//
//  SpaceWhileCopying.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Works out whether each file fits on the card at the moment it's copied
//  (#369). An update is copied in full next to the old copy, which only goes
//  after that, so it can run out of room in a sync that fits once it's done.
//
//  HOW IT FITS
//  `SyncSafety` asks before a sync, `CardRepair` before making damaged files
//  again. Both get the same sums, in the order `SyncExecutor` copies: a
//  change to its "ORDER OF WORK" goes here too.
//
//  WHAT IT LEAVES OUT
//  Covers and playlists, which are small and have no size in the plan.
//

import Foundation

/// One file a sync copies, with what it takes and gives back.
struct CopyStep: Sendable, Hashable {
    let file: CardFileRef
    /// The song's, book's or episode's title; a photo's file name.
    let title: String
    let bytes: UInt64
    /// Size of the old copy, there until this one is copied; 0 for none.
    let replacedBytes: UInt64
}

/// A file that doesn't fit at the moment it's copied.
struct CopyShortage: Sendable, Hashable {
    let step: CopyStep
    /// How much more free space it needs then.
    let missingBytes: Int64
}

extension SyncPlan {

    /// Goes through the copies in the executor's order and finds those that
    /// don't fit when their turn comes.
    ///
    /// - Parameters:
    ///   - freeBytes: Free space when the first copy starts: after the
    ///     removals. All of it counts, also what's kept free after a sync.
    ///   - skippingThem: `true` if a file that doesn't fit isn't copied, so
    ///     the next ones have its space. `false` counts it as copied, so each
    ///     shortage is what the sync would need more from the start.
    func copyShortages(freeBytes: Int64, skippingThem: Bool = false) -> [CopyShortage] {
        var free = freeBytes
        var shortages: [CopyShortage] = []
        func copy(_ step: CopyStep) {
            let missing = Int64(step.bytes) - free
            if missing > 0 {
                shortages.append(CopyShortage(step: step, missingBytes: missing))
                if skippingThem { return }
            }
            free += Int64(step.replacedBytes) - Int64(step.bytes)
        }
        for song in copies {
            copy(CopyStep(file: .song(song.track.id), title: song.track.title, bytes: song.bytes,
                          replacedBytes: song.replacedSize))
        }
        // Old files of updated books that have another name now.
        free += audiobooks.replacedFiles.reduce(0) { $0 + Int64($1.cardSize) }
        for book in audiobooks.copies {
            copy(CopyStep(file: .audiobook(book.bookID, book.destination), title: book.bookTitle, bytes: book.sourceSize,
                          replacedBytes: book.replacedSize))
        }
        for episode in podcasts.copies {
            copy(CopyStep(file: .episode(episode.episodeID), title: episode.title, bytes: episode.sourceSize,
                          replacedBytes: episode.replacedSize))
        }
        for photo in photos.copies {
            copy(CopyStep(file: .photo(photo.key), title: (photo.destination as NSString).lastPathComponent,
                          bytes: photo.estimatedSize, replacedBytes: photo.replacedSize))
        }
        return shortages
    }
}
