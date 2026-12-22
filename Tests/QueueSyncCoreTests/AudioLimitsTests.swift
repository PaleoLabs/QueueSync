//
//  AudioLimitsTests.swift
//  QueueSyncCoreTests
//
//  Per-player audio limits (#165): the highest sample rate and bit depth
//  a player plays, as player facts in its definition. Songs over them
//  count as unplayable and are converted within them.
//

import AudioToolbox
import Foundation
import Testing
@testable import QueueSyncCore

@Suite struct AudioLimitsTests {

    static let budget = AudioLimits(maximumSampleRate: 48_000, maximumBitDepth: 16)

    /// A budget player: MP3, FLAC and WAV, 16-bit 48 kHz at most.
    static func profile(_ formats: [AudioFormat] = [.mp3, .flac, .wav],
                        limits: AudioLimits = budget) -> DeviceProfile {
        var player = SamplePlayers.musicOnly
        player.baseFeatures.music?.playableFormats = formats
        player.baseFeatures.music?.limits = limits
        return player.profile(firmware: "android")!
    }

    static func song(_ ext: String, rate: Int?, url: URL? = nil) -> Track {
        var track = makeCopyableTrack(id: "1", title: "Song", fileURL: url ?? URL(filePath: "/tmp/none.\(ext)"))
        track.sampleRate = rate
        return track
    }

    // MARK: Model

    @Test("Rates come down within the family when that's close, else to the highest under the limit")
    func fitting() {
        let at48 = AudioLimits(maximumSampleRate: 48_000)
        #expect(at48.sampleRate(fitting: 96_000) == 48_000)
        #expect(at48.sampleRate(fitting: 192_000) == 48_000)
        #expect(at48.sampleRate(fitting: 88_200) == 44_100)
        #expect(at48.sampleRate(fitting: 176_400) == 44_100)
        #expect(at48.sampleRate(fitting: 44_100) == 44_100)
        let at44 = AudioLimits(maximumSampleRate: 44_100)
        #expect(at44.sampleRate(fitting: 48_000) == 44_100)
        #expect(at44.sampleRate(fitting: 96_000) == 44_100)
        let at32 = AudioLimits(maximumSampleRate: 32_000)
        #expect(at32.sampleRate(fitting: 44_100) == 32_000)
        #expect(AudioLimits.none.sampleRate(fitting: 192_000) == 192_000)
        #expect(Self.budget.bitDepth(fitting: 24) == 16)
        #expect(Self.budget.bitDepth(fitting: 16) == 16)
        #expect(AudioLimits(maximumBitDepth: 24).bitDepth(fitting: 16) == 16)
        #expect(AudioLimits.none.bitDepth(fitting: 24) == 24)
    }

    @Test("What's over the limits, in words")
    func excess() {
        #expect(Self.budget.excess(sampleRate: 96_000, bitDepth: 24) == "24-bit, 96 kHz")
        #expect(Self.budget.excess(sampleRate: 88_200, bitDepth: 16) == "88.2 kHz")
        #expect(Self.budget.excess(sampleRate: 44_100, bitDepth: 24) == "24-bit")
        #expect(Self.budget.excess(sampleRate: 48_000, bitDepth: 16) == nil)
        #expect(Self.budget.excess(sampleRate: nil, bitDepth: nil) == nil)
        #expect(AudioLimits.none.excess(sampleRate: 192_000, bitDepth: 32) == nil)
    }

    // MARK: Definition

