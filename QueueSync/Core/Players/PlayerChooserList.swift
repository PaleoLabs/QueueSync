//
//  PlayerChooserList.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The sections of the player chooser sheet (#151): the players with a
//  card set up on this Mac first ("Your Players"), then every other player
//  under its maker, makers in alphabetical order, then custom players, then
//  the catch-all players ("Other Rockbox player") under "Other". A search
//  narrows every section at once.
//
//  The wizard's Start From leaves out Your Players (`yoursFirst: false`):
//  there you pick a player to copy, and owning one doesn't make it a better
//  start, so your players sit under their makers like any other.
//
//  HOW IT FITS
//  `PlayerChooserSheet` shows these sections; the three player choices
//  (Connect page, setup window, the wizard's Start From) open that sheet.
//  Which players appear follows `splitForMenu`: a retired player is listed
//  only while a card is set up with it.
//
//  SEARCH
//  Every word typed must appear in the player's full name, short name,
//  maker or aliases. Case, spaces and punctuation are ignored, so "r3ii"
//  finds "HiBy R3 II (2025)" and "clip plus" finds "Sansa Clip+" through
//  its "Clip Plus" alias.
//

import Foundation

/// One titled group of rows in the player chooser.
struct PlayerChooserSection: Identifiable, Equatable, Sendable {
    let title: String
    let players: [PlayerDefinition]
    var id: String { title }

    static func == (a: Self, b: Self) -> Bool {
        a.title == b.title && a.players.map(\.id) == b.players.map(\.id)
    }
}

extension PlayerCatalog {

    /// The chooser's sections for `query`, leaving out empty ones. With
    /// `yoursFirst` false, the players set up are listed under their makers
    /// instead of in a Your Players section first.
    func chooserSections(setUp: Set<PlayerID>, query: String = "", yoursFirst: Bool = true) -> [PlayerChooserSection] {
        let split = splitForMenu(setUp: setUp)
        let words = Self.searchWords(query)
        func matches(_ player: PlayerDefinition) -> Bool {
            guard !words.isEmpty else { return true }
            let identity = player.identity
            let haystack = Self.normalized(([identity.fullName, identity.shortName, identity.maker] + identity.aliases)
                .joined(separator: " "))
            return words.allSatisfy { haystack.contains($0) }
        }

        var sections: [PlayerChooserSection] = []
        func add(_ title: String, _ players: [PlayerDefinition]) {
            let shown = players.filter(matches)
            if !shown.isEmpty { sections.append(PlayerChooserSection(title: title, players: shown)) }
        }

        let others: [PlayerDefinition]
        if yoursFirst {
            add("Your Players", split.yours)
            others = split.others
        } else {
            let listed = Set((split.yours + split.others).map(\.id))
            others = players.filter { listed.contains($0.id) }
        }
        let builtIn = others.filter { $0.origin == .builtIn && !$0.recognition.isFallback }
        let makers = Dictionary(grouping: builtIn) { $0.identity.maker.isEmpty ? "Other" : $0.identity.maker }
        for maker in makers.keys.filter({ $0 != "Other" }).sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
            add(maker, makers[maker] ?? [])
        }
        add("Custom Players", others.filter { $0.origin == .custom })
        add("Other", (makers["Other"] ?? []) + others.filter { $0.origin == .builtIn && $0.recognition.isFallback })
        return sections
    }

    /// The typed words, each normalized; empty for a blank query.
    static func searchWords(_ query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map { normalized(String($0)) }.filter { !$0.isEmpty }
    }

    /// Lowercased letters and digits only, accents removed.
    static func normalized(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return String(String.UnicodeScalarView(folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }))
    }
}
