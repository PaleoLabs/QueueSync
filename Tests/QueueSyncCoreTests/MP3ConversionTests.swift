//
//  MP3ConversionTests.swift
//  QueueSyncCoreTests
//
//  MP3 as a conversion target (#130): where it sits in the lists, the
//  first choice and "higher bit rate" format on players that play MP3 but
//  not AAC, the ID3 tag, and a real encode with LAME (which, unlike the
//  Mac's own encoders, works inside a sandboxed shell).
//

import AudioToolbox
import Foundation
import Testing
@testable import QueueSyncCore

@Suite struct MP3ConversionTests {

    /// A budget player: MP3, WMA-like extras aside, FLAC and WAV, no AAC.
    static let mp3Only = AudioFormatTests.profile([.mp3, .flac, .wav])

    // MARK: Model

    @Test("An MP3 target: .mp3 on the card, a name with its bit rate, a constant-bit-rate size")
    func target() {
        let target = ConversionTarget.mp3(192)
        #expect(target.cardExtension == "mp3")
        #expect(target.displayName == "MP3 192 kbps")
        #expect(ConversionTarget(format: .mp3, bitrate: nil).normalized == .mp3(MusicConversion.defaultBitrate))
        let song = makeCopyableTrack(id: "1", title: "Song", fileURL: URL(filePath: "/tmp/a.m4a"))
        #expect(ConversionEstimate.bytes(song, .mp3(192)) == ConversionEstimate.bytes(song, .aac(192)))
    }

    @Test("First choice: MP3 256 on a player that plays MP3 but not AAC, even with FLAC")
    func firstChoice() {
        #expect(AudioEncoders.firstChoice(playable: [.mp3, .flac, .wav]) == .mp3(256))
        #expect(AudioEncoders.firstChoice(playable: [.mp3]) == .mp3(256))
        #expect(AudioEncoders.firstChoice(playable: [.mp3, .aac]) == .aac(256))
        #expect(AudioEncoders.firstChoice(playable: [.mp3, .aac, .flac]) == .flac)
    }

    @Test("Higher bit rate songs shrink to AAC where it plays, else MP3")
    func shrinkFormat() {
        #expect(AudioEncoders.shrinkFormat(playable: [.mp3, .aac]) == .aac)
        #expect(AudioEncoders.shrinkFormat(playable: [.mp3, .flac]) == .mp3)
        #expect(AudioEncoders.shrinkFormat(playable: [.flac, .wav]) == nil)
    }

    @Test("On an MP3-only player: AAC songs become MP3, big MP3s shrink, small ones are copied")
    func chooser() {
        let unplayable = ConversionTests.chooser(MusicConversion(convertUnplayable: true), profile: Self.mp3Only)
        #expect(unplayable.choose(for: ConversionTests.song("aiff")) == .convert(.mp3(256)))
        #expect(unplayable.choose(for: ConversionTests.song("aiff")).cardExtension == "mp3")

        let shrink = ConversionTests.chooser(MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 192),
                                             profile: Self.mp3Only)
        #expect(shrink.choose(for: ConversionTests.song("mp3", kbps: 320)) == .convert(.mp3(192)))
        #expect(shrink.choose(for: ConversionTests.song("mp3", kbps: 128)) == .copy(cardExtension: "mp3"))
        #expect(shrink.choose(for: ConversionTests.song("wav")) == .convert(.mp3(192)))

