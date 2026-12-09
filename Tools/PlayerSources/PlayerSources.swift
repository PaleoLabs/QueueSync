//
//  PlayerSources.swift
//  QueueSync › Tools › PlayerSources
//
//  PURPOSE
//  Builds `QueueSync/Core/Players/BuiltInPlayers.json` from the files in
//  `PlayerDefinitions/` (#168, docs/PLAYERS.md §15 item 5): one file per
//  built-in player, and one per family base that players on the same
//  platform share. A player file names its base and lists only what
//  differs from it.
//
//  HOW IT FITS
//  Build time only. `swift run make-players` writes the file, and
//  `PlayerSourcesTests` checks the committed file is what these sources
//  make. The app, the fetchable catalog, custom players and import/export
//  see only the complete, standalone definitions in the generated file:
//  nothing at runtime knows about bases, and this target isn't part of
//  the app. Plain JSON and Foundation only; the app's own types check the
//  result (the catalog and checker tests run over the generated file).
//
//  SOURCE LAYOUT
//      PlayerDefinitions/catalog.json        catalogVersion, schemaVersion,
//                                            and the players in app order
//      PlayerDefinitions/bases/<name>.json   a family base
//      PlayerDefinitions/players/<id>.json   a player ("base": "<name>" if
//                                            it has one)
//
//  MERGE RULES (a player file over its base)
//  - A value or list in the player file takes the place of the base's.
//  - Objects merge key by key, all the way down, feature blocks included:
//    a player that changes one field of `music` gives only that field.
//    (This is the source files only. The app's own `baseFeatures` patch,
//    `Features.patched(with:)`, still swaps whole blocks.)
//  - `firmwares` match by `id` and merge the same way; a firmware the base
//    doesn't have comes after the base's.
//  - `null` takes the base's value away.
//  - `{shortName}` and `{fullName}` in any text become the player's own
//    names, so a base's instructions can name each player.
//  - A base can't name a base, and can hold an `about` note that isn't
//    copied out.
//  Which file a fact belongs in: a report about one player goes in that
//  player's file; a fact goes in the base only with family-wide evidence
//  (the maker's platform documentation, or reports from two players).
//

import Foundation

/// A JSON value. Objects keep no key order: the output sorts its keys.
public enum JSON: Equatable, Sendable {
    case object([String: JSON])
    case array([JSON])
    case string(String)
    case number(Double)
    case bool(Bool)
    case null

    /// Parses JSON text.
    public init(data: Data) throws {
        self = try JSON(any: JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]))
    }

    init(any: Any) throws {
        switch any {
        case let dictionary as [String: Any]:
            self = .object(try dictionary.mapValues { try JSON(any: $0) })
        case let list as [Any]:
            self = .array(try list.map { try JSON(any: $0) })
        case let text as String:
            self = .string(text)
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .bool(number.boolValue)
            } else {
                self = .number(number.doubleValue)
            }
        case is NSNull:
            self = .null
        default:
            throw PlayerSources.Problem.unreadable("a value of type \(type(of: any))")
        }
    }

    var any: Any {
        switch self {
        case .object(let fields): return fields.mapValues(\.any)
        case .array(let items): return items.map(\.any)
        case .string(let text): return text
        case .number(let number):
            // Whole numbers as integers, as the app's encoder writes them.
            if number.rounded() == number, abs(number) < 1e15 { return NSNumber(value: Int64(number)) }
            return NSNumber(value: number)
        case .bool(let flag): return NSNumber(value: flag)
        case .null: return NSNull()
        }
    }

    /// Pretty-printed with sorted keys and unescaped slashes, ending in a
    /// newline: byte for byte what `BuiltInPlayerCatalog.encode` writes.
    public func encoded() throws -> Data {
        var data = try JSONSerialization.data(
            withJSONObject: any, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed])
        data.append(0x0A)
        return data
    }

    subscript(key: String) -> JSON? {
        if case .object(let fields) = self { return fields[key] }
        return nil
    }

    var stringValue: String? {
        if case .string(let text) = self { return text }
        return nil
    }
}

