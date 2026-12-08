//
//  BuiltInPlayerCatalogTests.swift
//  QueueSyncCoreTests
//
//  The bundled JSON catalog of built-in players (#55), now the source of
//  `BuiltInPlayers.all`: it loads, every entry passes the checker, the
//  look-ups by ID match it, and the values the entries repeat (the Rockbox
//  firmware, the two Sansa Clips) haven't drifted apart.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Built-in player catalog")
struct BuiltInPlayerCatalogTests {

    @Test("The bundled catalog is BuiltInPlayers.all, in order")
    func bundledIsAll() throws {
        #expect(try BuiltInPlayerCatalog.load().players == BuiltInPlayers.all)
    }

    @Test("Every look-up by ID is in the catalog, in the app's order")
    func lookUpsMatchCatalog() {
        #expect(BuiltInPlayers.named.map(\.id) == BuiltInPlayers.all.map(\.id))
        #expect(BuiltInPlayers.named == BuiltInPlayers.all)
    }

    @Test("Player IDs are unique")
    func uniqueIDs() {
        let ids = BuiltInPlayers.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("Every bundled player passes the checker")
    func bundledPassesChecker() throws {
        for player in try BuiltInPlayerCatalog.load().players {
            #expect(PlayerDefinitionChecker.problems(in: player).isEmpty, "\(player.id)")
        }
    }

    @Test("The catalog saves back unchanged")
    func roundTrip() throws {
        let contents = try BuiltInPlayerCatalog.load()
        #expect(try BuiltInPlayerCatalog.decode(BuiltInPlayerCatalog.encode(contents)) == contents)
    }

    @Test("The bundled file is exactly what encoding it writes")
    func fileIsEncoded() throws {
        let url = try #require(BuiltInPlayerCatalog.bundledURL)
        let file = try Data(contentsOf: url)
        #expect(try BuiltInPlayerCatalog.encode(BuiltInPlayerCatalog.decode(file)) == file)
    }

    @Test("The bundled catalog has a catalog version and this app's schema")
    func bundledVersions() throws {
        let contents = try BuiltInPlayerCatalog.load()
        #expect(contents.catalogVersion >= 1)
        #expect(contents.schemaVersion == BuiltInPlayerCatalog.currentSchemaVersion)
        #expect(BuiltInPlayers.bundled == contents)
    }

    // MARK: - Repeated values (drift)

    /// Each Rockbox player: its short name in the steps, whether its screen
    /// shows album art, and the extra root folders it reserves.
    private static let rockboxPlayers: [(PlayerID, String, Bool, [String])] = [
        (.sansaClipPlus, "Clip+", false, []),
        (.sansaClipZip, "Clip Zip", true, []),
        (.iPodVideo, "iPod", true, ["iPod_Control"]),
        (.hifiWalkerH2, "player", true, []),
        (.rockboxPlayer, "player", true, []),
    ]

    /// Rockbox players checked on a real player, whose `featureFacts` say
    /// what was seen there instead of the shared documented ones.
    private static let checkedOnDevice: Set<PlayerID> = [.iPodVideo]

    /// Rockbox players that also have a stock firmware without covers or
    /// playlists (#54).
    private static let withStockFirmware: Set<PlayerID> = [.hifiWalkerH2]

    @Test("Every Rockbox player's firmware has the shared Rockbox values")
    func rockboxFirmwaresShareValues() throws {
        let withRockbox = BuiltInPlayers.all.filter { $0.firmware(.rockbox) != nil }.map(\.id)
        #expect(Set(withRockbox) == Set(Self.rockboxPlayers.map(\.0)), "a Rockbox player needs a row here")
        for (id, shortName, hasCovers, otherRoots) in Self.rockboxPlayers {
            let firmware = try #require(BuiltInPlayers.player(id).firmware(.rockbox))
            var expected = Self.rockbox(shortName: shortName, hasCovers: hasCovers, otherReservedRootNames: otherRoots)
            if Self.checkedOnDevice.contains(id) {
                // Checked on a real player: its facts are its own, but it
                // still answers for the same features.
                #expect(Set(firmware.featureFacts.keys) == Set(expected.featureFacts.keys))
                expected.featureFacts = firmware.featureFacts
            }
            if Self.withStockFirmware.contains(id) {
                // Stock has no covers or playlists, so Rockbox carries the
                // shared ones (as Other Rockbox player's base holds them).
                expected.features.playlists = BuiltInPlayers.rockboxPlayer.baseFeatures.playlists
                expected.features.albumCovers = BuiltInPlayers.rockboxPlayer.baseFeatures.albumCovers
            }
            #expect(firmware == expected, "\(id)'s Rockbox firmware differs from the shared values (docs/research/ROCKBOX.md)")
        }
    }

    @Test("The two Sansa Clips differ only in ID, name, search aliases, USB product, screen and Help page")
    func clipsShareValues() throws {
        let plus = BuiltInPlayers.sansaClipPlus
        var zip = BuiltInPlayers.sansaClipZip
        // The screen: covers on the Zip only (the firmware is checked above).
        zip.baseFeatures.albumCovers = nil
        zip.identity.helpPage = plus.identity.helpPage
        zip.identity.aliases = plus.identity.aliases
        zip.firmwares = plus.firmwares
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let zipJSON = try #require(String(data: encoder.encode(zip), encoding: .utf8))
            .replacingOccurrences(of: "sandisk.clip-zip", with: "sandisk.clip-plus")
            .replacingOccurrences(of: "Clip Zip", with: "Clip+")
            .replacingOccurrences(of: "\(0x74e5)", with: "\(0x74d1)")
        let plusJSON = try #require(String(data: encoder.encode(plus), encoding: .utf8))
        #expect(zipJSON == plusJSON)
    }

    /// Rockbox's firmware, as every Rockbox player's entry repeats it: what
    /// the Swift helper `rockbox(shortName:hasCovers:)` gave before the
    /// catalog moved to JSON.
    private static func rockbox(shortName: String, hasCovers: Bool,
                                otherReservedRootNames: [String]) -> FirmwareDefinition {
        FirmwareDefinition(
            id: .rockbox,
            name: "Rockbox",
            features: Features(
                audiobooks: AudiobookFeature(folderName: "Audiobooks"),
                podcasts: PodcastFeature(folderName: "Podcasts", allowsVideo: false)),
            instructions: Instructions(
                libraryScan: "On the \(shortName), new music shows in Files straight away. To see it in Database, choose Settings → General Settings → Database → Update Now (or turn on Auto Update there, which updates it each time the player starts). The first time, choose Initialize Now instead.",
                versionLocation: "On the \(shortName), choose System → Rockbox Info.",
                coversNote: hasCovers ? "On Rockbox, covers show in Now Playing when the theme shows album art." : nil),
            reservedItems: ReservedItemRules(
                reservedRootNames: Set(["Recordings"] + otherReservedRootNames),
                reservedAnywhereNames: ["database.ignore", "database.unignore"],
                reservedNameFragments: [],
                appOwnedHiddenNames: [".queuesync"]),
            featureFacts: [
                FeatureKey.music.rawValue: FeatureFact(kind: .documented, note: "Rockbox’s codecs; not yet checked on a device"),
                FeatureKey.playlists.rawValue: FeatureFact(kind: .documented, note: "relative .m3u8 from Rockbox’s source"),
                FeatureKey.albumCovers.rawValue: hasCovers
                    ? FeatureFact(kind: .documented, note: "Now Playing, when the theme shows it")
                    : FeatureFact(kind: .documented, note: "no album art on its screen"),
                FeatureKey.audiobooks.rawValue: FeatureFact(kind: .documented, note: "turn on Automatic Resume"),
                FeatureKey.podcasts.rawValue: FeatureFact(kind: .documented, note: "turn on Automatic Resume"),
                FeatureKey.photos.rawValue: FeatureFact(kind: .documented, note: "no photo library"),
            ])
    }
}
