//
//  RockboxErosQTests.swift
//  QueueSyncCoreTests
//
//  Rockbox on the HiFi Walker H2 and Surfans F20 (#29, #35): how it's
//  recognised over USB (apart from the stock firmware, which shows the
//  same IDs), that it wins over "Other Rockbox player", its one drive
//  (the card, which Rockbox names "Internal Storage"), and its covers. The
//  checker, round-trip and sync tests already run over every built-in
//  player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Rockbox on the HiFi Walker H2 and Surfans F20")
struct RockboxErosQTests {

    /// What Rockbox's source says the player reports over USB (🔶, not seen
    /// on a device).
    private func player(manufacturer: String = "Rockbox.org") -> DriveIdentity {
        DriveIdentity(usbVendorID: 0xc502, usbProductID: 0x0023,
                      usbManufacturer: manufacturer, usbProduct: "Rockbox media player",
                      diskVendor: "Rockbox", diskModel: "Internal Storage", busProtocol: "USB")
    }

    @Test("Recognised by its IDs and Rockbox's name; the stock firmware isn't")
    func recognised() {
        #expect(CardConnection.classify(player(), catalog: .builtIn) == .player(.hifiWalkerH2))
        #expect(CardConnection.classify(player(manufacturer: "HiBy"), catalog: .builtIn) == .otherDrive)
    }

    @Test("Wins over Other Rockbox player")
    func beatsFallback() {
        #expect(PlayerCatalog.builtIn.players(matching: player()).map(\.id) == [.hifiWalkerH2])
    }

    @Test("One drive, the card, at /: FAT on a Master Boot Record disk, safe to erase")
    func drive() throws {
        let definition = BuiltInPlayers.hifiWalkerH2
        #expect(definition.storage.effectiveDrives == [.defaultCard])
        let profile = try #require(definition.profile(firmware: .rockbox))
        #expect(profile.deviceMountPoint == "/")
        #expect(profile.fileSystems == [.fat])
        #expect(profile.partitionScheme == .masterBootRecord)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("All five formats and FLAC; a 240 px cover.jpg; relative .m3u8; audiobooks, podcasts and photos (#186)")
    func features() throws {
        let profile = try #require(BuiltInPlayers.hifiWalkerH2.profile(firmware: .rockbox))
        #expect(Set(profile.playableFormats) == Set(AudioFormat.known))
        #expect(profile.albumCovers?.style == .folderImage && profile.albumCovers?.fileName == "cover.jpg")
        #expect(profile.albumCovers?.maximumPixels == 240)
        #expect(profile.playlists?.format.fileExtension == "m3u8")
        #expect(profile.playlists?.format.pathStyle == .relative)
        #expect(profile.contentKinds.contains(.audiobooks))
        #expect(profile.contentKinds.contains(.podcasts))
        #expect(profile.photos?.folderName == "Photos")
        #expect(profile.photos?.screenSize == PixelSize(width: 320, height: 240))
        #expect(profile.photos?.outputSize == PixelSize(width: 640, height: 480))
    }

    @Test("Stock firmware (#54): music only, no ALAC, no covers or playlists")
    func stock() throws {
        let definition = BuiltInPlayers.hifiWalkerH2
        #expect(definition.firmwares.first?.id == .h2Stock)
        let profile = try #require(definition.profile(firmware: .h2Stock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac, .wav, .aiff])
        #expect(profile.albumCovers == nil)
        #expect(profile.playlists == nil)
        #expect(profile.contentKinds == [.music])
        #expect(profile.reservedItems.reservedRootNames.contains("update.upt"))
    }
}
