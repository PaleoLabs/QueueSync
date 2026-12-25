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
//  `SyncCoordinator` calls `SyncPlan.checkForDifferentLibrary()` right after
//  planning, before it looks for card-only music. If it applies, the songs
//  gone from Music become ordinary removals, so Sync and Remove makes the
//  player match the current library, and Ready to Sync's counts, space and
//  button include them. `AutoSyncPolicy` stops for it whatever the player's
//  answers, and Ready to Sync shows its line. It never blocks a sync.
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

    /// What the Music library just read makes Sync Now and automatic syncs
    /// stop for, whatever the answers: a different library, or one with no
    /// playlists (`MissingPlaylists`). Ready to Sync shows the same lines.
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    func libraryStopLines(on drive: String) -> [String] {
        (isDifferentLibrary ? [DifferentLibrary.line(on: drive)] : [])
            + [missingPlaylists?.line(on: drive)].compactMap { $0 }
    }

    /// If most of the card's songs aren't in the current library, sets
    /// `isDifferentLibrary` and turns those songs into removals. Only songs
    /// in the card's record: files QueueSync didn't put there stay card-only
    /// music. Does nothing with Music off, when no song is orphaned.
    ///
    /// Call after planning and before `CardOnlyFinder.find`, so the songs
    /// aren't also listed (and asked about) as card-only music.
    mutating func checkForDifferentLibrary() {
        guard DifferentLibrary.applies(missing: orphanedEntries.count, onCard: managedSongsOnCard) else { return }
        isDifferentLibrary = true
        removals += orphanedEntries.map {
            RemoveOperation(trackID: $0.trackID, entry: $0.entry, reason: .notInLibrary)
        }
        removals.sort { SortKey.compare($0.entry.path, $1.entry.path) }
        orphanedEntries = []
    }
}
