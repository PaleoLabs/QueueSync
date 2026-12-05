//
//  AutoSyncAnswers.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  A player's answers, chosen in advance, to the questions an automatic
//  sync would otherwise stop and ask (#99). Set in the Advanced… sheet on
//  the player's General tab, next to "When this player connects". Every
//  answer starts on today's behaviour: stop and ask, and leave card-only
//  files alone.
//
//  HOW IT FITS
//  Saved per player on `KnownDevice` (copied to the player's other
//  drives). `AutoSyncPolicy` turns them into the sync's options and
//  decides what still needs you. A sync you start yourself ignores them.
//

import Foundation

/// What an automatic sync does about one kind of question.
struct AutoSyncAnswers: Codable, Hashable, Sendable {

    /// Songs, audiobooks, podcast episodes and photos no longer chosen.
    enum Removals: String, Codable, Sendable, CaseIterable, Identifiable {
        case ask, keep, remove
        var id: String { rawValue }
    }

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

    var removals = Removals.ask
    var orphans = Orphans.ask
    var largeRemovals = LargeRemovals.ask
    /// Music on the player QueueSync didn't put there, and extra copies of
    /// songs in your library. Never stops a sync; Leave is today's answer.
    var cardOnly = CardOnlyAction.leave
    var firstSync = FirstSync.ask
    var whenFinished = WhenFinished.stayConnected

    /// `true` if every answer is today's behaviour.
    var isDefault: Bool { self == AutoSyncAnswers() }

    /// `true` if an answer takes things off the player.
    var removesAnything: Bool {
        removals == .remove || orphans == .moveToMac || orphans == .delete || cardOnly.removesFromCard
    }

    init() {}

    /// Reads each answer on its own, so an answer a newer QueueSync wrote
    /// falls back to its default instead of losing the others.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        removals = (try? c.decodeIfPresent(Removals.self, forKey: .removals)) ?? .ask
        orphans = (try? c.decodeIfPresent(Orphans.self, forKey: .orphans)) ?? .ask
        largeRemovals = (try? c.decodeIfPresent(LargeRemovals.self, forKey: .largeRemovals)) ?? .ask
        cardOnly = (try? c.decodeIfPresent(CardOnlyAction.self, forKey: .cardOnly)) ?? .leave
        firstSync = (try? c.decodeIfPresent(FirstSync.self, forKey: .firstSync)) ?? .ask
        whenFinished = (try? c.decodeIfPresent(WhenFinished.self, forKey: .whenFinished)) ?? .stayConnected
    }

    // MARK: - Options

    /// The sync's options for these answers. Removals are on only with
    /// Remove Them; card-only files get their group's answer; a large
    /// removal counts as confirmed only with Go Ahead.
    ///
    /// - Parameter items: The plan's card-only files.
    func options(cardOnly items: [CardOnlyItem]) -> SyncOptions {
        var options = SyncOptions()
        options.applyRemovals = removals == .remove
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
    /// asking, e.g. "Without asking, automatic syncs remove deselected
    /// items and keep songs no longer in your library." `nil` with every
    /// answer on its default.
    var summary: String? {
        var parts: [String] = []
        switch removals {
        case .ask: break
        case .keep: parts.append("keep deselected items")
        case .remove: parts.append("remove deselected items")
        }
        switch orphans {
        case .ask: break
        case .keep: parts.append("keep songs no longer in your library")
        case .moveToMac: parts.append("move songs no longer in your library to your Mac")
        case .delete: parts.append("delete songs no longer in your library")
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

    /// The grey footer under the General tab's Auto-Sync row: what
    /// automatic syncs never do, and that anything not answered stops
    /// them. "Never eject" only while Eject is off (#105).
    var footer: String {
        let removes = removesAnything
        let never: String
        switch (removes, whenFinished) {
        case (false, .stayConnected): never = "Automatic syncs never remove songs or eject."
        case (true, .stayConnected): never = "Automatic syncs never eject."
        case (false, .eject): never = "Automatic syncs never remove songs, and eject only after a clean finish."
        case (true, .eject): never = "Automatic syncs eject only after a clean finish."
        }
        // With a question answered, the orange summary below says which.
        var questions = self
        questions.whenFinished = .stayConnected
        let review = questions.isDefault ? "If something needs your review, they stop and notify you."
            : "If anything else needs your review, they stop and notify you."
        return "\(never) \(review) QueueSync keeps running in the menu bar."
    }
}
