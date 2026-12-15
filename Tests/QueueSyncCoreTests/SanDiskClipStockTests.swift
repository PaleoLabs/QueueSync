//
//  SanDiskClipStockTests.swift
//  QueueSyncCoreTests
//
//  SanDisk's Clip Sport Plus, Clip Sport and Clip Jam on SanDisk's own
//  firmware (#80). No USB identity (chosen by hand); the Sport Plus has
//  only its built-in memory, SPORT PLUS; the Sport and Jam have built-in
//  memory (CLIP SPORT, CLIP JAM) and a card. Audiobooks only on the Sport
//  Plus (the others' Books menus play only Audible); podcasts on all three,
//  which keep a place per episode in .pos files (SanDisk's manuals). The
//  checker, round-trip and sync tests already run over every built-in
//  player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("SanDisk Clips on stock firmware")
struct SanDiskClipStockTests {

    @Test("None has a USB identity, so each is chosen by hand")
    func notRecognised() {
        for player in [BuiltInPlayers.clipSportPlus, BuiltInPlayers.clipSport, BuiltInPlayers.clipJam] {
            #expect(player.recognition.usbSignatures.isEmpty)
            #expect(player.storage.fileSystems == [.fat])
        }
    }

    @Test("Sport Plus: one drive, SPORT PLUS, known by its name; no card")
    func sportPlusDrive() {
        let player = BuiltInPlayers.clipSportPlus
        let drives = player.storage.effectiveDrives
        #expect(drives.map(\.role) == [.disk])
        #expect(drives[0].effectiveWord == "Clip Sport Plus")
        let choice = DriveMatcher.choose(for: player, DriveMatcher.Input(connection: .otherDrive, volumeName: "SPORT PLUS"))
        #expect(choice.driveID == "internal")
        #expect(!choice.asks)
    }

    @Test("Sport and Jam: built-in memory by its name, and a card", arguments: [
        (BuiltInPlayers.clipSport, "CLIP SPORT"), (BuiltInPlayers.clipJam, "CLIP JAM"),
    ])
    func twoDrives(player: PlayerDefinition, volumeName: String) {
        #expect(player.storage.effectiveDrives.map(\.role) == [.builtIn, .card])
        let choice = DriveMatcher.choose(for: player, DriveMatcher.Input(connection: .otherDrive, volumeName: volumeName))
        #expect(choice.driveID == "internal")
    }

    @Test("Sport Plus: MP3, AAC, 16-bit FLAC and WAV, covers inside, audiobooks and podcasts")
    func sportPlusFeatures() throws {
        let profile = try #require(BuiltInPlayers.clipSportPlus.profile(firmware: .sanDiskStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac, .wav])
        #expect(profile.audioLimits == AudioLimits(maximumSampleRate: nil, maximumBitDepth: 16))
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.albumCovers?.maximumPixels == 400)
        #expect(profile.audiobooks?.folderName == "Audiobooks")
        // SanDisk: AAC files play up to about 15 minutes.
        #expect(profile.audiobooks?.longFileWarningSeconds == 900)
        #expect(profile.podcasts?.folderName == "Podcasts")
        #expect(!profile.contentKinds.contains(.photos))
    }

    @Test("Sport: MP3, AAC and FLAC, covers inside, podcasts; no audiobooks (Audible only)")
    func sportFeatures() throws {
        let profile = try #require(BuiltInPlayers.clipSport.profile(firmware: .sanDiskStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac])
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(profile.podcasts?.folderName == "Podcasts")
        #expect(!profile.contentKinds.contains(.photos))
        #expect(profile.missingKindReasons[.audiobooks] != nil)
    }

    @Test("Jam: MP3 and AAC, podcasts; no covers, playlists, audiobooks (Audible only) or photos")
    func jamFeatures() throws {
        let profile = try #require(BuiltInPlayers.clipJam.profile(firmware: .sanDiskStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac])
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers == nil)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(profile.podcasts?.folderName == "Podcasts")
        #expect(!profile.contentKinds.contains(.photos))
        #expect(profile.missingKindReasons[.audiobooks] != nil)
    }

    @Test("Untested: the Sport Plus's formats and the podcasts on the Sport and Jam")
    func appNotes() throws {
        let plus = try #require(BuiltInPlayers.clipSportPlus.profile(firmware: .sanDiskStock))
        #expect(Array(plus.featureNotes.keys) == [.music])
        let sport = try #require(BuiltInPlayers.clipSport.profile(firmware: .sanDiskStock))
        #expect(Array(sport.featureNotes.keys) == [.podcasts])
        let jam = try #require(BuiltInPlayers.clipJam.profile(firmware: .sanDiskStock))
        #expect(Array(jam.featureNotes.keys) == [.podcasts])
    }

    @Test("Audible's folder is left alone on all three")
    func reserved() throws {
        for player in [BuiltInPlayers.clipSportPlus, BuiltInPlayers.clipSport, BuiltInPlayers.clipJam] {
            let firmware = try #require(player.firmwares.first)
            #expect(firmware.reservedItems.reservedRootNames.contains("Audible"))
        }
    }

    @Test("A model name finds it, not the Rockbox Clips", arguments: [
        ("sport plus", PlayerID.clipSportPlus), ("clip jam", .clipJam), ("SDMX24", .clipSport),
    ])
    func search(query: String, id: PlayerID) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [id])
    }
}
