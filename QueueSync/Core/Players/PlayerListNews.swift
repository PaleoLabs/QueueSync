//
//  PlayerListNews.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  What a new player list brings, for its two notifications (#384): the
//  players added, and the audiobooks, podcasts or photos the user's own
//  players gained. Also words them.
//
//  WHAT COUNTS AS GAINED
//  A kind the player didn't hold before and holds now, on the firmware and
//  drive of a card the user set up, that isn't turned on for that card yet:
//  the user has to turn it on, so they're told. Any other change to a player
//  isn't announced, as there's nothing to do about it.
//
//  HOW IT FITS
//  `CatalogUpdateModel` makes one when it starts using a new list, and
//  `NotificationManager` shows it. Pure: no files, no settings.
//

import Foundation

/// The news in a new player list.
struct PlayerListNews: Equatable, Sendable {

    /// One of the user's players, and what QueueSync can now sync to it.
    struct Gain: Equatable, Sendable {
        /// The player's full name.
        let player: String
        /// In the registry's order, never empty.
        let kinds: [ContentKind]
    }

    /// Full names of the players added, in the list's order.
    let added: [String]
    /// The user's own players that gained something, in the list's order.
    let gained: [Gain]

    /// Compares the players in use before and after a new list.
    ///
    /// - Parameter cards: The cards set up on this Mac. A forgotten player
    ///   isn't among them, and a custom player is in neither list.
    init(old: [PlayerDefinition], new: [PlayerDefinition], cards: [KnownDevice]) {
        let before = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // A retired player can't be set up anymore.
        added = new.filter { before[$0.id] == nil && !$0.retired }.map(\.identity.fullName)
        gained = new.compactMap { player in
            guard let was = before[player.id] else { return nil }
            let owned = cards.filter { $0.playerID == player.id }
            let kinds = ContentKind.allCases.filter { kind in
                owned.contains { Self.gains(kind, on: $0, from: was, to: player) }
            }
            return kinds.isEmpty ? nil : Gain(player: player.identity.fullName, kinds: kinds)
        }
    }

    /// Whether this card can now hold a kind it couldn't, and the kind still
    /// has to be turned on. Every player holds music, so that's never news.
    private static func gains(_ kind: ContentKind, on card: KnownDevice,
                              from old: PlayerDefinition, to new: PlayerDefinition) -> Bool {
        guard kind != .music,
              let was = old.profile(firmware: card.firmwareID, drive: card.driveID),
              let now = new.profile(firmware: card.firmwareID, drive: card.driveID) else { return false }
        return !kind.isSupported(by: was) && kind.isSupported(by: now)
            && !kind.choice(in: card.syncSettings).isEnabled
    }

    // MARK: - The words

    /// The notification about added players, or `nil` if there are none.
    var addedNotification: (title: String, body: String)? {
        guard !added.isEmpty else { return nil }
        return (added.count == 1 ? "New Player in QueueSync" : "New Players in QueueSync", Self.names(added))
    }

    /// The notification about what the user's players gained, or `nil` if
    /// that's nothing. Players that gained the same are named together.
    var gainedNotification: (title: String, body: String)? {
        guard let first = gained.first else { return nil }
        let tabs = ContentKind.allCases.filter { kind in gained.contains { $0.kinds.contains(kind) } }
        let tabNames = Self.list(tabs.map(\.title))
        if gained.count == 1 {
            return ("New for Your \(first.player)",
                    "QueueSync can now sync \(Self.words(first.kinds)) to it. "
                        + "Turn them on in its \(tabNames) \(tabs.count == 1 ? "tab" : "tabs").")
        }
        var groups: [(kinds: [ContentKind], players: [String])] = []
        for gain in gained {
            if let index = groups.firstIndex(where: { $0.kinds == gain.kinds }) {
                groups[index].players.append(gain.player)
            } else {
                groups.append((gain.kinds, [gain.player]))
            }
        }
        let what = Self.list(groups.map { "\(Self.words($0.kinds)) to your \(Self.names($0.players))" })
        return ("New for Your Players", "QueueSync can now sync \(what). Turn them on in their \(tabNames) tabs.")
    }

    /// Kinds in a sentence: "audiobooks and podcasts".
    private static func words(_ kinds: [ContentKind]) -> String {
        list(kinds.map { $0.title.lowercased() })
    }

    /// "A", "A and B" or "A, B and C".
    private static func list(_ parts: [String]) -> String {
        parts.count > 2 ? parts.dropLast().joined(separator: ", ") + " and " + parts[parts.count - 1]
            : parts.joined(separator: " and ")
    }

    /// Up to two names, then how many more: "Mechen M30, Lotoo PAW Pico and
    /// 4 more".
    private static func names(_ names: [String]) -> String {
        names.count > 2 ? "\(names[0]), \(names[1]) and \(names.count - 2) more" : names.joined(separator: " and ")
    }
}
