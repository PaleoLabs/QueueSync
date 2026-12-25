//
//  AudioConverter.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Makes a converted copy of a song (#14, #118, #129, #130): AAC or MP3 at
//  a bit rate, Apple Lossless, FLAC or WAV. Reads the Mac file, writes one
//  output file; the card-safe steps around it (temp folder, dates, rename)
//  are in `CardFileSystem.convertFromMac`.
//
//  HOW (from the spike on #14)
//  - Decode with `ExtAudioFile` to float32 interleaved PCM. Not
//    `AVAssetReader`: it drops ~1 ms off the end of ALAC songs, which
//    breaks gapless albums.
//  - Encode and tag with `AVAssetWriter`. AAC is constant bit rate, so
//    size estimates hold. The last buffer is trimmed to its real frame
//    count, or the output is padded.
//  - AAC's sample rate is capped at 48 kHz (88.2/176.4 → 44.1, 96/192 →
//    48); the writer resamples with exact length. ALAC and WAV keep the
//    source's rate and its bit depth, 16 or 24 (`losslessBitDepth`, #262).
//  - Tags: an MPEG-4 source's own tags are copied, minus its gapless
//    info (`iTunSMPB`), which the writer writes afresh. Other sources get
//    the library's tags plus the file's artwork. WAV gets no tags.
//    What AVFoundation can't write (sort names, work, `----` items;
//    `MP4Tags`, #197) is added after: the writer then writes to a temp
//    file on the Mac, copied to `destination` with the items added.
//    For embedded covers (#111) a cover is added when the file has none.
//  - FLAC (#129): `AVAssetWriter` can't write it, so `ExtAudioFile`
//    encodes (AudioToolbox's FLAC encoder, at the source's bit depth, 16
//    or 24, and rate) into a temp file on the Mac. The encoder fills in
//    the sample count and the audio's MD5 but writes no tags, so
//    `FLACTags` then writes the library's tags and a picture (the file's
//    own artwork, else the added cover) as it copies the file to
//    `destination`.
//  - MP3 (#130): LAME, in `MP3Encoder.swift`.
//  - Mono stays mono; more than two channels isn't converted.
//  - Player limits (#165, `ConversionTarget.limits`): the sample rate is
//    brought down to the highest the player plays in the same family
//    (96 → 48 kHz, 88.2 → 44.1 kHz), and the bit depth to its limit (24 →
//    16, no dither). Lossless copies are resampled as they're decoded
//    (`ExtAudioFile`, mastering quality); AAC by the writer and MP3 by
//    LAME, as before, at a rate within the limit.
//
//  NOTE
//  Audio encoders aren't available inside a sandboxed shell: try this in
//  the app or the Terminal panel.
//

import AudioToolbox
import AVFoundation
import CoreMedia
import Foundation

/// The library's tags for a song, written into converted files whose
/// source isn't MPEG-4 (an MP3's ID3 tags don't carry over by themselves).
struct ConversionTags: Sendable {
    var title: String
    var artist: String?
    var albumArtist: String?
    var album: String?
    var genre: String?
    var composer: String?
    var year: Int?
    var trackNumber: Int
    var discNumber: Int
    var discCount: Int
    var isCompilation: Bool
    /// Lyrics read from the song file (`LyricsReader`, #196): the library
    /// has no lyrics text. `nil` for none.
    var lyrics: String? = nil
    /// From the library (#197): tracks on the disc, sort names, grouping,
    /// comments, BPM.
    var trackCount: Int
    var sortTitle: String?
    var sortArtist: String?
    var sortAlbum: String?
    var sortAlbumArtist: String?
    var sortComposer: String?
    var grouping: String?
    var comments: String?
    var bpm: Int?
    /// Read from the song file (`SourceTagReader`, #197): work and
    /// movement, ReplayGain, copyright, label, ISRC, MusicBrainz IDs.
    var file = SourceTags()

    init(_ track: Track) {
        trackCount = track.trackCount ?? 0
        sortTitle = track.sortTitle
        sortArtist = track.sortArtist
        sortAlbum = track.sortAlbum
        sortAlbumArtist = track.sortAlbumArtist
        sortComposer = track.sortComposer
        grouping = track.grouping
        comments = track.comments
        bpm = track.bpm
        title = track.title
        artist = track.artist
        albumArtist = track.albumArtist
        album = track.album
        genre = track.genre
        composer = track.composer
        year = track.year
        trackNumber = track.trackNumber
        discNumber = track.discNumber
        discCount = track.discCount
        isCompilation = track.isCompilation
    }
}

