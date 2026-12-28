//
//  SyncExecutor.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Applies a confirmed `SyncPlan` to the card: removes, moves, adopts and
//  copies, reporting progress, honouring Cancel, keeping the manifest up
//  to date, and logging every change.
//
//  HOW IT FITS
//      SyncCoordinator (App) ──run──▶ SyncExecutor ──▶ CardFileSystem ──▶ PathGuard
//                                          │
//                                          └──▶ SyncLog, SyncManifest
//
//  ORDER OF WORK
//  1. Clear leftover temp files from any interrupted sync.
//  2. Removals first (to free space): files only on the card that you chose
//     to delete, then the songs, audiobooks, podcast episodes and photos no
//     longer synced (emptied folders go too). All of them before anything is
//     copied (#383). `SyncPlan.copyShortages` counts on this order, and on
//     that of the copies below (#369).
//  2b. Folders whose capitals changed in Music (`FolderRename`).
//  3. Adoptions (record identical files already on the card).
//  4. Moves (renames for retagged songs).
//  5. Copies (new and changed songs).
//  5b. Audiobooks (Q2 Pod): old files of updated books that have another name
//      now, adoptions, then copies.
//  5c. Podcasts (Q2 Pod): copies.
//  5d. Photos (Q2 Pod): each photo is read from the Photos library, made into a JPEG
//      (`PhotoImage`) and written. Last, albums' folders that follow a new
//      name (`PhotoAlbumRename`, #351), listed in the saved manifest first,
//      so a sync cut off can be put right.
//  6. Album covers: QueueSync's covers are removed if covers were turned
//     off, if their album has no artwork in Music anymore, or if their folder
//     has no songs left (so the folder can go);
//     then new covers are listed in the saved manifest, then written.
//  7. Playlists: forgotten entries, removals, then the final names (`PlaylistWriter.finalNames`),
//     which are listed in the saved manifest, then the files. If the sync is
//     cancelled or the card fills up, only those naming a song it renamed or
//     converted are written again (#299).
//  The manifest is saved every 30 seconds (10 after a converted song, which
//  takes time to make again) and at the end. New covers and
//  playlists are listed in it just before they're written, so after a crash
//  or a pulled card the next sync knows them as QueueSync's (#280). The save
//  at the end has only what was really written.
//
//  ERRORS
//  A problem with one song (e.g. an unreadable Mac file) is recorded and the
//  sync continues. Anything that suggests a wider problem (the path guard
//  refusing, the card filling up or disappearing) stops the sync at once.
//  A file that was deleted from the Mac since the sync was planned isn't a
//  problem: it's skipped and counted (`DeletedSources`, #403). What's on the
//  card stays as it is until the next sync reads the libraries again.
//

import Foundation

/// Live progress for the UI.
struct SyncProgress: Sendable, Equatable {
    var completedOperations = 0
    var totalOperations = 0
    /// The operations the progress line counts as items: songs, books,
    /// episodes and photos removed, renamed, recorded or copied, and files
    /// only on the card. Leaves out covers (named on their own, "then 3
    /// covers") and playlists, which come last, so the count matches the
    /// preview's (#115).
    var itemsTotal = 0
    /// Items done so far: `completedOperations`, as items all come first.
    var itemsDone: Int { min(completedOperations, itemsTotal) }
    var bytesCopied: UInt64 = 0
    var totalBytes: UInt64 = 0
    /// `true` when `totalBytes` includes photos, whose size is only known
    /// once each is made, so it's an estimate ("of about 67.3 MB").
    var totalBytesIsEstimate = false
    /// What's happening now, e.g. "Copying “Hello”".
    var currentItem = ""
    /// Album covers to write, and written (or skipped) so far.
    var coversTotal = 0
    var coversDone = 0
    /// `true` during the album-cover step, which has its own progress bar
    /// and time estimate (covers aren't counted in bytes).
    var isAddingCovers = false
    /// Files to remove before copying (card-only deletes, and songs,
    /// audiobooks, episodes and photos no longer synced), and removed (or
    /// skipped) so far.
    var removalsTotal = 0
    var removalsDone = 0
    /// `true` during the removal step, which, like covers, has its own
    /// progress bar and time estimate: removals copy no bytes (#62).
    var isRemoving = false
    /// Covers to remove (turned off, or their folder has no synced song,
    /// book or episode left), and removed (or skipped) so far. Their own
    /// step, with its own bar and count, so the window doesn't sit at a
    /// full bar while many go (#177).
    var coverRemovalsTotal = 0
    var coverRemovalsDone = 0
    var isRemovingCovers = false

    /// 0…1, weighted by bytes when there's copying to do. During the
    /// removal, cover-removal or album-cover step, how far through that step.
    var fractionComplete: Double {
        if isRemoving && removalsTotal > 0 { return min(1, Double(removalsDone) / Double(removalsTotal)) }
        if isRemovingCovers && coverRemovalsTotal > 0 {
            return min(1, Double(coverRemovalsDone) / Double(coverRemovalsTotal))
        }
        if isAddingCovers && coversTotal > 0 { return min(1, Double(coversDone) / Double(coversTotal)) }
        if totalBytes > 0 { return min(1, Double(bytesCopied) / Double(totalBytes)) }
        return totalOperations == 0 ? 1 : Double(completedOperations) / Double(totalOperations)
    }
}

/// What a finished (or stopped) sync did.
struct SyncReport: Sendable, Equatable {
    var added = 0
    var updated = 0
    var moved = 0
    var removed = 0
    var adopted = 0
    var cardOnlyRemoved = 0
    var playlistsWritten = 0
    var playlistsUnchanged = 0
    var playlistsRemoved = 0
    /// Playlists in the import folder for the Q2 to import after this sync,
    /// one written again because it was damaged included (#364).
    var playlistsToImport = 0
    /// Unchanged playlists taken out of the import folder (already imported).
    var playlistsTakenOut = 0
    /// Unchanged playlists from an earlier sync still in the import folder,
    /// as nobody said they were imported (#273).
    var playlistsWaiting = 0
    /// Covers written (added or updated), those of them that replaced an
    /// older one, and covers removed.
    var coversWritten = 0
    var coversUpdated = 0
    var coversRemoved = 0
    /// Of those, music album covers written or removed: only these change
    /// Cover Flow, so only these need it refreshed on the Q2 (#114). Book
    /// and show covers don't.
    var albumCoversChanged = 0
    /// Audiobooks copied (added or updated), those of them updated, and
    /// removed, counted by book.
    var audiobooksCopied = 0
    var audiobooksUpdated = 0
    var audiobooksRemoved = 0
    /// Chosen audiobooks that couldn't be copied (protected, not downloaded…).
    var skippedAudiobooks: [Audiobook] = []
    /// Podcast episodes copied (added or updated), those of them updated,
    /// and removed.
    var podcastEpisodesCopied = 0
    var podcastEpisodesUpdated = 0
    var podcastEpisodesRemoved = 0
    /// Episodes of chosen shows that couldn't be copied (video, protected).
    var skippedPodcastEpisodes: [PodcastEpisode] = []
    /// Photos written (added or updated), those of them updated, and removed.
    var photosCopied = 0
    var photosUpdated = 0
    var photosRemoved = 0
    /// Photo albums whose folder got a new name (#351).
    var photoAlbumsRenamed = 0
    /// Planned photos the Photos library couldn't supply (not downloaded from
    /// iCloud, say): left for the next sync, not errors.
    var photosNotRead = 0
    /// Planned items whose file was deleted from the Mac before its turn came
    /// (#403): skipped, not errors. A book counts once, whichever of its
    /// files is gone.
    var deletedSongs = 0
    var deletedAudiobooks = 0
    var deletedPodcastEpisodes = 0
    var deletedPhotos = 0
    /// Songs left out of playlists because they aren't on the card.
    var playlistSongsMissing = 0
    var skipped: [Track] = []
    /// Songs, audiobooks and podcast episodes left out because the player
    /// can't play their format, and those formats' names (e.g. "ALAC").
    var unplayableSongs = 0
    var unplayableAudiobooks = 0
    var unplayablePodcastEpisodes = 0
    var unplayableFormatNames: [String] = []
    /// Per-song problems, e.g. "Music/A/B/01 X.mp3: file couldn't be read".
    var errors: [String] = []
    /// Set if the whole sync was stopped by a serious problem.
    var abortReason: String?
    var wasCancelled = false
    var bytesCopied: UInt64 = 0
    var duration: Duration = .zero
    var logURL: URL?

