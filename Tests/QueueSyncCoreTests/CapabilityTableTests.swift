//
//  CapabilityTableTests.swift
//  QueueSyncCoreTests
//
//  The capability table in docs/COMPATIBILITY.md ("Capability table in the
//  README, with a drift test", #8): how a cell gets its mark, per-feature evidence on
//  every built-in firmware, the "🔶 on, ❓ off" checker rule, and the drift
//  test that keeps the page matching the definitions.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Capability table")
struct CapabilityTableTests {

    /// The repository folder, found from this file's own path.
    private static let repository = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    @Test("The compatibility page's table matches the player definitions")
    func pageMatches() throws {
        let url = Self.repository.appending(path: "docs/COMPATIBILITY.md")
        let page = try String(contentsOf: url, encoding: .utf8)
        let expected = CapabilityTable.markdown(for: BuiltInPlayers.all)
        let updated = try #require(CapabilityTable.replacingBlock(in: page, with: expected),
                                   "docs/COMPATIBILITY.md has no capability-table markers")
        guard updated != page else { return }
        if ProcessInfo.processInfo.environment["QUEUESYNC_UPDATE_TABLE"] == "1" {
            try updated.write(to: url, atomically: true, encoding: .utf8)
            return
        }
        Issue.record("""
            docs/COMPATIBILITY.md's table is out of date. Rewrite it with
                QUEUESYNC_UPDATE_TABLE=1 swift test --filter CapabilityTable
            or paste this between the markers:

            \(expected)
            """)
    }

    @Test("A cell's mark follows whether the feature is on and how it's known")
    func marks() {
        func mark(_ present: Bool, _ kind: FactSource.Kind?) -> CapabilityTable.Mark {
            CapabilityTable.mark(present: present, fact: kind.map { FeatureFact(kind: $0) })
        }
        #expect(mark(true, .checkedOnDevice) == .checked)
        #expect(mark(true, .documented) == .toCheck)
        #expect(mark(true, .userReports) == .toCheck)
        #expect(mark(true, nil) == .toCheck)
        #expect(mark(false, .guess) == .unknown)
        #expect(mark(false, .documented) == .unsupported)
        #expect(mark(false, nil) == .unsupported)
    }

    @Test("Every built-in firmware says how each feature is known", arguments: BuiltInPlayers.all)
    func everyFeatureHasAFact(player: PlayerDefinition) {
        for firmware in player.firmwares {
            for feature in FeatureKey.allCases {
                #expect(firmware.fact(for: feature) != nil, "\(player.id) \(firmware.id): no fact for \(feature)")
            }
        }
    }

    @Test("A feature that's on can't rest on a guess; one that's off can")
    func guessesOnlyForFeaturesThatAreOff() {
        var player = BuiltInPlayers.shanlingQ2
        let stock = player.firmwares.firstIndex { $0.id == .q2Stock }!
        // Stock has no photos: "might work" is allowed.
        player.firmwares[stock].featureFacts[FeatureKey.photos.rawValue] = FeatureFact(kind: .guess)
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
        // Stock has playlists: a guess isn't enough.
        player.firmwares[stock].featureFacts[FeatureKey.playlists.rawValue] = FeatureFact(kind: .guess)
        #expect(PlayerDefinitionChecker.problems(in: player) == [.guessedFeatureOn("playlists", .q2Stock)])
    }

    @Test("Feature facts save and load, keeping ones this version doesn't know")
    func factsRoundTrip() throws {
        var player = BuiltInPlayers.shanlingQ2
        player.firmwares[0].featureFacts["video"] = FeatureFact(kind: .userReports, note: "MP4 only",
                                                                checked: "2026-12-01")
        let loaded = try JSONDecoder().decode(PlayerDefinition.self, from: JSONEncoder().encode(player))
        #expect(loaded == player)
        #expect(loaded.firmwares[0].featureFacts["video"]?.note == "MP4 only")
    }

    @Test("A custom player started from the Q2 carries no feature facts")
    func customPlayersHaveNoFacts() {
        let catalog = PlayerCatalog.withCustom([])
        var draft = CustomPlayerDraft()
        draft.fullName = "My Walkman"
        draft.shortName = "Walkman"
        let start = CustomPlayerDraft.starts(in: catalog).first { $0.firmware == .q2Pod }!
        draft.start(from: start, catalog: catalog)
        #expect(draft.definition.firmwares.allSatisfy { $0.featureFacts.isEmpty })
    }

    @Test("Only built-in players get a row")
    func customPlayersLeftOut() {
        var custom = BuiltInPlayers.shanlingQ2
        custom.origin = .custom
        custom.identity.fullName = "My Walkman"
        custom.identity.shortName = "Walkman"
        let table = CapabilityTable.markdown(for: [BuiltInPlayers.shanlingQ2, custom])
        #expect(!table.contains("Walkman"))
        #expect(table.contains("**Shanling Q2**: Q2 Pod"))
        #expect(table.contains("**Shanling Q2**: Shanling (stock)"))
    }

    @Test("Missing markers are reported, not guessed at")
    func missingMarkers() {
        #expect(CapabilityTable.replacingBlock(in: "# Page\n", with: "x") == nil)
        let reversed = CapabilityTable.endMarker + "\n" + CapabilityTable.startMarker
        #expect(CapabilityTable.replacingBlock(in: reversed, with: "x") == nil)
    }
}
