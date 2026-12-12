//
//  RockboxIPodTests.swift
//  QueueSyncCoreTests
//
//  Rockbox on the iPod 5th generation (#52): how it's recognised over USB
//  (apart from Apple's disk mode, which shows the same IDs), its one
//  drive, its covers, iTunes' reserved folder, and that QueueSync never
//  suggests erasing a disk that holds the iPod's firmware partition. The checker,
//  round-trip and sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Rockbox on the iPod 5th generation")
struct RockboxIPodTests {

    /// What Rockbox's source says an iPod Video reports over USB (🔶, not
    /// seen on a device). The disk's vendor and model are the hard drive's.
    private func iPod(manufacturer: String = "Rockbox.org") -> DriveIdentity {
        DriveIdentity(usbVendorID: 0x05ac, usbProductID: 0x1209,
                      usbManufacturer: manufacturer, usbProduct: "Rockbox media player",
                      diskVendor: "TOSHIBA", diskModel: "MK3008GAL", busProtocol: "USB")
    }

    @Test("Recognised by Apple's IDs and Rockbox's name; Apple's disk mode isn't")
    func recognised() {
        #expect(CardConnection.classify(iPod(), catalog: .builtIn) == .player(.iPodVideo))
        #expect(CardConnection.classify(iPod(manufacturer: "Apple Inc."), catalog: .builtIn) == .otherDrive)
    }

    @Test("One drive at /, FAT, on a Master Boot Record disk")
    func drive() throws {
        let player = BuiltInPlayers.iPodVideo
        // One disk, not a card (#64): the app calls it "the iPod".
        #expect(player.storage.effectiveDrives.map(\.role) == [.disk])
        #expect(!player.storage.hasManyDrives)
        let profile = try #require(player.profile(firmware: .rockbox))
        #expect(profile.deviceMountPoint == "/")
        #expect(profile.fileSystems == [.fat])
        #expect(profile.partitionScheme == .masterBootRecord)
        #expect(profile.keepsFirmwarePartition)
        #expect(profile.extensions.isEmpty)
    }

    @Test("All five formats and FLAC; a 240 px cover.jpg; audiobooks, podcasts and photos (#186)")
    func features() throws {
        let profile = try #require(BuiltInPlayers.iPodVideo.profile(firmware: .rockbox))
        #expect(Set(profile.playableFormats) == Set(AudioFormat.known))
        #expect(profile.albumCovers?.style == .folderImage && profile.albumCovers?.fileName == "cover.jpg")
        #expect(profile.albumCovers?.maximumPixels == 240)
        #expect(profile.playlists?.format.fileExtension == "m3u8")
        #expect(profile.contentKinds.contains(.audiobooks))
        #expect(profile.contentKinds.contains(.podcasts))
        #expect(profile.photos?.folderName == "Photos")
        #expect(profile.photos?.screenSize == PixelSize(width: 320, height: 240))
        #expect(profile.photos?.outputSize == PixelSize(width: 640, height: 480))
    }

    @Test("iTunes' iPod_Control is reserved on the iPod only")
    func iTunesFolderReserved() throws {
        let iPod = try #require(BuiltInPlayers.iPodVideo.profile(firmware: .rockbox))
        let clip = try #require(BuiltInPlayers.sansaClipPlus.profile(firmware: .rockbox, drive: .builtIn))
        #expect(iPod.reservedItems.isReserved(components: ["iPod_Control", "Music", "F00", "ABCD.m4a"]))
        #expect(iPod.reservedItems.isReserved(components: ["Recordings", "R1.wav"]))
        #expect(!iPod.reservedItems.isReserved(components: ["Music", "A", "B", "01 One.m4a"]))
        #expect(!clip.reservedItems.isReserved(components: ["iPod_Control", "x"]))
    }

