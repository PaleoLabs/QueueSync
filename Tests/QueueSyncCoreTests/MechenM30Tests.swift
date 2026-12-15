//
//  MechenM30Tests.swift
//  QueueSyncCoreTests
//
//  The Mechen M30 on its own firmware (#38), the DAP Neo's minimal shape:
//  no USB identity (chosen by hand), the card only (no built-in memory),
//  music (MP3, FLAC, WAV, AIFF; AAC plays in mono only, so it's left out)
//  with covers inside the songs at 640 px; no playlist files, audiobooks
//  (Mechen's manual doesn't list .m4b, Apple Books' format), podcasts or
//  photos. The checker,
//  round-trip and sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Mechen M30")
struct MechenM30Tests {

    @Test("Has no USB identity, so it's chosen by hand")
    func notRecognised() {
        #expect(BuiltInPlayers.mechenM30.recognition.usbSignatures.isEmpty)
        #expect(PlayerCatalog.builtIn.definition(.mechenM30) != nil)
    }

    @Test("One drive, the card, FAT32 or exFAT")
    func drive() throws {
        let definition = BuiltInPlayers.mechenM30
        #expect(definition.storage.effectiveDrives == [.defaultCard])
        #expect(Set(definition.storage.fileSystems) == [.fat, .exFAT])
        let profile = try #require(definition.profile(firmware: .mechenStock))
        #expect(profile.partitionScheme == nil)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("Music without AAC or ALAC, 640 px covers inside the songs, no audiobooks")
    func features() throws {
        let profile = try #require(BuiltInPlayers.mechenM30.profile(firmware: .mechenStock))
        #expect(Set(profile.playableFormats) == [.mp3, .flac, .wav, .aiff])
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.albumCovers?.maximumPixels == 640)
        #expect(profile.albumCovers?.writesFolderImage == false)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(!profile.contentKinds.contains(.podcasts))
        #expect(!profile.contentKinds.contains(.photos))
    }

    @Test("Its firmware file at the top of the card is reserved")
    func reserved() throws {
        let firmware = try #require(BuiltInPlayers.mechenM30.firmwares.first)
        #expect(firmware.reservedItems.reservedRootNames == ["MECHEN_M30.HEX"])
    }

    @Test("Found by its maker's name in the player chooser")
    func search() {
        let names = PlayerCatalog.builtIn.chooserSections(setUp: [], query: "mechen")
            .flatMap(\.players).map(\.identity.fullName)
        #expect(names == ["Mechen M30"])
    }
}