    /// `true` only if everything planned was done without any error.
    var succeeded: Bool { errors.isEmpty && ranToEnd }

    /// `true` if the sync went through the whole plan: not stopped by a
    /// serious problem and not cancelled. Per-file errors don't count, so a
    /// first sync with one bad file still counts as the card's first sync.
    var ranToEnd: Bool { abortReason == nil && !wasCancelled }
}

/// The user's choices from the preview sheet.
struct SyncOptions: Sendable, Equatable {
    /// Apply the planned removals at all.
    var applyRemovals = false
    /// The user says they ran Import on the Q2 after the previous sync, so
    /// unchanged playlists can be taken out of the import folder. Off,
    /// they stay (QueueSync can't see whether an import happened).
    var playlistsWereImported = false
    /// A sync's starting choices: what QueueSync put there and you no
    /// longer sync is removed, as Finder does (#244). Plain `SyncOptions()`
    /// keeps removals off, for a card repair.
    static var removingWhatsNoLongerSynced: SyncOptions {
        var options = SyncOptions()
        options.applyRemovals = true
        return options
    }
    /// What to do with each card-only file (missing = leave). The preview
    /// derives it from `cardOnlyChoices` (`setCardOnlyChoices`).
    var cardOnlyActions: [CardPath: CardOnlyAction] = [:]
    /// The choices the preview shows: one per group, or per file.
    var cardOnlyChoices = CardOnlyChoices()

    /// Changes the card-only choices and recomputes `cardOnlyActions`.
    mutating func setCardOnlyChoices(_ choices: CardOnlyChoices, items: [CardOnlyItem]) {
        cardOnlyChoices = choices
        cardOnlyActions = choices.actions(for: items)
    }
}

/// Applies sync plans to the card.
struct SyncExecutor: Sendable {

    let fileSystem: CardFileSystem
    let deviceName: String
    /// Reads album artwork from the library. `nil` writes no covers.
    var artwork: (any AlbumArtworkProviding)?
    /// Reads photos from the Photos library. `nil` writes no photos (the
    /// planned ones count as not read).
    var photoRenderer: (any PhotoRendering)?
    /// Where logs go (tests pass a temp folder).
    var logsDirectory: URL = SyncLog.logsDirectory
    /// A player's drive's heading in the log ("Built-in (“WALKMAN”)"), or
    /// `nil` for a player with one drive (docs/PLAYERS.md §7.1).
    var logSection: String?
    /// The log of the sync of the player's drive before, to carry on in:
    /// one sync of every drive writes one log.
    var continuingLog: URL?

    /// Save the manifest at most this often during a sync.
    static let manifestSaveInterval: Duration = .seconds(30)
    /// The same once a converted song isn't in the saved manifest yet: it
    /// takes seconds to make again. Not after every song: on a big library
    /// the manifest came to half as many bytes as the music (#346).
    static let convertedSaveInterval: Duration = .seconds(10)

    /// Applies a plan.
    ///
    /// `@concurrent` runs this on a background thread; the long copy loop
    /// never blocks the UI. Cancel by cancelling the calling `Task`.
    ///
    /// - Parameters:
    ///   - plan: The plan the user confirmed.
    ///   - manifest: The card's current manifest.
    ///   - options: The user's choices about removals.
    ///   - onProgress: Called (from a background thread) with progress,
    ///     at most ~10 times a second.
    /// - Returns: A report of what happened.
    /// - Side effects: Changes files on the card (through the PathGuard),
    ///   saves the manifest on the card, writes a log on the Mac.
    @concurrent
    func run(plan: SyncPlan, manifest: SyncManifest, options: SyncOptions,
             onProgress: @escaping @Sendable (SyncProgress) -> Void) async -> SyncReport {
        // Keeps the Mac from going to sleep by itself, and macOS from slowing
        // QueueSync down in the background, until this returns, however the
        // sync ends (#153). The display may still sleep; closing a laptop's
        // lid still puts the Mac to sleep.
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated,
                                                             reason: "Syncing music to your player")
        defer { ProcessInfo.processInfo.endActivity(activity) }

        let clock = ContinuousClock()
        let started = clock.now
        let log: SyncLog
        if let continuingLog, let logSection {
            log = SyncLog(continuing: continuingLog, section: logSection)
        } else {
            log = SyncLog(title: "Sync", deviceName: deviceName, directory: logsDirectory)
            if let logSection { log.writeSection(logSection) }
        }
        let entriesBefore = manifest.entries
        var manifest = manifest
        var report = SyncReport(skippedAudiobooks: plan.audiobooks.skipped, skipped: plan.skipped,
                                logURL: log.fileURL)

        let removals = options.applyRemovals ? plan.removals : []
        // Books, podcast episodes and photos: only with the same choice as
        // songs. Replaced parts of wanted books always go, but later (5b).
        let audiobookRemovals = options.applyRemovals ? plan.audiobooks.bookRemovals : []
        let replacedBookFiles = plan.audiobooks.replacedFiles
        let podcastRemovals = options.applyRemovals ? plan.podcasts.removals : []
        let photoRemovals = options.applyRemovals ? plan.photos.removals : []
        report.skippedPodcastEpisodes = plan.podcasts.skipped
        report.unplayableSongs = plan.unplayable.count
        report.unplayableAudiobooks = plan.audiobooks.unplayable.count
        report.unplayablePodcastEpisodes = plan.podcasts.unplayable.count
        let cantPlay = plan.unplayable.map(\.why) + plan.audiobooks.unplayable.map(\.why)
            + plan.podcasts.unplayable.map(\.why)
        report.unplayableFormatNames = Array(Set(cantPlay.map(\.formatName))).sorted()
        log.describeUnplayable(plan)
        let cardOnlyRemovals = plan.cardOnly.filter { options.cardOnlyActions[$0.path] == .delete }

        let playlistPlan = plan.playlistPlan
        let removalsTotal = cardOnlyRemovals.count + removals.count + audiobookRemovals.count
            + podcastRemovals.count + photoRemovals.count
        let items = removalsTotal + plan.adoptions.count + plan.moves.count + plan.copies.count
            + replacedBookFiles.count + plan.audiobooks.copies.count + plan.podcasts.copies.count
            + plan.photos.copies.count + plan.photos.folderRenames.count
        var progress = SyncProgress(
            totalOperations: items
                + playlistPlan.writes.count + playlistPlan.leavingImport.count + playlistPlan.removals.count
                + plan.coverWrites.count
                + plan.coverRemovals.count,
            itemsTotal: items,
            totalBytes: plan.allBytesToCopy,
            totalBytesIsEstimate: !plan.photos.copies.isEmpty || plan.hasConversions,
            coversTotal: plan.coverWrites.count,
            removalsTotal: removalsTotal)
        var lastReport = clock.now
        /// Sends progress, throttled so the UI isn't flooded.
        func publish(force: Bool = false) {
            if force || clock.now - lastReport > .milliseconds(100) {
                lastReport = clock.now
                onProgress(progress)
            }
        }
        // Covers and playlists about to be written, listed in the manifest
        // saved on the card but never in `manifest` itself (#280): the checks
        // for whose file is at a path ask `manifest`, and the save at the end
        // leaves out whatever wasn't written. Each leaves here once tried.
        var upcomingCovers: [CardPath: SyncManifest.CoverEntry] = [:]
        var upcomingPlaylists: [PersistentID: CardPath] = [:]
        // Playlists that may be written again: any save before that leaves
        // out their stamp, or after a crash the new file would look like
        // someone else's change (#346).
        var restampedPlaylists = Set<PersistentID>()
        var hasUnsavedConversion = false
        var lastManifestSave = clock.now
        /// Saves the manifest during the sync, with what's about to be written.
        func saveManifest() throws {
            var saved = manifest
            if !upcomingCovers.isEmpty {
                // Each will be written after this save, and soon (`isAsWritten`).
                for path in upcomingCovers.keys { upcomingCovers[path]?.writtenAt = .now }
                saved.albumCovers = (saved.albumCovers ?? [:]).merging(upcomingCovers) { _, upcoming in upcoming }
            }
            saved.playlistFiles.merge(upcomingPlaylists) { _, upcoming in upcoming }
            for id in restampedPlaylists { saved.playlistStamps?[id] = nil }
            try saved.save(to: fileSystem)
            lastManifestSave = clock.now
            hasUnsavedConversion = false
        }
        /// Marks one operation done and saves the manifest every 30 seconds.
        /// (Every 25 songs rewrote a multi-megabyte manifest hundreds of
        /// times on a big sync.) It's always saved at the end too, however
        /// the sync ends; after a crash or unplugging, the next sync adopts
        /// songs copied since the last save instead of copying them again.
        func finishOperation() throws {
            progress.completedOperations += 1
            publish(force: true)
            let interval = hasUnsavedConversion ? Self.convertedSaveInterval : Self.manifestSaveInterval
            if clock.now - lastManifestSave >= interval { try saveManifest() }
        }

