//
//  CustomPlayerStore.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Remembers the players the user set up in the custom player wizard, in
//  `players.json` beside `devices.json` (docs/PLAYERS.md §9, §10).
//
//  SAVED FORMAT
//  `{ "schemaVersion": 1, "players": [PlayerDefinition…] }`. Fields a newer
//  QueueSync wrote are kept (the file's and each definition's), and a file
//  from a newer QueueSync is read but never written.
//
//  SAFETY
//  The store refuses to save a player the checker finds a problem in, or
//  one that isn't marked custom, and refuses to delete a player a saved
//  card uses (principle 7). `PlayerCatalog.withCustom` checks again on
//  load, so a hand-edited file can't bring in an unsafe player.
//
//  HOW IT FITS
//  `DeviceMonitor` loads it at launch, builds its catalog from it, and saves
//  through it when the wizard or Settings › Custom Players saves or deletes.
//

import Foundation
import Observation

/// The user's own players, saved in `players.json`.
@Observable
final class CustomPlayerStore {

    /// The format version this QueueSync writes.
    static let currentSchemaVersion = 1

    /// The saved file's structure.
    private struct FileFormat: Codable {
        var schemaVersion = CustomPlayerStore.currentSchemaVersion
        var players: [PlayerDefinition] = []
        var unknownFields: [String: JSONValue] = [:]

        init() {}

        enum CodingKeys: String, CodingKey, CaseIterable {
            case schemaVersion, players
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
            players = try c.decodeIfPresent([PlayerDefinition].self, forKey: .players) ?? []
            unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(CustomPlayerStore.currentSchemaVersion, forKey: .schemaVersion)
            try c.encode(players, forKey: .players)
            try encoder.encodeUnknownFields(unknownFields)
        }
    }

    /// Where the JSON is saved.
    let fileURL: URL

    /// In-memory contents.
    private var contents = FileFormat()

    /// `true` if the file was saved by a newer QueueSync. It's read, but
    /// never written, so nothing this version can't read is lost.
    let isReadOnly: Bool

    /// The user's players, in the order they were made.
    var players: [PlayerDefinition] { contents.players }

    /// Creates a store, loading any existing file.
    ///
    /// - Parameter directory: Folder to save in. Defaults to the folder
    ///   `devices.json` is in. Tests pass a temp folder.
    init(directory: URL = DeviceStore.defaultDirectory) {
        fileURL = directory.appending(path: "players.json")
        var loaded = FileFormat()
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(FileFormat.self, from: data) {
            loaded = decoded
        }
        // A missing or unreadable file just means "no custom players yet".
        isReadOnly = loaded.schemaVersion > Self.currentSchemaVersion
        contents = loaded
    }

    /// The player with this ID, if it's one of the user's.
    func player(_ id: PlayerID) -> PlayerDefinition? {
        contents.players.first { $0.id == id }
    }

    /// Adds a new player, or replaces the one with the same ID, and saves.
    ///
    /// - Throws: `CustomPlayerStoreError` if the player isn't custom or has
    ///   problems, or the file is from a newer QueueSync; file-system errors
    ///   from saving.
    func save(_ player: PlayerDefinition) throws {
        try save([player])
    }

    /// Adds or replaces several players in one write (an import, #18):
    /// all of them are saved, or none if any has a problem.
    ///
    /// - Throws: As `save(_:)`, for the first player that can't be saved.
    func save(_ players: [PlayerDefinition]) throws {
        var updated = contents
        for player in players {
            guard player.origin == .custom else { throw CustomPlayerStoreError.notCustom }
            let problems = PlayerDefinitionChecker.problems(in: player)
            guard problems.isEmpty else { throw CustomPlayerStoreError.problems(problems) }
            if let index = updated.players.firstIndex(where: { $0.id == player.id }) {
                updated.players[index] = player
            } else {
                updated.players.append(player)
            }
        }
        try write(updated)
    }

    /// Deletes a player and saves.
    ///
    /// - Parameter cards: Every saved card. A player one of them uses
    ///   can't be deleted until the card is forgotten.
    /// - Throws: `CustomPlayerStoreError.inUse` naming the cards, or
    ///   `.newerVersion`; file-system errors from saving.
    func delete(_ id: PlayerID, cards: [KnownDevice]) throws {
        let users = cards.filter { $0.playerID == id }
            .rememberedCards(in: .withCustom(contents.players)).map(\.name)
        guard users.isEmpty else { throw CustomPlayerStoreError.inUse(users) }
        var updated = contents
        updated.players.removeAll { $0.id == id }
        try write(updated)
    }

    /// Writes the JSON file atomically, then keeps `updated` in memory.
    ///
    /// - Side effects: Creates the directory if needed; writes one file in
    ///   the app's own container.
    private func write(_ updated: FileFormat) throws {
        if isReadOnly { throw CustomPlayerStoreError.newerVersion }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(updated).write(to: fileURL, options: .atomic)
        contents = updated
    }
}

/// Why a custom player couldn't be saved or deleted.
enum CustomPlayerStoreError: LocalizedError, Equatable {
    /// Only custom players are saved here.
    case notCustom
    /// The checker found problems.
    case problems([PlayerDefinitionProblem])
    /// Saved cards use the player (their names).
    case inUse([String])
    /// `players.json` was saved by a newer QueueSync.
    case newerVersion

    var errorDescription: String? {
        switch self {
        case .notCustom:
            return "Only players you set up yourself can be saved."
        case .problems(let problems):
            return problems.map { $0.message(forCustomPlayer: true) }.joined(separator: " ")
        case .inUse(let names):
            let list = ListFormatter.localizedString(byJoining: names.map { "“\($0)”" })
            return "\(list) \(names.count == 1 ? "uses" : "use") this player. Forget \(names.count == 1 ? "that card" : "those cards") first."
        case .newerVersion:
            return "Your players were saved by a newer version of QueueSync, so this version won't change them. Update QueueSync to make changes."
        }
    }
}
