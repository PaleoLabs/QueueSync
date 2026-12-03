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
//  `{ "schemaVersion": 1, "players": [PlayerDefinition…] }`, the same shape
//  as the user's `players.json` (CustomPlayerStore), pretty-printed with
//  sorted keys so diffs stay readable.
//
//  HOW IT FITS
//  This file is the source of the built-in players: `BuiltInPlayers.all`
//  is what `load()` returns, and `BuiltInPlayers.swift` only names their
//  IDs. Edit the JSON by hand; why each value is what it is lives in the
//  player's notes in `docs/research/`. The file is a resource of the
//  SwiftPM target (`Bundle.module`) and, through the app target's
//  `QueueSync` folder, of the app (`Bundle.main`).
//

import Foundation

/// The bundled catalog of built-in players.
enum BuiltInPlayerCatalog {

    /// The format version this QueueSync writes.
    static let currentSchemaVersion = 1

    /// The resource's name, without its extension.
    static let resourceName = "BuiltInPlayers"

    /// Why the catalog couldn't be read.
    enum LoadError: Error, Equatable {
        /// The JSON isn't in the bundle.
        case missingResource
    }

    /// The file's structure.
    private struct FileFormat: Codable {
        var schemaVersion = BuiltInPlayerCatalog.currentSchemaVersion
        var players: [PlayerDefinition]
    }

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

    /// The players in the bundled catalog, in its order.
    static func load() throws -> [PlayerDefinition] {
        guard let url = bundledURL else { throw LoadError.missingResource }
        return try decode(Data(contentsOf: url))
    }

    /// The players in catalog JSON.
    static func decode(_ data: Data) throws -> [PlayerDefinition] {
        try JSONDecoder().decode(FileFormat.self, from: data).players
    }

    /// Catalog JSON for `players`, ending in a newline.
    static func encode(_ players: [PlayerDefinition]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(FileFormat(players: players))
        data.append(0x0A)
        return data
    }
}