/// Why a conversion failed.
enum ConversionError: LocalizedError, Equatable {
    case unreadable(OSStatus)
    case tooManyChannels(Int)
    case writerFailed(String)
    /// The drive it was written to is full (`OutOfSpace` words it).
    case outOfSpace

    /// The writer's own error, telling a full drive apart from the rest.
    static func writing(_ error: Error?, otherwise reason: String) -> ConversionError {
        guard let error else { return .writerFailed(reason) }
        return OutOfSpace.isCause(of: error) ? .outOfSpace : .writerFailed(error.localizedDescription)
    }

    var errorDescription: String? {
        switch self {
        case .unreadable(let status):
            return "The song file on your Mac couldn't be decoded (error \(status))."
        case .tooManyChannels(let count):
            return "Only mono and stereo songs can be converted; this one has \(count) channels."
        case .writerFailed(let reason):
            return "The song couldn't be converted: \(reason)"
        case .outOfSpace:
            return "There isn't enough space."
        }
    }
}

enum AudioConverter {

    /// Frames decoded per buffer.
    private static let framesPerBuffer: UInt32 = 8192

    /// Converts `source` into a new file at `destination`.
    ///
    /// - Parameters:
    ///   - source: The Mac file. Opened read-only.
    ///   - destination: Where to write; must not exist. Its extension
    ///     doesn't matter (the file type is set explicitly).
    ///   - target: The format (and AAC or MP3 bit rate) to write.
    ///   - tags: The library's tags, for sources that aren't MPEG-4.
    ///   - cover: A cover to add when the source has no artwork of its own
    ///     (embedded covers, #111). Never replaces the file's own.
    ///   - onFraction: Called with how much is done (0…1) after each buffer.
    /// - Throws: `ConversionError`, `CancellationError`.
    static func convert(_ source: URL, to destination: URL, target: ConversionTarget, tags: ConversionTags,
                        cover: Data? = nil, onFraction: (Double) -> Void = { _ in }) async throws {
        var opened: ExtAudioFileRef?
        let status = ExtAudioFileOpenURL(source as CFURL, &opened)
        guard status == noErr, let file = opened else { throw ConversionError.unreadable(status) }
        defer { ExtAudioFileDispose(file) }

        var sourceFormat = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileDataFormat, &size, &sourceFormat)
        var totalFrames: Int64 = 0
        size = UInt32(MemoryLayout<Int64>.size)
        ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileLengthFrames, &size, &totalFrames)
        let channels = sourceFormat.mChannelsPerFrame, rate = sourceFormat.mSampleRate
        guard channels == 1 || channels == 2 else { throw ConversionError.tooManyChannels(Int(channels)) }
        let limits = target.limits ?? .none
        // Lossless copies are resampled as they're decoded; AAC and MP3 by
        // their encoders.
        let decodeRate = target.format.isLossyTarget ? rate : limits.sampleRate(fitting: rate)

        // Decode to float32 interleaved PCM.
        var pcm = AudioStreamBasicDescription(
            mSampleRate: decodeRate, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 4 * channels, mFramesPerPacket: 1, mBytesPerFrame: 4 * channels,
            mChannelsPerFrame: channels, mBitsPerChannel: 32, mReserved: 0)
        let setStatus = ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat,
                                                UInt32(MemoryLayout<AudioStreamBasicDescription>.size), &pcm)
        guard setStatus == noErr else { throw ConversionError.unreadable(setStatus) }
        if decodeRate != rate {
            useBestResampler(file)
            totalFrames = Int64((Double(totalFrames) * decodeRate / rate).rounded())
        }
        var formatDescription: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &pcm, layoutSize: 0, layout: nil, magicCookieSize: 0,
                                       magicCookie: nil, extensions: nil, formatDescriptionOut: &formatDescription)
        guard let formatDescription else { throw ConversionError.writerFailed("no audio format") }

        if target.format == .mp3 {
            try await convertToMP3(file, from: source, pcm: pcm, totalFrames: totalFrames,
                                   bitrate: target.bitrate ?? MusicConversion.defaultBitrate, limits: limits,
                                   to: destination,
                                   tags: tags, cover: cover, onFraction: onFraction)
            return
        }
        if target.format == .flac {
            try await convertToFLAC(file, from: source, sourceFormat: sourceFormat, pcm: pcm, totalFrames: totalFrames,
                                    limits: limits, to: destination, tags: tags, cover: cover, onFraction: onFraction)
            return
        }

        // The writer. Tags AVFoundation can't write (#197, `MP4Tags`) are
        // added afterwards, so then it writes to a temp file on the Mac.
        let isWAV = target.format == .wav
        let extraItems = isWAV || isMPEG4(source) ? Data() : MP4Tags.items(tags)
        let output = extraItems.isEmpty
            ? destination
            : FileManager.default.temporaryDirectory.appending(path: "QueueSync-\(UUID().uuidString).m4a")
        defer { if output != destination { try? FileManager.default.removeItem(at: output) } }
        let writer: AVAssetWriter
        do { writer = try AVAssetWriter(outputURL: output, fileType: isWAV ? .wav : .m4a) }
        catch { throw ConversionError.writing(error, otherwise: "couldn't start") }
        let input = AVAssetWriterInput(mediaType: .audio,
                                       outputSettings: outputSettings(target, source: sourceFormat, rate: decodeRate))
        input.expectsMediaDataInRealTime = false
        guard writer.canAdd(input) else { throw ConversionError.writerFailed("settings not accepted") }
        writer.add(input)
        if !isWAV { writer.metadata = try await metadata(for: source, tags: tags, cover: cover) }
        guard writer.startWriting() else {
            throw ConversionError.writing(writer.error, otherwise: "couldn't start")
        }
        writer.startSession(atSourceTime: .zero)

        // Pump: decode a buffer, hand it to the writer, until the end.
        var position: Int64 = 0
        do {
            while true {
                try Task.checkCancellation()
                while !input.isReadyForMoreMediaData {
                    if writer.status == .failed { throw ConversionError.writing(writer.error, otherwise: "failed") }
                    try await Task.sleep(for: .milliseconds(2))
                }
                guard let buffer = try nextBuffer(file, channels: channels, rate: decodeRate, position: position,
                                                  format: formatDescription) else { break }
                position += Int64(CMSampleBufferGetNumSamples(buffer))
                guard input.append(buffer) else {
                    throw ConversionError.writing(writer.error, otherwise: "couldn't add audio")
                }
                if totalFrames > 0 { onFraction(min(1, Double(position) / Double(totalFrames))) }
            }
        } catch {
            writer.cancelWriting()
            throw error
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw ConversionError.writing(writer.error, otherwise: "didn't finish")
        }
        if output != destination {
            guard let made = FileSource(output) else { throw ConversionError.writerFailed("the converted file couldn't be read back") }
            // A file the tag writer refuses is copied as it is: the
            // library's main tags are already in it.
            let pieces = MP4Cover.pieces(for: made, addingItems: extraItems)
                ?? [.source(offset: 0, length: made.size)]
            try write(pieces, from: output, to: destination)
        }
    }

    /// `true` for an MPEG-4 source (AAC or Apple Lossless), whose own tags
    /// are copied into the converted file.
    static func isMPEG4(_ source: URL) -> Bool {
        AudioFormat.candidates(forExtension: source.pathExtension).contains(.alac)
    }

    /// Makes `file`'s decoder resample at its best (mastering) quality.
    /// Failures are ignored: the default resampler still gives the right
    /// rate and length.
    private static func useBestResampler(_ file: ExtAudioFileRef) {
        var converter: AudioConverterRef?
        var size = UInt32(MemoryLayout<AudioConverterRef?>.size)
        guard ExtAudioFileGetProperty(file, kExtAudioFileProperty_AudioConverter, &size, &converter) == noErr,
              let converter else { return }
        var complexity = kAudioConverterSampleRateConverterComplexity_Mastering
        AudioConverterSetProperty(converter, kAudioConverterSampleRateConverterComplexity,
                                  UInt32(MemoryLayout<UInt32>.size), &complexity)
        var quality = UInt32(kAudioConverterQuality_Max)
        AudioConverterSetProperty(converter, kAudioConverterSampleRateConverterQuality,
                                  UInt32(MemoryLayout<UInt32>.size), &quality)
        // Tells ExtAudioFile the converter's settings changed (a NULL
        // CFArrayRef).
        var config: UnsafeRawPointer? = nil
        ExtAudioFileSetProperty(file, kExtAudioFileProperty_ConverterConfig,
                                UInt32(MemoryLayout<UnsafeRawPointer?>.size), &config)
    }

    /// The writer's settings for a target.
    ///
    /// - Parameter rate: The rate the audio is decoded at (the source's,
    ///   or for a lossless target already within the player's limits).
    private static func outputSettings(_ target: ConversionTarget, source: AudioStreamBasicDescription,
                                       rate: Double) -> [String: Any] {
        let channels = Int(source.mChannelsPerFrame)
        let limits = target.limits ?? .none
        switch target.format {
        case .aac:
            return [AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: limits.sampleRate(fitting: aacSampleRate(rate)),
                    AVNumberOfChannelsKey: channels,
                    AVEncoderBitRateKey: (target.bitrate ?? MusicConversion.defaultBitrate) * 1000,
                    AVEncoderBitRateStrategyKey: AVAudioBitRateStrategy_Constant]
        case .alac:
            let bits = limits.bitDepth(fitting: losslessBitDepth(source))
            return [AVFormatIDKey: kAudioFormatAppleLossless, AVSampleRateKey: rate,
                    AVNumberOfChannelsKey: channels, AVEncoderBitDepthHintKey: bits]
        default:
            let bits = limits.bitDepth(fitting: losslessBitDepth(source))
            return [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
                    AVLinearPCMBitDepthKey: bits, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
                    AVLinearPCMIsNonInterleaved: false]
        }
    }

    /// The bit depth of a lossless copy: 24 for a source deeper than 16
    /// bits, else 16. A lossless source tells its depth in its flags (its
    /// bits per channel is 0); a lossy one has none, so 16.
    static func losslessBitDepth(_ source: AudioStreamBasicDescription) -> Int {
        losslessBitDepth(AudioShape.bitDepth(of: source))
    }

    /// The same, from a source's depth in bits (`nil` for a lossy one).
    static func losslessBitDepth(_ bits: Int?) -> Int {
        (bits ?? 16) > 16 ? 24 : 16
    }

    /// AAC's sample rate: the source's up to 48 kHz, else 44.1 or 48 kHz
    /// from the same family.
    static func aacSampleRate(_ rate: Double) -> Double {
        guard rate > 48_000 else { return rate }
        return Int(rate) % 44_100 == 0 ? 44_100 : 48_000
    }

    /// Decodes the next buffer, or `nil` at the end. The last buffer holds
    /// only its real frames.
    private static func nextBuffer(_ file: ExtAudioFileRef, channels: UInt32, rate: Double, position: Int64,
                                   format: CMAudioFormatDescription) throws -> CMSampleBuffer? {
        let bytesPerFrame = Int(4 * channels)
        let capacity = Int(framesPerBuffer) * bytesPerFrame
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: capacity,
                                           blockAllocator: nil, customBlockSource: nil, offsetToData: 0,
                                           dataLength: capacity, flags: kCMBlockBufferAssureMemoryNowFlag,
                                           blockBufferOut: &block)
        guard let block else { throw ConversionError.writerFailed("out of memory") }
        var pointer: UnsafeMutablePointer<CChar>?
        CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: nil,
                                    dataPointerOut: &pointer)
        var list = AudioBufferList(mNumberBuffers: 1,
                                   mBuffers: AudioBuffer(mNumberChannels: channels, mDataByteSize: UInt32(capacity),
                                                         mData: pointer))
        var frames = framesPerBuffer
        let status = ExtAudioFileRead(file, &frames, &list)
        guard status == noErr else { throw ConversionError.unreadable(status) }
        guard frames > 0 else { return nil }

        var data = block
        if frames < framesPerBuffer {
            var trimmed: CMBlockBuffer?
            CMBlockBufferCreateWithBufferReference(allocator: nil, referenceBuffer: block, offsetToData: 0,
                                                   dataLength: Int(frames) * bytesPerFrame, flags: 0,
                                                   blockBufferOut: &trimmed)
            guard let trimmed else { throw ConversionError.writerFailed("out of memory") }
            data = trimmed
        }
        var sample: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: nil, dataBuffer: data, formatDescription: format, sampleCount: CMItemCount(frames),
            presentationTimeStamp: CMTime(value: position, timescale: CMTimeScale(rate)),
            packetDescriptions: nil, sampleBufferOut: &sample)
        guard let sample else { throw ConversionError.writerFailed("couldn't make a sample buffer") }
        return sample
    }

    // MARK: - FLAC (#129)

    /// Encodes the decoded `file` as FLAC into a temp file on the Mac, then
    /// copies it to `destination` with tags and a picture (`FLACTags`).
    private static func convertToFLAC(_ file: ExtAudioFileRef, from source: URL,
                                      sourceFormat: AudioStreamBasicDescription, pcm: AudioStreamBasicDescription,
                                      totalFrames: Int64, limits: AudioLimits, to destination: URL,
                                      tags: ConversionTags, cover: Data?,
                                      onFraction: (Double) -> Void) async throws {
        let channels = pcm.mChannelsPerFrame
        let bits = limits.bitDepth(fitting: losslessBitDepth(sourceFormat))
        var flac = AudioStreamBasicDescription()
        flac.mFormatID = kAudioFormatFLAC
        flac.mSampleRate = pcm.mSampleRate
        flac.mChannelsPerFrame = channels
        flac.mFormatFlags = bits == 24 ? kAppleLosslessFormatFlag_24BitSourceData : kAppleLosslessFormatFlag_16BitSourceData
        var infoSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        AudioFormatGetProperty(kAudioFormatProperty_FormatInfo, 0, nil, &infoSize, &flac)

        let raw = FileManager.default.temporaryDirectory.appending(path: "QueueSync-\(UUID().uuidString).flac")
        defer { try? FileManager.default.removeItem(at: raw) }
        var created: ExtAudioFileRef?
        let createStatus = ExtAudioFileCreateWithURL(raw as CFURL, kAudioFileFLACType, &flac, nil,
                                                     AudioFileFlags.eraseFile.rawValue, &created)
        guard createStatus == noErr, let output = created else {
            throw ConversionError.writerFailed("the FLAC encoder didn't start (error \(createStatus))")
        }
        var client = pcm
        let clientStatus = ExtAudioFileSetProperty(output, kExtAudioFileProperty_ClientDataFormat,
                                                   UInt32(MemoryLayout<AudioStreamBasicDescription>.size), &client)
        guard clientStatus == noErr else {
            ExtAudioFileDispose(output)
            throw ConversionError.writerFailed("the FLAC encoder refused the audio (error \(clientStatus))")
        }

        // Pump: decode a buffer, encode it, until the end.
        var position: Int64 = 0
        var samples = [Float](repeating: 0, count: Int(framesPerBuffer * channels))
        do {
            while true {
                try Task.checkCancellation()
                var frames = framesPerBuffer
                let status = samples.withUnsafeMutableBytes { bytes -> OSStatus in
                    var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(
                        mNumberChannels: channels, mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
                    let read = ExtAudioFileRead(file, &frames, &list)
                    guard read == noErr, frames > 0 else { return read }
                    list.mBuffers.mDataByteSize = frames * 4 * channels
                    return ExtAudioFileWrite(output, frames, &list)
                }
                guard status == noErr else { throw ConversionError.writerFailed("FLAC encoding failed (error \(status))") }
                guard frames > 0 else { break }
                position += Int64(frames)
                if totalFrames > 0 { onFraction(min(1, Double(position) / Double(totalFrames))) }
                await Task.yield()
            }
        } catch {
            ExtAudioFileDispose(output)
            throw error
        }
        let closeStatus = ExtAudioFileDispose(output)
        guard closeStatus == noErr else { throw ConversionError.writerFailed("the FLAC file didn't finish (error \(closeStatus))") }

        // Tags and picture: the file's own artwork, else the added cover.
        let items = (try? await AVURLAsset(url: source).load(.metadata)) ?? []
        var picture = cover
        if let art = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).first,
           let data = try? await art.load(.dataValue) {
            picture = data
        }
        guard let pieces = FLACTags.pieces(for: raw, cover: picture, comments: FLACComments(tags),
                                           totalSamples: UInt64(position)) else {
            throw ConversionError.writerFailed("the FLAC file couldn't be read back")
        }
        try write(pieces, from: raw, to: destination)
    }

    /// Writes `pieces` of `source` to a new file at `destination`.
    static func write(_ pieces: [CopyPiece], from source: URL, to destination: URL) throws {
        guard FileManager.default.createFile(atPath: destination.path, contents: nil) else {
            if errno == ENOSPC { throw ConversionError.outOfSpace }
            throw ConversionError.writerFailed("couldn't create the file")
        }
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        for piece in pieces {
            switch piece {
            case .bytes(let data):
                try output.write(contentsOf: data)
            case .source(let offset, let length):
                try input.seek(toOffset: offset)
                var left = length
                while left > 0 {
                    let count: Int = try autoreleasepool {
                        guard let chunk = try input.read(upToCount: Int(min(left, 1 << 20))), !chunk.isEmpty else { return 0 }
                        try output.write(contentsOf: chunk)
                        return chunk.count
                    }
                    guard count > 0 else { throw ConversionError.writerFailed("the converted file ended early") }
                    left -= UInt64(count)
                }
            }
        }
    }

    /// The tags for a converted MPEG-4 file.
    private static func metadata(for source: URL, tags: ConversionTags, cover: Data?) async throws -> [AVMetadataItem] {
        let items = (try? await AVURLAsset(url: source).load(.metadata)) ?? []
        let sourceIsMPEG4 = isMPEG4(source)
        let hasOwnArtwork = !AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork)
            .isEmpty
        // An added cover (#111), only when the file has none of its own.
        var added: AVMetadataItem?
        if let cover, !hasOwnArtwork {
            let item = AVMutableMetadataItem()
            item.identifier = .iTunesMetadataCoverArt
            item.value = cover as NSData
            let isPNG = cover.starts(with: [0x89, 0x50, 0x4E, 0x47])
            item.dataType = (isPNG ? kCMMetadataBaseDataType_PNG : kCMMetadataBaseDataType_JPEG) as String
            added = item
        }
        if sourceIsMPEG4 {
            return items.filter { $0.identifier?.rawValue != "itlk/com.apple.iTunes.iTunSMPB" } + [added].compactMap { $0 }
        }
        var out: [AVMetadataItem] = []
        func add(_ id: AVMetadataIdentifier, _ value: (NSCopying & NSObjectProtocol)?, dataType: String? = nil) {
            guard let value else { return }
            let item = AVMutableMetadataItem()
            item.identifier = id
            item.value = value
            if let dataType { item.dataType = dataType }
            out.append(item)
        }
        add(.iTunesMetadataSongName, tags.title as NSString)
        add(.iTunesMetadataArtist, tags.artist as NSString?)
        add(.iTunesMetadataAlbumArtist, tags.albumArtist as NSString?)
        add(.iTunesMetadataAlbum, tags.album as NSString?)
        add(.iTunesMetadataUserGenre, tags.genre as NSString?)
        add(.iTunesMetadataComposer, tags.composer as NSString?)
        add(.iTunesMetadataReleaseDate, tags.year.map { String($0) as NSString })
        if tags.trackNumber > 0 {
            add(.iTunesMetadataTrackNumber, numberPair(tags.trackNumber, of: tags.trackCount) as NSData,
                dataType: kCMMetadataBaseDataType_RawData as String)
        }
        if tags.discNumber > 0 {
            add(.iTunesMetadataDiscNumber, numberPair(tags.discNumber, of: tags.discCount) as NSData,
                dataType: kCMMetadataBaseDataType_RawData as String)
        }
        add(.iTunesMetadataLyrics, tags.lyrics as NSString?)
        if tags.isCompilation {
            add(.iTunesMetadataDiscCompilation, Data([1]) as NSData, dataType: kCMMetadataBaseDataType_RawData as String)
        }
        // The file's own artwork (ID3, AIFF), whatever key space it's in.
        if let art = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).first,
           let data = try? await art.load(.dataValue) {
            let isPNG = data.starts(with: [0x89, 0x50, 0x4E, 0x47])
            add(.iTunesMetadataCoverArt, data as NSData,
                dataType: (isPNG ? kCMMetadataBaseDataType_PNG : kCMMetadataBaseDataType_JPEG) as String)
        }
        if let added { out.append(added) }
        return out
    }

    /// iTunes' `trkn`/`disk` value: number and total, big-endian, padded.
    private static func numberPair(_ number: Int, of total: Int) -> Data {
        let n = UInt16(clamping: number), t = UInt16(clamping: total)
        return Data([0, 0, UInt8(n >> 8), UInt8(n & 0xFF), UInt8(t >> 8), UInt8(t & 0xFF), 0, 0])
    }
}
