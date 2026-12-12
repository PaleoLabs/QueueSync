//
//  SonyWalkmanE390Tests.swift
//  QueueSyncCoreTests
//
//  Sony's NW-E390 series Walkmans on Sony's own firmware (#78): the
//  NW-E393, E394, E395 and the L bundles. No USB identity (chosen by
//  hand), one drive (WALKMAN, its built-in memory, no card), MP3, AAC and
//  WAV in MUSIC kept to 44.1 kHz and 16-bit, covers inside the songs;
//  playlists, audiobooks, podcasts and photos off. The checker, round-trip
//  and sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Sony Walkman E390 series")
struct SonyWalkmanE390Tests {

    private let player = BuiltInPlayers.sonyWalkmanE390

    @Test("Has no USB identity, so it's chosen by hand")
    func notRecognised() {
        #expect(player.recognition.usbSignatures.isEmpty)
        #expect(PlayerCatalog.builtIn.definition(.sonyWalkmanE390) != nil)
    }

    @Test("One drive, the Walkman itself, named WALKMAN; no card")
    func drive() {
        let drives = player.storage.effectiveDrives
        #expect(drives.map(\.role) == [.disk])
        #expect(drives[0].effectiveWord == "Walkman")
        #expect(drives[0].recognition.volumeNames == ["WALKMAN"])
        let choice = DriveMatcher.choose(for: player, DriveMatcher.Input(connection: .otherDrive, volumeName: "WALKMAN"))
        #expect(choice.driveID == "internal")
        #expect(!choice.asks)
    }

    @Test("MP3, AAC and WAV in MUSIC, at most 44.1 kHz and 16-bit; covers inside the songs; photos in PICTURE (#185)")
    func features() throws {
        let profile = try #require(player.profile(firmware: .sonyWalkmanE390Stock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .wav])
        #expect(profile.audioLimits == AudioLimits(maximumSampleRate: 44_100, maximumBitDepth: 16))
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.albumCovers?.writesFolderImage == false)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(!profile.contentKinds.contains(.podcasts))
        // Sony's guide: PICTURE, shown landscape on the 128 × 160 screen.
        #expect(profile.photos?.folderName == "PICTURE")
        #expect(profile.photos?.screenSize == PixelSize(width: 160, height: 128))
        #expect(profile.photos?.outputSize == PixelSize(width: 320, height: 256))
        #expect(profile.missingKindReasons[.photos] == nil)
        #expect(player.baseFeatures.music?.folderName == "MUSIC")
        #expect(profile.driveWord == "Walkman")
    }

    @Test("A 96 kHz WAV is brought down to 44.1 kHz, which Sony says WAV needs")
    func wavLimit() {
        #expect(player.baseFeatures.music?.limits.sampleRate(fitting: 96_000) == 44_100)
        #expect(player.baseFeatures.music?.limits.sampleRate(fitting: 48_000) == 44_100)
        #expect(player.baseFeatures.music?.limits.bitDepth(fitting: 24) == 16)
    }

    @Test("PICTURE, DCIM and Important_Information are left alone")
    func reserved() throws {
        let firmware = try #require(player.firmwares.first)
        #expect(Set(firmware.reservedItems.reservedRootNames) == ["PICTURE", "DCIM", "Important_Information"])
    }

    @Test("A model name finds it, not the other Walkmans", arguments: ["NW-E394", "e395", "NW-E393L", "E390"])
    func aliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.sonyWalkmanE390])
    }
}
