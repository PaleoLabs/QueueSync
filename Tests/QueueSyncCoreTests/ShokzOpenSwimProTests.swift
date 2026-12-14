//
//  ShokzOpenSwimProTests.swift
//  QueueSyncCoreTests
//
//  The Shokz OpenSwim Pro on Shokz's own firmware (#140): built-in memory
//  only, known by its SWIM PRO drive name, no USB identity; music (MP3,
//  AAC, FLAC, WAV, up to 24-bit and 96 kHz), audiobooks and podcasts in the
//  folders Shokz suggests; no screen, so no covers or photos; no playlist
//  files. The checker, round-trip and sync tests already run over every
//  built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Shokz OpenSwim Pro")
struct ShokzOpenSwimProTests {

    private let player = BuiltInPlayers.shokzOpenSwimPro

    @Test("No USB identity; built-in memory named SWIM PRO, FAT32 or exFAT")
    func storage() {
        #expect(player.recognition.usbSignatures.isEmpty)
        let drives = player.storage.effectiveDrives
        #expect(drives.map(\.role) == [.builtIn])
        #expect(drives.first?.recognition.volumeNames == ["SWIM PRO"])
        #expect(Set(player.storage.fileSystems) == [.fat, .exFAT])
    }

    @Test("MP3, AAC, FLAC and WAV up to 24-bit and 96 kHz; audiobooks and podcasts; nothing else")
    func features() throws {
        let profile = try #require(player.profile(firmware: .shokzStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac, .wav])
        #expect(profile.albumCovers == nil)
        #expect(profile.playlists == nil)
        #expect(profile.contentKinds.contains(.audiobooks))
        #expect(profile.contentKinds.contains(.podcasts))
        #expect(!profile.contentKinds.contains(.photos))
        #expect(profile.featureNotes.isEmpty)
    }

    @Test("Found by its maker's and model's names")
    func search() {
        func names(_ query: String) -> [String] {
            PlayerCatalog.builtIn.chooserSections(setUp: [], query: query)
                .flatMap(\.players).map(\.identity.fullName)
        }
        #expect(names("shokz") == ["Shokz OpenSwim Pro"])
        #expect(names("openswim") == ["Shokz OpenSwim Pro"])
        #expect(names("S710") == ["Shokz OpenSwim Pro"])
    }
}
