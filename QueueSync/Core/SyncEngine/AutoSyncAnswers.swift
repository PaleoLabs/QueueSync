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

    var removals = Removals.ask
    var orphans = Orphans.ask
    var largeRemovals = LargeRemovals.ask
    /// Music on the player QueueSync didn't put there, and extra copies of
    /// songs in your library. Never stops a sync; Leave is today's answer.
    var cardOnly = CardOnlyAction.leave
    var firstSync = FirstSync.ask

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
    /// asking, e.g. "Automatic syncs remove deselected items and leave
    /// songs no longer in your library without asking." `nil` with every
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
        if firstSync == .syncWithoutReview { parts.append("run the first sync without review") }
        guard !parts.isEmpty else { return nil }
        return "Automatic syncs \(parts.formatted(.list(type: .and))) without asking."
    }
}