    @Test("The limits sit in the music block, are optional, and are left out when not set")
    func json() throws {
        let json = #"{"folderName":"Music","playableFormats":["mp3","flac"],"maximumSampleRate":48000,"maximumBitDepth":16}"#
        let music = try JSONDecoder().decode(MusicFeature.self, from: Data(json.utf8))
        #expect(music.limits == Self.budget)
        let round = try JSONDecoder().decode(MusicFeature.self, from: JSONEncoder().encode(music))
        #expect(round == music)
        let plain = try JSONDecoder().decode(MusicFeature.self, from: Data(#"{"folderName":"Music"}"#.utf8))
        #expect(plain.limits.isNone)
        let encoded = try String(decoding: JSONEncoder().encode(plain), as: UTF8.self)
        #expect(!encoded.contains("maximum"))
        #expect(Self.profile().audioLimits == Self.budget)
    }

    @Test("The checker refuses a rate below 8 kHz or a depth other than 16 or 24")
    func checker() {
        func problems(_ limits: AudioLimits) -> [PlayerDefinitionProblem] {
            var player = SamplePlayers.musicOnly
            player.baseFeatures.music?.limits = limits
            return PlayerDefinitionChecker.problems(in: player)
        }
        #expect(problems(AudioLimits(maximumSampleRate: 4_000)).contains(.badAudioLimit("android")))
        #expect(problems(AudioLimits(maximumBitDepth: 20)).contains(.badAudioLimit("android")))
        #expect(!problems(Self.budget).contains(.badAudioLimit("android")))
    }

    @Test("A custom player keeps limits added to its definition when it's edited")
    func customKept() throws {
        var player = SamplePlayers.musicOnly
        player.baseFeatures.music?.limits = Self.budget
        let draft = CustomPlayerDraft(editing: player)
        #expect(draft.definition.baseFeatures.music?.limits == Self.budget)
    }

    // MARK: Chooser

    @Test("Over the limits: skipped with a reason; a song that fits is copied without opening it")
    func skipped() {
        let reader = AudioFormatReader()
        let lossy = AudioOutputChooser(profile: Self.profile(), reader: reader)
        #expect(lossy.choose(for: Self.song("mp3", rate: 44_100)) == .copy(cardExtension: "mp3"))
        #expect(reader.readCount == 0)
        let chooser = AudioOutputChooser(profile: Self.profile(), reader: AudioFormatReader())
        #expect(!chooser.playsEverything)
        let high = chooser.choose(for: Self.song("flac", rate: 96_000))
        #expect(high.cantPlay?.overLimit == "96 kHz")
        #expect(high.cantPlay?.reason.hasSuffix(": FLAC at 96 kHz") == true)
        // A lossless song that fits (the file is opened for its depth).
        #expect(chooser.choose(for: Self.song("flac", rate: 44_100)) == .copy(cardExtension: "flac"))
        // No limits: as before.
        let free = AudioOutputChooser(profile: Self.profile(limits: .none), reader: AudioFormatReader())
        #expect(free.choose(for: Self.song("flac", rate: 96_000)) == .copy(cardExtension: "flac"))
    }

    @Test("Converted: lossless in its own format within the limits, others to the target within them")
    func converted() {
        let chooser = ConversionTests.chooser(MusicConversion(convertUnplayable: true), profile: Self.profile())
        #expect(chooser.choose(for: Self.song("flac", rate: 96_000))
                == .convert(ConversionTarget.flac.limited(to: Self.budget)))
        #expect(chooser.choose(for: Self.song("wav", rate: 192_000))
                == .convert(ConversionTarget.wav.limited(to: Self.budget)))
        // AIFF isn't written: the player's first choice, MP3 256.
        #expect(chooser.choose(for: Self.song("aiff", rate: 96_000))
                == .convert(ConversionTarget.mp3(256).limited(to: Self.budget)))
        // Higher bit rate songs shrink within the limits too.
        let shrink = ConversionTests.chooser(MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 192),
                                             profile: Self.profile())
        #expect(shrink.choose(for: Self.song("wav", rate: 44_100))
                == .convert(ConversionTarget.mp3(192).limited(to: Self.budget)))
        // No limits: targets compare as before.
        #expect(ConversionTarget.flac.limited(to: .none) == .flac)
    }

    @Test("The bit depth is read from the file: a 24-bit WAV is over a 16-bit limit")
    func depthFromFile() throws {
        let folder = try AudioFormatTests.temporaryFolder()
        let deep = folder.appending(path: "deep.wav"), plain = folder.appending(path: "plain.wav")
        try Self.wav24(rate: 44_100).write(to: deep)
        try MP3ConversionTests.wav(rate: 44_100).write(to: plain)
        #expect(AudioFormatReader().shape(of: deep, modified: nil) == AudioShape(sampleRate: 44_100, bitDepth: 24))
        let chooser = AudioOutputChooser(profile: Self.profile(), reader: AudioFormatReader())
        #expect(chooser.choose(for: Self.song("wav", rate: 44_100, url: deep)).cantPlay?.overLimit == "24-bit")
        #expect(chooser.choose(for: Self.song("wav", rate: nil, url: plain)) == .copy(cardExtension: "wav"))
    }

    // MARK: Manifest

    @Test("The manifest records the limits, so a converted copy isn't made again")
    func manifest() throws {
        let target = ConversionTarget.flac.limited(to: Self.budget)
        let track = Self.song("flac", rate: 96_000)
        let entry = SyncExecutor.entry(for: track, path: "Music/A/B/01 Song.flac", cardSize: 1, conversion: target)
        #expect(entry.conversion == target)
        let round = try JSONDecoder().decode(SyncManifest.Entry.self, from: JSONEncoder().encode(entry))
        #expect(round.conversion == target)
        // Older entries load with no limits.
        var old = entry
        old.outputLimits = nil
        #expect(old.conversion == .flac)
        // A smaller size estimate at the lower rate.
        #expect(ConversionEstimate.bytes(track, target) < ConversionEstimate.bytes(track, .flac))
    }

    // MARK: WAV depth (#262)

    /// A song whose file is a second of 24-bit 96 kHz WAV.
    static func deepSong() throws -> Track {
        let source = try AudioFormatTests.temporaryFolder().appending(path: "deep.wav")
        try wav24(rate: 96_000).write(to: source)
        var track = makeCopyableTrack(id: "1", title: "Song", seconds: 1, fileURL: source)
        track.sampleRate = 96_000
        return track
    }

    @Test("A converted WAV keeps 24 bits unless the player's limit is lower")
    func wavDepth() async throws {
        let track = try Self.deepSong(), source = try #require(track.fileURL)
        for (limits, rate, bits) in [(AudioLimits.none, 96_000.0, 24),
                                     (AudioLimits(maximumSampleRate: 48_000, maximumBitDepth: 24), 48_000, 24),
                                     (AudioLimits(maximumSampleRate: 48_000), 48_000, 24),
                                     (Self.budget, 48_000, 16)] {
            let target = ConversionTarget.wav.limited(to: limits)
            let output = try AudioFormatTests.temporaryFolder().appending(path: "out.wav")
            try await AudioConverter.convert(source, to: output, target: target, tags: MP3ConversionTests.tags())
            #expect(AudioFormatReader().shape(of: output, modified: nil) == AudioShape(sampleRate: rate, bitDepth: bits))
            // The estimate is the audio's size; the file adds a few kB of header.
            let made = try Data(contentsOf: output).count
            let estimate = Int(ConversionEstimate.bytes(track, target, reader: AudioFormatReader()))
            #expect(abs(made - estimate) < 8_192, "\(bits)-bit: \(made) made, \(estimate) estimated")
        }
    }

    @Test("A 16-bit song stays 16-bit as WAV, and its file isn't opened when it can't matter")
    func wavDepthShallow() async throws {
        let folder = try AudioFormatTests.temporaryFolder()
        let source = folder.appending(path: "plain.wav"), output = folder.appending(path: "out.wav")
        try MP3ConversionTests.wav(rate: 96_000).write(to: source)
        let target = ConversionTarget.wav.limited(to: AudioLimits(maximumSampleRate: 48_000, maximumBitDepth: 24))
        try await AudioConverter.convert(source, to: output, target: target, tags: MP3ConversionTests.tags())
        #expect(AudioFormatReader().shape(of: output, modified: nil) == AudioShape(sampleRate: 48_000, bitDepth: 16))
        // An MP3 has no depth, and a 16-bit player settles it.
        let reader = AudioFormatReader()
        _ = ConversionEstimate.bytes(Self.song("mp3", rate: 44_100), .wav, reader: reader)
        _ = ConversionEstimate.bytes(try Self.deepSong(), .wav.limited(to: Self.budget), reader: reader)
        #expect(reader.readCount == 0)
    }

    // MARK: Encoding

    @Test("MP3 on a 32 kHz player: a 44.1 kHz song comes out at 32 kHz")
    func mp3Rate() async throws {
        let folder = try AudioFormatTests.temporaryFolder()
        let source = folder.appending(path: "tone.wav"), output = folder.appending(path: "tone.mp3")
        try MP3ConversionTests.wav(rate: 44_100).write(to: source)
        let target = ConversionTarget.mp3(128).limited(to: AudioLimits(maximumSampleRate: 32_000))
        try await AudioConverter.convert(source, to: output, target: target, tags: MP3ConversionTests.tags())
        let file = try Data(contentsOf: output)
        let start = try MP3ConversionTests.audioStart(file)
        #expect((file[start + 2] >> 2) & 3 == 2)   // MPEG-1 rate index 2: 32 kHz
    }

    /// One second of a tone as 24-bit stereo WAV at `rate`.
    static func wav24(rate: Int) -> Data {
        var pcm = Data()
        for i in 0..<rate {
            let sample = Int32(sin(Double(i) * 2 * .pi * 440 / Double(rate)) * 3_000_000)
            let bytes = withUnsafeBytes(of: sample.littleEndian) { Array($0.prefix(3)) }
            for _ in 0..<2 { pcm.append(contentsOf: bytes) }
        }
        func le32(_ v: Int) -> Data { withUnsafeBytes(of: UInt32(v).littleEndian) { Data($0) } }
        func le16(_ v: Int) -> Data { withUnsafeBytes(of: UInt16(v).littleEndian) { Data($0) } }
        var out = Data("RIFF".utf8) + le32(36 + pcm.count) + Data("WAVEfmt ".utf8)
        out += le32(16) + le16(1) + le16(2) + le32(rate) + le32(rate * 6) + le16(6) + le16(24)
        out += Data("data".utf8) + le32(pcm.count) + pcm
        return out
    }
}

