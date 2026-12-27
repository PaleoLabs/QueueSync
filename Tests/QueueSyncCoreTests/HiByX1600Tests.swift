//
//  HiByX1600Tests.swift
//  QueueSyncCoreTests
//
//  The HiBy R3 II (2025) and R3 Pro II on HiBy's own firmware (#34), from
//  research only: the R1's platform (Ingenic X1600E), so the R1's stock
//  firmware without its firmware install. The R3 Pro II is recognised by
//  the identity Sonix's source says stock gives it (the R1's IDs, its own
//  name); the R3 II (2025) is chosen by hand. The R3 Pro II also has Sonix
//  as a firmware choice, with no firmware install (#391), from Sonix's docs
//  and source. The checker, round-trip and sync tests already run over
//  every built-in player.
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

    @Test("HiBy's firmware first; only the R3 Pro II also has Sonix (#391); no firmware install on either", arguments: players)
    func firmware(player: PlayerDefinition) throws {
        #expect(player.firmwares.map(\.id) == (player.id == .hibyR3ProII ? [.hibyStock, .r1Sonix] : [.hibyStock]))
        #expect(player.firmwares.allSatisfy { $0.extensions.isEmpty && $0.firmwareSource == nil })
        #expect(InstallableFirmware.all(for: player.id).isEmpty)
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

    // MARK: Sonix on the R3 Pro II (#391)

    private static func sonix() throws -> DeviceProfile {
        try #require(BuiltInPlayers.hibyR3ProII.profile(firmware: .r1Sonix))
    }

    @Test("Sonix: audiobooks and podcasts in its own folders, playlists in HiBy's folder, no photos")
    func sonixFeatures() throws {
        let sonix = try Self.sonix(), stock = try Self.profile(BuiltInPlayers.hibyR3ProII)
        #expect(sonix.audiobooks?.folderName == "Audiobooks")
        #expect(sonix.podcasts?.folderName == "Podcast" && sonix.podcasts?.allowsVideo == false)
        #expect(sonix.photos == nil)
        // The same music, covers and playlist files, so a card works on either.
        #expect(sonix.playlists?.folderName == stock.playlists?.folderName)
        #expect(sonix.playlists?.format == stock.playlists?.format)
        #expect(sonix.albumCovers == stock.albumCovers)
        #expect(Set(sonix.playableFormats) == Set(stock.playableFormats))
        #expect(sonix.importsPlaylists)
    }

    @Test("Sonix: nothing counts as checked on a device")
    func sonixUnchecked() throws {
        #expect(try Self.sonix().playlists?.format.isVerifiedOnDevice == false)
        let firmware = try #require(BuiltInPlayers.hibyR3ProII.firmware(.r1Sonix))
        #expect(FeatureKey.allCases.allSatisfy { firmware.fact(for: $0)?.kind == .documented })
        #expect(BuiltInPlayers.hibyR3ProII.sources.allSatisfy { $0.kind == .documented })
    }

    @Test("Sonix: the steps after a sync, its own items left alone")
    func sonixSteps() throws {
        let sonix = try Self.sonix()
        let steps = sonix.postSyncSteps(connection: .player(.hibyR3ProII), includePlaylists: true, includeCovers: true)
        #expect(steps.count == 3)
        #expect(steps[1].hasPrefix("Restart the R3 Pro II"))
        #expect(steps[1].contains("Scan options → Rescan whole library") && steps[1].contains("Scan audiobooks"))
        #expect(steps[2].contains("Overwrite"))
        #expect(sonix.versionLocationHint == "On the R3 Pro II, open Settings → System → About.")
        for path in [".local/library.db", "r3proii.upt", "Playlist/Mine.m3u", "Podcast/Sonix.opml", "Screenshots/1.png"] {
            #expect(sonix.reservedItems.isReserved(relativePath: path), "\(path)")
        }
        #expect(!sonix.reservedItems.isReserved(relativePath: "playlist_data/Road Trip.m3u"))
    }

    @Test("On HiBy's firmware the Audiobooks and Podcasts tabs say they need Sonix; nothing new syncs")
    func stockNeedsSonix() throws {
        let stock = try Self.profile(BuiltInPlayers.hibyR3ProII)
        #expect(stock.audiobooks == nil && stock.podcasts == nil && stock.photos == nil)
        #expect(DeviceTab.tabs(for: stock) == [.general, .content(.music), .content(.audiobooks), .content(.podcasts)])
        for kind in [ContentKind.audiobooks, .podcasts] {
            #expect(stock.needsFirmwareTitle(for: kind) == "\(kind.singularTitle) Sync Needs Sonix")
            #expect(stock.needsFirmwareExplanation(for: kind).hasSuffix("an R3 Pro II running Sonix."))
        }
        #expect(stock.firmwareHowToGetURLs["Sonix"]?.host() == "github.com")
        // The R3 II (2025) has no Sonix, so no tabs for them.
        #expect(DeviceTab.tabs(for: try Self.profile(BuiltInPlayers.hibyR3II2025)) == [.general, .content(.music)])
    }
}
