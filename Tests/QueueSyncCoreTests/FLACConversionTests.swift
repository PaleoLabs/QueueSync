//
//  FLACConversionTests.swift
//  QueueSyncCoreTests
//
//  Converting to FLAC (#129): Apple Lossless becomes FLAC with identical
//  samples at the same bit depth and rate, the sample count and MD5 the
//  encoder writes, the library's tags, and a cover only when the song has
//  none. Needs the Mac's audio encoders: run `swift test` in the Terminal
//  panel, not a sandboxed shell.
//

import AudioToolbox
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import QueueSyncCore

@Suite struct FLACConversionTests {

    /// A stereo WAV of a tone with a little noise, at `bits` (16 or 24).
    static func wav(bits: Int, rate: Int = 44_100, frames: Int = 30_000) -> Data {
        var pcm = Data(capacity: frames * 2 * bits / 8)
        var noise: UInt32 = 1
        let amplitude = Double(1 << (bits - 2))
        for i in 0..<frames {
            for channel in 0..<2 {
                noise = noise &* 1_664_525 &+ 1_013_904_223
                let tone = sin(Double(i) * 2 * .pi * Double(440 + 110 * channel) / Double(rate)) * amplitude
                let sample = Int32(tone) + Int32(noise >> 24) - 128
                for byte in 0..<(bits / 8) { pcm.append(UInt8(truncatingIfNeeded: sample >> (8 * byte))) }
            }
        }
        func le32(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)] }
        let blockAlign = 2 * bits / 8
        var out = Data("RIFF".utf8) + le32(36 + pcm.count) + Data("WAVEfmt ".utf8)
        out += le32(16) + [1, 0, 2, 0] + le32(rate) + le32(rate * blockAlign)
        out += [UInt8(blockAlign), 0, UInt8(bits), 0]
        out += Data("data".utf8) + le32(pcm.count)
        return out + pcm
    }

    /// A real baseline JPEG, `size` pixels square.
    static func jpeg(size: Int = 64) throws -> Data {
        let context = try #require(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 0.8, green: 0.2, blue: 0.1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        let image = try #require(context.makeImage())
        return try #require(CoverImage.baselineJPEG(from: image, width: size, height: size, quality: 0.8))
    }

    /// Every sample of a file, decoded to float.
    static func samples(_ url: URL) throws -> (samples: [Float], rate: Double) {
        var opened: ExtAudioFileRef?
        #expect(ExtAudioFileOpenURL(url as CFURL, &opened) == noErr)
        let file = try #require(opened)
        defer { ExtAudioFileDispose(file) }
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileDataFormat, &size, &format)
        var pcm = AudioStreamBasicDescription(
            mSampleRate: format.mSampleRate, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked, mBytesPerPacket: 8, mFramesPerPacket: 1,
            mBytesPerFrame: 8, mChannelsPerFrame: 2, mBitsPerChannel: 32, mReserved: 0)
        ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat, size, &pcm)
        var out: [Float] = []
        var buffer = [Float](repeating: 0, count: 8192)
        while true {
            var frames: UInt32 = 4096
            let status = buffer.withUnsafeMutableBytes { bytes -> OSStatus in
                var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(
                    mNumberChannels: 2, mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
                return ExtAudioFileRead(file, &frames, &list)
            }
            #expect(status == noErr)
            if frames == 0 || status != noErr { break }
            out += buffer.prefix(Int(frames) * 2)
        }
        return (out, format.mSampleRate)
    }

    static func tags() -> ConversionTags {
        var tags = ConversionTags(makeCopyableTrack(id: "1", title: "Tone"))
        tags.artist = "Artist"
        tags.album = "Album"
        tags.trackNumber = 2
        return tags
    }

    /// WAV → ALAC → FLAC in a fresh folder; returns the ALAC and FLAC files.
    static func alacThenFLAC(bits: Int, rate: Int = 44_100, alacCover: Data? = nil, flacCover: Data? = nil)
        async throws -> (alac: URL, flac: URL) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "FLACConversion-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let source = folder.appending(path: "tone.wav")
        try wav(bits: bits, rate: rate).write(to: source)
        let alac = folder.appending(path: "tone.m4a")
        try await AudioConverter.convert(source, to: alac, target: .alac, tags: tags(), cover: alacCover)
        let flac = folder.appending(path: "tone.flac")
        try await AudioConverter.convert(alac, to: flac, target: .flac, tags: tags(), cover: flacCover)
        return (alac, flac)
    }

    @Test("Apple Lossless → FLAC: identical samples, 16 bits, and the encoder's sample count and MD5")
    func identical16() async throws {
        let (alac, flac) = try await Self.alacThenFLAC(bits: 16)
        let a = try Self.samples(alac), f = try Self.samples(flac)
        #expect(a.samples.count == 60_000)
        #expect(f.samples == a.samples)
        #expect(f.rate == 44_100)
        let info = try FLACTags.readMetadata(Data(contentsOf: flac)).blocks[0].body
        #expect(FLACTags.streamInfoSamples(info) == 30_000)
        #expect(FLACTags.streamInfoMD5(info) != Data(count: 16))
        #expect(([UInt8](info)[12] & 0x01) << 4 | [UInt8](info)[13] >> 4 == 15)   // bits − 1
    }

    @Test("24-bit, 96 kHz Apple Lossless stays 24-bit, 96 kHz, with identical samples")
    func identical24() async throws {
        let (alac, flac) = try await Self.alacThenFLAC(bits: 24, rate: 96_000)
        let a = try Self.samples(alac), f = try Self.samples(flac)
        #expect(f.samples == a.samples)
        #expect(f.rate == 96_000)
        let info = [UInt8](try FLACTags.readMetadata(Data(contentsOf: flac)).blocks[0].body)
        #expect((info[12] & 0x01) << 4 | info[13] >> 4 == 23)
    }

    @Test("The library's tags are written; the added cover goes in when the song has none")
    func tagsAndCover() async throws {
        let cover = try Self.jpeg()
        let (_, flac) = try await Self.alacThenFLAC(bits: 16, flacCover: cover)
        let metadata = try FLACTags.readMetadata(Data(contentsOf: flac))
        let fields = try #require(metadata.comments.flatMap(FLACTags.commentFields))
        #expect(fields.contains("TITLE=Tone") && fields.contains("ARTIST=Artist") && fields.contains("ALBUM=Album"))
        #expect(fields.contains("TRACKNUMBER=2"))
        let picture = try #require(metadata.blocks.first { $0.type == FLACTags.BlockType.picture })
        #expect(picture.body.suffix(cover.count) == cover)
        let bytes = [UInt8](picture.body)
        #expect(Array(bytes[22..<30]) == [0, 0, 0, 64, 0, 0, 0, 64])       // width, height
    }

    @Test("A song with artwork of its own keeps it; the added cover isn't used")
    func ownArtwork() async throws {
        let own = try Self.jpeg(size: 32), added = try Self.jpeg(size: 48)
        let (_, flac) = try await Self.alacThenFLAC(bits: 16, alacCover: own, flacCover: added)
        let pictures = try FLACTags.readMetadata(Data(contentsOf: flac)).blocks.filter { $0.type == FLACTags.BlockType.picture }
        #expect(pictures.count == 1)
        #expect(pictures.first?.body.suffix(own.count) == own)
    }

    @Test("WAV → AAC and FLAC carry the other tags (#197): sort names, grouping, work, MusicBrainz IDs…")
    func otherTags() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "FLACConversion-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appending(path: "tone.wav")
        try Self.wav(bits: 16).write(to: source)
        let tags = ConvertedTagsTests.tags()
        for target in [ConversionTarget.aac(128), .flac] {
            let out = folder.appending(path: "tone.\(target.cardExtension)")
            try await AudioConverter.convert(source, to: out, target: target, tags: tags)
            #expect(SourceTagReader.tags(in: out) == ConvertedTagsTests.fileTags(), "\(target.displayName)")
            let items = try await AVURLAsset(url: out).load(.metadata)
            let titles = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierTitle)
            #expect(try await titles.first?.load(.stringValue) == "Tone", "\(target.displayName)")
            let duration = try await AVURLAsset(url: out).load(.duration)
            #expect(abs(duration.seconds - 30_000.0 / 44_100) < 0.03, "\(target.displayName)")
        }
        let m4a = try MP4Cover.readMoov(Data(contentsOf: folder.appending(path: "tone.m4a"))).data
        #expect(m4a.range(of: Data("sonm".utf8)) != nil && m4a.range(of: Data("soaa".utf8)) != nil)
    }

    @Test("AVFoundation reads the tags and the cover")
    func avFoundationReads() async throws {
        let (_, flac) = try await Self.alacThenFLAC(bits: 16, flacCover: try Self.jpeg())
        let items = try await AVURLAsset(url: flac).load(.metadata)
        let titles = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierTitle)
        let title = try await titles.first?.load(.stringValue)
        #expect(title == "Tone")
        #expect(!AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).isEmpty)
        let duration = try await AVURLAsset(url: flac).load(.duration)
        #expect(abs(duration.seconds - 30_000.0 / 44_100) < 0.01)
    }
}