/// Lossless copies brought within a player's limits (#165). Uses the Mac's
/// own encoders, which aren't available in a sandboxed shell: skipped there
/// with the FLAC conversion tests ("FLACConversion" in the name).
@Suite struct FLACConversionLimitTests {

    func convert(to target: ConversionTarget) async throws -> AudioStreamBasicDescription {
        let folder = try AudioFormatTests.temporaryFolder()
        let source = folder.appending(path: "deep.wav"), output = folder.appending(path: "out.\(target.cardExtension)")
        try AudioLimitsTests.wav24(rate: 96_000).write(to: source)
        try await AudioConverter.convert(source, to: output, target: target, tags: MP3ConversionTests.tags())
        var file: AudioFileID?
        try #require(AudioFileOpenURL(output as CFURL, .readPermission, 0, &file) == noErr)
        defer { AudioFileClose(file!) }
        var description = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        AudioFileGetProperty(file!, kAudioFilePropertyDataFormat, &size, &description)
        return description
    }

    @Test("24-bit 96 kHz becomes 16-bit 48 kHz FLAC, Apple Lossless and WAV on a 16/48 player")
    func lossless() async throws {
        let free = try await convert(to: .flac)
        #expect(free.mSampleRate == 96_000 && AudioShape.bitDepth(of: free) == 24)
        for target in [ConversionTarget.flac, .alac, .wav] {
            let made = try await convert(to: target.limited(to: AudioLimitsTests.budget))
            #expect(made.mSampleRate == 48_000, "\(target.format)")
            #expect(AudioShape.bitDepth(of: made) == 16, "\(target.format)")
        }
    }
}
