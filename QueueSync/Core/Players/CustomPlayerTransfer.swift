//
//  CustomPlayerTransfer.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Saving custom players to a file and reading such a file back (#18,
//  docs/PLAYERS.md §15 item 2). One format serves both reasons for it:
//  - a contribution: an owner exports the player they got working, with a
//    note on what they tested, and submits the file to the public player
//    catalog (`contributions/`, §16.7);
//  - a backup: every custom player in one file, brought back on another
//    Mac or after a reinstall.
//
//  FILE FORMAT
//  Plain JSON, so it can go straight into the catalog repo:
//  `{ "kind": "queuesync.players", "formatVersion": 1, "appVersion": "…",
//     "notes": "…", "players": [PlayerDefinition…] }`. Each player is the
//  same `Codable` definition `players.json` and the catalog hold. Unknown
//  fields are kept, like everywhere else.
//
//  SAFETY
//  Nothing in a file is trusted. `CustomPlayerImport.plan` runs every
//  player through `PlayerDefinitionChecker` (folder names, hands-off
//  folders, no extensions, no catalog-only fields) and refuses built-in
//  players and IDs. Replacing a player a saved card uses follows the
//  wizard's edit locks (`CustomPlayerChanges.refusals`). The store checks
//  again when it saves.
//
//  HOW IT FITS
//  Settings › Custom Players exports and imports through these types;
//  `DeviceMonitor.importCustomPlayers` saves the result.
//

import Foundation

// MARK: - The file

/// A file of custom players: a contribution or a backup.
struct CustomPlayerFile: Codable, Equatable, Sendable {

    /// Marks the file as QueueSync's, so any other JSON is refused.
    static let kind = "queuesync.players"
    /// The format version this QueueSync writes.
    static let currentFormatVersion = 1

    /// The QueueSync version that wrote the file, e.g. "1.4": for whoever
    /// reviews a contribution.
    var appVersion: String?
    /// The owner's note: firmware version, what they tested, what worked.
    var notes: String?
    /// The players, in the order they were exported.
    var players: [PlayerDefinition]
    /// The version the file was written in (read only; always written as
    /// `currentFormatVersion`).
    private(set) var formatVersion = CustomPlayerFile.currentFormatVersion
    var unknownFields: [String: JSONValue] = [:]

    init(players: [PlayerDefinition], notes: String? = nil, appVersion: String? = nil) {
        self.players = players
        let trimmed = notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.notes = trimmed.isEmpty ? nil : trimmed
        self.appVersion = appVersion
    }

    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, formatVersion, appVersion, notes, players
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard try c.decodeIfPresent(String.self, forKey: .kind) == Self.kind else {
            throw CustomPlayerFileError.notPlayerFile
        }
        formatVersion = try c.decodeIfPresent(Int.self, forKey: .formatVersion) ?? 1
        guard formatVersion <= Self.currentFormatVersion else {
            throw CustomPlayerFileError.newerVersion
        }
        appVersion = try c.decodeIfPresent(String.self, forKey: .appVersion)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        players = try c.decodeIfPresent([PlayerDefinition].self, forKey: .players) ?? []
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Self.kind, forKey: .kind)
        try c.encode(Self.currentFormatVersion, forKey: .formatVersion)
        try c.encodeIfPresent(appVersion, forKey: .appVersion)
        try c.encodeIfPresent(notes, forKey: .notes)
        try c.encode(players, forKey: .players)
        try encoder.encodeUnknownFields(unknownFields)
    }

    /// The file's bytes: pretty-printed, sorted keys, so a contribution
    /// reads well and diffs cleanly.
    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    /// Reads a file's bytes.
    ///
    /// - Throws: `CustomPlayerFileError`: not QueueSync's, from a newer
    ///   QueueSync, unreadable, or holding no players.
    static func read(_ data: Data) throws -> CustomPlayerFile {
        let file: CustomPlayerFile
        do {
            file = try JSONDecoder().decode(CustomPlayerFile.self, from: data)
        } catch let error as CustomPlayerFileError {
            throw error
        } catch {
            throw CustomPlayerFileError.unreadable
        }
        guard !file.players.isEmpty else { throw CustomPlayerFileError.empty }
        return file
    }

    /// A file name for exporting `players`: the player's name for one
    /// ("FiiO JM21.json"), "QueueSync Players.json" for several.
    static func suggestedFileName(for players: [PlayerDefinition]) -> String {
        guard players.count == 1, let name = players.first?.identity.fullName else {
            return "QueueSync Players.json"
        }
        let safe = name.components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: "-")
            .trimmingCharacters(in: .whitespaces)
        return (safe.isEmpty ? "QueueSync Player" : safe) + ".json"
    }
}

/// Why a file couldn't be read as custom players.
enum CustomPlayerFileError: LocalizedError, Equatable {
    /// Some other JSON, or not JSON.
    case notPlayerFile
    /// A QueueSync player file whose contents can't be read.
    case unreadable
    /// Written by a newer QueueSync in a format this one doesn't know.
    case newerVersion
    /// A player file with no players in it.
    case empty

