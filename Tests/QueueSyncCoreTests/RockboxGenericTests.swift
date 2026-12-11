//
//  RockboxGenericTests.swift
//  QueueSyncCoreTests
//
//  The generic Rockbox player (#45): offered for any device that names
//  itself "Rockbox.org" over USB, but never over a model's own definition;
//  its two drives told apart by Rockbox's disk names; no erase advice;
//  `isFallback` saved only when set. The checker, round-trip and sync
//  tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Generic Rockbox player")
struct RockboxGenericTests {

    /// A Rockbox player QueueSync has no definition for (🔶).
    private func rockbox(vendor: Int = 0x1234, product: Int = 0x5678, manufacturer: String = "Rockbox.org",
                         model: String? = "Internal Storage") -> DriveIdentity {
        DriveIdentity(usbVendorID: vendor, usbProductID: product,
                      usbManufacturer: manufacturer, usbProduct: "Rockbox media player",
                      diskVendor: "Rockbox", diskModel: model, busProtocol: "USB")
    }

    private func input(model: String?, connection: CardConnection = .player(.rockboxPlayer)) -> DriveMatcher.Input {
        DriveMatcher.Input(connection: connection, volumeName: "NO NAME", diskModel: model, diskBytes: 8_000_000_000,
                           siblingDrives: [])
    }

    @Test("Any device named Rockbox.org is the generic player")
    func recognised() {
        #expect(CardConnection.classify(rockbox(), catalog: .builtIn) == .player(.rockboxPlayer))
        #expect(CardConnection.classify(rockbox(manufacturer: "rockbox.org"), catalog: .builtIn)
                == .player(.rockboxPlayer))
        #expect(CardConnection.classify(rockbox(manufacturer: "SanDisk"), catalog: .builtIn) == .otherDrive)
    }

    @Test("A model's own definition always wins")
    func modelWins() {
        #expect(CardConnection.classify(rockbox(vendor: 0x0781, product: 0x74d1), catalog: .builtIn)
                == .player(.sansaClipPlus))
        #expect(CardConnection.classify(rockbox(vendor: 0x0781, product: 0x74e5, model: "SD Card Slot"),
                                        catalog: .builtIn) == .player(.sansaClipZip))
        #expect(CardConnection.classify(rockbox(vendor: 0x05ac, product: 0x1209, model: "MK3008GAL"),
                                        catalog: .builtIn) == .player(.iPodVideo))
        #expect(CardConnection.classify(rockbox(vendor: 0x05ac, product: 0x1261, model: "MK8022GAA"),
                                        catalog: .builtIn) == .player(.iPodClassic))
        #expect(CardConnection.classify(rockbox(vendor: 0x05ac, product: 0x1205, model: "HMS360404D5CF00"),
                                        catalog: .builtIn) == .player(.iPodMini))
    }

    @Test("Without a model's definition, the fallback still matches")
    func fallbackAlone() {
        let catalog = PlayerCatalog(players: [BuiltInPlayers.shanlingQ2, BuiltInPlayers.rockboxPlayer])
        let clip = rockbox(vendor: 0x0781, product: 0x74d1)
        #expect(catalog.players(matching: clip).map(\.id) == [.rockboxPlayer])
    }

    @Test("SD Card Slot is the Card; any other disk is Built-in; no model name asks")
    func drives() {
        let player = BuiltInPlayers.rockboxPlayer
        #expect(DriveMatcher.choose(for: player, input(model: "SD Card Slot")) == .sure(.card, because: .hints))
        #expect(DriveMatcher.choose(for: player, input(model: "Internal Storage")) == .sure(.builtIn, because: .hints))
        #expect(DriveMatcher.choose(for: player, input(model: "MK3008GAL")) == .sure(.builtIn, because: .hints))
        #expect(DriveMatcher.choose(for: player, input(model: nil)).asks)
        #expect(DriveMatcher.choose(for: player, input(model: nil, connection: .otherDrive))
                == .sure(.card, because: .cardReader))
    }

    @Test("FAT, all five formats and FLAC, relative playlists, a 240 px cover.jpg, no erase advice")
    func profile() throws {
        for drive in [DriveID.builtIn, .card] {
            let profile = try #require(BuiltInPlayers.rockboxPlayer.profile(firmware: .rockbox, drive: drive))
            #expect(profile.fileSystems == [.fat])
            #expect(profile.keepsFirmwarePartition)
            #expect(profile.playlists?.format.pathStyle == .relative)
            #expect(Set(profile.playableFormats) == Set(AudioFormat.known))
            #expect(profile.albumCovers?.style == .folderImage && profile.albumCovers?.maximumPixels == 240)
            #expect(profile.contentKinds.contains(.audiobooks))
            #expect(profile.contentKinds.contains(.podcasts))
            #expect(profile.extensions.isEmpty)
        }
    }

    @Test("isFallback is saved only when set, and a custom player never keeps it")
    func codable() throws {
        let generic = String(decoding: try JSONEncoder().encode(BuiltInPlayers.rockboxPlayer.recognition), as: UTF8.self)
        let clip = String(decoding: try JSONEncoder().encode(BuiltInPlayers.sansaClipPlus.recognition), as: UTF8.self)
        #expect(generic.contains("isFallback"))
        #expect(!clip.contains("isFallback"))
        #expect(try JSONDecoder().decode(Recognition.self, from: Data(generic.utf8)).isFallback)

        var draft = CustomPlayerDraft()
        draft.start(from: CustomPlayerDraft.start(copying: BuiltInPlayers.rockboxPlayer,
                                                   firmware: BuiltInPlayers.rockboxPlayer.firmwares[0]),
                    catalog: .builtIn)
        draft.fullName = "My player"; draft.shortName = "Mine"
        #expect(!draft.definition.recognition.isFallback)
        #expect(draft.definition.recognition.usbSignatures.isEmpty)
    }
}