        // Photos, covers or playlists just written, whose `._` companions are
        // still there. Deleted after every 100, after each kind, and when the
        // sync stops: one by one is slow on a nearly full card (#287).
        var companions = CardFileSystem.CompanionBatch()

        /// Removes one file of a book, with its record.
        ///
        /// - Returns: `true` if it was the book's last one.
        func removeBookFile(_ removal: AudiobookRemoval) throws -> Bool {
            progress.currentItem = "Removing “\(removal.bookTitle)”"
            publish()
            do {
                try fileSystem.removeFile(removal.path)
                log.write("REMOVE AUDIOBOOK FILE  \(removal.path)")
                let key = CardLayout.caseKey(removal.path)
                manifest.audiobooks?[removal.bookID]?.files.removeAll { CardLayout.caseKey($0.path) == key }
                fileSystem.removeEmptyFolders(above: removal.path)
                guard manifest.audiobooks?[removal.bookID]?.files.isEmpty == true else { return false }
                manifest.audiobooks?[removal.bookID] = nil
                return true
            } catch let error where Self.isPerSongError(error) {
                record(error, path: removal.path, in: &report, log: log)
                return false
            }
        }

        // Noted now, to tell a deleted file from a disconnected drive (#403).
        let deletedSources = DeletedSources(noting: plan.copies.compactMap(\.track.fileURL)
                                            + plan.audiobooks.copies.map(\.source) + plan.podcasts.copies.map(\.source))
        /// Skips a file that's gone from the Mac: named in the log, and what's
        /// left of it taken out of the total, so the time remaining is right.
        ///
        /// - Parameter copied: How much of `bytes` was counted already.
        func skipDeleted(_ path: CardPath, bytes: UInt64, copied: UInt64 = 0, why: String = VerifySources.gone) {
            log.write("SKIP  \(path): \(why)")
            let left = bytes > copied ? bytes - copied : 0
            progress.totalBytes -= min(left, progress.totalBytes)
        }

        fileSystem.cleanTempFolder()
        // Paths (`caseKey`) this sync deleted, so songs given a " (2)" name
        // because of them get their plain name back (issue #61).
        var freedKeys = Set<String>()