    var errorDescription: String? {
        switch self {
        case .notPlayerFile: return "This isn't a QueueSync player file."
        case .unreadable: return "This player file is damaged and can't be read."
        case .newerVersion: return "This player file was made by a newer version of QueueSync. Update QueueSync to import it."
        case .empty: return "This player file has no players in it."
        }
    }
}

// MARK: - Importing

/// What importing a file would do, player by player, before anything is
/// saved: Settings shows it and lets the user choose for clashes.
struct CustomPlayerImport: Sendable {

    /// What happens to one player in the file.
    enum Outcome: Equatable, Sendable {
        /// Not saved yet: it's added.
        case new
        /// Already saved exactly like this: nothing to do.
        case alreadySaved
        /// A saved player has the same ID but differs. `canReplace` is
        /// `false` when a card uses the saved one and the file's version
        /// changes something locked (`replaceRefusals` says what); it can
        /// still be kept as a second player.
        case clash(saved: PlayerDefinition, canReplace: Bool)
        /// Can't be imported, with the reasons.
        case refused([String])
    }

    /// The user's choice for a clash.
    enum ClashChoice: Hashable, Sendable {
        /// The file's version replaces the saved one.
        case replace
        /// The file's version is added as another player, with a new ID
        /// and a numbered name.
        case keepBoth
    }

    /// One player in the file.
    struct Item: Identifiable, Sendable {
        /// Its place in the file (IDs can repeat in a bad file).
        let id: Int
        let player: PlayerDefinition
        let outcome: Outcome
        /// Why Replace isn't offered, for a clash with a locked player.
        let replaceRefusals: [String]
    }

    /// The file's players, in order.
    let items: [Item]
    /// The owner's note from the file, if any.
    let notes: String?

    /// Works out what importing `file` would do.
    ///
    /// - Parameters:
    ///   - saved: The custom players already saved.
    ///   - inUse: IDs of players a saved card uses: their edit locks apply
    ///     to Replace.
    static func plan(_ file: CustomPlayerFile, saved: [PlayerDefinition],
                     inUse: Set<PlayerID>) -> CustomPlayerImport {
        var seen = Set<PlayerID>()
        let items = file.players.enumerated().map { index, player in
            let (outcome, refusals) = outcome(for: player, saved: saved, inUse: inUse, seen: &seen)
            return Item(id: index, player: player, outcome: outcome, replaceRefusals: refusals)
        }
        return CustomPlayerImport(items: items, notes: file.notes)
    }

    private static func outcome(for player: PlayerDefinition, saved: [PlayerDefinition],
                                inUse: Set<PlayerID>, seen: inout Set<PlayerID>)
        -> (Outcome, [String]) {
        guard player.origin == .custom, player.id.rawValue.hasPrefix("custom.") else {
            return (.refused(["It's one of QueueSync's own players, not one somebody set up."]), [])
        }
        let problems = PlayerDefinitionChecker.problems(in: player)
        guard problems.isEmpty else {
            return (.refused(problems.map { $0.message(forCustomPlayer: true) }), [])
        }
        guard seen.insert(player.id).inserted else {
            return (.refused(["It appears twice in this file."]), [])
        }
        guard let existing = saved.first(where: { $0.id == player.id }) else { return (.new, []) }
        if existing == player { return (.alreadySaved, []) }
        let refusals = inUse.contains(player.id)
            ? CustomPlayerChanges(old: existing, new: player).refusals : []
        return (.clash(saved: existing, canReplace: refusals.isEmpty), refusals)
    }

    /// The players to save, given the user's choices for clashes (a clash
    /// with no choice is skipped; Replace on a locked clash is ignored).
    ///
    /// - Parameter allNames: Names of every player QueueSync knows, so a
    ///   kept copy gets a name nobody has ("FiiO JM21 2").
    func playersToSave(choices: [Int: ClashChoice], allNames: [String],
                       makeID: () -> PlayerID = { PlayerID(rawValue: "custom.\(UUID().uuidString)") })
        -> [PlayerDefinition] {
        var names = Set(allNames.map { $0.lowercased() })
        var result: [PlayerDefinition] = []
        for item in items {
            switch item.outcome {
            case .new:
                result.append(item.player)
                names.insert(item.player.identity.fullName.lowercased())
            case .clash(_, let canReplace):
                switch choices[item.id] {
                case .replace where canReplace:
                    result.append(item.player)
                case .keepBoth:
                    var copy = item.player
                    copy.id = makeID()
                    copy.identity.fullName = Self.unusedName(copy.identity.fullName, among: names)
                    names.insert(copy.identity.fullName.lowercased())
                    result.append(copy)
                default:
                    break
                }
            case .alreadySaved, .refused:
                break
            }
        }
        return result
    }

    /// `name` followed by the lowest number from 2 that nobody has.
    static func unusedName(_ name: String, among taken: Set<String>) -> String {
        var number = 2
        while taken.contains("\(name) \(number)".lowercased()) { number += 1 }
        return "\(name) \(number)"
    }
}
