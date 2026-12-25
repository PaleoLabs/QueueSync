//
//  AutoSyncAnswers.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  A player's answers, chosen in advance, to the questions an automatic
//  sync would otherwise stop and ask (#99). Set in the Advanced… sheet on
//  the player's General tab, next to "When this player connects". Every
//  answer starts on today's behaviour: stop and ask, and leave card-only
//  files alone. What QueueSync put there and you no longer sync, or deleted
//  from the Mac, isn't a question: it's removed, as in a sync you start
//  yourself (#244, #322).
//
//  HOW IT FITS
//  Saved per player on `KnownDevice` (copied to the player's other
//  drives). `AutoSyncPolicy` turns them into the sync's options and
//  decides what still needs you. A sync you start yourself ignores them.
//

import Foundation

/// What an automatic sync does about one kind of question.
struct AutoSyncAnswers: Codable, Hashable, Sendable {

    /// The player's first sync.
    enum FirstSync: String, Codable, Sendable, CaseIterable, Identifiable {
        case ask, syncWithoutReview
        var id: String { rawValue }
    }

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
    var firstSync = FirstSync.ask
    var whenFinished = WhenFinished.stayConnected

    /// `true` if every answer is today's behaviour.
    var isDefault: Bool { self == AutoSyncAnswers() }

    /// `true` if an answer takes off the player what QueueSync didn't put
    /// there.
    var removesAnything: Bool { cardOnly.removesFromCard }

    init() {}

    /// The answers for a sync you start yourself without Ready to Sync
    /// (#247): no review for a first sync, and extra files left on the
    /// player (Sync Complete says so). A failed check, a different Music
    /// library and a long conversion stop it, with the sheet shown, as they
    /// stop any automatic sync.
    static var withoutReview: AutoSyncAnswers {
        var answers = AutoSyncAnswers()
        answers.firstSync = .syncWithoutReview
        answers.cardOnly = .leave
        return answers
    }

    /// `withoutReview`, except that a first sync waits for you when the card
    /// already has a sync record and there's something to do. Someone
    /// setting up a card Q2 Sync or another Mac synced may not have finished
    /// choosing, and what isn't chosen is removed.
    ///
    /// - Parameters:
    ///   - plan: The planned sync.
    ///   - manifest: The card's record, as read before the sync.
    static func withoutReview(plan: SyncPlan, manifest: SyncManifest) -> AutoSyncAnswers {
        var answers = withoutReview
        if manifest.hasContent && !plan.isEmpty { answers.firstSync = .ask }
        return answers
    }

    /// Reads each answer on its own, so an answer a newer QueueSync wrote
    /// falls back to its default instead of losing the others.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cardOnly = (try? c.decodeIfPresent(CardOnlyAction.self, forKey: .cardOnly)) ?? .leave
        firstSync = (try? c.decodeIfPresent(FirstSync.self, forKey: .firstSync)) ?? .ask
        whenFinished = (try? c.decodeIfPresent(WhenFinished.self, forKey: .whenFinished)) ?? .stayConnected
    }

    // MARK: - Options

    /// The sync's options for these answers. What you no longer sync is
    /// removed, as in a sync you start yourself (#244); card-only files get
    /// their group's answer.
    ///
    /// - Parameter items: The plan's card-only files.
    func options(cardOnly items: [CardOnlyItem]) -> SyncOptions {
        var options = SyncOptions()
        options.applyRemovals = true
        var choices = CardOnlyChoices()
        choices.groups[.unmanaged] = .all(cardOnly)
        // Your library has these songs, so there's nothing to move: Move
        // to Mac leaves them.
        choices.groups[.inLibrary] = .all(cardOnly == .delete ? .delete : .leave)
        options.setCardOnlyChoices(choices, items: items)
        return options
    }

    // MARK: - Wording

    /// One line saying what this player's automatic syncs do without
    /// asking, e.g. "Without asking, automatic syncs skip the first sync's
    /// review and eject when done." `nil` with every answer on its default.
    var summary: String? {
        var parts: [String] = []
        switch cardOnly {
        case .leave: break
        case .moveToMac: parts.append("move music QueueSync didn't put there to your Mac")
        case .delete: parts.append("delete music QueueSync didn't put there")
        }
        if firstSync == .syncWithoutReview { parts.append("skip the first sync's review") }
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