/// Reads `PlayerDefinitions/` and builds the catalog.
public enum PlayerSources {

    /// Why the sources couldn't be built.
    public enum Problem: Error, Equatable, CustomStringConvertible {
        case unreadable(String)
        case missingFile(String)
        /// A file in `players/` that `catalog.json` doesn't list.
        case unlisted(String)
        case listedTwice(String)
        /// A player file whose `id` isn't its file name.
        case idMismatch(file: String, id: String)
        case unknownBase(player: String, base: String)
        case baseNamesBase(String)
        /// A `{…}` left in a player's text after the names are filled in.
        case unfilledPlaceholder(player: String, text: String)
        /// A `null` with no base value to take away.
        case strayNull(player: String, key: String)
        case notAnObject(String)

        public var description: String {
            switch self {
            case .unreadable(let what): return "Can't read \(what)."
            case .missingFile(let path): return "\(path) is missing."
            case .unlisted(let id): return "players/\(id).json isn't listed in catalog.json."
            case .listedTwice(let id): return "\(id) is listed twice in catalog.json."
            case .idMismatch(let file, let id): return "\(file) has id \"\(id)\"; the file name and id must match."
            case .unknownBase(let player, let base): return "\(player) names base \"\(base)\", which isn't in bases/."
            case .baseNamesBase(let base): return "Base \(base) names a base; bases can't."
            case .unfilledPlaceholder(let player, let text): return "\(player) still has a placeholder: \"\(text)\"."
            case .strayNull(let player, let key): return "\(player) sets \"\(key)\" to null, but its base has no \"\(key)\"."
            case .notAnObject(let path): return "\(path) isn't a JSON object."
            }
        }
    }

    /// The names a player's text can use.
    public static let placeholders = ["shortName", "fullName"]

    /// The catalog these sources make, as written to `BuiltInPlayers.json`.
    public static func generate(from folder: URL) throws -> Data {
        try catalog(from: folder).encoded()
    }

    /// The catalog these sources make.
    public static func catalog(from folder: URL) throws -> JSON {
        let head = try object(at: folder.appending(path: "catalog.json"))
        guard case .array(let listed)? = head["players"] else {
            throw Problem.unreadable("catalog.json's \"players\" list")
        }
        let ids = try listed.map { item -> String in
            guard let id = item.stringValue else { throw Problem.unreadable("catalog.json's \"players\" list") }
            return id
        }
        if let repeated = ids.first(where: { id in ids.filter { $0 == id }.count > 1 }) {
            throw Problem.listedTwice(repeated)
        }
        let playersFolder = folder.appending(path: "players")
        let files = (try? FileManager.default.contentsOfDirectory(atPath: playersFolder.path)) ?? []
        for file in files.sorted() where file.hasSuffix(".json") {
            let id = String(file.dropLast(".json".count))
            if !ids.contains(id) { throw Problem.unlisted(id) }
        }

        var bases: [String: JSON] = [:]
        var players: [JSON] = []
        for id in ids {
            let source = try object(at: playersFolder.appending(path: "\(id).json"))
            guard source["id"]?.stringValue == id else {
                throw Problem.idMismatch(file: "players/\(id).json", id: source["id"]?.stringValue ?? "")
            }
            var merged = source
            if let baseName = source["base"]?.stringValue {
                if bases[baseName] == nil {
                    let url = folder.appending(path: "bases/\(baseName).json")
                    guard FileManager.default.fileExists(atPath: url.path) else {
                        throw Problem.unknownBase(player: id, base: baseName)
                    }
                    let base = try object(at: url)
                    if base["base"] != nil { throw Problem.baseNamesBase(baseName) }
                    bases[baseName] = base
                }
                merged = try merge(base: bases[baseName]!, player: source, id: id)
            }
            players.append(try filled(merged, id: id))
        }
        var result = head.objectFields
        result["players"] = .array(players)
        return .object(result)
    }

