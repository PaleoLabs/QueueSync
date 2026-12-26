//
//  AutoSyncPolicy.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Decides whether a sync that started on its own (auto-sync, or "Sync
//  Now" from a notification) may go ahead without you, or must stop and
//  wait for you to review it. Also asked for a sync you start yourself
//  without Ready to Sync (Sync Now, #247).
//
//  THE RULE
//  Auto-sync follows every safety rule. Anything that needs you makes it
//  STOP and wait, whatever the player's answers chosen in advance
//  (`AutoSyncAnswers`, #99). It goes ahead only if all of these are true:
//    • it isn't this card's first sync (you review that one yourself), or
//      there's nothing to do (#380);
//    • no safety check failed (library health, free space);
//    • most of the songs QueueSync put on the card are in the current
//      Music library (#322);
//    • Music doesn't suddenly show no playlists (`MissingPlaylists`);
//    • converting songs wouldn't take very long;
//    • QueueSync may read the library of every kind switched on (#267).
//  Sync Now on the player's page differs in one rule: a first sync goes
//  ahead, unless the card already has a sync record and there's something
//  to do.
//
//  A library that may be read but couldn't be this time doesn't stop it:
//  there's nothing to answer, so the rest syncs and the notification says
//  what was left out. What you no longer sync, or deleted from the Mac, is
//  removed however much it is, as in a sync you start yourself and as
//  Finder does (#244, #322). Music QueueSync didn't put on the card never
//  blocks it: by default auto-sync leaves those files alone, and the
//  notification tells you they're there.
//
//  HOW IT FITS
//  `SyncCoordinator` asks this after planning an automatic sync, or one
//  started with Sync Now.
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

    /// Decides whether a sync nobody reviews may proceed.
    ///
    /// - Parameters:
    ///   - plan: The planned sync.
    ///   - assessment: The safety assessment for `answers.options`.
    ///   - answers: The player's answers chosen in advance (#99). They only
    ///     count here for what is work: card-only files to delete are.
    ///   - hasRecord: The card already has a record of a sync
    ///     (`SyncManifest.hasContent`), from before a Forget, another Mac,
    ///     Q2 Sync or a first sync that was cut off. Changes how a first
    ///     sync's reason reads (#297), and stops one you started.
    ///   - startedByYou: `true` for Sync Now on the player's page (#247): a
    ///     first sync goes ahead on a card without a record. With one it
    ///     stops: someone setting up a card Q2 Sync or another Mac synced
    ///     may not have finished choosing, and what isn't chosen is removed.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    /// - Returns: The decision.
    static func decide(plan: SyncPlan, assessment: SafetyAssessment, answers: AutoSyncAnswers = AutoSyncAnswers(),
                       hasRecord: Bool = false, startedByYou: Bool = false, on drive: String) -> AutoSyncDecision {
        // Playlists waiting in the import folder are only taken out when the
        // user ticks "I imported them on the Q2", which auto-sync never does,
        // so on their own they're not work for an automatic sync.
        var work = plan
        work.playlistPlan.leavingImport = []
        // Card-only files to delete are.
        let hasWork = !work.isEmpty || !answers.options(cardOnly: plan.cardOnly).cardOnlyActions.isEmpty

        var reasons: [String] = []
        // Started by you, playlists waiting for import count as something to
        // do: you're there to tick that you imported them.
        let firstSyncStops = startedByYou ? hasRecord && !plan.isEmpty : hasWork
        if assessment.isFirstSync && firstSyncStops {
            reasons.append(hasRecord
                ? "This \(drive) already has synced files, so it waits for you to review it."
                : "This is the \(drive)'s first sync, so it waits for you to review it.")
        }
        reasons += assessment.blockers
        // Switched on, but QueueSync may not read its library: allow it, or
        // go ahead without it (#267).
        reasons += plan.accessNeeded.map(\.noAccessLine)
        // Another Music library than the player was synced with (#322), or no
        // playlists in Music: they may all be deleted, or the read may have
        // failed. No answer chosen in advance covers either.
        // Anything else that's removed doesn't stop it, as in a sync you
        // start yourself (#244, #322).
        reasons += plan.libraryStopLines(on: drive)
        let converting = ConversionEstimate.seconds(plan.copies)
        if converting > ConversionEstimate.autoSyncLimit {
            let songs = plan.copies.filter { $0.conversion != nil }.count
            reasons.append("Converting \(pluralized(songs, "song")) would take \(ConversionEstimate.wording(seconds: converting)).")
        }
        if !reasons.isEmpty { return .needsReview(reasons) }
        return hasWork ? .apply : .nothingToDo
    }

    /// The reasons Ready to Sync has to add when a sync stopped there: it
    /// already lists blockers, missing access with its button (#267), missing
    /// playlists and a different library by itself.
    ///
    /// - Parameters:
    ///   - reasons: The reasons of `.needsReview`.
    ///   - plan: The plan `decide` was asked about.
    ///   - assessment: The assessment it was asked with.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    /// - Returns: What's left of `reasons`, in the same order.
    static func reasonsToAdd(_ reasons: [String], plan: SyncPlan, assessment: SafetyAssessment,
                             on drive: String) -> [String] {
        let listed = assessment.blockers + plan.accessNeeded.map(\.noAccessLine) + plan.libraryStopLines(on: drive)
        return reasons.filter { !listed.contains($0) }
    }
}
