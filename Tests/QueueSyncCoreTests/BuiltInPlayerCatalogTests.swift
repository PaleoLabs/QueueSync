//
//  BuiltInPlayerCatalogTests.swift
//  QueueSyncCoreTests
//
//  The bundled JSON catalog of built-in players (#55): the file matches the
//  Swift definitions (rewrite it with QUEUESYNC_UPDATE_CATALOG=1), and the
//  bundled copy decodes to exactly `BuiltInPlayers.all`, entry by entry.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Built-in player catalog")
struct BuiltInPlayerCatalogTests {

    /// The catalog's source file in the repository, found from this file's path.
    private static let sourceURL = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appending(path: "QueueSync/Core/Players/BuiltInPlayers.json")

    @Test("BuiltInPlayers.json matches the Swift definitions")
    func fileMatches() throws {
        let expected = try BuiltInPlayerCatalog.encode(BuiltInPlayers.all)
        let current = try? Data(contentsOf: Self.sourceURL)
        guard current != expected else { return }
        if ProcessInfo.processInfo.environment["QUEUESYNC_UPDATE_CATALOG"] == "1" {
            try expected.write(to: Self.sourceURL, options: .atomic)
            return
        }
        Issue.record("""
            BuiltInPlayers.json is out of date. Rewrite it with
                QUEUESYNC_UPDATE_CATALOG=1 swift test --filter BuiltInPlayerCatalog
            """)
    }

    @Test("The bundled catalog decodes to BuiltInPlayers.all, in order")
    func bundledMatches() throws {
        let loaded = try BuiltInPlayerCatalog.load()
        #expect(loaded.map(\.id) == BuiltInPlayers.all.map(\.id))
        for (decoded, swift) in zip(loaded, BuiltInPlayers.all) {
            #expect(decoded == swift, "\(swift.id) differs between the JSON and the Swift definition")
            for (a, b) in zip(decoded.firmwares, swift.firmwares) {
                #expect(a == b, "\(swift.id) firmware \(b.id) differs")
            }
        }
    }

    @Test("Every bundled player passes the checker")
    func bundledPassesChecker() throws {
        for player in try BuiltInPlayerCatalog.load() {
            #expect(PlayerDefinitionChecker.problems(in: player).isEmpty, "\(player.id)")
        }
    }
}
