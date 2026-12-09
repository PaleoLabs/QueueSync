//
//  HiByOSMakersTests.swift
//  QueueSyncCoreTests
//
//  Other makers' players on HiBy OS, from their makers' pages and manuals
//  (#75, #74, #139, #172): the TempoTec Variations V1 and V3 Blaze and the
//  Hidizs AP80 Pro Max on the HiBy X1600E family base, and the Hidizs AP80
//  Pro-X and Surfans F28 (X1000 / X1000E) on their own. None has a known USB identity, so each is chosen
//  by hand. The checker, round-trip and sync tests already run over every
//  built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("TempoTec, Hidizs and Surfans players on HiBy OS")
struct HiByOSMakersTests {

    static let players: [PlayerDefinition] = [BuiltInPlayers.tempotecV1, BuiltInPlayers.tempotecV3Blaze,
                                              BuiltInPlayers.hidizsAP80ProX, BuiltInPlayers.hidizsAP80ProMax,
                                              BuiltInPlayers.surfansF28]
    static let tempotec: [PlayerDefinition] = [BuiltInPlayers.tempotecV1, BuiltInPlayers.tempotecV3Blaze]

    private static func profile(_ player: PlayerDefinition) throws -> DeviceProfile {
        try #require(player.profile(firmware: .tempotecStock))
    }

    @Test("Listed after the HiBy R3 Pro II: V1, V3 Blaze, AP80 Pro-X, AP80 Pro Max, F28")
    func listed() throws {
        let ids = BuiltInPlayers.all.map(\.id)
        let r3Pro = try #require(ids.firstIndex(of: .hibyR3ProII))
        #expect(Array(ids[(r3Pro + 1)...(r3Pro + 5)])
                == [.tempotecV1, .tempotecV3Blaze, .hidizsAP80ProX, .hidizsAP80ProMax, .surfansF28])
    }

    @Test("Chosen by hand, stock only, the card only", arguments: players)
    func basics(player: PlayerDefinition) throws {
        #expect(player.recognition.usbSignatures.isEmpty)
        #expect(player.firmwares.map(\.id) == ["stock"])
        #expect(player.firmwares[0].extensions.isEmpty && player.firmwares[0].firmwareSource == nil)
        #expect(player.storage.effectiveDrives == [.defaultCard])
        #expect(try Self.profile(player).contentKinds == [.music])
    }

    @Test("Named for its own maker, not HiBy", arguments: tempotec)
    func tempotecMaker(player: PlayerDefinition) {
        #expect(player.identity.maker == "TempoTec")
        #expect(player.firmwares[0].name == "TempoTec (stock)")
        #expect(player.firmwares[0].instructions.coversNote?.contains("TempoTec’s firmware") == true)
    }

    @Test("TempoTec: the R1's playlists (playlist_data, relative paths); the V1's covers at 350 px", arguments: tempotec)
    func tempotecFeatures(player: PlayerDefinition) throws {
        let profile = try Self.profile(player)
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName == "playlist_data" && playlists.format.pathStyle == .relative)
        let covers = try #require(profile.albumCovers)
        #expect(covers.maximumPixels == (player.id == .tempotecV1 ? 350 : 500))
    }

    @Test("The V1 and F28 don't list ALAC, so songs they can't play become FLAC")
    func noALAC() throws {
        for player in [BuiltInPlayers.tempotecV1, BuiltInPlayers.surfansF28] {
            let profile = try Self.profile(player)
            #expect(!profile.playableFormats.contains(.alac))
            #expect(AudioEncoders.firstChoice(playable: profile.playableFormats) == .flac)
        }
        #expect(try Self.profile(BuiltInPlayers.tempotecV3Blaze).playableFormats.contains(.alac))
    }

    @Test("AP80 Pro-X: M3U in playlist_data with A:\\ paths; cover.jpg")
    func ap80() throws {
        let profile = try Self.profile(BuiltInPlayers.hidizsAP80ProX)
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName == "playlist_data")
        #expect(playlists.format.pathStyle == .windowsDrive(letter: "A"))
        #expect(playlists.format.fileExtension == "m3u")
        #expect(profile.albumCovers?.style == .folderImage)
    }

    @Test("AP80 Pro Max: the R1's platform (playlist_data, relative paths, 500 px cover.jpg), Hidizs's name")
    func ap80ProMax() throws {
        let player = BuiltInPlayers.hidizsAP80ProMax
        let profile = try Self.profile(player)
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName == "playlist_data" && playlists.format.pathStyle == .relative)
        #expect(profile.albumCovers?.style == .folderImage && profile.albumCovers?.maximumPixels == 500)
        #expect(profile.playableFormats.contains(.alac))
        #expect(player.identity.maker == "Hidizs" && player.firmwares[0].name == "Hidizs (stock)")
        #expect(player.firmwares[0].instructions.coversNote?.contains("Hidizs’s firmware") == true)
        #expect(player.firmwares[0].reservedItems.reservedRootNames.contains("update.upt"))
    }

    @Test("F28: no playlists (its manual gives no file format), covers inside the songs, playlist_data kept")
    func f28() throws {
        let profile = try Self.profile(BuiltInPlayers.surfansF28)
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers?.style == .embedded)
        #expect(BuiltInPlayers.surfansF28.firmwares[0].reservedItems.reservedRootNames.contains("playlist_data"))
    }

    @Test("Says why audiobooks and podcasts are off", arguments: players)
    func missingReasons(player: PlayerDefinition) {
        let reasons = player.firmwares[0].instructions.missingKindReasons
        #expect(reasons["audiobooks"] != nil && reasons["podcasts"] != nil)
    }

    @Test("The connect steps choose Storage and name the player", arguments: players)
    func connectSteps(player: PlayerDefinition) {
        let steps = player.recognition.connectSteps.joined(separator: " ")
        #expect(steps.contains("Storage"))
        #expect(steps.contains("your \(player.identity.shortName)"))
        #expect(!steps.contains("{shortName}"))
    }
}
