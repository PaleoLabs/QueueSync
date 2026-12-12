//
//  FosiDAPNeoTests.swift
//  QueueSyncCoreTests
//
//  The Fosi Audio DAP Neo on its own firmware (#32), the Echo Mini's
//  minimal shape: no USB identity (chosen by hand), the card only (DAP Sys
//  is the firmware's), FAT32, music (MP3, AAC, FLAC, WAV) with covers inside
//  the songs; no playlist files, audiobooks or podcasts. The checker,
//  round-trip and sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Fosi DAP Neo")
struct FosiDAPNeoTests {

    @Test("Has no USB identity, so it's chosen by hand")
    func notRecognised() {
        #expect(BuiltInPlayers.fosiDAPNeo.recognition.usbSignatures.isEmpty)
        #expect(PlayerCatalog.builtIn.definition(.fosiDAPNeo) != nil)
    }

    @Test("One drive, the card, FAT32 only")
    func drive() throws {
        let definition = BuiltInPlayers.fosiDAPNeo
        #expect(definition.storage.effectiveDrives == [.defaultCard])
        #expect(definition.storage.fileSystems == [.fat])
        let profile = try #require(definition.profile(firmware: .fosiStock))
        #expect(profile.partitionScheme == nil)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("Music (MP3, AAC, FLAC, WAV) with covers inside the songs; nothing else")
    func features() throws {
        let profile = try #require(BuiltInPlayers.fosiDAPNeo.profile(firmware: .fosiStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac, .wav])
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.albumCovers?.writesFolderImage == false)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(!profile.contentKinds.contains(.podcasts))
        #expect(!profile.contentKinds.contains(.photos))
    }

    @Test("Found by its maker's name in the player chooser")
    func search() {
        let names = PlayerCatalog.builtIn.chooserSections(setUp: [], query: "fosi")
            .flatMap(\.players).map(\.identity.fullName)
        #expect(names == ["Fosi Audio DAP Neo"])
    }
}
