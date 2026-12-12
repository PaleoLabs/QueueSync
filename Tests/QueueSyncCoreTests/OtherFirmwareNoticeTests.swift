//
//  OtherFirmwareNoticeTests.swift
//  QueueSyncCoreTests
//
//  A Rockbox iPod started in Apple's disk mode or on Apple's firmware shows
//  the same disk without Rockbox's USB signature. QueueSync holds off
//  syncing it and says why (#182). Only players whose definition has the
//  note (the iPods) are held; cards, drives whose details couldn't be read
//  and players whose firmwares look alike over USB never are.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A player started in another firmware")
struct OtherFirmwareNoticeTests {

    private let catalog = PlayerCatalog.builtIn

    private func rockbox(vendor: Int, product: Int) -> DriveIdentity {
        DriveIdentity(usbVendorID: vendor, usbProductID: product, usbManufacturer: "Rockbox.org",
                      usbProduct: "Rockbox media player", diskVendor: "", diskModel: "Disk", busProtocol: "USB")
    }

    /// Apple's disk mode: the iPod's own IDs, Apple's name.
    private func appleFirmware(product: Int) -> DriveIdentity {
        var identity = rockbox(vendor: 0x05ac, product: product)
        identity.usbManufacturer = "Apple Inc."
        identity.usbProduct = "iPod"
        return identity
    }

    private func notice(_ player: PlayerID, firmware: FirmwareID = .rockbox, isCard: Bool = false,
                        identity: DriveIdentity?) -> OtherFirmwareNotice? {
        catalog.otherFirmwareNotice(player: player, firmware: firmware, isCard: isCard,
                                    connection: CardConnection.classify(identity, catalog: catalog),
                                    identity: identity)
    }

    private let iPods: [(PlayerID, Int)] = [(.iPodVideo, 0x1209), (.iPodClassic, 0x1261), (.iPodMini, 0x1205)]

    @Test("Each Rockbox iPod on Apple's firmware is held, with its notice")
    func iPodOnAppleFirmware() throws {
        for (id, product) in iPods {
            let shown = try #require(notice(id, identity: appleFirmware(product: product)), "\(id)")
            let name = try #require(catalog.definition(id)?.identity.shortName)
            #expect(shown.problem == "This \(name) isn't running Rockbox right now.")
            #expect(shown.note.contains("Restart it into Rockbox"))
        }
    }

    @Test("Each Rockbox iPod running Rockbox syncs as usual")
    func iPodOnRockbox() {
        for (id, product) in iPods {
            #expect(notice(id, identity: rockbox(vendor: 0x05ac, product: product)) == nil, "\(id)")
        }
    }

    @Test("A drive whose details couldn't be read isn't held")
    func unknownConnection() {
        #expect(notice(.iPodVideo, identity: nil) == nil)
    }

    @Test("A card is never held: it may be in a card reader")
    func cardNotHeld() {
        #expect(notice(.iPodVideo, isCard: true, identity: appleFirmware(product: 0x1209)) == nil)
    }

    @Test("Other Rockbox players have no note, so they sync as before")
    func otherRockboxPlayersNotHeld() {
        let reader = DriveIdentity(usbManufacturer: "SanDisk", diskVendor: "SanDisk", diskModel: "Sansa Clip+",
                                   busProtocol: "USB")
        for id in [PlayerID.sansaClipPlus, .sansaClipZip, .hifiWalkerH2, .rockboxPlayer] {
            #expect(notice(id, identity: reader) == nil, "\(id)")
        }
    }

    @Test("Only the iPods have the note in the built-in catalog")
    func onlyIPods() {
        let withNote = Set(BuiltInPlayers.all.filter { $0.recognition.otherFirmwareNote != nil }.map(\.id))
        #expect(withNote == Set(iPods.map(\.0)))
    }

    @Test("The HiBy R1 is never held: its firmwares look alike over USB")
    func r1NotHeld() throws {
        var r1 = BuiltInPlayers.hibyR1
        r1.recognition.otherFirmwareNote = "Restart it."
        let catalog = PlayerCatalog(players: [r1])
        let firmware = try #require(r1.firmwares.first?.id)
        let reader = DriveIdentity(usbManufacturer: "Generic", diskModel: "SD Reader", busProtocol: "USB")
        #expect(catalog.otherFirmwareNotice(player: .hibyR1, firmware: firmware, isCard: false,
                                            connection: .otherDrive, identity: reader) == nil)
    }

    @Test("A note without a signature that names a firmware is refused; the field round-trips")
    func checkedAndCoded() throws {
        var player = BuiltInPlayers.hibyR1
        player.recognition.otherFirmwareNote = "Restart it."
        #expect(PlayerDefinitionChecker.problems(in: player).contains(.otherFirmwareNoteWithoutFirmwareSignature))
        #expect(!PlayerDefinitionChecker.problems(in: BuiltInPlayers.iPodMini)
            .contains(.otherFirmwareNoteWithoutFirmwareSignature))
        let recognition = BuiltInPlayers.iPodMini.recognition
        #expect(try JSONDecoder().decode(Recognition.self, from: JSONEncoder().encode(recognition)) == recognition)
        let plain = String(decoding: try JSONEncoder().encode(BuiltInPlayers.shanlingQ2.recognition), as: UTF8.self)
        #expect(!plain.contains("otherFirmwareNote"))
    }
}