    @Test("No layout advice: erasing would remove the firmware partition")
    func neverErase() throws {
        let profile = try #require(BuiltInPlayers.iPodVideo.profile(firmware: .rockbox))
        let firmwareShown = CardPartitions(scheme: .masterBootRecord, volumeBytes: 29_900_000_000,
                                           cardBytes: 30_000_000_000, volumeName: "IPOD",
                                           otherPartitionBytes: [100_000_000])
        let macFormatted = CardPartitions(scheme: .apple, volumeBytes: 29_900_000_000,
                                          cardBytes: 30_000_000_000, volumeName: "IPOD",
                                          otherPartitionBytes: [])
        #expect(CardFormatAdvice.check(layout: firmwareShown, profile: profile) == nil)
        #expect(CardFormatAdvice.check(layout: macFormatted, profile: profile) == nil)
        // Another player with the same layout still gets advice.
        let clip = try #require(BuiltInPlayers.sansaClipPlus.profile(firmware: .rockbox, drive: .builtIn))
        #expect(CardFormatAdvice.check(layout: firmwareShown, profile: clip) != nil)
    }

    @Test("Saved only when set, so other players' JSON is unchanged")
    func codable() throws {
        let iPodJSON = String(decoding: try JSONEncoder().encode(BuiltInPlayers.iPodVideo.storage), as: UTF8.self)
        let clipJSON = String(decoding: try JSONEncoder().encode(BuiltInPlayers.sansaClipPlus.storage), as: UTF8.self)
        #expect(iPodJSON.contains("keepsFirmwarePartition"))
        #expect(!clipJSON.contains("keepsFirmwarePartition"))
        let decoded = try JSONDecoder().decode(StorageFacts.self, from: Data(iPodJSON.utf8))
        #expect(decoded.keepsFirmwarePartition)
    }
}

/// Rockbox on the iPod classic and iPod mini (#155): the Video's definition
/// with their own USB product IDs, names and cover sizes. From Rockbox's
/// source (🔶, not seen on a device); docs/research/ROCKBOX_IPOD_CLASSIC_MINI.md.
@Suite("Rockbox on the iPod classic and iPod mini")
struct RockboxIPodClassicMiniTests {

    /// Each iPod, its USB product ID, a drive model one might hold, and
    /// its cover size.
    static let iPods: [(PlayerID, Int, String, Int)] = [
        (.iPodClassic, 0x1261, "MK8022GAA", 240),
        (.iPodMini, 0x1205, "HMS360404D5CF00", 110),
    ]

    private func identity(product: Int, model: String, manufacturer: String = "Rockbox.org") -> DriveIdentity {
        DriveIdentity(usbVendorID: 0x05ac, usbProductID: product,
                      usbManufacturer: manufacturer, usbProduct: "Rockbox media player",
                      diskVendor: "", diskModel: model, busProtocol: "USB")
    }

    @Test("Recognised by Apple's IDs and Rockbox's name, whatever the drive; Apple's disk mode isn't")
    func recognised() {
        for (id, product, model, _) in Self.iPods {
            #expect(CardConnection.classify(identity(product: product, model: model), catalog: .builtIn) == .player(id))
            // A flash mod names its own disk.
            #expect(CardConnection.classify(identity(product: product, model: "iFlash Quad"), catalog: .builtIn)
                    == .player(id))
            #expect(CardConnection.classify(identity(product: product, model: model, manufacturer: "Apple Inc."),
                                            catalog: .builtIn) == .otherDrive)
        }
    }

    @Test("Like the Video: one disk at /, FAT on MBR, never erase advice, iPod_Control reserved")
    func likeTheVideo() throws {
        let video = try #require(BuiltInPlayers.iPodVideo.profile(firmware: .rockbox))
        for (id, _, _, pixels) in Self.iPods {
            let player = BuiltInPlayers.player(id)
            #expect(player.storage == BuiltInPlayers.iPodVideo.storage)
            #expect(player.storage.effectiveDrives.map(\.role) == [.disk])
            let profile = try #require(player.profile(firmware: .rockbox))
            #expect(profile.keepsFirmwarePartition)
            #expect(profile.partitionScheme == .masterBootRecord)
            #expect(profile.fileSystems == [.fat])
            #expect(profile.reservedItems == video.reservedItems)
            #expect(Set(profile.playableFormats) == Set(AudioFormat.known))
            #expect(profile.albumCovers?.maximumPixels == pixels)
            #expect(profile.contentKinds.contains(.audiobooks) && profile.contentKinds.contains(.podcasts))
            // Photos only on a colour screen: not the iPod mini's grey one.
            #expect(profile.photos?.screenSize == (id == .iPodMini ? nil : PixelSize(width: 320, height: 240)))
            #expect(PlayerWording.drive(profile) == "iPod")
        }
    }
}
