//
//  SyncSafety.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The last checks before a plan may be applied. Collects everything that
//  must STOP the sync ("blockers"). How much a sync removes isn't one: it's
//  what the user chose (#322).
//
//  RULES
//  Blockers (the sync can't be applied):
//   • The library failed the "Mac looks empty" check.
//   • What's chosen won't fit on the card.
//   • It fits afterwards, but a file to update doesn't fit next to its old
//     copy, which stays until the new one is copied (#369).
//  Also flagged: this is the device's first sync. It may be applied by hand,
//  but never automatically (see `AutoSyncPolicy`).
//
//  HOW IT FITS
//  The preview sheet shows the assessment. Auto-sync stops and waits for the
//  user whenever anything here needs attention.
//

import Foundation

/// The result of the pre-sync safety checks.
struct SafetyAssessment: Sendable, Equatable {
    /// Reasons the sync can't be applied. Empty means it may proceed.
    var blockers: [String] = []
    /// `true` if nothing has been synced to this card yet. Doesn't block a
    /// sync you start yourself; automatic syncs wait for you instead.
    var isFirstSync = false
    /// Free space left after the sync, in bytes (negative = won't fit).
    var projectedFreeBytes: Int64 = 0

    /// `true` if nothing blocks applying the plan.
    var canApply: Bool { blockers.isEmpty }
}

/// Pre-sync safety checks.
enum SyncSafety {

    /// Checks a plan before it may be applied.
    ///
    /// - Parameters:
    ///   - plan: The planned sync.
    ///   - health: The library health check result.
    ///   - isFirstSync: `true` if nothing has been synced to this device yet.
    ///   - availableBytes: Free space on the card now.
    ///   - reservedFreeBytes: Space always left free on the card (the
    ///     player's `reservedFreeBytes`).
    ///   - includeRemovals: Whether removals will be applied.
    ///   - cardOnlyActions: The user's choices for card-only files; those
    ///     set to delete free their space.
    ///   - leftoverBytes: Temp files an interrupted sync left on the card
    ///     (`CardFileSystem.leftoverTempBytes`): the sync deletes them first.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    /// - Returns: The assessment.
    static func assess(plan: SyncPlan, health: LibraryHealth, isFirstSync: Bool,
                       availableBytes: Int64, reservedFreeBytes: Int64 = StorageFacts.defaultReservedFreeBytes,
                       includeRemovals: Bool,
                       cardOnlyActions: [CardPath: CardOnlyAction] = [:],
                       leftoverBytes: Int64 = 0,
                       on drive: String) -> SafetyAssessment {
        var result = SafetyAssessment()

        if case .unsafe(let reason) = health {
            result.blockers.append(reason)
        }

        result.isFirstSync = isFirstSync

        let cardOnlyFreed = plan.cardOnly
            .filter { cardOnlyActions[$0.path] == .delete }
            .reduce(Int64(0)) { $0 + Int64($1.size) }
        let removalsFreed = includeRemovals
            ? Int64(plan.bytesFreedByRemovals + plan.audiobooks.bytesFreedByRemovals
                    + plan.podcasts.bytesFreedByRemovals + plan.photos.bytesFreedByRemovals) : 0
        let replacedAudiobookFiles = Int64(plan.audiobooks.replacedFiles.reduce(0) { $0 + $1.cardSize })
        // Updated books' files, episodes and redone photos replace their
        // old file in place, as updated songs do (#337).
        let updatesFreed = Int64(plan.bytesFreedByUpdates + plan.audiobooks.bytesFreedByUpdates
                                 + plan.podcasts.bytesFreedByUpdates + plan.photos.bytesFreedByUpdates)
        let freed = updatesFreed + cardOnlyFreed + removalsFreed + replacedAudiobookFiles
        result.projectedFreeBytes = availableBytes + freed - Int64(plan.allBytesToCopy)
        if result.projectedFreeBytes < reservedFreeBytes {
            let short = reservedFreeBytes - result.projectedFreeBytes
            let message = "Your selection doesn't fit on the \(drive). Deselect about "
                + "\(fileSizeText(short)) and try again."
            result.blockers.append(message)
        } else {
            // The space kept free may be used while copying. Only updates:
            // the words don't fit a new file.
            let start = availableBytes + leftoverBytes + cardOnlyFreed + removalsFreed
            let tightest = plan.copyShortages(freeBytes: start).filter { $0.step.replacedBytes > 0 }
                .max { $0.missingBytes < $1.missingBytes }
            if let tightest {
                let size = fileSizeText(tightest.missingBytes)
                result.blockers.append("Updating “\(tightest.step.title)” needs about \(size) more free space: "
                    + "the old copy stays until the new one is copied. Deselect about \(size) and try again.")
            }
        }

        return result
    }
}
