//
//  EmptiedFolderCovers.swift
//  QueueSync › Core › SyncEngine
//
//  The covers a sync removes because nothing QueueSync put in their folder
//  is left, worked out ahead so Ready to Sync can count and list them.
//

import Foundation

/// QueueSync's covers in folders the sync leaves with no managed song,
/// book or episode: the album of an artist you stopped syncing, say.
///
/// `SyncExecutor` decides this itself at its covers step (6), from the
/// manifest as it stands after the removals and copies; this repeats that
/// rule from the plan, for the preview only. Nothing here changes what a
/// sync removes. Covers already in `SyncPlan.coverRemovals` (covers turned
/// off) are left out, so none is counted twice, and so are covers whose
/// file is already gone: the sync only drops those from the record (#341).
/// Pure function.
enum EmptiedFolderCovers {

    /// - Parameters:
    ///   - plan: The finished plan (songs, audiobooks and podcasts planned).
    ///   - manifest: The card's manifest before the sync.
    ///   - isOnCard: Whether a cover's file is on the card.
    ///   - coverWasReplaced: `CardFileSystem.coverWasReplaced(at:entry:)`:
    ///     the user's picture stays (#350).
    /// - Returns: The covers' paths, sorted.
    static func find(plan: SyncPlan, manifest: SyncManifest,
                     isOnCard: (CardPath) -> Bool,
                     coverWasReplaced: AlbumCovers.CoverCheck = { _, _ in false }) -> [CardPath] {
        guard let covers = manifest.albumCovers, !covers.isEmpty else { return [] }

        // Where each managed song will be after the sync.
        var songs = manifest.entries.mapValues(\.path)
        for removal in plan.removals { songs[removal.trackID] = nil }
        for id in plan.forgottenEntries { songs[id] = nil }
        for move in plan.moves { songs[move.track.id] = move.to }
        for copy in plan.copies { songs[copy.track.id] = copy.destination }
        for adoption in plan.adoptions { songs[adoption.track.id] = adoption.path }

        // Each managed book's folder after the sync.
        let bookPlan = plan.audiobooks
        var books = (manifest.audiobooks ?? [:]).mapValues(\.folder)
        for removal in bookPlan.bookRemovals { books[removal.bookID] = nil }
        for id in bookPlan.forgotten { books[id] = nil }
        for copy in bookPlan.copies { books[copy.bookID] = copy.folder }
        for (id, record) in bookPlan.adoptions { books[id] = record.folder }

        // Where each managed episode will be after the sync.
        let podcastPlan = plan.podcasts
        var episodes = (manifest.podcasts ?? [:]).mapValues(\.path)
        for removal in podcastPlan.removals { episodes[removal.episodeID] = nil }
        for id in podcastPlan.forgotten { episodes[id] = nil }
        for copy in podcastPlan.copies { episodes[copy.episodeID] = copy.destination }

        // The executor's `songFolders`, as they'll be.
        let folders = Set(songs.values.map(SyncExecutor.folderKey))
            .union(books.values.map(CardLayout.caseKey))
            .union(episodes.values.map(SyncExecutor.folderKey))
        let turnedOff = Set(plan.coverRemovals + plan.forgottenCovers)
        return covers
            .filter { path, entry in
                !turnedOff.contains(path) && !folders.contains(SyncExecutor.folderKey(path)) && isOnCard(path)
                    && !coverWasReplaced(path, entry)
            }
            .map(\.key)
            .sorted { SortKey.compare($0, $1) }
    }
}
