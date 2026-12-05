//
//  CatalogSelection.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Picks the built-in players the app uses from the catalog it ships with
//  and a downloaded one (the fetchable catalog, #50, docs/PLAYERS.md
//  §16.4). Pure logic: no files, no network, no signature (the caller
//  hands over only a download whose signature it verified).
//
//  THE RULES
//  1. The download counts only if its `schemaVersion` is one this app
//     reads and its `catalogVersion` is higher than the bundled one.
//  2. Entry by entry, in the download's order: an entry is used if it's
//     built-in, this app is at least its `minimumAppVersion`, and the
//     checker finds no problem. Otherwise the bundled entry with that ID
//     takes its place, or nothing. A repeated ID counts once. An entry
//     the app couldn't read at all (`Contents.unreadable`, schema 2) is
//     treated the same way, by its `id` if that much was readable.
//  3. Extensions stay code-only: a downloaded firmware keeps only the
//     extensions the bundled definition of the same player and firmware
//     has. A new player or firmware gets none.
//  4. A bundled player the download lacks stays, after the download's.
//
//  HOW IT FITS
//  `ActivePlayerCatalog` holds the result; `PlayerCatalog.withCustom`,
//  `InstallableFirmware` and `FirmwareWording` read it.
//

import Foundation

/// The built-in players chosen from the bundled and a downloaded catalog.
enum CatalogSelection {

    /// What became of the downloaded catalog as a whole.
    enum Verdict: Equatable, Sendable {
        /// No download: the bundled catalog.
        case bundledOnly
        /// The download's entries were used, where they passed.
        case downloadUsed
        /// The download's `catalogVersion` isn't higher than the bundled
        /// one (an older download, or the app was updated past it).
        case downloadNotNewer
        /// The download is in a format this app can't read.
        case downloadNewerSchema
    }

    /// Why a downloaded entry wasn't used.
    enum SkipReason: Equatable, Sendable {
        /// It needs a newer QueueSync.
        case needsNewerApp(String)
        /// It isn't marked as a built-in player.
        case notBuiltIn
        /// The checker found problems in it.
        case problems([PlayerDefinitionProblem])
        /// Another entry earlier in the download has its ID.
        case duplicate
        /// This app couldn't read it (likely written for a newer app).
        case unreadable
    }

    /// One downloaded entry that wasn't used, for the log.
    struct Skipped: Equatable, Sendable {
        /// Empty for an unreadable entry whose ID couldn't be read either.
        let id: PlayerID
        let reason: SkipReason
        /// The bundled entry took its place.
        let usedBundled: Bool
    }

    /// The players to use, and how they were chosen.
    struct Result: Equatable, Sendable {
        /// The built-in players, in the order the app lists them.
        let players: [PlayerDefinition]
        /// The `catalogVersion` in use: the download's when it was used.
        let catalogVersion: Int
        let verdict: Verdict
        /// Downloaded entries left out, in the download's order.
        let skipped: [Skipped]
    }

    /// The bundled catalog alone.
    static func bundledOnly(_ bundled: BuiltInPlayerCatalog.Contents) -> Result {
        Result(players: bundled.players, catalogVersion: bundled.catalogVersion, verdict: .bundledOnly, skipped: [])
    }

    /// The players to use.
    ///
    /// - Parameters:
    ///   - bundled: The catalog the app ships with.
    ///   - downloaded: A downloaded catalog whose signature was verified,
    ///     or `nil`.
    ///   - appVersion: This app's version, e.g. "0.6". If it can't be read,
    ///     no entry with a `minimumAppVersion` is used.
    static func choose(bundled: BuiltInPlayerCatalog.Contents,
                       downloaded: BuiltInPlayerCatalog.Contents?,
                       appVersion: String) -> Result {
        guard let downloaded else { return bundledOnly(bundled) }
        guard downloaded.schemaVersion <= BuiltInPlayerCatalog.currentSchemaVersion else {
            return Result(players: bundled.players, catalogVersion: bundled.catalogVersion,
                          verdict: .downloadNewerSchema, skipped: [])
        }
        guard downloaded.catalogVersion > bundled.catalogVersion else {
            return Result(players: bundled.players, catalogVersion: bundled.catalogVersion,
                          verdict: .downloadNotNewer, skipped: [])
        }

        let app = FirmwareVersion(appVersion)
        var players: [PlayerDefinition] = []
        var skipped: [Skipped] = []
        var seen: Set<PlayerID> = []
        /// Uses the bundled entry with `id` in place of a downloaded one.
        func skip(_ id: PlayerID, _ reason: SkipReason) {
            let original = bundled.players.first { $0.id == id }
            skipped.append(Skipped(id: id, reason: reason, usedBundled: original != nil))
            if let original { players.append(original) }
        }

        for position in 0...downloaded.players.count {
            for unreadable in downloaded.unreadable where unreadable.position == position {
                guard let id = unreadable.id else {
                    skipped.append(Skipped(id: "", reason: .unreadable, usedBundled: false))
                    continue
                }
                guard seen.insert(id).inserted else {
                    skipped.append(Skipped(id: id, reason: .duplicate, usedBundled: false))
                    continue
                }
                skip(id, .unreadable)
            }
            guard position < downloaded.players.count else { break }
            let entry = downloaded.players[position]
            guard seen.insert(entry.id).inserted else {
                skipped.append(Skipped(id: entry.id, reason: .duplicate, usedBundled: false))
                continue
            }
            let original = bundled.players.first { $0.id == entry.id }
            let candidate = keepingBundledExtensions(entry, bundled: original)
            if let reason = skipReason(candidate, app: app) {
                skip(entry.id, reason)
            } else {
                players.append(candidate)
            }
        }
        players += bundled.players.filter { !seen.contains($0.id) }
        return Result(players: players, catalogVersion: downloaded.catalogVersion,
                      verdict: .downloadUsed, skipped: skipped)
    }

    /// Why `entry` can't be used, or `nil` if it can.
    private static func skipReason(_ entry: PlayerDefinition, app: FirmwareVersion?) -> SkipReason? {
        guard entry.origin == .builtIn else { return .notBuiltIn }
        if let minimum = entry.minimumAppVersion {
            // A malformed version is the checker's to report.
            if let needed = FirmwareVersion(minimum), PlayerDefinitionChecker.isValidAppVersion(minimum),
               app.map({ $0 < needed }) ?? true {
                return .needsNewerApp(minimum)
            }
        }
        let problems = PlayerDefinitionChecker.problems(in: entry)
        return problems.isEmpty ? nil : .problems(problems)
    }

    /// `entry` with each firmware's extensions cut to those the bundled
    /// definition of the same player and firmware has (rule 3).
    static func keepingBundledExtensions(_ entry: PlayerDefinition, bundled: PlayerDefinition?) -> PlayerDefinition {
        var entry = entry
        for index in entry.firmwares.indices {
            let allowed = bundled?.firmware(entry.firmwares[index].id)?.extensions ?? []
            entry.firmwares[index].extensions.formIntersection(allowed)
        }
        return entry
    }
}
