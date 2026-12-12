//
//  RockboxClipTests.swift
//  QueueSyncCoreTests
//
//  Rockbox on the Sansa Clip+ and Clip Zip (#40), the first built-in
//  players with two drives (docs/PLAYERS.md §7.1, step 6): how they're
//  recognised over USB, which drive is which, and their playlists. The
//  checker, round-trip and sync tests already run over every built-in
//  player and drive.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Rockbox on the Sansa Clip+ and Clip Zip")
struct RockboxClipTests {

    /// What Rockbox's source says a Clip+ reports over USB (🔶, not seen on
    /// a device).
    private func clip(product: Int = 0x74d1, model: String = "Internal Storage") -> DriveIdentity {
        DriveIdentity(usbVendorID: 0x0781, usbProductID: product,
                      usbManufacturer: "Rockbox.org", usbProduct: "Rockbox media player",
                      diskVendor: "Rockbox", diskModel: model, busProtocol: "USB")
    }

    private func input(_ player: PlayerID, model: String?, bytes: Int64?) -> DriveMatcher.Input {
        DriveMatcher.Input(connection: .player(player), volumeName: "NO NAME", diskModel: model, diskBytes: bytes,
                           siblingDrives: [])
    }

    @Test("Each Clip is recognised by its IDs and Rockbox's name; SanDisk's firmware isn't")
    func recognised() {
        #expect(CardConnection.classify(clip(), catalog: .builtIn) == .player(.sansaClipPlus))
        #expect(CardConnection.classify(clip(product: 0x74e5), catalog: .builtIn) == .player(.sansaClipZip))
        #expect(CardConnection.classify(clip(model: "SD Card Slot"), catalog: .builtIn) == .player(.sansaClipPlus))
        var original = clip(); original.usbManufacturer = "SanDisk"
        #expect(CardConnection.classify(original, catalog: .builtIn) == .otherDrive)
    }

    @Test("Both have a Built-in drive at / and a Card drive at /<microSD1>",
          arguments: [BuiltInPlayers.sansaClipPlus, BuiltInPlayers.sansaClipZip])
    func drives(player: PlayerDefinition) throws {
        #expect(player.storage.hasManyDrives)
        #expect(player.storage.effectiveDrives.map(\.role) == [.builtIn, .card])
        let builtIn = try #require(player.profile(firmware: .rockbox, drive: .builtIn))
        let card = try #require(player.profile(firmware: .rockbox, drive: .card))
        #expect(builtIn.driveName == "Built-in" && builtIn.deviceMountPoint == "/")
        #expect(card.driveName == "Card" && card.deviceMountPoint == "/<microSD1>")
        #expect(card.fileSystems == [.fat])
        // The firmware isn't installed or updated by QueueSync.
        #expect(builtIn.extensions.isEmpty && card.extensions.isEmpty)
    }

    @Test("Rockbox's disk models tell the drives apart",
          arguments: [PlayerID.sansaClipPlus, .sansaClipZip])
    func whichDrive(id: PlayerID) throws {
        let player = try #require(BuiltInPlayers.all.first { $0.id == id })
        #expect(DriveMatcher.choose(for: player, input(id, model: "Internal Storage", bytes: 7_800_000_000))
                == .sure(.builtIn, because: .hints))
        #expect(DriveMatcher.choose(for: player, input(id, model: "SD Card Slot", bytes: 128_000_000_000))
                == .sure(.card, because: .hints))
    }

    @Test("Playlists are relative .m3u8, so the card's work wherever its volume is")
    func playlists() throws {
        let profile = try #require(BuiltInPlayers.sansaClipPlus.profile(firmware: .rockbox, drive: .card))
        #expect(profile.playlists?.format.fileExtension == "m3u8")
        let entry = SyncManifest.Entry(path: "Music/A/B/01 One.m4a", sourceSize: 1, sourceModified: nil, cardSize: 1,
                                       syncedAt: .now, title: "One", artist: "A", album: nil)
        let rendered = PlaylistWriter.render(makePlaylist("p", "Mix", ["a"]), entries: ["a": entry], tracks: [:],
                                             profile: profile)
        let text = String(decoding: rendered.data, as: UTF8.self)
        #expect(text.contains("../Music/A/B/01 One.m4a"))
        #expect(!text.contains("microSD"))
    }

    @Test("Only the Clip Zip has album covers (a cover.jpg) and photos (#186); both play all five and FLAC and have audiobooks and podcasts")
    func features() throws {
        let plus = try #require(BuiltInPlayers.sansaClipPlus.profile(firmware: .rockbox))
        let zip = try #require(BuiltInPlayers.sansaClipZip.profile(firmware: .rockbox))
        #expect(plus.albumCovers == nil)
        #expect(zip.albumCovers?.style == .folderImage && zip.albumCovers?.fileName == "cover.jpg")
        for profile in [plus, zip] {
            #expect(Set(profile.playableFormats) == Set(AudioFormat.known))
            #expect(profile.contentKinds.contains(.audiobooks))
            #expect(profile.contentKinds.contains(.podcasts))
        }
        // The Clip+'s screen is black and white: no photos.
        #expect(plus.photos == nil)
        #expect(zip.photos?.screenSize == PixelSize(width: 96, height: 96))
        #expect(zip.photos?.outputSize == PixelSize(width: 192, height: 192))
    }
}