        do {
            // 1. Card-only files the user chose to delete. With step 2, this
            //    is the removal step (own bar and estimate).
            progress.isRemoving = progress.removalsTotal > 0
            for item in cardOnlyRemovals {
                try Task.checkCancellation()
                progress.currentItem = "Removing “\(item.displayName)”"
                publish()
                do {
                    try fileSystem.removeFile(item.path, confirmedByUser: true)
                    report.cardOnlyRemoved += 1
                    log.write("DELETE (card-only)  \(item.path)")
                    freedKeys.insert(CardLayout.caseKey(item.path))
                    fileSystem.removeEmptyFolders(above: item.path)
                } catch let error where Self.isPerSongError(error) {
                    record(error, path: item.path, in: &report, log: log)
                }
                progress.removalsDone += 1
                try finishOperation()
            }

            // 2. Removals.
            for removal in removals {
                try Task.checkCancellation()
                progress.currentItem = "Removing “\(removal.entry.title)”"
                publish()
                do {
                    try fileSystem.removeFile(removal.entry.path)
                    report.removed += 1
                    log.write("REMOVE  \(removal.entry.path)")
                    manifest.entries[removal.trackID] = nil
                    freedKeys.insert(CardLayout.caseKey(removal.entry.path))
                    fileSystem.removeEmptyFolders(above: removal.entry.path)
                } catch let error where Self.isPerSongError(error) {
                    record(error, path: removal.entry.path, in: &report, log: log)
                }
                progress.removalsDone += 1
                try finishOperation()
            }
            for removal in audiobookRemovals {
                try Task.checkCancellation()
                if try removeBookFile(removal) { report.audiobooksRemoved += 1 }
                progress.removalsDone += 1
                try finishOperation()
            }
            for removal in podcastRemovals {
                try Task.checkCancellation()
                progress.currentItem = "Removing “\(removal.title)”"
                publish()
                do {
                    try fileSystem.removeFile(removal.path)
                    log.write("REMOVE PODCAST EPISODE  \(removal.path)")
                    manifest.podcasts?[removal.episodeID] = nil
                    report.podcastEpisodesRemoved += 1
                    fileSystem.removeEmptyFolders(above: removal.path)
                } catch let error where Self.isPerSongError(error) {
                    record(error, path: removal.path, in: &report, log: log)
                }
                progress.removalsDone += 1
                try finishOperation()
            }
            for removal in photoRemovals {
                try Task.checkCancellation()
                progress.currentItem = "Removing photos"
                publish()
                do {
                    try fileSystem.removeFile(removal.path)
                    fileSystem.removeAppleDoubleCompanion(of: removal.path)
                    log.write("REMOVE PHOTO  \(removal.path)")
                    manifest.photos?[removal.key] = nil
                    report.photosRemoved += 1
                    fileSystem.removeEmptyFolders(above: removal.path)
                } catch let error where Self.isPerSongError(error) {
                    record(error, path: removal.path, in: &report, log: log)
                }
                progress.removalsDone += 1
                try finishOperation()
            }
            if progress.isRemoving {
                progress.isRemoving = false
                publish(force: true)
            }
            for id in plan.forgottenEntries { manifest.entries[id] = nil }

            // 2b. Folders that get other capitals, before anything goes into
            // them. The record follows, and is saved at once: cut off here,
            // the next sync sees which playlists still name the old ones.
            var foldersNotRenamed: [String] = []
            for rename in plan.folderRenames where fileSystem.fileExists(at: rename.from) {
                try Task.checkCancellation()
                do {
                    try fileSystem.renameFolder(rename)
                    manifest.apply(rename)
                    log.write("RENAME FOLDER  \(rename.from)  →  \(rename.to)")
                } catch let error where Self.isPerSongError(error) {
                    foldersNotRenamed.append(CardLayout.caseKey(rename.to) + "/")
                    record(error, path: rename.from, in: &report, log: log)
                }
            }
            if plan.changesSongs { for (id, path) in plan.recordedSpellings { manifest.entries[id]?.path = path } }
            if !plan.folderRenames.isEmpty { try saveManifest() }

            // Plain names freed above. Checked on the card again right
            // before use: a copy replaces whatever is at its destination,
            // so a file still there (a delete that found nothing under that
            // spelling) keeps the song's " (2)" name.
            let reclaimed = plan.reclaimedNames(freed: freedKeys)
            func finalPath(_ id: PersistentID, planned: CardPath) -> CardPath {
                guard let plain = reclaimed[id] else { return planned }
                guard !fileSystem.fileExists(at: plain) else {
                    log.write("NAME KEPT  \(planned): a file is still at \(plain)")
                    return planned
                }
                return plain
            }

            // 3. Adoptions.
            for adoption in plan.adoptions {
                manifest.entries[adoption.track.id] = Self.entry(for: adoption.track, path: adoption.path,
                                                                 cardSize: adoption.size)
                report.adopted += 1
                log.write("ADOPT  \(adoption.path)")
                try finishOperation()
            }
            // Songs found to have artwork of their own (#111): not checked again.
            for id in plan.coverLeftOut { manifest.entries[id]?.coverLeftOut = true }

            // 4. Moves.
            for move in plan.moves {
                try Task.checkCancellation()
                progress.currentItem = "Renaming “\(move.track.title)”"
                publish()
                let to = finalPath(move.track.id, planned: move.to)
                // Only capitals, and its folder couldn't be renamed: reported
                // there, and tried again by the next sync.
                if move.isRespelling, foldersNotRenamed.contains(where: CardLayout.caseKey(to).hasPrefix) {
                    try finishOperation()
                    continue
                }
                do {
                    if move.isRespelling {
                        // The folders are done: only its own name is left.
                        try respellFile(like: move.from, to: to)
                    } else {
                        try fileSystem.move(move.from, to: to)
                    }
                    manifest.entries[move.track.id]?.path = to
                    if !move.isRespelling { fileSystem.removeEmptyFolders(above: move.from) }
                    report.moved += 1
                    log.write("MOVE  \(move.from)  →  \(to)")
                } catch let error where Self.isPerSongError(error) {
                    record(error, path: move.from, in: &report, log: log)
                }
                try finishOperation()
            }

            // 5. Copies.
            // The last album's cover JPEG: songs come album by album, so
            // one picture is made per album, and only one is kept.
            var lastCover: (key: String, jpeg: Data?)?
            for copy in plan.copies {
                try Task.checkCancellation()
                let verb = copy.conversion == nil ? "Copying" : "Converting"
                progress.currentItem = "\(verb) “\(copy.track.title)”"
                publish(force: true)
                guard let source = copy.track.fileURL else { continue }
                let destination = finalPath(copy.track.id, planned: copy.destination)
                if deletedSources.isDeleted(source) {
                    skipDeleted(destination, bytes: copy.bytes)
                    report.deletedSongs += 1
                    try finishOperation()
                    continue
                }
                let copiedBefore = progress.bytesCopied
                // An embedded cover (#111): the album's artwork as a JPEG.
                var coverJPEG: Data?
                if case .add(let cover) = copy.cover {
                    if let last = lastCover, last.key == cover.key {
                        coverJPEG = last.jpeg
                    } else {
                        coverJPEG = autoreleasepool {
                            artwork?.artworkData(for: cover.sourceTrackID)
                                .flatMap { CoverImage.makeJPEG(from: $0, maxPixels: cover.maximumPixels) }
                        }
                        lastCover = (cover.key, coverJPEG)
                    }
                }
                do {
                    try refuseIfEmpty(source)
                    let own = manifest.entries[copy.track.id]?.path
                    try refuseIfTaken(destination, own: own)
                    // A copy over a file keeps that file's capitals.
                    if copy.obsoletePath == nil, own != nil { try respellFile(like: copy.nameOnCard ?? destination, to: destination) }
                    let written: WrittenFile
                    var coverAdded = false
                    if let target = copy.conversion {
                        // Progress counts the estimated size as the song is made;
                        // the report counts what really landed on the card.
                        let estimate = copy.bytes
                        var counted: UInt64 = 0
                        coverAdded = coverJPEG != nil
                        // The library has no lyrics text: read it from the file (#196).
                        var tags = ConversionTags(copy.track)
                        tags.lyrics = await LyricsReader.lyrics(in: source)
                        // Work, ReplayGain, MusicBrainz IDs… aren't in the library either (#197).
                        tags.file = SourceTagReader.tags(in: source)
                        written = try await fileSystem.convertFromMac(source: source, to: destination, target: target,
                                                                      tags: tags,
                                                                      cover: coverJPEG) { fraction in
                            let now = UInt64(Double(estimate) * fraction)
                            if now > counted { progress.bytesCopied += now - counted; counted = now }
                            publish()
                        }
                        if estimate > counted { progress.bytesCopied += estimate - counted }
                        hasUnsavedConversion = true
                    } else {
                        let pieces = coverJPEG.flatMap { EmbeddedCoverWriter.pieces(for: source, jpeg: $0) }
                        coverAdded = pieces != nil
                        written = try fileSystem.copyFromMac(source: source, to: destination, pieces: pieces) { bytes in
                            progress.bytesCopied += UInt64(bytes)
                            publish()
                        }
                    }
                    let size = written.size
                    report.bytesCopied += size
                    var pictureUnreadable = false
                    if case .add = copy.cover, !coverAdded {
                        pictureUnreadable = coverJPEG == nil
                        log.write("NOTE  No cover added to \(destination)"
                                  + (pictureUnreadable ? ": its picture couldn't be read" : ""))
                    }
                    var entry = Self.entry(for: copy.track, path: destination, cardSize: size,
                                           conversion: copy.conversion)
                    entry.stamp = written.stamp
                    if let cover = copy.cover {
                        if coverAdded, let key = cover.addedKey {
                            entry.embeddedCover = key
                        } else {
                            EmbeddedCovers.recordMissing(on: &entry, pictureUnreadable: pictureUnreadable,
                                                         previous: manifest.entries[copy.track.id])
                        }
                    }
                    manifest.entries[copy.track.id] = entry
                    if let obsolete = copy.obsoletePath,
                       CardLayout.caseKey(obsolete) != CardLayout.caseKey(destination) {
                        try? fileSystem.removeFile(obsolete)
                        fileSystem.removeEmptyFolders(above: obsolete)
                    }
                    if copy.isAdd { report.added += 1 } else { report.updated += 1 }
                    let converted = copy.conversion.map { ", converted to \($0.displayName)" } ?? ""
                    let covered = coverAdded ? ", cover added" : ""
                    log.write("\(copy.isAdd ? "ADD" : "UPDATE")  \(destination)  (\(SyncLog.size(size))\(converted)\(covered))")
                } catch let error where Self.isPerSongError(error) {
                    if deletedSources.isDeleted(source) {
                        skipDeleted(destination, bytes: copy.bytes, copied: progress.bytesCopied - copiedBefore)
                        report.deletedSongs += 1
                    } else {
                        record(error, path: destination, in: &report, log: log)
                    }
                }
                try finishOperation()
            }
            // 5b. Audiobooks: old files of updated books that have another
            //     name now, adoptions, then copies. A book with a file
            //     that's gone from the Mac is skipped whole, old files
            //     included: half a book is no use (#403).
            var deletedBooks = Set(plan.audiobooks.copies.filter { deletedSources.isDeleted($0.source) }.map(\.bookID))
            for removal in replacedBookFiles {
                try Task.checkCancellation()
                if !deletedBooks.contains(removal.bookID) { _ = try removeBookFile(removal) }
                try finishOperation()
            }
            var books = manifest.audiobooks ?? [:]
            for id in plan.audiobooks.forgotten { books[id] = nil }
            for (id, adopted) in plan.audiobooks.adoptions {
                books[id] = adopted
                log.write("ADOPT AUDIOBOOK  \(adopted.folder)")
            }
            manifest.audiobooks = books
            var copiedBooks = Set<String>()
            for copy in plan.audiobooks.copies {
                try Task.checkCancellation()
                let isDeleted = deletedSources.isDeleted(copy.source)
                if isDeleted || deletedBooks.contains(copy.bookID) {
                    skipDeleted(copy.destination, bytes: copy.sourceSize,
                                why: isDeleted ? VerifySources.gone : "Another file of this book is no longer on your Mac")
                    deletedBooks.insert(copy.bookID)
                    try finishOperation()
                    continue
                }
                let copiedBefore = progress.bytesCopied
                progress.currentItem = "Copying “\(copy.bookTitle)”"
                publish(force: true)
                do {
                    try refuseIfEmpty(copy.source)
                    let key = CardLayout.caseKey(copy.destination)
                    try refuseIfTaken(copy.destination, own: books[copy.bookID]?.files
                        .first { CardLayout.caseKey($0.path) == key }?.path)
                    let written = try fileSystem.copyFromMac(source: copy.source, to: copy.destination) { bytes in
                        progress.bytesCopied += UInt64(bytes)
                        publish()
                    }
                    let size = written.size
                    report.bytesCopied += size
                    var book = books[copy.bookID]
                        ?? AudiobookRecord(folder: copy.folder, title: copy.bookTitle, files: [])
                    book.title = copy.bookTitle
                    book.files.removeAll { CardLayout.caseKey($0.path) == key }
                    book.files.append(AudiobookFileRecord(path: copy.destination, sourceSize: copy.sourceSize,
                                                          cardSize: size, syncedAt: .now, stamp: written.stamp))
                    books[copy.bookID] = book
                    manifest.audiobooks = books
                    copiedBooks.insert(copy.bookID)
                    log.write("\(copy.isAdd ? "ADD" : "UPDATE") AUDIOBOOK  \(copy.destination)  (\(SyncLog.size(size)))")
                } catch let error where Self.isPerSongError(error) {
                    if deletedSources.isDeleted(copy.source) {
                        skipDeleted(copy.destination, bytes: copy.sourceSize, copied: progress.bytesCopied - copiedBefore)
                        deletedBooks.insert(copy.bookID)
                    } else {
                        record(error, path: copy.destination, in: &report, log: log)
                    }
                }
                try finishOperation()
            }
            // One cut short isn't added or updated. The files it did get are
            // in the record, so the next sync completes or removes it.
            copiedBooks.subtract(deletedBooks)
            report.deletedAudiobooks = deletedBooks.count
            report.audiobooksCopied = copiedBooks.count
            report.audiobooksUpdated = copiedBooks.intersection(plan.audiobooks.updatedBookIDs).count

            // 5c. Podcasts: forgotten records, then copies. Only files
            //     recorded in the manifest are ever touched.
            var episodes = manifest.podcasts ?? [:]
            for id in plan.podcasts.forgotten { episodes[id] = nil }
            manifest.podcasts = episodes
            for copy in plan.podcasts.copies {
                try Task.checkCancellation()
                if deletedSources.isDeleted(copy.source) {
                    skipDeleted(copy.destination, bytes: copy.sourceSize)
                    report.deletedPodcastEpisodes += 1
                    try finishOperation()
                    continue
                }
                let copiedBefore = progress.bytesCopied
                progress.currentItem = "Copying “\(copy.title)”"
                publish(force: true)
                do {
                    try refuseIfEmpty(copy.source)
                    try refuseIfTaken(copy.destination, own: episodes[copy.episodeID]?.path)
                    let written = try fileSystem.copyFromMac(source: copy.source, to: copy.destination) { bytes in
                        progress.bytesCopied += UInt64(bytes)
                        publish()
                    }
                    let size = written.size
                    report.bytesCopied += size
                    episodes[copy.episodeID] = PodcastEpisodeRecord(
                        path: copy.destination, showID: copy.showID, showTitle: copy.showTitle, title: copy.title,
                        sourceSize: copy.sourceSize, cardSize: size, syncedAt: .now, stamp: written.stamp)
                    manifest.podcasts = episodes
                    report.podcastEpisodesCopied += 1
                    if !copy.isAdd { report.podcastEpisodesUpdated += 1 }
                    log.write("\(copy.isAdd ? "ADD" : "UPDATE") PODCAST EPISODE  \(copy.destination)  (\(SyncLog.size(size)))")
                } catch let error where Self.isPerSongError(error) {
                    if deletedSources.isDeleted(copy.source) {
                        skipDeleted(copy.destination, bytes: copy.sourceSize, copied: progress.bytesCopied - copiedBefore)
                        report.deletedPodcastEpisodes += 1
                    } else {
                        record(error, path: copy.destination, in: &report, log: log)
                    }
                }
                try finishOperation()
            }

            // 5d. Photos: forgotten records, then copies. Only files recorded
            //     in the manifest are ever replaced or removed; new photos
            //     were given free names when planned.
            var photos = manifest.photos ?? [:]
            for key in plan.photos.forgotten { photos[key] = nil }
            manifest.photos = photos
            for copy in plan.photos.copies {
                try Task.checkCancellation()
                progress.currentItem = "Copying photos"
                publish()
                // A pool per photo: the original, the decoded image and
                // the JPEG are freed as we go (thousands of photos).
                try autoreleasepool {
                    defer {
                        // The bar moves by the estimate the total was made of.
                        progress.bytesCopied += copy.estimatedSize
                    }
                    guard let box = fileSystem.pathGuard.profile.photos?.outputSize,
                          let content = photoRenderer?.content(for: copy.assetID, fitting: box),
                          let jpeg = PhotoImage.makeJPEG(from: content, fitting: box) else {
                        if photoRenderer?.isDeleted(copy.assetID) == true {
                            report.deletedPhotos += 1
                            log.write("SKIP  \(copy.destination): \(VerifySources.gone)")
                            try finishOperation()
                            return
                        }
                        report.photosNotRead += 1
                        log.write("NOTE  Photo not read from the Photos library, left for the next sync: \(copy.destination)")
                        try finishOperation()
                        return
                    }
                    do {
                        try refuseIfTaken(copy.destination, own: photos[copy.key]?.path)
                        let stamp = try fileSystem.writeAtomically(jpeg, to: copy.destination, leavingCompanion: true)
                        companions.add(copy.destination, on: fileSystem)
                        let size = UInt64(jpeg.count)
                        photos[copy.key] = PhotoRecord(path: copy.destination, assetID: copy.assetID,
                                                       albumID: copy.albumID, albumTitle: copy.albumTitle,
                                                       modified: copy.modified, fullResolution: false,
                                                       cardSize: size, syncedAt: .now, stamp: stamp)
                        manifest.photos = photos
                        report.photosCopied += 1
                        if !copy.isAdd { report.photosUpdated += 1 }
                        report.bytesCopied += size
                        log.write("\(copy.isAdd ? "ADD" : "UPDATE") PHOTO  \(copy.destination)  (\(SyncLog.size(size)))")
                    } catch let error where Self.isPerSongError(error) {
                        record(error, path: copy.destination, in: &report, log: log)
                    }
                    try finishOperation()
                }
            }
            companions.removeCompanions(on: fileSystem)

            // Album folders that follow a new name (#351), after the copies
            // into them. Gone if nothing could be copied into it.
            let albumRenames = plan.photos.folderRenames.filter { fileSystem.fileExists(at: $0.folder.from) }
            if !albumRenames.isEmpty {
                manifest.pendingFolderRenames = albumRenames.map(\.folder)
                try saveManifest()
            }
            for rename in plan.photos.folderRenames {
                try Task.checkCancellation()
                if albumRenames.contains(rename) {
                    progress.currentItem = "Renaming “\(rename.title)”"
                    publish(force: true)
                    do {
                        try fileSystem.renameFolder(rename.folder, allowingNewName: true)
                        manifest.apply(rename)
                        report.photoAlbumsRenamed += 1
                        log.write("RENAME FOLDER  \(rename.folder.from)  →  \(rename.folder.to)")
                    } catch let error where Self.isPerSongError(error) {
                        record(error, path: rename.folder.from, in: &report, log: log)
                    }
                }
                try finishOperation()
            }
            if !albumRenames.isEmpty {
                manifest.pendingFolderRenames = nil
                try saveManifest()
            }

            // 6. Covers (albums, books, shows). First remove QueueSync's
            //    covers from folders with no managed song, book or episode
            //    left (so the empty folder can go), then write the planned
            //    covers into folders that still hold one.
            let songFolders = Set(manifest.entries.values.map { Self.folderKey($0.path) })
                .union((manifest.audiobooks ?? [:]).values.map { CardLayout.caseKey($0.folder) })
                .union((manifest.podcasts ?? [:]).values.map { Self.folderKey($0.path) })
            // Looked up ignoring case: a folder's new capitals change the
            // record's paths, not the plan's (#289).
            let forgottenCovers = Set(plan.forgottenCovers.map(CardLayout.caseKey))
            manifest.albumCovers = manifest.albumCovers?.filter { !forgottenCovers.contains(CardLayout.caseKey($0.key)) }
            let recorded = Dictionary((manifest.albumCovers ?? [:]).keys.map { (CardLayout.caseKey($0), $0) },
                                      uniquingKeysWith: { first, _ in first })
            for cover in plan.coverWrites {
                guard let old = recorded[CardLayout.caseKey(cover.path)], old != cover.path else { continue }
                let entry = manifest.albumCovers?.removeValue(forKey: old)
                manifest.albumCovers?[cover.path] = entry
            }
            let withoutArtwork = Dictionary(plan.coversWithoutArtwork.map { (CardLayout.caseKey($0.key), $0.value) },
                                            uniquingKeysWith: { first, _ in first })
            let planned = Set(plan.coverRemovals.map(CardLayout.caseKey))
            let coversToRemove = (manifest.albumCovers ?? [:]).keys
                .filter { planned.contains(CardLayout.caseKey($0)) || !songFolders.contains(Self.folderKey($0)) }
                .sorted { SortKey.compare($0, $1) }
            progress.coverRemovalsTotal = coversToRemove.count
            progress.isRemovingCovers = !coversToRemove.isEmpty
            if progress.isRemovingCovers {
                progress.currentItem = "Removing covers…"
                publish(force: true)
            }
            for path in coversToRemove {
                try Task.checkCancellation()
                defer {
                    progress.coverRemovalsDone += 1
                    // Only planned removals are in the operation total.
                    if planned.contains(CardLayout.caseKey(path)) { try? finishOperation() } else { publish() }
                }
                // The user's picture took its place: it isn't QueueSync's
                // anymore, so the record of it goes, not the file (#350).
                if let entry = manifest.albumCovers?[path], fileSystem.coverWasReplaced(at: path, entry: entry) {
                    manifest.albumCovers?[path] = nil
                    log.write("COVER KEPT  \(path): another picture took its place")
                    continue
                }
                if let songs = withoutArtwork[CardLayout.caseKey(path)], songFolders.contains(Self.folderKey(path)),
                   !isStillWithoutArtwork(songs) {
                    log.write("COVER KEPT  \(path): its album has artwork after all")
                    continue
                }
                do {
                    let wasThere = fileSystem.fileExists(at: path)
                    try fileSystem.removeFile(path)
                    fileSystem.removeAppleDoubleCompanion(of: path)
                    manifest.albumCovers?[path] = nil
                    fileSystem.removeEmptyFolders(above: path)
                    // Already gone: only the record changes (#341).
                    guard wasThere else { continue }
                    report.coversRemoved += 1
                    if isAlbumCover(path) { report.albumCoversChanged += 1 }
                    log.write("REMOVE COVER  \(path)")
                } catch let error where Self.isPerSongError(error) {
                    record(error, path: path, in: &report, log: log)
                }
            }
            progress.isRemovingCovers = false
            // List the new covers before writing them. Not an update: listed
            // early, the old picture would look up to date. Nor one with a
            // file at its path: that's the user's, added since the preview.
            for cover in plan.coverWrites where !cover.isUpdate && songFolders.contains(Self.folderKey(cover.path)) {
                guard manifest.albumCovers?[cover.path]?.sourceKey != cover.sourceKey,
                      !fileSystem.fileExists(at: cover.path) else { continue }
                upcomingCovers[cover.path] = SyncManifest.CoverEntry(sourceKey: cover.sourceKey, writtenAt: .now,
                                                                          isUpcoming: true)
            }
            if !upcomingCovers.isEmpty { try saveManifest() }
            progress.isAddingCovers = !plan.coverWrites.isEmpty
            for cover in plan.coverWrites {
                try Task.checkCancellation()
                // A pool per cover: the artwork data, the decoded image
                // and the JPEG are freed as we go, not at the end of the
                // whole loop (thousands of albums would otherwise pile
                // up, as copying did before it got its own pools).
                // A book's picture is read from its file first (async).
                let inManagedFolder = songFolders.contains(Self.folderKey(cover.path))
                var embedded: Data?
                if inManagedFolder, case .embedded(let url) = cover.source {
                    embedded = await EmbeddedArtwork.data(in: url)
                }
                try autoreleasepool {
                if inManagedFolder, let image = Self.coverPicture(cover.source, embedded: embedded, artwork: artwork) {
                    progress.currentItem = "Adding cover for “\(cover.albumName)”"
                    publish()
                    if let pixels = fileSystem.pathGuard.profile.albumCovers?.maximumPixels,
                       let jpeg = CoverImage.makeJPEG(from: image, maxPixels: pixels) {
                        do {
                            // Only an update has a file to replace, if it's
                            // still QueueSync's (#350). With any other cover,
                            // a file here is the user's, added since the
                            // preview (#153). An old record of the path goes
                            // too, or their picture would count as
                            // QueueSync's from the next sync on.
                            let isTheirs = cover.isUpdate
                                ? manifest.albumCovers?[cover.path].map {
                                    fileSystem.coverWasReplaced(at: cover.path, entry: $0) } ?? false
                                : fileSystem.fileExists(at: cover.path)
                            if isTheirs {
                                let key = CardLayout.caseKey(cover.path)
                                manifest.albumCovers = manifest.albumCovers?.filter { CardLayout.caseKey($0.key) != key }
                                throw CardFileError.coverNameTaken
                            }
                            if cover.isUpdate, let old = manifest.albumCovers?[cover.path],
                               (try? Data(contentsOf: fileSystem.urlForReading(cover.path))) == jpeg {
                                // The same picture from another song: nothing
                                // to write, or to refresh on the player (#291).
                                manifest.albumCovers?[cover.path] = SyncManifest.CoverEntry(
                                    sourceKey: cover.sourceKey, writtenAt: old.writtenAt,
                                    stamp: self.stamp(of: jpeg, at: cover.path))
                                log.write("COVER UNCHANGED  \(cover.path)")
                            } else {
                                let stamp = try fileSystem.writeAtomically(jpeg, to: cover.path, leavingCompanion: true)
                                companions.add(cover.path, on: fileSystem)
                                if manifest.albumCovers == nil { manifest.albumCovers = [:] }
                                manifest.albumCovers?[cover.path] = SyncManifest.CoverEntry(sourceKey: cover.sourceKey,
                                                                                            writtenAt: .now, stamp: stamp)
                                report.coversWritten += 1
                                if cover.isUpdate { report.coversUpdated += 1 }
                                if isAlbumCover(cover.path) { report.albumCoversChanged += 1 }
                                log.write("COVER  \(cover.path)  (\(SyncLog.size(UInt64(jpeg.count))))")
                            }
                        } catch let error where Self.isPerSongError(error) {
                            record(error, path: cover.path, in: &report, log: log)
                        }
                    } else {
                        log.write("NOTE  No usable artwork for \(cover.albumName)")
                    }
                } else if inManagedFolder {
                    log.write("NOTE  No artwork found for \(cover.albumName)")
                }
                upcomingCovers[cover.path] = nil
                progress.coversDone += 1
                try finishOperation()
                }
            }
            companions.removeCompanions(on: fileSystem)
            progress.isAddingCovers = false

            // 7. Playlists, last, so they list exactly the songs now on the card.
            // One that's no longer synced also loses its fingerprint, so it
            // goes up for import again if it comes back (#332).
            for id in playlistPlan.forgotten {
                manifest.playlistFiles[id] = nil
                manifest.playlistDigests?[id] = nil
                manifest.playlistStamps?[id] = nil
            }
            var keepingOldName = Set<PersistentID>()
            for removal in playlistPlan.removals {
                try Task.checkCancellation()
                do {
                    try fileSystem.removeFile(removal.path)
                    manifest.playlistFiles[removal.playlistID] = nil
                    manifest.playlistDigests?[removal.playlistID] = nil
                    manifest.playlistStamps?[removal.playlistID] = nil
                    report.playlistsRemoved += 1
                    log.write("REMOVE PLAYLIST  \(removal.path)")
                } catch let error where Self.isPerSongError(error) {
                    if removal.reason == .renamed { keepingOldName.insert(removal.playlistID) }
                    record(error, path: removal.path, in: &report, log: log)
                }
                try finishOperation()
            }
            // Every name is final before the first playlist is written.
            let toWrite = playlistPlan.writes + playlistPlan.leavingImport
            let named = PlaylistWriter.finalNames(for: toWrite, manifest: manifest,
                                                  profile: fileSystem.pathGuard.profile,
                                                  keepingOldName: keepingOldName,
                                                  fileExists: fileSystem.fileExists(at:))
            for (before, after) in zip(toWrite, named) where before.path != after.path {
                log.write(keepingOldName.contains(after.id)
                          ? "NAME KEPT  \(after.path): it couldn't be deleted, so the playlist isn't renamed yet"
                          : "NAME KEPT  \(after.path): a file is still at \(before.path)")
            }
            // List the new and renamed ones before writing them. Only now:
            // before the removals, a renamed one's old file would be forgotten.
            for planned in named where manifest.playlistFiles[planned.playlist.id] != planned.path {
                upcomingPlaylists[planned.playlist.id] = planned.path
            }
            if manifest.playlistStamps == nil { manifest.playlistStamps = [:] }
            restampedPlaylists = Set(named.map(\.playlist.id)).filter { manifest.playlistStamps?[$0] != nil }
            if !upcomingPlaylists.isEmpty { try saveManifest() }
            for planned in named {
                try Task.checkCancellation()
                progress.currentItem = "Writing playlist “\(planned.playlist.name)”"
                publish(force: true)
                let rendered = PlaylistWriter.render(planned.playlist, entries: manifest.entries,
                                                     tracks: plan.tracksByID, profile: fileSystem.pathGuard.profile)
                report.playlistSongsMissing += rendered.missingCount
                do {
                    let existing = try? Data(contentsOf: fileSystem.urlForReading(planned.path))
                    let id = planned.playlist.id
                    // Counted only where the user imports playlists on the player.
                    let imports = fileSystem.pathGuard.profile.importsPlaylists
                    let upForImport = !playlistPlan.onlyChangedForImport
                        || PlaylistImportRule.needsImport(rendered.data,
                                                          previousDigest: PlaylistImportRule.knownDigest(
                                                            of: id, at: planned.path, in: manifest),
                                                          fileOnCard: existing, reimportAll: playlistPlan.reimportAll)
                    if manifest.playlistDigests == nil { manifest.playlistDigests = [:] }
                    if !upForImport, !options.playlistsWereImported, manifest.playlistFiles[id] == planned.path,
                       fileSystem.playlistIsDamaged(at: planned.path, stamp: manifest.playlistStamps?[id]) {
                        // Still waiting for import, but damaged: the same
                        // playlist again (#364). Counted as an updated one.
                        manifest.playlistStamps?[id] = try fileSystem.writeAtomically(rendered.data, to: planned.path,
                                                                                      leavingCompanion: true)
                        companions.add(planned.path, on: fileSystem)
                        report.playlistsWritten += 1
                        report.playlistsToImport += 1
                        manifest.playlistDigests?[id] = PlaylistImportRule.digest(rendered.data)
                        log.write("PLAYLIST  \(planned.path)  (\(rendered.songCount) songs, written again: the file was damaged)")
                    } else if !upForImport {
                        // Unchanged, and the user says they imported it after
                        // an earlier sync: take it out so the Q2's Import
                        // doesn't read it again. Without their word, leave it.
                        if options.playlistsWereImported, existing != nil, manifest.playlistFiles[id] == planned.path {
                            try fileSystem.removeFile(planned.path)
                            manifest.playlistStamps?[id] = nil
                            report.playlistsTakenOut += 1
                            log.write("TAKE OUT OF IMPORT  \(planned.path)  (unchanged, already imported)")
                        } else {
                            report.playlistsUnchanged += 1
                            if existing != nil { report.playlistsWaiting += 1 }
                        }
                        manifest.playlistDigests?[id] = PlaylistImportRule.digest(rendered.data)
                    } else if existing == rendered.data {
                        // Skip the write: the file already has exactly these bytes.
                        report.playlistsUnchanged += 1
                        if playlistPlan.onlyChangedForImport && imports { report.playlistsToImport += 1 }
                        manifest.playlistStamps?[id] = stamp(of: rendered.data, at: planned.path)
                        manifest.playlistDigests?[id] = PlaylistImportRule.digest(rendered.data)
                    } else {
                        try refuseIfTaken(planned.path, own: manifest.playlistFiles[id])
                        manifest.playlistStamps?[id] = try fileSystem.writeAtomically(rendered.data, to: planned.path,
                                                                                      leavingCompanion: true)
                        companions.add(planned.path, on: fileSystem)
                        report.playlistsWritten += 1
                        if imports { report.playlistsToImport += 1 }
                        manifest.playlistDigests?[id] = PlaylistImportRule.digest(rendered.data)
                        log.write("PLAYLIST  \(planned.path)  (\(rendered.songCount) songs"
                            + (rendered.missingCount > 0 ? ", \(rendered.missingCount) not on card)" : ")"))
                    }
                    manifest.playlistFiles[planned.playlist.id] = planned.path
                } catch let error where Self.isPerSongError(error) {
                    if keepingOldName.contains(planned.playlist.id) {
                        // Reported already, when it couldn't be deleted.
                        log.write("NOTE  \(planned.path) couldn't be written either: \(ErrorDetail.forLog(error))")
                    } else {
                        record(error, path: planned.path, in: &report, log: log)
                    }
                }
                upcomingPlaylists[planned.playlist.id] = nil
                restampedPlaylists.remove(planned.playlist.id)
                try finishOperation()
            }
            companions.removeCompanions(on: fileSystem)
        } catch is CancellationError {
            companions.removeCompanions(on: fileSystem)
            report.wasCancelled = true
            log.write("CANCELLED by the user.")
            rewritePlaylists(plan, entriesBefore: entriesBefore, manifest: &manifest, log: log)
        } catch {
            companions.removeCompanions(on: fileSystem)
            // Pulled mid-sync: say that, whatever failed first. The log
            // keeps the error itself.
            let pathGuard = fileSystem.pathGuard
            report.abortReason = pathGuard.isCardConnected ? message(for: error)
                : PathGuard.Violation.disconnected(drive: PlayerWording.drive(pathGuard.profile)).localizedDescription
            log.write("STOPPED  \(ErrorDetail.forLog(error))")
            if OutOfSpace.isCause(of: error) {
                rewritePlaylists(plan, entriesBefore: entriesBefore, manifest: &manifest, log: log)
            }
        }

