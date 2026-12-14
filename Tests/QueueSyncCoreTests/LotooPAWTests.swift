//
//  LotooPAWTests.swift
//  QueueSyncCoreTests
//
//  Lotoo's PAW players on Lotoo's own firmware (#42): the PAW 6000
//  (microSD) and the PAW GT2 family (full-size SD), both card-only with no
//  USB identity, music (MP3, AAC, FLAC, WAV) and covers inside the songs;
//  and the PAW Pico, built-in memory only, known by its PAWPICO drive name,
//  music in every Apple format and no covers (no screen). No playlists,
//  audiobooks, podcasts or photos on any. The checker, round-trip and sync
//  tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Lotoo PAW players")
struct LotooPAWTests {

    private let touchPlayers = [BuiltInPlayers.lotooPAW6000, BuiltInPlayers.lotooPAWGT2]
    private let pico = BuiltInPlayers.lotooPAWPico

    @Test("No USB identity, so each is chosen by hand")
    func notRecognised() {
        for player in touchPlayers + [pico] {
            #expect(player.recognition.usbSignatures.isEmpty)
        }
    }

    @Test("Touch players: the card only, exFAT or FAT32, UPGRADE left alone")
    func touchStorage() throws {
        for player in touchPlayers {
            #expect(player.storage.effectiveDrives.map(\.role) == [.card])
            #expect(Set(player.storage.fileSystems) == [.exFAT, .fat])
            let firmware = try #require(player.firmwares.first)
            #expect(firmware.reservedItems.reservedRootNames == ["UPGRADE"])
        }
    }

    @Test("Touch players: MP3, AAC, FLAC and WAV with covers inside the songs; nothing else")
    func touchFeatures() throws {
        for player in touchPlayers {
            let profile = try #require(player.profile(firmware: .lotooStock))
            #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac, .wav])
            #expect(profile.playlists == nil)
            #expect(profile.albumCovers?.style == .embedded)
            #expect(profile.albumCovers?.maximumPixels == 500)
            #expect(!profile.contentKinds.contains(.audiobooks))
            #expect(!profile.contentKinds.contains(.podcasts))
            #expect(!profile.contentKinds.contains(.photos))
        }
    }

    @Test("PAW Pico: built-in memory named PAWPICO, exFAT")
    func picoStorage() throws {
        let drives = pico.storage.effectiveDrives
        #expect(drives.map(\.role) == [.builtIn])
        #expect(drives.first?.recognition.volumeNames == ["PAWPICO"])
        #expect(pico.storage.fileSystems == [.exFAT])
    }

    @Test("PAW Pico: every Apple format plus FLAC, no covers, nothing else")
    func picoFeatures() throws {
        let profile = try #require(pico.profile(firmware: .lotooStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .alac, .flac, .wav, .aiff])
        #expect(profile.albumCovers == nil)
        #expect(profile.playlists == nil)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(!profile.contentKinds.contains(.podcasts))
        #expect(!profile.contentKinds.contains(.photos))
    }

    @Test("Found by maker's name, and the GT2 by its siblings' names")
    func search() {
        func names(_ query: String) -> [String] {
            PlayerCatalog.builtIn.chooserSections(setUp: [], query: query)
                .flatMap(\.players).map(\.identity.fullName)
        }
        #expect(Set(names("lotoo")) == ["Lotoo PAW 6000", "Lotoo PAW GT2", "Lotoo PAW Pico"])
        #expect(names("mjolnir") == ["Lotoo PAW GT2"])
        #expect(names("gold touch") == ["Lotoo PAW GT2"])
    }
}
