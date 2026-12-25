//
//  ConversionTests.swift
//  QueueSyncCoreTests
//
//  The General tab's conversion settings (#14, #118): which songs are converted
//  and to what, their estimated sizes, the planner's "output changed"
//  updates, and old saves loading. Encoding itself needs the Mac's audio
//  encoders, so it's tried in the app, not here.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite struct ConversionTests {

    /// A player that plays MP3 and AAC only.
    static let mp3AAC = AudioFormatTests.profile([.mp3, .aac])

    static func song(_ ext: String, kbps: Int? = nil, id: String = "1") -> Track {
        var track = makeCopyableTrack(id: id, title: "Song", fileURL: URL(filePath: "/tmp/none.\(ext)"))
        track.bitRate = kbps
        return track
    }

    static func chooser(_ conversion: MusicConversion, profile: DeviceProfile = mp3AAC) -> AudioOutputChooser {
        AudioOutputChooser(profile: profile, conversion: conversion, reader: AudioFormatReader())
    }

    // MARK: Chooser

    @Test("Both boxes off: songs are copied or skipped as before")
    func off() {
        let chooser = Self.chooser(MusicConversion())
        #expect(chooser.choose(for: Self.song("mp3", kbps: 320)) == .copy(cardExtension: "mp3"))
        #expect(chooser.choose(for: Self.song("wav")).cantPlay != nil)
    }

    @Test("An unplayable song becomes the chosen target, with its extension")
    func convertUnplayable() {
        let chooser = Self.chooser(MusicConversion(convertUnplayable: true, target: .aac(192)))
        let output = chooser.choose(for: Self.song("wav"))
        #expect(output == .convert(.aac(192)))
        #expect(output.cardExtension == "m4a")
        #expect(chooser.cantPlay(Self.song("wav")) == nil)
        // A playable song is left alone.
        #expect(chooser.choose(for: Self.song("mp3", kbps: 320)) == .copy(cardExtension: "mp3"))
    }

    @Test("A target the player no longer plays falls back to one it does")
    func staleTarget() {
        let chooser = Self.chooser(MusicConversion(convertUnplayable: true, target: .alac))
        #expect(chooser.choose(for: Self.song("aiff")) == .convert(.aac(MusicConversion.defaultBitrate)))
        let wavPlayer = AudioFormatTests.profile([.wav])
        let toWAV = Self.chooser(MusicConversion(convertUnplayable: true, target: .aac(256)), profile: wavPlayer)
        #expect(toWAV.choose(for: Self.song("aiff")) == .convert(.wav))
        #expect(toWAV.choose(for: Self.song("aiff")).cardExtension == "wav")
    }

    @Test("An unknown format is still skipped")
    func unknownSkipped() {
        let chooser = Self.chooser(MusicConversion(convertUnplayable: true))
        #expect(chooser.choose(for: Self.song("ogg")).cantPlay != nil)
    }

    @Test("Shrinking: lossless always, lossy only above the bit rate")
    func shrink() {
        let chooser = Self.chooser(MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 192),
                                   profile: AudioFormatTests.profile(AudioFormat.all))
        #expect(chooser.choose(for: Self.song("wav")) == .convert(.aac(192)))
        #expect(chooser.choose(for: Self.song("aiff")) == .convert(.aac(192)))
        #expect(chooser.choose(for: Self.song("mp3", kbps: 320)) == .convert(.aac(192)))
        #expect(chooser.choose(for: Self.song("mp3", kbps: 192)) == .copy(cardExtension: "mp3"))
        #expect(chooser.choose(for: Self.song("mp3", kbps: 128)) == .copy(cardExtension: "mp3"))
        // Bit rate unknown and unreadable: left alone.
        #expect(chooser.choose(for: Self.song("mp3")) == .copy(cardExtension: "mp3"))
    }

    @Test("Shrinking needs a player that plays AAC or MP3")
    func shrinkNeedsAAC() {
        let chooser = Self.chooser(MusicConversion(shrinkHighBitRate: true),
                                   profile: AudioFormatTests.profile([.flac, .wav]))
        #expect(chooser.choose(for: Self.song("wav")) == .copy(cardExtension: "wav"))
    }

    @Test("Both boxes: an unplayable lossless song takes the shrink bit rate")
    func both() {
        let conversion = MusicConversion(convertUnplayable: true, target: .aac(320),
                                         shrinkHighBitRate: true, shrinkBitrate: 128)
        let chooser = Self.chooser(conversion)
        #expect(chooser.choose(for: Self.song("wav")) == .convert(.aac(128)))
        let wavPlayer = Self.chooser(conversion, profile: AudioFormatTests.profile([.wav]))
        #expect(wavPlayer.choose(for: Self.song("aiff")) == .convert(.wav))
    }

    @Test("Books and episodes are never converted")
    func booksAndEpisodesSkipped() {
        let chooser = Self.chooser(MusicConversion(convertUnplayable: true, shrinkHighBitRate: true))
        // Books and episodes go through the URL chooser, which ignores the boxes.
        #expect(chooser.choose(for: URL(filePath: "/tmp/book.wav"), modified: nil).cantPlay != nil)
        #expect(chooser.choose(for: URL(filePath: "/tmp/ep.mp3"), modified: nil) == .copy(cardExtension: "mp3"))
    }

    @Test("The card path takes the converted extension")
    func cardPath() {
        let layout = CardLayout(profile: Self.mp3AAC, conversion: MusicConversion(convertUnplayable: true))
        #expect(layout.preferredPath(for: Self.song("wav")).hasSuffix(".m4a"))
    }

    // MARK: Estimates

    @Test("Estimated sizes follow length and bit rate")
    func estimate() {
        let track = Self.song("wav") // 100 seconds
        let aac = ConversionEstimate.bytes(track, .aac(256))
        #expect(aac > 3_200_000 && aac < 3_300_000)
        #expect(ConversionEstimate.bytes(track, .wav) == 17_640_044)
        #expect(ConversionEstimate.bytes(track, .alac) < ConversionEstimate.bytes(track, .wav))
        let copy = CopyOperation(kind: .add, track: track, destination: "Music/a.m4a", obsoletePath: nil,
                                 reason: nil, conversion: .aac(256))
        #expect(copy.bytes == aac)
        #expect(ConversionEstimate.seconds([copy]) == 100 / ConversionEstimate.speedFactor)
    }

    @Test("AAC sample rates are capped at 48 kHz in the same family")
    func aacRate() {
        #expect(AudioConverter.aacSampleRate(44_100) == 44_100)
        #expect(AudioConverter.aacSampleRate(88_200) == 44_100)
        #expect(AudioConverter.aacSampleRate(176_400) == 44_100)
        #expect(AudioConverter.aacSampleRate(96_000) == 48_000)
        #expect(AudioConverter.aacSampleRate(192_000) == 48_000)
    }

    // MARK: Planner

    static func plan(_ track: Track, entry: SyncManifest.Entry, conversion: MusicConversion) -> SyncPlan {
        var manifest = SyncManifest()
        manifest.entries[track.id] = entry
        return SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: [track.id], manifest: manifest,
                                cardFiles: [CardLayout.caseKey(entry.path): CardFile(path: entry.path, size: entry.cardSize)],
                                layout: CardLayout(profile: AudioFormatTests.profile(AudioFormat.all),
                                                   conversion: conversion))
    }

    @Test("New songs to convert are planned as conversions, never adopted")
    func plannedAdd() {
        let track = Self.song("wav")
        let layout = CardLayout(profile: AudioFormatTests.profile(AudioFormat.all),
                                conversion: MusicConversion(shrinkHighBitRate: true))
        let path = layout.preferredPath(for: track)
        let plan = SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: [track.id], manifest: SyncManifest(),
                                    cardFiles: [CardLayout.caseKey(path): CardFile(path: path, size: track.fileSize)],
                                    layout: layout)
        #expect(plan.adoptions.isEmpty)
        #expect(plan.copies.first?.conversion == .aac(256))
        #expect(plan.hasConversions)
    }

    @Test("Changing the bit rate re-converts at the same path")
    func bitrateChanged() {
        // A WAV song whose card copy is an .m4a made at 256 kbps.
        let wav = Self.song("wav")
        let path = CardLayout(profile: AudioFormatTests.profile(AudioFormat.all),
                              conversion: MusicConversion(shrinkHighBitRate: true)).preferredPath(for: wav)
        var entry = makeEntry(path)
        entry.outputFormat = .aac
        entry.outputBitrate = 256
        let plan = Self.plan(wav, entry: entry, conversion: MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 192))
        #expect(plan.copies.count == 1)
        #expect(plan.copies.first?.reason == SyncPlanner.outputChanged)
        #expect(plan.copies.first?.destination == path)
        #expect(plan.copies.first?.conversion == .aac(192))
        // Same settings: nothing to do.
        let same = Self.plan(wav, entry: entry, conversion: MusicConversion(shrinkHighBitRate: true))
        #expect(same.copies.isEmpty && same.unchangedCount == 1)
    }

    @Test("Turning conversion off restores the original, removing the converted copy")
    func turnedOff() {
        let wav = Self.song("wav")
        let convertedPath = CardLayout(profile: AudioFormatTests.profile(AudioFormat.all),
                                       conversion: MusicConversion(shrinkHighBitRate: true)).preferredPath(for: wav)
        var entry = makeEntry(convertedPath)
        entry.outputFormat = .aac
        entry.outputBitrate = 256
        let plan = Self.plan(wav, entry: entry, conversion: MusicConversion())
        #expect(plan.moves.isEmpty)
        #expect(plan.copies.first?.conversion == nil)
        #expect(plan.copies.first?.destination.hasSuffix(".wav") == true)
        #expect(plan.copies.first?.obsoletePath == convertedPath)
        #expect(plan.copies.first?.reason == SyncPlanner.outputChanged)
    }

    // MARK: Sizes shown before a sync

    static let allFormats = AudioFormatTests.profile(AudioFormat.all)

    static func bigWAV() -> Track {
        makeCopyableTrack(id: "wav", title: "Two", size: 40_000_000, fileURL: URL(filePath: "/tmp/two.wav"))
    }

    @Test("The song-count line counts converted songs at their converted size")
    func resolvedCardBytes() {
        var mp3 = makeCopyableTrack(id: "mp3", title: "One", size: 2_000_000, fileURL: URL(filePath: "/tmp/one.mp3"))
        mp3.bitRate = 128
        let library = LibrarySnapshot(tracks: [mp3, Self.bigWAV()], playlists: [], mediaFolderURL: nil)
        let off = SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: library,
                                            formats: AudioOutputChooser(profile: Self.allFormats))
        #expect(off.convertedBytes == nil && off.cardBytes == 42_000_000)
        let shrink = MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 128)
        let on = SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: library,
                                           formats: Self.chooser(shrink, profile: Self.allFormats))
        #expect(on.totalBytes == 42_000_000)
        #expect(on.cardBytes == 2_000_000 + ConversionEstimate.bytes(Self.bigWAV(), .aac(128)))
    }

    @Test("A converted song already on the card counts at its real size, not an estimate")
    func resolvedCardBytesOnCard() {
        let library = LibrarySnapshot(tracks: [Self.bigWAV()], playlists: [], mediaFolderURL: nil)
        let formats = Self.chooser(MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 128), profile: Self.allFormats)
        var entry = makeEntry("Music/two.m4a", size: 3_210_000)
        entry.outputFormat = .aac
        entry.outputBitrate = 128
        func resolve(_ onCard: [PersistentID: SyncManifest.Entry]) -> ResolvedSelection {
            SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: library, formats: formats, onCard: onCard)
        }
        #expect(resolve(["wav": entry]).cardBytes == 3_210_000)
        #expect(!resolve(["wav": entry]).isSizeEstimated)
        // Made at another bit rate: it'll be converted again.
        entry.outputBitrate = 256
        #expect(resolve(["wav": entry]).isSizeEstimated)
        #expect(resolve([:]).isSizeEstimated)
    }

    @Test("A WAV made into a WAV is resampled, not converted")
    func resampledNote() {
        func plan(_ target: ConversionTarget) -> SyncPlan {
            var plan = SyncPlan()
            plan.copies = [CopyOperation(kind: .add, track: Self.bigWAV(), destination: "Music/two.wav",
                                         obsoletePath: nil, reason: nil, conversion: target)]
            return plan
        }
        #expect(PreviewSummary.conversionText(for: plan(.wav))?.hasPrefix("1 song resampled") == true)
        #expect(PreviewSummary.conversionText(for: plan(.flac))?.hasPrefix("1 song converted to FLAC") == true)
        // Its row in the list says the same.
        #expect(ConversionTarget.wav.label(for: Self.bigWAV()) == "Resampled")
        #expect(ConversionTarget.flac.label(for: Self.bigWAV()) == "Converted to FLAC")
        #expect(ConversionTarget.aac(256).label(for: Self.bigWAV()) == "Converted to AAC 256 kbps")
    }

    @Test("Shrinking songs already on the card shows the difference as to free")
    func capacityFreed() {
        let wav = Self.bigWAV()
        var manifest = SyncManifest()
        manifest.entries[wav.id] = makeEntry(CardLayout(profile: Self.allFormats).preferredPath(for: wav),
                                             size: 40_000_000)
        let layout = CardLayout(profile: Self.allFormats,
                                conversion: MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 128))
        let estimate = CapacityEstimate.compute(totalBytes: 100_000_000_000, freeBytes: 50_000_000_000,
                                                manifest: manifest, selection: resolved([wav]), layout: layout)
        let converted = Int64(ConversionEstimate.bytes(wav, .aac(128)))
        #expect(estimate.toAddBytes == 0)
        #expect(estimate.toFreeBytes == 40_000_000 - converted)
        #expect(estimate.selectedMusicBytes == converted)
        #expect(estimate.freeAfterBytes == 50_000_000_000 + 40_000_000 - converted)
    }

    // MARK: Ready to Sync summary (#144)

    static func adds(_ count: Int, _ target: ConversionTarget?, from start: Int = 0) -> [CopyOperation] {
        (start..<start + count).map {
            CopyOperation(kind: .add, track: Self.song("wav", id: "\($0)"), destination: "Music/\($0).m4a",
                          obsoletePath: nil, reason: nil, conversion: target)
        }
    }

    @Test("The summary names one target, and says \"about\" for estimated sizes")
    func summaryOneTarget() {
        var plan = SyncPlan()
        plan.copies = Self.adds(2, .aac(192)) + Self.adds(1, nil, from: 2)
        let text = plan.summary(applyRemovals: false, on: "card")
        #expect(text.hasPrefix("This sync will add 3 songs (about "))
        #expect(text.hasSuffix("). It converts 2 songs to AAC 192 kbps."))
    }

    @Test("Two targets: just the count")
    func summaryTwoTargets() {
        var plan = SyncPlan()
        plan.copies = Self.adds(1, .alac) + Self.adds(1, .aac(256), from: 1)
        #expect(plan.summary(applyRemovals: false, on: "card").hasSuffix(". It converts 2 songs."))
    }

    @Test("No conversion: the summary is as before")
    func summaryNoConversion() {
        var plan = SyncPlan()
        plan.copies = Self.adds(1, nil)
        let text = plan.summary(applyRemovals: false, on: "card")
        #expect(!text.contains("about") && !text.contains("converts"))
    }

    @Test("The time shows from a minute up")
    func summaryTime() {
        var plan = SyncPlan()
        plan.copies = Self.adds(50, .aac(256)) // 50 × 100 s / 90 ≈ 56 s
        #expect(plan.conversionSentence == "It converts 50 songs to AAC 256 kbps.")
        plan.copies = Self.adds(60, .aac(256)) // ≈ 67 s
        #expect(plan.conversionSentence == "It converts 60 songs to AAC 256 kbps (about 1 minute).")
    }

    @Test("Time wording rounds to minutes and hours")
    func timeWording() {
        #expect(ConversionEstimate.wording(seconds: 20) == "about 1 minute")
        #expect(ConversionEstimate.wording(seconds: 20 * 60 + 10) == "about 20 minutes")
        #expect(ConversionEstimate.wording(seconds: 3600) == "about 1 hour")
        #expect(ConversionEstimate.wording(seconds: 2 * 3600 + 5 * 60) == "about 2 hours 5 minutes")
    }

    // MARK: Old saves

    @Test("Settings from before conversion still load, and new ones survive a round trip")
    func oldSaves() throws {
        let settings = try JSONDecoder().decode(MusicConversion.self, from: Data("{}".utf8))
        #expect(settings == MusicConversion())
        #expect(settings.isOff)
        let round = try JSONDecoder().decode(MusicConversion.self, from: JSONEncoder().encode(
            MusicConversion(convertUnplayable: true, target: .wav, shrinkHighBitRate: true, shrinkBitrate: 128)))
        #expect(round.target == .wav && round.shrinkBitrate == 128 && round.convertUnplayable)
    }
}
