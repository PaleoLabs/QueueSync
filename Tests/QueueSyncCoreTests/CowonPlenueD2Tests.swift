//
//  CowonPlenueD2Tests.swift
//  QueueSyncCoreTests
//
//  The Cowon Plenue D2 on Cowon's own firmware (#43): no USB identity
//  (chosen by hand), two drives (built-in memory and the card), FAT32,
//  music (all six formats; AAC isn't in Cowon's manual, so it carries an
//  app note, as do the covers) with covers inside the songs; no playlists, audiobooks, podcasts or photos.
//  The checker, round-trip and sync tests already run over every built-in
//  player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Cowon Plenue D2")
struct CowonPlenueD2Tests {

    private let player = BuiltInPlayers.cowonPlenueD2

    @Test("Has no USB identity, so it's chosen by hand")
    func notRecognised() {
        #expect(player.recognition.usbSignatures.isEmpty)
        #expect(PlayerCatalog.builtIn.definition(.cowonPlenueD2) != nil)
    }

    @Test("Two drives, built-in memory and the card, FAT32 only")
    func drives() {
        #expect(player.storage.effectiveDrives.map(\.role) == [.builtIn, .card])
        #expect(player.storage.fileSystems == [.fat])
    }

    @Test("All six formats with covers inside the songs; nothing else")
    func features() throws {
        let profile = try #require(player.profile(firmware: .cowonStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .alac, .flac, .wav, .aiff])
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.albumCovers?.maximumPixels == 500)
        #expect(!profile.contentKinds.contains(.audiobooks))
        #expect(!profile.contentKinds.contains(.podcasts))
        #expect(!profile.contentKinds.contains(.photos))
    }

    @Test("AAC and covers say they're untested; nothing else does")
    func appNotes() throws {
        let profile = try #require(player.profile(firmware: .cowonStock))
        #expect(profile.featureNotes[.music]?.contains("AAC") == true)
        #expect(profile.featureNotes[.albumCovers]?.contains("untested") == true)
        #expect(profile.featureNotes.count == 2)
    }

    @Test("Cowon's System folder is left alone")
    func reserved() throws {
        let firmware = try #require(player.firmwares.first)
        #expect(firmware.reservedItems.reservedRootNames == ["System"])
    }

    @Test("Found by its maker's name in the player chooser")
    func search() {
        let names = PlayerCatalog.builtIn.chooserSections(setUp: [], query: "cowon")
            .flatMap(\.players).map(\.identity.fullName)
        #expect(names == ["Cowon Plenue D2"])
    }
}
