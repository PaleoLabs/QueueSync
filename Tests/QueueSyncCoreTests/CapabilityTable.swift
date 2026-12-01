//
//  CapabilityTable.swift
//  QueueSyncCoreTests
//
//  PURPOSE
//  Builds the README's capability table from the built-in player
//  definitions ("Capability table in the README, with a drift test", #8).
//  One column per firmware of each built-in player, one row per feature,
//  plus the audio formats. Custom players are left out: they live on one
//  Mac, not in the README.
//
//  HOW IT FITS
//  CapabilityTableTests compares the README's block (between the two
//  markers below) with `markdown(for:)`. To rewrite the block:
//      QUEUESYNC_UPDATE_README=1 swift test --filter CapabilityTable
//  Lives in the test target: the app never shows this table.
//

import Foundation
@testable import QueueSyncCore

enum CapabilityTable {

    /// A cell's mark (docs/PLAYERS.md principle 9).
    enum Mark: String, CaseIterable {
        /// On, and checked on a real player.
        case checked = "✅"
        /// On, from documentation or user reports; not yet checked on a player.
        case toCheck = "🔶"
        /// Off: it might work, but that's only a guess.
        case unknown = "❓"
        /// Off: not supported.
        case unsupported = "❌"

        /// What the mark means, for the legend.
        var meaning: String {
            switch self {
            case .checked: return "checked on a player"
            case .toCheck: return "on, from documentation or user reports; not yet checked on a player"
            case .unknown: return "off: might work, not tried"
            case .unsupported: return "not supported"
            }
        }
    }

    static let startMarker = "<!-- capability-table:start -->"
    static let endMarker = "<!-- capability-table:end -->"

    /// The mark for a feature that's `present` (or not) with `fact` as its
    /// evidence. A feature that's on is never ❓: the checker refuses a
    /// guess as its evidence.
    static func mark(present: Bool, fact: FeatureFact?) -> Mark {
        if present { return fact?.kind == .checkedOnDevice ? .checked : .toCheck }
        return fact?.kind == .guess ? .unknown : .unsupported
    }

    /// The table, with its legend, for the built-in players in `players`.
    static func markdown(for players: [PlayerDefinition]) -> String {
        let columns = players.filter { $0.origin == .builtIn }.flatMap { player in
            player.firmwares.map { (player: player, firmware: $0,
                                    features: player.baseFeatures.patched(with: $0.features)) }
        }
        var lines: [String] = []
        lines.append(row([""] + columns.map { "\($0.player.identity.shortName): \($0.firmware.name)" }))
        lines.append(row(Array(repeating: "---", count: columns.count + 1)))
        for feature in FeatureKey.allCases {
            lines.append(row([feature.title] + columns.map { column in
                let fact = column.firmware.fact(for: feature)
                let cellMark = Self.mark(present: feature.isPresent(in: column.features), fact: fact)
                return [cellMark.rawValue, fact?.note].compactMap { $0 }.joined(separator: " ")
            }))
        }
        lines.append(row(["Audio formats"] + columns.map { column in
            column.features.music?.playableFormats.map(\.displayName).joined(separator: ", ") ?? "—"
        }))
        let legend = Mark.allCases.map { "\($0.rawValue) \($0.meaning)" }.joined(separator: " · ")
        return lines.joined(separator: "\n") + "\n\n" + legend + "\n"
    }

    /// `readme` with the text between the markers replaced by `table`, or
    /// `nil` if the markers are missing or out of order.
    static func replacingBlock(in readme: String, with table: String) -> String? {
        guard let start = readme.range(of: startMarker),
              let end = readme.range(of: endMarker, range: start.upperBound..<readme.endIndex) else { return nil }
        return readme.replacingCharacters(in: start.upperBound..<end.lowerBound, with: "\n" + table)
    }

    private static func row(_ cells: [String]) -> String {
        "| " + cells.map { $0.replacingOccurrences(of: "|", with: "\\|") }.joined(separator: " | ") + " |"
    }
}
