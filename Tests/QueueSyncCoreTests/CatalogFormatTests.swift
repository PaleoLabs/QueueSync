//
//  CatalogFormatTests.swift
//  QueueSyncCoreTests
//
//  The fetchable catalog's format (#50, docs/PLAYERS.md §16.2): the
//  catalog's `catalogVersion`, and each player's `minimumAppVersion` and
//  `retired`, how they're saved and checked, and retired players left out
//  of the setup menus.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Catalog format")
struct CatalogFormatTests {

    private static let q2 = BuiltInPlayers.shanlingQ2

    private static func json(_ player: PlayerDefinition) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(player)) as? [String: Any])
    }

    // MARK: - catalogVersion

    @Test("A catalog with no catalogVersion reads as version 0")
    func missingCatalogVersion() throws {
        let data = Data(#"{ "schemaVersion" : 1, "players" : [] }"#.utf8)
        let contents = try BuiltInPlayerCatalog.decode(data)
        #expect(contents.catalogVersion == 0)
        #expect(contents.players.isEmpty)
    }

    @Test("catalogVersion is saved and read back")
    func catalogVersionRoundTrip() throws {
        let contents = BuiltInPlayerCatalog.Contents(catalogVersion: 7, players: [Self.q2])
        let data = try BuiltInPlayerCatalog.encode(contents)
        #expect(String(decoding: data, as: UTF8.self).contains(#""catalogVersion" : 7"#))
        #expect(try BuiltInPlayerCatalog.decode(data) == contents)
    }

    // MARK: - minimumAppVersion and retired

    @Test("Unset, the new fields aren't written")
    func defaultsNotWritten() throws {
        let object = try Self.json(Self.q2)
        #expect(object["minimumAppVersion"] == nil)
        #expect(object["retired"] == nil)
        #expect(Self.q2.minimumAppVersion == nil)
        #expect(!Self.q2.retired)
    }

    @Test("Set, the new fields are saved and read back")
    func fieldsRoundTrip() throws {
        var player = Self.q2
        player.minimumAppVersion = "0.6"
        player.retired = true
        let object = try Self.json(player)
        #expect(object["minimumAppVersion"] as? String == "0.6")
        #expect(object["retired"] as? Bool == true)
        let read = try JSONDecoder().decode(PlayerDefinition.self, from: JSONEncoder().encode(player))
        #expect(read == player)
        #expect(read.unknownFields.isEmpty)
    }

    // MARK: - Checker

    @Test("A minimum app version must be a plain version number",
          arguments: [("0.6", true), ("1", true), ("1.2.3", true),
                      ("", false), ("v0.6", false), ("0.6 beta", false), ("1.2.3.4", false), ("0..6", false)])
    func minimumAppVersionChecked(text: String, valid: Bool) {
        var player = Self.q2
        player.minimumAppVersion = text
        let problems = PlayerDefinitionChecker.problems(in: player)
        #expect(problems.contains(.badMinimumAppVersion(text)) == !valid)
    }

    @Test("A retired built-in player still passes the checker")
    func retiredBuiltInIsFine() {
        var player = Self.q2
        player.retired = true
        player.minimumAppVersion = "0.6"
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
    }

    @Test("A custom player can't use the catalog's fields")
    func customPlayerCantUseCatalogFields() {
        #expect(PlayerDefinitionChecker.problems(in: SamplePlayers.musicOnly).isEmpty)
        var retired = SamplePlayers.musicOnly
        retired.retired = true
        #expect(PlayerDefinitionChecker.problems(in: retired) == [.catalogFieldsOnCustomPlayer])
        var versioned = SamplePlayers.musicOnly
        versioned.minimumAppVersion = "0.6"
        #expect(PlayerDefinitionChecker.problems(in: versioned) == [.catalogFieldsOnCustomPlayer])
    }

    // MARK: - Setup menus

    @Test("A retired player is left out of the menu, unless a card is set up with it")
    func retiredHiddenFromMenu() {
        var retired = BuiltInPlayers.hibyR1
        retired.retired = true
        let catalog = PlayerCatalog(players: [Self.q2, retired])

        let fresh = catalog.splitForMenu(setUp: [])
        #expect(fresh.others.map(\.id) == [Self.q2.id])

        let setUp = catalog.splitForMenu(setUp: [retired.id])
        #expect(setUp.yours.map(\.id) == [retired.id])
        #expect(setUp.others.map(\.id) == [Self.q2.id])
    }

    @Test("A retired player still resolves for a card set up with it")
    func retiredStillResolves() {
        var retired = BuiltInPlayers.hibyR1
        retired.retired = true
        let catalog = PlayerCatalog(players: [Self.q2, retired])
        #expect(catalog.definition(retired.id) != nil)
        #expect(catalog.profile(player: retired.id, firmware: .r1Stock) != nil)
    }
}