        let both = ConversionTests.chooser(MusicConversion(convertUnplayable: true, target: .flac,
                                                           shrinkHighBitRate: true, shrinkBitrate: 128),
                                           profile: Self.mp3Only)
        #expect(both.choose(for: ConversionTests.song("aiff")) == .convert(.mp3(128)))
    }

    @Test("Higher bit rate songs: AAC by default, MP3 when picked, back to AAC where MP3 isn't played (#166)")
    func pickedShrinkFormat() {
        #expect(MusicConversion(shrinkBitrate: 192).shrinkTarget(playable: [.mp3, .aac]) == .aac(192))
        let mp3 = MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 192, shrinkFormat: .mp3)
        #expect(mp3.shrinkTarget(playable: [.mp3, .aac]) == .mp3(192))
        #expect(mp3.shrinkTarget(playable: [.aac, .alac]) == .aac(192))
        #expect(MusicConversion(shrinkFormat: .flac).shrinkTarget(playable: [.mp3, .aac]) == .aac(256))
        #expect(mp3.shrinkTarget(playable: [.flac]) == nil)

        let chooser = ConversionTests.chooser(mp3, profile: AudioFormatTests.profile([.mp3, .aac, .alac, .wav]))
        #expect(chooser.choose(for: ConversionTests.song("wav")) == .convert(.mp3(192)))
        #expect(chooser.choose(for: ConversionTests.song("mp3", kbps: 320)) == .convert(.mp3(192)))
        #expect(chooser.choose(for: ConversionTests.song("m4a", kbps: 256)) == .convert(.mp3(192)))
        #expect(chooser.choose(for: ConversionTests.song("m4a", kbps: 128)) == .copy(cardExtension: "m4a"))
    }

    @Test("The picked format survives a save; settings saved before it load as AAC")
    func savedShrinkFormat() throws {
        let picked = MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 320, shrinkFormat: .mp3)
        let round = try JSONDecoder().decode(MusicConversion.self, from: JSONEncoder().encode(picked))
        #expect(round.shrinkFormat == .mp3 && round.shrinkBitrate == 320)
        let old = #"{"shrinkHighBitRate":true,"shrinkBitrate":192}"#
        let loaded = try JSONDecoder().decode(MusicConversion.self, from: Data(old.utf8))
        #expect(loaded.shrinkFormat == nil)
        #expect(loaded.shrinkTarget(playable: [.mp3, .aac]) == .aac(192))
    }

    @Test("A picked MP3 target survives a save")
    func saved() throws {
        let conversion = MusicConversion(convertUnplayable: true, target: .mp3(320))
        let round = try JSONDecoder().decode(MusicConversion.self, from: JSONEncoder().encode(conversion))
        #expect(round.target == .mp3(320))
        #expect(round.unplayableTarget(playable: [.mp3, .flac]) == .mp3(320))
        #expect(round.unplayableTarget(playable: [.aac, .flac]) == .flac)
    }

    @Test("Sample rates: 32, 44.1 and 48 kHz kept, others to their family")
    func sampleRates() {
        #expect(AudioConverter.mp3SampleRate(44_100) == 44_100)
        #expect(AudioConverter.mp3SampleRate(32_000) == 32_000)
        #expect(AudioConverter.mp3SampleRate(96_000) == 48_000)
        #expect(AudioConverter.mp3SampleRate(88_200) == 44_100)
        #expect(AudioConverter.mp3SampleRate(22_050) == 44_100)
        #expect(AudioConverter.mp3SampleRate(16_000) == 48_000)
    }

    // MARK: ID3 tag

    static func tags() -> ConversionTags {
        let track = makeCopyableTrack(id: "1", title: "Café Song", fileURL: URL(filePath: "/tmp/a.m4a"))
        var tags = ConversionTags(track)
        tags.artist = "Björk"
        tags.albumArtist = nil
        tags.album = "日本語"
        tags.genre = nil
        tags.composer = nil
        tags.trackNumber = 3
        tags.discNumber = 1
        tags.discCount = 2
        tags.year = 1997
        tags.isCompilation = true
        return tags
    }

    @Test("The ID3v2.3 tag holds the text frames and the cover")
    func id3() throws {
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3])
        let tag = try #require(ID3Tags.tag(Self.tags(), picture: jpeg))
        #expect(tag.starts(with: Data("ID3".utf8) + [3, 0, 0]))
        let parsed = try #require(try ID3Cover.readTag(tag))
        #expect(parsed.version == 3 && parsed.hasCover)
        let ids = parsed.frames.map(\.id)
        #expect(ids == ["TIT2", "TPE1", "TALB", "TYER", "TRCK", "TPOS", "TCMP", "APIC"])
        let body = { (id: String) in parsed.bytes[parsed.frames.first { $0.id == id }!.body] }
        #expect(Data(body("TIT2")) == Data([0]) + "Café Song".data(using: .isoLatin1)!)
        #expect(Data(body("TALB")) == Data([1, 0xFF, 0xFE]) + "日本語".data(using: .utf16LittleEndian)!)
        #expect(Data(body("TPOS")) == Data([0]) + Data("1/2".utf8))
        let plain = try #require(ID3Tags.tag(Self.tags(), picture: nil))
        #expect(try ID3Cover.readTag(plain)?.hasCover == false)
    }

    // MARK: Encoding

    /// One second of a 440 Hz tone as 16-bit stereo WAV at `rate`.
    static func wav(rate: Int = 44_100, channels: Int = 2) -> Data {
        var pcm = Data()
        for i in 0..<rate {
            let sample = Int16(sin(Double(i) * 2 * .pi * 440 / Double(rate)) * 12_000)
            for _ in 0..<channels { withUnsafeBytes(of: sample.littleEndian) { pcm.append(contentsOf: $0) } }
        }
        func le32(_ v: Int) -> Data { withUnsafeBytes(of: UInt32(v).littleEndian) { Data($0) } }
        func le16(_ v: Int) -> Data { withUnsafeBytes(of: UInt16(v).littleEndian) { Data($0) } }
        var out = Data("RIFF".utf8) + le32(36 + pcm.count) + Data("WAVEfmt ".utf8)
        out += le32(16) + le16(1) + le16(channels) + le32(rate) + le32(rate * channels * 2) + le16(channels * 2) + le16(16)
        out += Data("data".utf8) + le32(pcm.count) + pcm
        return out
    }

    static func encode(rate: Int = 44_100, channels: Int = 2, kbps: Int = 192) async throws -> (Data, URL) {
        let folder = try AudioFormatTests.temporaryFolder()
        let source = folder.appending(path: "tone.wav"), output = folder.appending(path: "tone.mp3")
        try wav(rate: rate, channels: channels).write(to: source)
        try await AudioConverter.convert(source, to: output, target: .mp3(kbps), tags: tags(),
                                         cover: Data([0xFF, 0xD8, 0xFF, 0xE0, 9, 9]))
        return (try Data(contentsOf: output), output)
    }

    /// The first MPEG audio frame after the ID3 tag: its offset.
    static func audioStart(_ file: Data) throws -> Int {
        let tag = try #require(try ID3Cover.readTag(file))
        return tag.bytes.count
    }

    @Test("A real encode: ID3 tag, then an MPEG-1 Layer III frame carrying the LAME Info tag")
    func encodes() async throws {
        let (file, _) = try await Self.encode()
        let start = try Self.audioStart(file)
        // Frame sync, MPEG-1, Layer III.
        #expect(file[start] == 0xFF && file[start + 1] & 0xFE == 0xFA)
        let first = file[start..<min(file.count, start + 200)]
        #expect(first.range(of: Data("Info".utf8)) != nil)
        #expect(first.range(of: Data("LAME".utf8)) != nil)
        // About 1 s at 192 kbps, plus the tag.
        let audio = file.count - start
        #expect(audio > 20_000 && audio < 28_000)
    }

    @Test("Gapless: decoded, the MP3 is exactly as long as the source")
    func gapless() async throws {
        let (_, url) = try await Self.encode()
        var opened: ExtAudioFileRef?
        try #require(ExtAudioFileOpenURL(url as CFURL, &opened) == noErr)
        let file = try #require(opened)
        defer { ExtAudioFileDispose(file) }
        var frames: Int64 = 0
        var size = UInt32(MemoryLayout<Int64>.size)
        ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileLengthFrames, &size, &frames)
        #expect(frames == 44_100)
    }

    @Test("Mono stays mono; 96 kHz comes out at 48 kHz")
    func monoAndRate() async throws {
        let (mono, _) = try await Self.encode(channels: 1, kbps: 128)
        let start = try Self.audioStart(mono)
        #expect(mono[start + 3] >> 6 == 3)   // channel mode: single channel
        let (high, _) = try await Self.encode(rate: 96_000)
        let highStart = try Self.audioStart(high)
        #expect((high[highStart + 2] >> 2) & 3 == 1)   // MPEG-1 rate index 1: 48 kHz
    }
}
