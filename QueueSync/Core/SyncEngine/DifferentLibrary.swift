//
//  DifferentLibrary.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Notices when most of the songs QueueSync put on the player aren't in the
//  current Music library, and stops for a review (#322).
//
//  WHY IT MATTERS
//  Music can open another library (hold Option while opening it), and another
//  Mac has its own. A sync would then replace nearly everything on the player.
//
//  HOW IT FITS
//  Songs gone from Music are ordinary removals (`SyncPlanner`, with the
//  reason `.notInLibrary`), however many they are. This rule only decides
//  whether to stop: `AutoSyncPolicy` stops for it whatever the player's
//  answers, and Ready to Sync shows its line. It never blocks a sync: Sync
//  and Remove makes the player match the current library.
//

import Foundation

/// The rule for a Music library other than the one the player was synced with.
enum DifferentLibrary {

    /// Fewer missing songs than this never count, so deleting two of three
    /// songs, or replacing an album on a nearly empty card, doesn't stop a sync.
    static let minimumMissing = 25

    /// - Parameters:
    ///   - missing: Songs QueueSync put on the card, still there, that
    ///     aren't in the current library. Unchecked songs are in it.
    ///   - onCard: All the songs QueueSync put on the card that are still there.
    /// - Returns: `true` for more than half, and at least `minimumMissing`.
    static func applies(missing: Int, onCard: Int) -> Bool {
        missing >= minimumMissing && missing * 2 > onCard
    }

    /// The line in Ready to Sync, and an automatic sync's reason to stop.
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    static func line(on drive: String) -> String {
        "Most songs on the \(drive) aren't in the current Music library."
    }
}

extension SyncPlan {

    /// Most of the songs QueueSync put on the card aren't in the current
    /// Music library, so the sync stops for a review. Never with Music off,
    /// when no removal has the reason `.notInLibrary`.
    var isDifferentLibrary: Bool {
        DifferentLibrary.applies(missing: removals.count { $0.reason == .notInLibrary }, onCard: managedSongsOnCard)
    }

    /// What the Music library just read makes Sync Now and automatic syncs
    /// stop for, whatever the answers: a different library, or one with no
    /// playlists (`MissingPlaylists`). Ready to Sync shows the same lines.
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    func libraryStopLines(on drive: String) -> [String] {
        (isDifferentLibrary ? [DifferentLibrary.line(on: drive)] : [])
            + [missingPlaylists?.line(on: drive)].compactMap { $0 }
    }
}
