//
//  VictorReaderStream3Tests.swift
//  QueueSyncCoreTests
//
//  The HumanWare Victor Reader Stream 3 on HumanWare's own firmware (#141):
//  MTP over USB, so its SD card syncs in a card reader only, chosen by hand;
//  music (MP3, AAC, FLAC, WAV) in $VRMusic with .m3u playlists at its top,
//  audiobooks in $VROtherBooks and podcasts in $VRPodcasts, the bookshelves
//  HumanWare's guide names; no screen, so no covers or photos. The checker,
//  round-trip and sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("HumanWare Victor Reader Stream 3")
struct VictorReaderStream3Tests {

    private let player = BuiltInPlayers.victorReaderStream3

    @Test("Card reader only: no USB identity, one card, FAT32 or exFAT")
    func storage() {
        #expect(player.recognition.cardReaderOnly)
        #expect(player.recognition.usbSignatures.isEmpty)
        #expect(player.storage.effectiveDrives.map(\.role) == [.card])
        #expect(Set(player.storage.fileSystems) == [.fat, .exFAT])
    }

    @Test("MP3, AAC, FLAC and WAV; playlists in the music folder; audiobooks and podcasts; nothing else")
    func features() throws {
        let profile = try #require(player.profile(firmware: .humanWareStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac, .wav])
        #expect(profile.musicFolderName == "$VRMusic")
        #expect(profile.playlists?.folderName == "$VRMusic")
        #expect(profile.playlistsInMusicFolder)
        #expect(profile.albumCovers == nil)
        #expect(profile.contentKinds.contains(.audiobooks))
        #expect(profile.contentKinds.contains(.podcasts))
        #expect(!profile.contentKinds.contains(.photos))
        #expect(profile.featureNotes.count == 1)
    }

    @Test("The Stream's own bookshelves are left alone")
    func reserved() throws {
        let rules = try #require(player.firmwares.first?.reservedItems)
        for name in ["$VRDTB", "$VRText", "$VRNotes", "$VRAudioBkm", "$VRAudible", "$VRLabel.txt"] {
            #expect(rules.reservedRootNames.contains(name))
        }
    }

    @Test("Found by its maker's and model's names")
    func search() {
        func names(_ query: String) -> [String] {
            PlayerCatalog.builtIn.chooserSections(setUp: [], query: query)
                .flatMap(\.players).map(\.identity.fullName)
        }
        #expect(names("humanware") == ["HumanWare Victor Reader Stream 3"])
        #expect(names("victor") == ["HumanWare Victor Reader Stream 3"])
        #expect(names("talking book") == ["HumanWare Victor Reader Stream 3"])
    }
}
