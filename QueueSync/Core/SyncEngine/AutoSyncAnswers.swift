//
//  AutoSyncAnswers.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  A player's answers, chosen in advance, to the questions an automatic
//  sync would otherwise stop and ask (#99). Set in the Advanced… sheet on
//  the player's General tab, next to "When this player connects". Every
//  answer starts on today's behaviour: stop and ask, and leave card-only
//  files alone. What QueueSync put there and you no longer sync isn't a
//  question: it's removed, as in a sync you start yourself (#244).
//
//  HOW IT FITS
//  Saved per player on `KnownDevice` (copied to the player's other
//  drives). `AutoSyncPolicy` turns them into the sync's options and
//  decides what still needs you. A sync you start yourself ignores them.
//

import Foundation

/// What an automatic sync does about one kind of question.
struct AutoSyncAnswers: Codable, Hashable, Sendable {

    /// Songs QueueSync put on the player whose track left your library.
    enum Orphans: String, Codable, Sendable, CaseIterable, Identifiable {
        case ask, keep, moveToMac, delete
        var id: String { rawValue }

        /// The card-only action it stands for, or `nil` for Stop and Ask.
        var action: CardOnlyAction? {
            switch self {
            case .ask: return nil
            case .keep: return .leave
            case .moveToMac: return .moveToMac
            case .delete: return .delete
            }
        }
    }

    /// Removing more than 20% of what QueueSync manages.
    enum LargeRemovals: String, Codable, Sendable, CaseIterable, Identifiable {
        case ask, goAhead
        var id: String { rawValue }
    }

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

    var orphans = Orphans.ask
    var largeRemovals = LargeRemovals.ask
    /// Music on the player QueueSync didn't put there, and extra copies of
    /// songs in your library. Never stops a sync; Leave is today's answer.
    var cardOnly = CardOnlyAction.leave
    var firstSync = FirstSync.ask
    var whenFinished = WhenFinished.stayConnected

    /// `true` if every answer is today's behaviour.
    var isDefault: Bool { self == AutoSyncAnswers() }

    /// `true` if an answer takes off the player what QueueSync didn't put
    /// there, or what has left your library.
    var removesAnything: Bool {
        orphans == .moveToMac || orphans == .delete || cardOnly.removesFromCard
    }

    init() {}

    /// The answers for a sync you start yourself without Ready to Sync
    /// (#247): no review for a first sync, songs gone from your library and
    /// other extra files left on the player (Sync Complete says so), and a
    /// stop, with the sheet shown, for a large removal. A failed check and
    /// a long conversion stop it too, as they stop any automatic sync.
    static var withoutReview: AutoSyncAnswers {
        var answers = AutoSyncAnswers()
        answers.firstSync = .syncWithoutReview
        answers.orphans = .keep
        answers.cardOnly = .leave
        answers.largeRemovals = .ask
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
        orphans = (try? c.decodeIfPresent(Orphans.self, forKey: .orphans)) ?? .ask
        largeRemovals = (try? c.decodeIfPresent(LargeRemovals.self, forKey: .largeRemovals)) ?? .ask
        cardOnly = (try? c.decodeIfPresent(CardOnlyAction.self, forKey: .cardOnly)) ?? .leave
        firstSync = (try? c.decodeIfPresent(FirstSync.self, forKey: .firstSync)) ?? .ask
        whenFinished = (try? c.decodeIfPresent(WhenFinished.self, forKey: .whenFinished)) ?? .stayConnected
    }

    // MARK: - Options

    /// The sync's options for these answers. What you no longer sync is
    /// removed, as in a sync you start yourself (#244); card-only files get
    /// their group's answer; a large removal counts as confirmed only with
    /// Go Ahead.
    ///
    /// - Parameter items: The plan's card-only files.
    func options(cardOnly items: [CardOnlyItem]) -> SyncOptions {
        var options = SyncOptions()
        options.applyRemovals = true
        options.largeRemovalConfirmed = largeRemovals == .goAhead
        var choices = CardOnlyChoices()
        if let action = orphans.action { choices.groups[.removedFromLibrary] = .all(action) }
        choices.groups[.unmanaged] = .all(cardOnly)
        // Your library has these songs, so there's nothing to move: Move
        // to Mac leaves them.
        choices.groups[.inLibrary] = .all(cardOnly == .delete ? .delete : .leave)
        options.setCardOnlyChoices(choices, items: items)
        return options
    }

    // MARK: - Wording

    /// One line saying what this player's automatic syncs do without
    /// asking, e.g. "Without asking, automatic syncs keep songs no longer in
    /// your library and eject when done." `nil` with every
    /// answer on its default.
    var summary: String? {
        var parts: [String] = []
        switch orphans {
        case .ask: break
        case .keep: parts.append("keep songs no longer in Music")
        case .moveToMac: parts.append("move songs no longer in Music to your Mac")
        case .delete: parts.append("delete songs no longer in Music")
        }
        if largeRemovals == .goAhead { parts.append("go ahead with large removals") }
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
