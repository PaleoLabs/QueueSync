//
//  FirmwarePreselectionTests.swift
//  QueueSyncCoreTests
//
//  The setup sheet starts on a firmware only when the drive's USB identity
//  proves it (#181): every Rockbox player's signature names Rockbox, since
//  Rockbox's USB stack calls itself "Rockbox.org". Players whose firmwares
//  look alike over USB (the HiBy R1) and drives with no identity still ask.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Firmware the USB identity proves")
struct FirmwarePreselectionTests {

    private let catalog = PlayerCatalog.builtIn

    private func rockbox(vendor: Int, product: Int) -> DriveIdentity {
        DriveIdentity(usbVendorID: vendor, usbProductID: product, usbManufacturer: "Rockbox.org",
                      usbProduct: "Rockbox media player", diskVendor: "", diskModel: "Disk", busProtocol: "USB")
    }

    /// Each Rockbox player and what it reports.
    private var rockboxPlayers: [(PlayerID, DriveIdentity)] {
        [(.iPodVideo, rockbox(vendor: 0x05ac, product: 0x1209)),
         (.iPodClassic, rockbox(vendor: 0x05ac, product: 0x1261)),
         (.iPodMini, rockbox(vendor: 0x05ac, product: 0x1205)),
         (.sansaClipPlus, rockbox(vendor: 0x0781, product: 0x74d1)),
         (.sansaClipZip, rockbox(vendor: 0x0781, product: 0x74e5)),
         (.hifiWalkerH2, rockbox(vendor: 0xc502, product: 0x0023)),
         (.rockboxPlayer, rockbox(vendor: 0x1234, product: 0x5678))]
    }

    @Test("A Rockbox player recognised over USB starts on Rockbox, the H2 too despite its stock firmware")
    func rockboxProven() {
        for (id, identity) in rockboxPlayers {
            #expect(CardConnection.classify(identity, catalog: catalog) == .player(id))
            #expect(catalog.provenFirmware(of: id, identity: identity) == .rockbox, "\(id)")
        }
    }

    @Test("Every built-in signature with Rockbox's name proves Rockbox, and no other does")
    func onlyRockboxSignatures() {
        for player in BuiltInPlayers.all {
            for signature in player.recognition.usbSignatures {
                let namesRockbox = signature.allOf.contains(.usbManufacturer("Rockbox.org"))
                #expect((signature.firmware == .rockbox) == namesRockbox, "\(player.id)")
            }
        }
    }

    @Test("The HiBy R1 still asks: HiBy's firmware and Sonix look the same over USB")
    func r1Asks() {
        let r1 = DriveIdentity(usbVendorID: 12987, usbProductID: 257, usbManufacturer: "HiBy",
                               usbProduct: "R1", diskVendor: "HiBy", diskModel: "R1 U-DISK", busProtocol: "USB")
        #expect(CardConnection.classify(r1, catalog: catalog) == .player(.hibyR1))
        #expect(catalog.provenFirmware(of: .hibyR1, identity: r1) == nil)
    }

    @Test("No identity, or one the player's signature doesn't match, proves nothing")
    func nothingProven() {
        #expect(catalog.provenFirmware(of: .iPodMini, identity: nil) == nil)
        // A card reader: the player was chosen by hand.
        let reader = DriveIdentity(usbManufacturer: "Generic", diskVendor: "Generic", diskModel: "SD Reader",
                                   busProtocol: "USB")
        #expect(catalog.provenFirmware(of: .iPodMini, identity: reader) == nil)
        // Apple's disk mode: the same IDs, Apple's name.
        var diskMode = rockbox(vendor: 0x05ac, product: 0x1209)
        diskMode.usbManufacturer = "Apple Inc."
        #expect(catalog.provenFirmware(of: .iPodVideo, identity: diskMode) == nil)
    }

    @Test("A signature naming a firmware the player lacks is refused; the field is written only when set")
    func checkedAndCoded() throws {
        var player = BuiltInPlayers.iPodMini
        player.recognition.usbSignatures[0].firmware = "stock"
        #expect(PlayerDefinitionChecker.problems(in: player).contains(.signatureFirmwareUnknown("stock")))
        let plain = String(decoding: try JSONEncoder().encode(USBSignature(allOf: [.usbProduct("R1")])), as: UTF8.self)
        #expect(!plain.contains("firmware"))
        let proven = BuiltInPlayers.iPodMini.recognition.usbSignatures[0]
        #expect(try JSONDecoder().decode(USBSignature.self, from: JSONEncoder().encode(proven)) == proven)
    }
}
