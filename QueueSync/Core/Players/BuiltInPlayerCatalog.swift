//
//  BuiltInPlayerCatalog.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Reads and writes `BuiltInPlayers.json`, the built-in players as a
//  bundled JSON catalog ("Built-in players as a bundled JSON catalog",
//  #55).
//
//  SAVED FORMAT
//  `{ "schemaVersion": 2, "catalogVersion": 1, "players": [PlayerDefinition…] }`,
//  the shape of the user's `players.json` (CustomPlayerStore) plus
//  `catalogVersion`, pretty-printed with sorted keys so diffs stay readable.
//  `catalogVersion` is a whole number that only goes up: every publish of
//  the fetchable catalog bumps it here first (docs/PLAYERS.md §16.2), so
//  the app can tell a downloaded catalog is newer than the one it ships.
//
//  SCHEMA VERSIONS
//  1: the first fetchable catalog. 2: a downloaded catalog is read entry
//  by entry (`decodeDownload`), so an entry this app can't read (a field
//  value from a newer app, say) costs only that entry, not the whole
//  catalog. A catalog that needs this goes out as schema 2, so apps that
//  read the players as one list skip it whole instead of failing on it.
//  The bundled file is still read strictly (`decode`).
//
//  HOW IT FITS
//  This file is the source of the built-in players: `BuiltInPlayers.all`
//  is what `load()` returns, and `BuiltInPlayers.swift` only names their
//  IDs. The JSON is generated: never edit it by hand. Edit the player's
//  file in `PlayerDefinitions/` (or its family base) and run
//  `swift run make-players` (#168, Tools/PlayerSources). Why each value is
//  what it is lives in the player's notes in `docs/research/`. The file is
//  a resource of the
//  SwiftPM target (`Bundle.module`) and, through the app target's
//  `QueueSync` folder, of the app (`Bundle.main`).
//

import Foundation

/// The bundled catalog of built-in players.
enum BuiltInPlayerCatalog {

    /// The format version this QueueSync writes.
    static let currentSchemaVersion = 2

    /// The resource's name, without its extension.
    static let resourceName = "BuiltInPlayers"

    /// Why the catalog couldn't be read.
    enum LoadError: Error, Equatable {
        /// The JSON isn't in the bundle.
        case missingResource
    }

    /// A downloaded entry that couldn't be read as a player.
    struct Unreadable: Equatable, Sendable {
        /// Its `id`, if that much could be read.
        let id: PlayerID?
        /// How many readable players came before it in the file, so it
        /// can be put back in its place among `players`.
        let position: Int
    }

    /// A whole catalog: its version and its players.
    struct Contents: Codable, Equatable, Sendable {
        var schemaVersion = BuiltInPlayerCatalog.currentSchemaVersion
        /// Goes up with every publish. `0` if the file has none (a
        /// catalog from before #50), which any versioned catalog beats.
        var catalogVersion: Int
        var players: [PlayerDefinition]
        /// Entries `decodeDownload` couldn't read, in file order. Never
        /// saved; always empty from `decode`, which throws instead.
        var unreadable: [Unreadable] = []

        private enum CodingKeys: String, CodingKey {
            case schemaVersion, catalogVersion, players
        }

        init(catalogVersion: Int, players: [PlayerDefinition], unreadable: [Unreadable] = []) {
            self.catalogVersion = catalogVersion
            self.players = players
            self.unreadable = unreadable
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
            catalogVersion = try c.decodeIfPresent(Int.self, forKey: .catalogVersion) ?? 0
            guard decoder.userInfo[BuiltInPlayerCatalog.entryByEntry] as? Bool == true else {
                players = try c.decode([PlayerDefinition].self, forKey: .players)
                return
            }
            var list = try c.nestedUnkeyedContainer(forKey: .players)
            players = []
            while !list.isAtEnd {
                if let player = try? list.decode(PlayerDefinition.self) {
                    players.append(player)
                } else {
                    // A failed decode doesn't move on; `AnyEntry` always
                    // succeeds (or reads `null`), so this one does.
                    let entry = try list.decodeIfPresent(AnyEntry.self)
                    unreadable.append(Unreadable(id: entry?.id, position: players.count))
                }
            }
        }
    }

    /// Any JSON value, keeping its `id` if it's an object with one.
    private struct AnyEntry: Decodable {
        let id: PlayerID?
        init(from decoder: Decoder) {
            id = try? decoder.container(keyedBy: Key.self).decodeIfPresent(PlayerID.self, forKey: .id)
        }
        private enum Key: String, CodingKey { case id }
    }

    /// Set in a decoder's `userInfo` to read `players` entry by entry.
    private static let entryByEntry = CodingUserInfoKey(rawValue: "entryByEntry")!

    /// The bundle the catalog ships in: the package's resource bundle under
    /// `swift test`, the app itself in the Xcode build.
    static var bundle: Bundle {
        #if SWIFT_PACKAGE
        Bundle.module
        #else
        Bundle.main
        #endif
    }

    /// The bundled catalog's location, or `nil` if it's missing.
    static var bundledURL: URL? {
        bundle.url(forResource: resourceName, withExtension: "json")
    }

    /// The bundled catalog.
    static func load() throws -> Contents {
        guard let url = bundledURL else { throw LoadError.missingResource }
        return try decode(Data(contentsOf: url))
    }

    /// A catalog from its JSON, failing if any player can't be read. For
    /// the bundled catalog.
    static func decode(_ data: Data) throws -> Contents {
        try JSONDecoder().decode(Contents.self, from: data)
    }

    /// A downloaded catalog from its JSON. Players that can't be read go
    /// in `unreadable` instead of failing the whole catalog;
    /// `CatalogSelection` puts the bundled entry with the same ID in
    /// their place. Throws only if the catalog itself can't be read.
    static func decodeDownload(_ data: Data) throws -> Contents {
        let decoder = JSONDecoder()
        decoder.userInfo[entryByEntry] = true
        return try decoder.decode(Contents.self, from: data)
    }

    /// Catalog JSON, ending in a newline.
    static func encode(_ contents: Contents) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(contents)
        data.append(0x0A)
        return data
    }
}
