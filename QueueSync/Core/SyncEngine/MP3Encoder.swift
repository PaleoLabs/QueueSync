//
//  MP3Encoder.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  MP3 as a conversion target (#130). macOS reads MP3 but has no encoder
//  apps can use, so this uses LAME (Vendor/lame, LGPL; built as the app's
//  LAME framework, and as a C target for `swift test`).
//
//  HOW
//  - `AudioConverter.convert` has already opened the song with
//    `ExtAudioFile` and set it to decode to float32 interleaved PCM; this
//    reads it buffer by buffer and hands it to LAME.
//  - Constant bit rate (128–320 kbps), so size estimates hold as for AAC.
//    Joint stereo, or mono for a mono song. LAME quality 2 (its
//    "high quality" setting, as `-h`).
//  - Sample rate: 32, 44.1 and 48 kHz are kept; anything else becomes
//    44.1 or 48 kHz from the same family (96 → 48, 88.2 → 44.1,
//    22.05 → 44.1), then brought within the player's limit if it has one
//    (#165; 48 and 44.1 → 32 kHz on a 32 kHz player). LAME resamples.
//  - Gapless and length: LAME leaves an empty first frame; after the last
//    one it's replaced by the LAME "Info" tag, which holds the frame count
//    and the encoder delay and padding.
//  - Tags: the audio goes to a temp file on the Mac, then `ID3Tags` puts an
//    ID3v2.3 tag (the library's tags and a cover) in front as it's copied
//    to `destination`.
//
//  NOTE
//  Unlike the Mac's own encoders, LAME works inside a sandboxed shell, so
//  `MP3EncoderTests` run with the others.
//

import AudioToolbox
import AVFoundation
import Foundation
import LAME

extension AudioConverter {

    /// Frames read and encoded per buffer.
    private static let mp3FramesPerBuffer: Int32 = 8192

    /// The sample rate an MP3 gets: 32, 44.1 and 48 kHz as they are, else
    /// 44.1 or 48 kHz from the source's family.
    static func mp3SampleRate(_ rate: Double) -> Double {
        if [32_000, 44_100, 48_000].contains(rate) { return rate }
        return Int(rate) % 11_025 == 0 ? 44_100 : 48_000
    }

    /// Encodes the decoded `file` as MP3 at `bitrate` kbps into a temp file,
    /// then copies it to `destination` behind an ID3 tag.
    ///
    /// - Parameters:
    ///   - pcm: The client format `file` decodes to (float32 interleaved).
    ///   - cover: A cover for a song whose file has no artwork of its own.
    /// - Throws: `ConversionError`, `CancellationError`.
    static func convertToMP3(_ file: ExtAudioFileRef, from source: URL, pcm: AudioStreamBasicDescription,
                             totalFrames: Int64, bitrate: Int, limits: AudioLimits = .none,
                             to destination: URL, tags: ConversionTags,
                             cover: Data?, onFraction: (Double) -> Void) async throws {
        let channels = Int32(pcm.mChannelsPerFrame)
        guard let lame = lame_init() else { throw ConversionError.writerFailed("the MP3 encoder didn't start") }
        defer { lame_close(lame) }
        lame_set_in_samplerate(lame, Int32(pcm.mSampleRate))
        lame_set_out_samplerate(lame, Int32(limits.sampleRate(fitting: mp3SampleRate(pcm.mSampleRate))))
        lame_set_num_channels(lame, channels)
        lame_set_mode(lame, channels == 1 ? MONO : JOINT_STEREO)
        lame_set_VBR(lame, vbr_off)
        lame_set_brate(lame, Int32(bitrate))
        lame_set_quality(lame, 2)
        lame_set_write_id3tag_automatic(lame, 0)
        lame_set_bWriteVbrTag(lame, 1)
        let initStatus = lame_init_params(lame)
        guard initStatus >= 0 else {
            throw ConversionError.writerFailed("the MP3 encoder refused the settings (error \(initStatus))")
        }

        let raw = FileManager.default.temporaryDirectory.appending(path: "QueueSync-\(UUID().uuidString).mp3")
        defer { try? FileManager.default.removeItem(at: raw) }
        guard FileManager.default.createFile(atPath: raw.path, contents: nil) else {
            throw ConversionError.writerFailed("couldn't make a temporary file")
        }
        let output = try FileHandle(forUpdating: raw)
        defer { try? output.close() }

        // Pump: decode a buffer, encode it, until the end.
        var samples = [Float](repeating: 0, count: Int(mp3FramesPerBuffer * channels))
        // LAME's worst case for a buffer: 1.25 × samples + 7200 bytes.
        var encoded = [UInt8](repeating: 0, count: Int(mp3FramesPerBuffer) * 5 / 4 + 7200)
        var position: Int64 = 0
        while true {
            try Task.checkCancellation()
            var frames = UInt32(mp3FramesPerBuffer)
            let readStatus = samples.withUnsafeMutableBytes { bytes -> OSStatus in
                var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(
                    mNumberChannels: UInt32(channels), mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
                return ExtAudioFileRead(file, &frames, &list)
            }
            guard readStatus == noErr else { throw ConversionError.unreadable(readStatus) }
            guard frames > 0 else { break }
            let count = samples.withUnsafeBufferPointer { pcmBuffer in
                encoded.withUnsafeMutableBufferPointer { out in
                    channels == 1
                        ? lame_encode_buffer_ieee_float(lame, pcmBuffer.baseAddress, pcmBuffer.baseAddress,
                                                        Int32(frames), out.baseAddress, Int32(out.count))
                        : lame_encode_buffer_interleaved_ieee_float(lame, pcmBuffer.baseAddress, Int32(frames),
                                                                    out.baseAddress, Int32(out.count))
                }
            }
            guard count >= 0 else { throw ConversionError.writerFailed("MP3 encoding failed (error \(count))") }
            if count > 0 { try output.write(contentsOf: Data(encoded[0..<Int(count)])) }
            position += Int64(frames)
            if totalFrames > 0 { onFraction(min(1, Double(position) / Double(totalFrames))) }
            await Task.yield()
        }
        let tail = encoded.withUnsafeMutableBufferPointer { lame_encode_flush(lame, $0.baseAddress, Int32($0.count)) }
        guard tail >= 0 else { throw ConversionError.writerFailed("MP3 encoding failed (error \(tail))") }
        if tail > 0 { try output.write(contentsOf: Data(encoded[0..<Int(tail)])) }

        // The LAME tag replaces the empty frame at the start.
        var lameTag = [UInt8](repeating: 0, count: 2880)
        let tagSize = lame_get_lametag_frame(lame, &lameTag, lameTag.count)
        if tagSize > 0, tagSize <= lameTag.count {
            try output.seek(toOffset: 0)
            try output.write(contentsOf: Data(lameTag[0..<tagSize]))
        }
        let rawSize = try output.seekToEnd()
        try output.close()

        // Tags and picture: the file's own artwork, else the added cover.
        let items = (try? await AVURLAsset(url: source).load(.metadata)) ?? []
        var picture = cover
        if let art = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).first,
           let data = try? await art.load(.dataValue) {
            picture = data
        }
        let id3 = ID3Tags.tag(tags, picture: picture) ?? ID3Tags.tag(tags, picture: nil) ?? Data()
        try write([.bytes(id3), .source(offset: 0, length: rawSize)], from: raw, to: destination)
    }
}
