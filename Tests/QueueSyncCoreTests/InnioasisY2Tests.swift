//
//  InnioasisY2Tests.swift
//  QueueSyncCoreTests
//
//  The Innioasis Y2 on its own firmware (#31), a minimal definition like
//  the Y1's: no USB identity (chosen by hand), the card only (built-in
//  memory is #58), music (MP3, AAC) and audiobooks only. The checker,
//  round-trip and sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Innioasis Y2")
struct InnioasisY2Tests {

    @Test("Has no USB identity, so a MediaTek drive isn't taken for it")
    func notRecognised() {
        #expect(BuiltInPlayers.innioasisY2.recognition.usbSignatures.isEmpty)
        let drive = DriveIdentity(usbVendorID: 0x0e8d, usbProductID: 0x2008,
                                  usbManufacturer: "MediaTek", usbProduct: "Android",
                                  diskVendor: "Linux", diskModel: "File-CD Gadget", busProtocol: "USB")
        #expect(!PlayerCatalog.builtIn.players(matching: drive).contains { $0.id == .innioasisY2 })
    }

    @Test("Listed in the catalog after the Y1, so it can be chosen in the setup window")
    func listed() throws {
        #expect(PlayerCatalog.builtIn.definition(.innioasisY2) != nil)
        let ids = BuiltInPlayers.all.map(\.id)
        let y1 = try #require(ids.firstIndex(of: .innioasisY1))
        #expect(ids[y1 + 1] == .innioasisY2)
    }

    @Test("One drive, the card, at /storage/sdcard1; no layout demands")
    func drive() throws {
        let definition = BuiltInPlayers.innioasisY2
        #expect(definition.storage.effectiveDrives == [.defaultCard])
        let profile = try #require(definition.profile(firmware: .y2Stock))
        #expect(profile.deviceMountPoint == "/storage/sdcard1")
        #expect(profile.partitionScheme == nil)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("Music (MP3, AAC and FLAC), audiobooks and podcasts in Audiobooks (#184), photos (#185), embedded covers")
    func features() throws {
        let profile = try #require(BuiltInPlayers.innioasisY2.profile(firmware: .y2Stock))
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

    @Test("The connect steps say to turn on USB storage, as Innioasis's Y2 pages do")
    func connectSteps() {
        let steps = BuiltInPlayers.innioasisY2.recognition.connectSteps
        #expect(steps.contains { $0.contains("confirm “Turn on USB storage”") })
        #expect(!steps.contains { $0.contains("asks") })
    }

    @Test("Android's folders, Themes and Y2Player on the card are left alone")
    func reserved() throws {
        let profile = try #require(BuiltInPlayers.innioasisY2.profile(firmware: .y2Stock))
        for name in ["Android", "LOST.DIR", "Podcasts", "Playlists", "Themes", "Y2Player"] {
            #expect(profile.reservedItems.isReserved(relativePath: name), "\(name)")
        }
    }
}
