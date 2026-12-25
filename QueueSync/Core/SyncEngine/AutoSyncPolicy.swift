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
//    • it wouldn't remove more than 20% of the songs on the card;
//    • no songs QueueSync put on the card have left your library;
//    • most of them aren't missing from the current Music library (#322);
//    • QueueSync may read the library of every kind switched on (#267).
//  A failed safety check, a missing permission or a different Music library
//  always stops it, whatever the answers. A library that may be read but
//  couldn't be this time doesn't: there's nothing to answer, so the rest
//  syncs and the notification says what was left out. What you no longer
//  sync is removed, as in a sync you start yourself and as Finder does
//  (#244). Music that's only on the card never blocks it: by default
//  auto-sync leaves those files alone, and the notification tells you
//  they're there.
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
        // Switched on, but QueueSync may not read its library: allow it, or
        // go ahead without it (#267).
        reasons += plan.accessNeeded.map(\.noAccessLine)
        // Another Music library than the player was synced with (#322), or no
        // playlists in Music: they may all be deleted, or the read may have
        // failed. No answer chosen in advance covers either.
        reasons += plan.libraryStopLines(on: drive)
        // What you no longer sync is removed without asking, as in a sync
        // you start yourself (#244); only the 20% limit below stops it.
        if answers.orphans == .ask && !plan.orphanedEntries.isEmpty {
            reasons.append("\(pluralized(plan.orphanedEntries.count, "song")) on the \(drive) \(plan.orphanedEntries.count == 1 ? "is" : "are") no longer in Music.")
        }
        // A different library's line already says it's most of the songs.
        if assessment.needsLargeRemovalConfirmation && answers.largeRemovals == .ask && !plan.isDifferentLibrary {
            reasons.append("It would remove more than \(Int(SyncSafety.largeRemovalThreshold * 100))% of the songs on the \(drive).")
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
        // Card-only files to move or delete are.
        let cardOnlyWork = !answers.options(cardOnly: plan.cardOnly).cardOnlyActions.isEmpty
        return work.isEmpty && !cardOnlyWork ? .nothingToDo : .apply
    }
}
