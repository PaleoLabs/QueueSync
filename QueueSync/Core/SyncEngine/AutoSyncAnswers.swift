//
//  AutoSyncAnswers.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  A player's answers, chosen in advance, for what its automatic syncs do
//  without asking (#99). Set in the Advanced… sheet on the player's General
//  tab, next to "When this player connects". Every answer starts on the
//  careful one: leave card-only files alone, and keep the player connected.
//  What QueueSync put there and you no longer sync, or deleted from the
//  Mac, isn't a question: it's removed, as in a sync you start yourself
//  (#244, #322). Neither is a first sync: it always waits for you (#380).
//
//  HOW IT FITS
//  Saved per player on `KnownDevice` (copied to the player's other
//  drives). `options` turns them into the sync's options; `AutoSyncPolicy`
//  decides what needs you. A sync you start yourself uses the defaults.
//

import Foundation

/// What an automatic sync does about one kind of question.
struct AutoSyncAnswers: Codable, Hashable, Sendable {

    /// What happens once an automatic sync finishes (#105).
    enum WhenFinished: String, Codable, Sendable, CaseIterable, Identifiable {
        /// Leave the player connected (today's behaviour).
        case stayConnected
        /// Eject every drive of the player after a clean finish: nothing
        /// stopped for review, nothing failed, no card-only files left.
        case eject
        var id: String { rawValue }
    }

    /// Music on the player QueueSync didn't put there, and extra copies of
    /// songs in your library. Never stops a sync; Leave is today's answer.
    var cardOnly = CardOnlyAction.leave
    var whenFinished = WhenFinished.stayConnected

    /// `true` if every answer is today's behaviour.
    var isDefault: Bool { self == AutoSyncAnswers() }

    /// `true` if an answer takes off the player what QueueSync didn't put
    /// there.
    var removesAnything: Bool { cardOnly == .delete }

    init() {}

    /// Reads each answer on its own, so an answer this QueueSync doesn't
    /// have falls back to its default instead of losing the others: one a
    /// newer version wrote, or 1.0.0's Move to Mac, which reads as Leave
    /// Them (#347). A question it no longer has is ignored, such as 1.0.0's
    /// First sync (#380).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cardOnly = (try? c.decodeIfPresent(CardOnlyAction.self, forKey: .cardOnly)) ?? .leave
        whenFinished = (try? c.decodeIfPresent(WhenFinished.self, forKey: .whenFinished)) ?? .stayConnected
    }

    // MARK: - Options

    /// The sync's options for these answers. What you no longer sync is
    /// removed, as in a sync you start yourself (#244); card-only files of
    /// both groups get the one answer.
    ///
    /// - Parameter items: The plan's card-only files.
    func options(cardOnly items: [CardOnlyItem]) -> SyncOptions {
        var options = SyncOptions()
        options.applyRemovals = true
        var choices = CardOnlyChoices()
        for group in CardOnlyGroup.allCases { choices.groups[group] = .all(cardOnly) }
        options.setCardOnlyChoices(choices, items: items)
        return options
    }

    // MARK: - Wording

    /// One line saying what this player's automatic syncs do without
    /// asking, e.g. "Without asking, automatic syncs delete music QueueSync
    /// didn't put there and eject when done." `nil` with every answer on its
    /// default.
    var summary: String? {
        var parts: [String] = []
        if cardOnly == .delete { parts.append("delete music QueueSync didn't put there") }
        if whenFinished == .eject { parts.append("eject when done") }
        guard !parts.isEmpty else { return nil }
        return "Without asking, automatic syncs \(parts.formatted(.list(type: .and)))."
    }

    /// The one-line footer under the General tab's Auto-Sync row, shown
    /// while it's Automatic: whether automatic syncs eject (#105). They
    /// remove what you no longer sync, as Finder does (#244), so "never
    /// removes songs" is gone. That they stop for anything else is in the
    /// footer's help tag (#241).
    var footer: String {
        switch whenFinished {
        case .stayConnected: "Never ejects."
        case .eject: "Ejects only after a clean finish."
        }
    }
}
