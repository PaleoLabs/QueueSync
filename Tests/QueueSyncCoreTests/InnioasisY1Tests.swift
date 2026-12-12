//
//  InnioasisY1Tests.swift
//  QueueSyncCoreTests
//
//  The Innioasis Y1 on its own firmware (#30), a minimal definition: no
//  USB identity (chosen by hand), one drive, music (MP3, AAC) and
//  audiobooks only. The checker, round-trip and sync tests already run
//  over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Innioasis Y1")
struct InnioasisY1Tests {

    @Test("Has no USB identity, so a MediaTek drive isn't taken for it")
    func notRecognised() {
        #expect(BuiltInPlayers.innioasisY1.recognition.usbSignatures.isEmpty)
        let drive = DriveIdentity(usbVendorID: 0x0e8d, usbProductID: 0x2008,
                                  usbManufacturer: "MediaTek", usbProduct: "Android",
                                  diskVendor: "Linux", diskModel: "File-CD Gadget", busProtocol: "USB")
        #expect(!PlayerCatalog.builtIn.players(matching: drive).contains { $0.id == .innioasisY1 })
    }

    @Test("Listed in the catalog, so it can be chosen in the setup window")
    func listed() {
        #expect(PlayerCatalog.builtIn.definition(.innioasisY1) != nil)
    }

    @Test("One drive, the card, at /sdcard; no layout demands")
    func drive() throws {
        let definition = BuiltInPlayers.innioasisY1
        #expect(definition.storage.effectiveDrives == [.defaultCard])
        let profile = try #require(definition.profile(firmware: .y1Stock))
        #expect(profile.deviceMountPoint == "/sdcard")
        #expect(profile.partitionScheme == nil)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("Music (MP3, AAC and FLAC), audiobooks and podcasts in Audiobooks (#184), photos (#185), embedded covers")
    func features() throws {
        let profile = try #require(BuiltInPlayers.innioasisY1.profile(firmware: .y1Stock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .flac])
        #expect(profile.audiobooks?.folderName == "Audiobooks")
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.albumCovers?.writesFolderImage == false)
        // Innioasis's FAQ: your place is kept only in Audiobooks, podcasts too.
        #expect(profile.podcasts?.folderName == "Audiobooks")
        #expect(SharedSpokenFolder.isShared(on: profile))
        #expect(profile.photos?.folderName == "Photos")
        #expect(profile.photos?.screenSize == PixelSize(width: 480, height: 360))
        #expect(profile.photos?.outputSize == PixelSize(width: 960, height: 720))
        #expect(profile.missingKindReasons.isEmpty)
    }

    @Test("Android's folders on the card are left alone")
    func reserved() throws {
        let profile = try #require(BuiltInPlayers.innioasisY1.profile(firmware: .y1Stock))
        for name in ["Android", "LOST.DIR", "Podcasts", ".rockbox", "Playlists", "Recording files"] {
            #expect(profile.reservedItems.isReserved(relativePath: name), "\(name)")
        }
    }
}
