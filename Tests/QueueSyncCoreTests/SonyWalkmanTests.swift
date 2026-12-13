//
//  SonyWalkmanTests.swift
//  QueueSyncCoreTests
//
//  Sony's Walkmans before Android on Sony's own firmware (#39, #76): the
//  NW-A30, A40 and A50 series, the ZX300 and the WM1A/WM1Z in one
//  definition. No USB identity (chosen by hand), two drives (WALKMAN, the
//  built-in memory, and the card), music in MUSIC with covers inside the
//  songs; playlists as .m3u directly in MUSIC, untested (#206). The
//  checker, round-trip and sync tests already run over every built-in
//  player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Sony Walkman")
struct SonyWalkmanTests {

    @Test("Has no USB identity, so it's chosen by hand")
    func notRecognised() {
        #expect(BuiltInPlayers.sonyWalkman.recognition.usbSignatures.isEmpty)
        #expect(PlayerCatalog.builtIn.definition(.sonyWalkman) != nil)
    }

    @Test("Two drives: Built-in, known by the name WALKMAN, and the Card")
    func drives() {
        let drives = BuiltInPlayers.sonyWalkman.storage.effectiveDrives
        #expect(drives.map(\.role) == [.builtIn, .card])
        #expect(drives[0].recognition.volumeNames == ["WALKMAN"])
        #expect(drives[1].recognition.volumeNames.isEmpty)
        #expect(Set(BuiltInPlayers.sonyWalkman.storage.fileSystems) == [.fat, .exFAT])
    }

    @Test("WALKMAN is the built-in memory; the other volume is the card")
    func driveMatching() {
        let player = BuiltInPlayers.sonyWalkman
        let walkman = DriveMatcher.Input(connection: .otherDrive, volumeName: "WALKMAN")
        let card = DriveMatcher.Input(connection: .otherDrive, volumeName: "NO NAME")
        let choices = DriveMatcher.chooseTogether(for: player, [walkman, card])
        #expect(choices.map(\.driveID) == ["internal", "card"])
        #expect(choices.allSatisfy { !$0.asks })
    }

    @Test("Music in MUSIC (six formats), covers inside the songs, playlists in MUSIC; nothing else")
    func features() throws {
        let profile = try #require(BuiltInPlayers.sonyWalkman.profile(firmware: .sonyWalkmanStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .alac, .flac, .wav, .aiff])
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.albumCovers?.writesFolderImage == false)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(!profile.contentKinds.contains(.podcasts))
        #expect(!profile.contentKinds.contains(.photos))
        #expect(BuiltInPlayers.sonyWalkman.baseFeatures.music?.folderName == "MUSIC")
    }

    @Test("Playlists: .m3u directly in MUSIC, paths from there, UTF-8 without a BOM, untested (#206)")
    func playlists() throws {
        let profile = try #require(BuiltInPlayers.sonyWalkman.profile(firmware: .sonyWalkmanStock))
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName == "MUSIC")
        #expect(playlists.format.fileExtension == "m3u")
        #expect(playlists.format.includesByteOrderMark == false)
        #expect(playlists.format.includesExtendedInfo)
        #expect(playlists.format.isVerifiedOnDevice == false)
        #expect(playlists.format.pathStyle == .relative)
        #expect(playlists.loading == .direct)
        let fact = try #require(BuiltInPlayers.sonyWalkman.firmware(.sonyWalkmanStock)?.featureFacts["playlists"])
        #expect(fact.appNote?.contains("untested") == true)
    }

    @Test("A model name finds it, not the Android Walkmans", arguments: ["NW-A45", "a55", "zx300a", "A37HN"])
    func aliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.sonyWalkman])
    }

    @Test("WM1Z also finds the Android WM1ZM2 and M3, so both show")
    func wm1Z() {
        let found = Set(PlayerCatalog.builtIn.chooserSections(setUp: [], query: "nw-wm1z").flatMap(\.players).map(\.id))
        #expect(found == [.sonyWalkman, .sonyAndroid])
    }
}
