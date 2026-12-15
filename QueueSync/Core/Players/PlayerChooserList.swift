//
//  PlayerChooserList.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The sections of the player chooser sheet (#151): the players the
//  connected drive matches first ("Recognized Now"), then the players with a
//  card set up on this Mac ("Your Players"), then every other player
//  under its maker, makers in alphabetical order, then custom players, then
//  the catch-all players ("Other Rockbox player") under "Other". A search
//  narrows every section at once.
//
//  Recognized Now lists the players whose USB signature the drive being set
//  up matches: one, or several lookalikes on the same chip. A player listed
//  there isn't repeated in a later section. Only the setup window passes
//  any (`recognized`); elsewhere no drive is being set up.
//
//  Two kinds of heading (#199). Recognized Now and Your Players are parts
//  of the list of their own (`isPart`), and so is the catalog, which starts
//  at the first section after them (`startsCatalog`, under "Add a New
//  Player"). Parts get a large heading; the catalog's makers, Custom
//  Players and Other are groups inside it, under grey bars. Without
//  Recognized Now or Your Players the list is all catalog, so it has no
//  part headings at all.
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
    /// `true` for Recognized Now and Your Players: a part of the list of its
    /// own, shown under a large heading instead of a grey bar (#199).
    var isPart = false
    /// `true` for the first section after the parts: the catalog starts
    /// here, under a large "Add a New Player" heading (#199).
    var startsCatalog = false
    var id: String { title }

    /// The heading over the catalog part (#199).
    static let catalogHeading = "Add a New Player"

    static func == (a: Self, b: Self) -> Bool {
        a.title == b.title && a.players.map(\.id) == b.players.map(\.id)
            && a.isPart == b.isPart && a.startsCatalog == b.startsCatalog
    }
}

extension PlayerCatalog {

    /// The chooser's sections for `query`, leaving out empty ones.
    /// `recognized` (the players the connected drive matches, in that order)
    /// come first under Recognized Now and aren't repeated below; one the
    /// chooser doesn't list (retired, not set up) is left out. With
    /// `yoursFirst` false, the players set up are listed under their makers
    /// instead of in a Your Players section first.
    func chooserSections(setUp: Set<PlayerID>, recognized: [PlayerID] = [], query: String = "",
                         yoursFirst: Bool = true) -> [PlayerChooserSection] {
        let full = splitForMenu(setUp: setUp)
        let listed = full.yours + full.others
        let recognizedPlayers = recognized.compactMap { id in listed.first { $0.id == id } }
        let recognizedIDs = Set(recognizedPlayers.map(\.id))
        let split = (yours: full.yours.filter { !recognizedIDs.contains($0.id) },
                     others: full.others.filter { !recognizedIDs.contains($0.id) })
        let words = Self.searchWords(query)
        func matches(_ player: PlayerDefinition) -> Bool {
            guard !words.isEmpty else { return true }
            let identity = player.identity
            let haystack = Self.normalized(([identity.fullName, identity.shortName, identity.maker] + identity.aliases)
                .joined(separator: " "))
            return words.allSatisfy { haystack.contains($0) }
        }

        var sections: [PlayerChooserSection] = []
        func add(_ title: String, _ players: [PlayerDefinition], isPart: Bool = false) {
            let shown = players.filter(matches)
            if !shown.isEmpty { sections.append(PlayerChooserSection(title: title, players: shown, isPart: isPart)) }
        }

        add("Recognized Now", recognizedPlayers, isPart: true)
        let others: [PlayerDefinition]
        if yoursFirst {
            add("Your Players", split.yours, isPart: true)
            others = split.others
        } else {
            let rest = Set((split.yours + split.others).map(\.id))
            others = players.filter { rest.contains($0.id) }
        }
        let builtIn = others.filter { $0.origin == .builtIn && !$0.recognition.isFallback }
        let makers = Dictionary(grouping: builtIn) { $0.identity.maker.isEmpty ? "Other" : $0.identity.maker }
        for maker in makers.keys.filter({ $0 != "Other" }).sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
            add(maker, makers[maker] ?? [])
        }
        add("Custom Players", others.filter { $0.origin == .custom })
        add("Other", (makers["Other"] ?? []) + others.filter { $0.origin == .builtIn && $0.recognition.isFallback })
        // Mark where the catalog starts, when a part comes before it (#199).
        if let first = sections.firstIndex(where: { !$0.isPart }), first > 0 {
            sections[first].startsCatalog = true
        }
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
