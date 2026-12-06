//
//  AutoSyncPolicy.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Decides whether a sync that started on its own (auto-sync, or "Sync
//  Now" from a notification) may go ahead without you, or must stop and
//  wait for you to review it.
//
//  THE RULE
//  Auto-sync follows every safety rule. Anything that would normally ask
//  you something makes it STOP and wait, unless the player has an answer
//  chosen in advance (`AutoSyncAnswers`, #99). With the default answers it
//  goes ahead only if all of these are true:
//    • it isn't this card's first sync (you review that one yourself);
//    • no safety check failed (library health, free space);
//    • no songs you deselected would be removed;
//    • no songs QueueSync put on the card have left your library.
//  A failed safety check always stops it, whatever the answers. Music
//  that's only on the card never blocks it: by default auto-sync leaves
//  those files alone, and the notification tells you they're there. With
//  the default answers auto-sync never removes anything.
//
//  HOW IT FITS
//  `SyncCoordinator` asks this after planning an automatic sync.
//

import Foundation

/// What happens when a card connects.
enum AutoSyncMode: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Nothing; sync by hand.
    case off
    /// Show a notification with a "Sync Now" button.
    case ask
    /// Sync straight away, stopping for anything that needs review.
    case automatic

    var id: String { rawValue }

    /// Label for the setting.
    var title: String {
        switch self {
        case .off:       return "Do Nothing"
        case .ask:       return "Ask Me (Notification)"
        case .automatic: return "Sync Automatically"
        }
    }
}

/// The outcome of checking an automatic sync.
enum AutoSyncDecision: Sendable, Equatable {
    /// Safe to apply without asking.
    case apply
    /// Nothing to do: the card is up to date.
    case nothingToDo
    /// Must wait for the user. Each string is a user-facing reason.
    case needsReview([String])
}

/// The decision rules for automatic syncs.
enum AutoSyncPolicy {

    /// Decides whether an automatic sync may proceed.
    ///
    /// - Parameters:
    ///   - plan: The planned sync.
    ///   - assessment: The safety assessment for `answers.options`.
    ///   - answers: The player's answers chosen in advance (#99). The
    ///     defaults stop for everything, as before.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    /// - Returns: The decision.
    static func decide(plan: SyncPlan, assessment: SafetyAssessment, answers: AutoSyncAnswers = AutoSyncAnswers(),
                       on drive: String) -> AutoSyncDecision {
        var reasons: [String] = []
        if assessment.isFirstSync && answers.firstSync == .ask {
            reasons.append("This is the \(drive)'s first sync, so it waits for you to review it.")
        }
        reasons += assessment.blockers
        if answers.removals == .ask {
            if !plan.removals.isEmpty {
                reasons.append("\(pluralized(plan.removals.count, "song")) you deselected would be removed.")
            }
            if plan.audiobooks.booksToRemove > 0 {
                reasons.append("\(pluralized(plan.audiobooks.booksToRemove, "audiobook")) no longer chosen would be removed.")
            }
            if !plan.podcasts.removals.isEmpty {
                reasons.append("\(pluralized(plan.podcasts.removals.count, "podcast episode")) no longer synced would be removed.")
            }
            if !plan.photos.removals.isEmpty {
                reasons.append("\(pluralized(plan.photos.removals.count, "photo")) no longer synced would be removed.")
            }
        }
        if answers.orphans == .ask && !plan.orphanedEntries.isEmpty {
            reasons.append("\(pluralized(plan.orphanedEntries.count, "song")) on the \(drive) \(plan.orphanedEntries.count == 1 ? "is" : "are") no longer in your library.")
        }
        if assessment.needsLargeRemovalConfirmation && answers.largeRemovals == .ask {
            reasons.append("It would remove more than \(Int(SyncSafety.largeRemovalThreshold * 100))% of what QueueSync put on the \(drive).")
        }
        let converting = ConversionEstimate.seconds(plan.copies)
        if converting > ConversionEstimate.autoSyncLimit {
            let songs = plan.copies.filter { $0.conversion != nil }.count
            reasons.append("Converting \(pluralized(songs, "song")) would take \(ConversionEstimate.wording(seconds: converting)).")
        }
        if !reasons.isEmpty { return .needsReview(reasons) }
        // Playlists waiting in the import folder are only taken out when the
        // user ticks "I imported them on the Q2", which auto-sync never does,
        // so on their own they're not work for an automatic sync.
        var work = plan
        work.playlistPlan.leavingImport = []
        // Removals kept by the answers aren't work either.
        if answers.removals != .remove {
            work.removals = []
            work.audiobooks.removals.removeAll { !$0.isReplaced }
            work.podcasts.removals = []
            work.photos.removals = []
        }
        // Card-only files to move or delete are.
        let cardOnlyWork = !answers.options(cardOnly: plan.cardOnly).cardOnlyActions.isEmpty
        return work.isEmpty && !cardOnlyWork ? .nothingToDo : .apply
    }
}