    /// `player` over `base`, by the rules at the top of this file.
    public static func merge(base: JSON, player: JSON, id: String) throws -> JSON {
        var fields = base.objectFields
        fields["about"] = nil
        var own = player.objectFields
        own["base"] = nil
        return try merge(.object(fields), over: .object(own), id: id, key: "")
    }

    private static func merge(_ base: JSON, over: JSON, id: String, key: String) throws -> JSON {
        switch (base, over) {
        case (.object(var fields), .object(let changes)):
            for (name, change) in changes {
                let path = key.isEmpty ? name : "\(key).\(name)"
                if change == .null {
                    guard fields[name] != nil else { throw Problem.strayNull(player: id, key: path) }
                    fields[name] = nil
                } else if let old = fields[name] {
                    fields[name] = name == "firmwares"
                        ? try mergeFirmwares(old, over: change, id: id, key: path)
                        : try merge(old, over: change, id: id, key: path)
                } else {
                    fields[name] = change
                }
            }
            return .object(fields)
        default:
            return over
        }
    }

    /// Firmwares by `id`: the base's in its order, each merged with the
    /// player's own of the same `id`, then the player's others.
    private static func mergeFirmwares(_ base: JSON, over: JSON, id: String, key: String) throws -> JSON {
        guard case .array(let baseList) = base, case .array(let ownList) = over else { return over }
        var result: [JSON] = []
        var used = Set<String>()
        for firmware in baseList {
            let firmwareID = firmware["id"]?.stringValue
            if let firmwareID, let own = ownList.first(where: { $0["id"]?.stringValue == firmwareID }) {
                used.insert(firmwareID)
                result.append(try merge(firmware, over: own, id: id, key: "\(key)[\(firmwareID)]"))
            } else {
                result.append(firmware)
            }
        }
        for own in ownList where !used.contains(own["id"]?.stringValue ?? "") {
            result.append(own)
        }
        return .array(result)
    }

    /// The player with its names filled into its text, refusing any `{name}`
    /// left over.
    private static func filled(_ player: JSON, id: String) throws -> JSON {
        var names: [String: String] = [:]
        for name in placeholders {
            if let value = player["identity"]?[name]?.stringValue { names[name] = value }
        }
        func fill(_ value: JSON) throws -> JSON {
            switch value {
            case .object(let fields): return .object(try fields.mapValues(fill))
            case .array(let items): return .array(try items.map(fill))
            case .string(var text):
                for (name, replacement) in names { text = text.replacingOccurrences(of: "{\(name)}", with: replacement) }
                if text.range(of: #"\{[A-Za-z]+\}"#, options: .regularExpression) != nil {
                    throw Problem.unfilledPlaceholder(player: id, text: text)
                }
                return .string(text)
            case .null:
                // Only for taking a base's value away; none reaches the app.
                throw Problem.strayNull(player: id, key: "a value")
            default: return value
            }
        }
        return try fill(player)
    }

    /// The IDs of players that are new, gone or different between two
    /// catalogs, in the order of `new` (gone ones last).
    public static func changedPlayers(old: JSON, new: JSON) -> [String] {
        func byID(_ catalog: JSON) -> [(String, JSON)] {
            guard case .array(let players)? = catalog["players"] else { return [] }
            return players.map { ($0["id"]?.stringValue ?? "?", $0) }
        }
        let before = Dictionary(byID(old), uniquingKeysWith: { first, _ in first })
        let after = byID(new)
        var changed = after.filter { before[$0.0] != $0.1 }.map(\.0)
        let kept = Set(after.map(\.0))
        changed += byID(old).map(\.0).filter { !kept.contains($0) }
        return changed
    }

    private static func object(at url: URL) throws -> JSON {
        guard let data = FileManager.default.contents(atPath: url.path) else {
            throw Problem.missingFile(url.lastPathComponent)
        }
        let value: JSON
        do { value = try JSON(data: data) } catch { throw Problem.unreadable(url.lastPathComponent) }
        guard case .object = value else { throw Problem.notAnObject(url.lastPathComponent) }
        return value
    }
}

private extension JSON {
    var objectFields: [String: JSON] {
        if case .object(let fields) = self { return fields }
        return [:]
    }
}