        // Tidy up `._` files in the folders QueueSync uses: next to our files
        // and folders, next to ones copied in Finder, and ones left behind.
        // Each must prove it's macOS metadata (see `checkStrayAppleDouble`).
        let sweep = fileSystem.removeStrayAppleDoubleFiles()
        if sweep.removed > 0 {
            log.write("TIDY  Removed \(sweep.removed) macOS “._” files")
        }
        // Log the first few failures with their reason (not a sync error:
        // the songs themselves are fine).
        let failures = sweep.failures
        for reason in failures.prefix(3) { log.write("NOTE  Couldn't remove a “._” file: \(reason)") }
        if failures.count > 3 { log.write("NOTE  …and \(failures.count - 3) more “._” files") }

        // Always save the manifest, whatever happened above.
        do {
            try manifest.save(to: fileSystem)
        } catch {
            report.errors.append("Couldn't save QueueSync's record of the card: \(message(for: error))")
            log.write("ERROR  Manifest not saved: \(ErrorDetail.forLog(error))")
        }
        fileSystem.cleanTempFolder()

        report.duration = clock.now - started
        log.write(String(repeating: "-", count: 72))
        log.write("Added \(report.added), updated \(report.updated), moved \(report.moved), "
            + "removed \(report.removed), adopted \(report.adopted), "
            + "card-only deleted \(report.cardOnlyRemoved), "
            + "playlists written \(report.playlistsWritten) / unchanged \(report.playlistsUnchanged) / removed \(report.playlistsRemoved), "
            + "covers written \(report.coversWritten) / removed \(report.coversRemoved), "
            + (plan.photos.isEmpty ? "" : "photos written \(report.photosCopied) / removed \(report.photosRemoved)"
               + " / not read \(report.photosNotRead), ")
            + "deleted from the Mac \(report.deletedSongs + report.deletedAudiobooks + report.deletedPodcastEpisodes + report.deletedPhotos), "
            + "skipped \(report.skipped.count), can't play \(report.unplayableSongs), errors \(report.errors.count). "
            + "Copied \(SyncLog.size(report.bytesCopied)) in \(report.duration.formatted(.units(allowed: [.minutes, .seconds])))")
        onProgress(progress)
        return report
    }

    // MARK: - Helpers

    /// After a sync that was cancelled, or stopped by a full card: writes the
    /// playlists again that name a song it renamed, moved or converted, or the
    /// player couldn't find that song from them until the next sync (#299).
    /// Only changes the log: the report says how the sync itself ended.
    ///
    /// The next sync still puts them up for import: their fingerprint stays
    /// that of what was put up last. Without one, the file as it was counts.
    private func rewritePlaylists(_ plan: SyncPlan, entriesBefore: [PersistentID: SyncManifest.Entry],
                                  manifest: inout SyncManifest, log: SyncLog) {
        guard fileSystem.pathGuard.isCardConnected else { return }
        var companions = CardFileSystem.CompanionBatch()
        defer { companions.removeCompanions(on: fileSystem) }
        for (playlist, path) in PlaylistWriter.namingChangedSongs(in: plan.playlistPlan, before: entriesBefore,
                                                                  manifest: manifest) {
            guard let existing = try? Data(contentsOf: fileSystem.urlForReading(path)) else { continue }
            let rendered = PlaylistWriter.render(playlist, entries: manifest.entries, tracks: plan.tracksByID,
                                                 profile: fileSystem.pathGuard.profile)
            guard rendered.data != existing else { continue }
            do {
                let stamp = try fileSystem.writeAtomically(rendered.data, to: path, leavingCompanion: true)
                companions.add(path, on: fileSystem)
                manifest.playlistStamps = manifest.playlistStamps ?? [:]
                manifest.playlistStamps?[playlist.id] = stamp
                if manifest.playlistDigests?[playlist.id] == nil {
                    manifest.playlistDigests = manifest.playlistDigests ?? [:]
                    manifest.playlistDigests?[playlist.id] = PlaylistImportRule.digest(existing)
                }
                log.write("PLAYLIST  \(path)  (it names songs that were renamed or converted)")
            } catch {
                log.write("NOTE  \(path) still names songs by their old names: \(ErrorDetail.forLog(error))")
            }
        }
    }

    /// The stamp of a file already on the card, just read and found to hold
    /// exactly `data`.
    private func stamp(of data: Data, at path: CardPath) -> CardStamp? {
        CardStamp.date(of: fileSystem.urlForReading(path)).map { CardStamp(sha: FileHasher.sha(of: data), date: $0) }
    }

    /// Gives a song's file on the card the capitals of `destination`, whose
    /// folders have theirs already. Nothing to do if its name has them.
    ///
    /// - Parameter path: Its path as it's spelled on the card.
    private func respellFile(like path: CardPath, to destination: CardPath) throws {
        let name = (path as NSString).lastPathComponent
        guard name != (destination as NSString).lastPathComponent else { return }
        let current = "\((destination as NSString).deletingLastPathComponent)/\(name)"
        guard fileSystem.fileExists(at: current) else { return }
        try fileSystem.move(current, to: destination)
    }

    /// Refuses a copy onto a file that isn't QueueSync's. The planner only
    /// gives names that were free, but someone may have copied a file there
    /// since (in Finder, with the preview open), and a copy replaces
    /// whatever has its name (#153). Runs after this sync's deletions, so a
    /// name they freed (#61) is free here too. Playlists have had their
    /// final names by now (`PlaylistWriter.finalNames`), so for them this
    /// only catches a file added while the playlists are being written.
    ///
    /// - Parameter own: Where QueueSync's record has this same item now.
    ///   That copy is the one being replaced, so it's fine.
    /// - Throws: `CardFileError.nameTaken`, which skips this item only.
    private func refuseIfTaken(_ destination: CardPath, own: CardPath?) throws {
        if let own, CardLayout.caseKey(own) == CardLayout.caseKey(destination) { return }
        if fileSystem.fileExists(at: destination) { throw CardFileError.nameTaken }
    }

    /// Stops one copy whose file on the Mac became empty (0 bytes) after the
    /// sync was planned, so it never replaces the good copy (#283). A file
    /// that's gone was skipped before this (`DeletedSources`), or is left to
    /// the copy itself to report.
    private func refuseIfEmpty(_ source: URL) throws {
        if SongFileFacts(of: source)?.size == 0 { throw CardFileError.sourceEmpty }
    }

    /// Asks Music once more whether an album's songs have artwork, right
    /// before its cover goes (#340). A library that doesn't open, or doesn't
    /// know a song, is no answer, and the cover stays (#353).
    private func isStillWithoutArtwork(_ songs: [PersistentID]) -> Bool {
        guard let artwork else { return false }
        return songs.allSatisfy { id in autoreleasepool { artwork.artwork(for: id) == .none } }
    }

    /// `true` for a music album's cover, `false` for a book's or a show's
    /// (in one of the profile's content folders).
    private func isAlbumCover(_ path: CardPath) -> Bool {
        let top = CardLayout.caseKey(String(path.split(separator: "/").first ?? ""))
        return !fileSystem.pathGuard.profile.contentFolderRules.contains { CardLayout.caseKey($0.folderName) == top }
    }

    /// The album folder of a card path, as a case-insensitive key.
    static func folderKey(_ path: CardPath) -> String {
        CardLayout.caseKey((path as NSString).deletingLastPathComponent)
    }

    /// A cover's picture: a song's artwork from Apple Music, a book's
    /// picture already read from its file, or a show's cached image file.
    /// Reading only.
    static func coverPicture(_ source: CoverSource, embedded: Data?,
                             artwork: (any AlbumArtworkProviding)?) -> Data? {
        switch source {
        case .track(let id): return artwork?.artworkData(for: id)
        case .embedded: return embedded
        case .imageFile(let url): return try? Data(contentsOf: url)
        }
    }

    /// A new manifest entry for a copied or adopted track.
    static func entry(for track: Track, path: CardPath, cardSize: UInt64,
                      conversion: ConversionTarget? = nil) -> SyncManifest.Entry {
        SyncManifest.Entry(path: path, sourceSize: track.fileSize, sourceModified: track.modifiedDate,
                           cardSize: cardSize, syncedAt: .now, title: track.title,
                           artist: track.artist, album: track.album,
                           outputFormat: conversion?.format, outputBitrate: conversion?.bitrate,
                           outputLimits: conversion?.limits)
    }

    /// `true` for errors that affect one song only; `false` for errors
    /// that must stop the whole sync.
    static func isPerSongError(_ error: Error) -> Bool {
        if error is CancellationError || error is PathGuard.Violation { return false }
        if let posix = error as? POSIXError, [.ENOSPC, .ENXIO, .ENODEV, .EROFS, .EIO].contains(posix.code) {
            return false
        }
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileWriteOutOfSpaceError { return false }
        if nsError.domain == NSPOSIXErrorDomain,
           [Int(ENOSPC), Int(ENXIO), Int(ENODEV), Int(EROFS), Int(EIO)].contains(nsError.code) {
            return false
        }
        return true
    }

    /// An error in words for the report: a full drive always reads the same,
    /// and so does a file too big for the card's format.
    private func message(for error: Error) -> String {
        let pathGuard = fileSystem.pathGuard
        // Over the format's limit after all: its size was an estimate, or it
        // grew since the plan (#278).
        if ErrorDetail.isFileTooBig(error) { return FileSizeLimit.fat(on: PlayerWording.drive(pathGuard.profile)).reason + "." }
        return OutOfSpace.message(for: error, cardRoot: pathGuard.cardRoot, drive: PlayerWording.drive(pathGuard.profile))
    }

    /// Records a per-song error in the report and log. The log line adds the
    /// error's domain, code and underlying POSIX error (`ErrorDetail`), so
    /// it says why; the report keeps the plain description (`message(for:)`).
    private func record(_ error: Error, path: CardPath, in report: inout SyncReport, log: SyncLog) {
        report.errors.append("\(path): \(message(for: error))")
        log.write("ERROR  \(path): \(ErrorDetail.forLog(error))")
    }
}
