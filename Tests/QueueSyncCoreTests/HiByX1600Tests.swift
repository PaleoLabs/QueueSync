//
//  HiByX1600Tests.swift
//  QueueSyncCoreTests
//
//  The HiBy R3 II (2025) and R3 Pro II on HiBy's own firmware (#34), from
//  research only: the R1's platform (Ingenic X1600E), so the R1's stock
//  firmware without its firmware install. The R3 Pro II is recognised by
//  the identity Sonix's source says stock gives it (the R1's IDs, its own
//  name); the R3 II (2025) is chosen by hand. The checker, round-trip and
//  sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("HiBy R3 II (2025) and R3 Pro II")
struct HiByX1600Tests {

    static let players: [PlayerDefinition] = [BuiltInPlayers.hibyR3II2025, BuiltInPlayers.hibyR3ProII]

    private let r3Pro = DriveIdentity(usbVendorID: 0x32BB, usbProductID: 0x0101,
                                      usbManufacturer: "HiBy", usbProduct: "R3 Pro II",
                                      diskVendor: "HiBy", diskModel: "R3 Pro II U-DISK", busProtocol: "USB")

    private static func profile(_ player: PlayerDefinition) throws -> DeviceProfile {
        try #require(player.profile(firmware: .hibyStock))
    }

    @Test("Listed after the Shanling M1 Plus: R3 II (2025), then R3 Pro II")
    func listed() throws {
        let ids = BuiltInPlayers.all.map(\.id)
        let m1 = try #require(ids.firstIndex(of: .shanlingM1Plus))
        #expect(Array(ids[(m1 + 1)...(m1 + 2)]) == [.hibyR3II2025, .hibyR3ProII])
    }

    @Test("An R3 Pro II is recognised by its name; an R1 stays an R1; the R3 II (2025) is chosen by hand")
    func recognised() {
        #expect(CardConnection.classify(r3Pro, catalog: .builtIn) == .player(.hibyR3ProII))
        var r1 = r3Pro; r1.usbProduct = "R1"; r1.diskModel = "R1 U-DISK"
        #expect(CardConnection.classify(r1, catalog: .builtIn) == .player(.hibyR1))
        #expect(BuiltInPlayers.hibyR3II2025.recognition.usbSignatures.isEmpty)
    }

    @Test("Stock only, with no firmware install", arguments: players)
    func firmware(player: PlayerDefinition) throws {
        #expect(player.firmwares.map(\.id) == [.hibyStock])
        #expect(player.firmwares[0].extensions.isEmpty)
        #expect(player.firmwares[0].firmwareSource == nil)
    }

    @Test("The R1's playlists and covers: playlist_data with relative paths, a 500 px cover.jpg", arguments: players)
    func features(player: PlayerDefinition) throws {
        let profile = try Self.profile(player)
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName == "playlist_data")
        #expect(playlists.format.pathStyle == .relative)
        let covers = try #require(profile.albumCovers)
        #expect(covers.style == .folderImage && covers.fileName == "cover.jpg" && covers.maximumPixels == 500)
        #expect(Set(profile.playableFormats) == Set(AudioFormat.all + [.flac]))
        #expect(profile.audiobooks == nil)
    }

    @Test("Says why audiobooks and podcasts are off", arguments: players)
    func missingReasons(player: PlayerDefinition) throws {
        let firmware = try #require(player.firmware(.hibyStock))
        #expect(Set(firmware.instructions.missingKindReasons.keys) == ["audiobooks", "podcasts"])
    }

    @Test("The connect steps say USB working mode Device, as HiBy's guides for these two do (no USB device mode, unlike the 2023 R3 II)", arguments: players)
    func connectSteps(player: PlayerDefinition) {
        #expect(player.recognition.connectSteps.joined(separator: " ").contains("USB working mode → Device"))
        #expect(!player.recognition.connectSteps.joined(separator: " ").contains("USB device mode"))
    }
}
