//
//  CapabilityTable.swift
//  QueueSyncCoreTests
//
//  PURPOSE
//  Builds the compatibility page's capability table
//  (docs/COMPATIBILITY.md) from the built-in player definitions
//  ("Capability table in the README, with a drift test", #8; it moved out
//  of the README when it outgrew it). One row per firmware of each
//  built-in player, one column per feature, plus the audio formats.
//  Custom players are left out: they live on one Mac, not in the docs.
//
//  HOW IT FITS
//  CapabilityTableTests compares the page's block (between the two
//  markers below) with `markdown(for:)`. To rewrite the block:
//      QUEUESYNC_UPDATE_TABLE=1 swift test --filter CapabilityTable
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
        var lines: [String] = []
        lines.append(row(["Player: firmware"] + FeatureKey.allCases.map(\.title) + ["Audio formats"]))
        lines.append(row(Array(repeating: "---", count: FeatureKey.allCases.count + 2)))
        for player in players where player.origin == .builtIn {
            for firmware in player.firmwares {
                let features = player.baseFeatures.patched(with: firmware.features)
                let marks = FeatureKey.allCases.map { feature in
                    let fact = firmware.fact(for: feature)
                    let cellMark = Self.mark(present: feature.isPresent(in: features), fact: fact)
                    return [cellMark.rawValue, fact?.note].compactMap { $0 }.joined(separator: " ")
                }
                let formats = features.music?.playableFormats.map(\.displayName).joined(separator: ", ") ?? "—"
                lines.append(row(["**\(player.identity.fullName)**: \(firmware.name)"] + marks + [formats]))
            }
        }
        let legend = Mark.allCases.map { "\($0.rawValue) \($0.meaning)" }.joined(separator: " · ")
        return lines.joined(separator: "\n") + "\n\n" + legend + "\n"
    }

    /// `page` with the text between the markers replaced by `table`, or
    /// `nil` if the markers are missing or out of order.
    static func replacingBlock(in page: String, with table: String) -> String? {
        guard let start = page.range(of: startMarker),
              let end = page.range(of: endMarker, range: start.upperBound..<page.endIndex) else { return nil }
        return page.replacingCharacters(in: start.upperBound..<end.lowerBound, with: "\n" + table)
    }

    private static func row(_ cells: [String]) -> String {
        "| " + cells.map { $0.replacingOccurrences(of: "|", with: "\\|") }.joined(separator: " | ") + " |"
    }
}
