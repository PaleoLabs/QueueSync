//
//  SyncResultText.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  How a sync ended, in words: the title the result window and the
//  notification share, the window's summary line, and the notification's
//  text.
//
//  HOW IT FITS
//  `SyncResultView` and `AutoSyncController` show these; the words come
//  from here so they can be tested, and so both say the same.
//

import Foundation

/// How a sync ended.
enum SyncOutcome: Sendable, Equatable {
    /// Everything planned was done.
    case complete
    /// It ran to the end, but some items had errors (#282).
    case problems
    /// A serious problem stopped it.
    case stopped
    /// You stopped it.
    case cancelled

    /// The title of the result window and of the notification.
    var title: String {
        switch self {
        case .complete: "Sync Complete"
        case .problems: "Sync Finished with Problems"
        case .stopped: "Sync Stopped"
        case .cancelled: "Sync Cancelled"
        }
    }
}

extension SyncReport {

    /// How this drive's sync ended. A reason to stop goes first: unplugging
    /// a player cancels the copy too, but nobody chose that.
    var outcome: SyncOutcome {
        if abortReason != nil { return .stopped }
        if wasCancelled { return .cancelled }
        return errors.isEmpty ? .complete : .problems
    }

    /// The result window's summary, e.g. "12 songs added, 1 updated, 3
    /// podcast episodes added · 84.3 MB copied". Counts of zero are left
    /// out (#114).
    ///
    /// - Parameters:
    ///   - profile: The player, for its name and what its drive is called.
    ///   - saysCantSync: `false` when the window's notes already say what
    ///     can't be synced, for every kind (#281, #344).
    func summary(profile: DeviceProfile, saysCantSync: Bool = true) -> String {
        let player = profile.playerShortName
        let drive = PlayerWording.drive(profile)
        var parts = Self.counts("song", [(added, "added"), (updated, "updated"), (moved, "renamed"), (removed, "removed")])
        if adopted > 0 { parts.append("recorded \(adopted) already on the \(drive)") }
        if cardOnlyRemoved > 0 {
            // "3 card-only files deleted"; "3 files only on the built-in memory deleted".
            parts.append(profile.driveRole != .card
                         ? "\(pluralized(cardOnlyRemoved, "file")) only on the \(drive) deleted"
                         : "\(pluralized(cardOnlyRemoved, "card-only file")) deleted")
        }
        // Where playlists are imported, "ready to import" counts these too (#276).
        if playlistsWritten > 0, !profile.importsPlaylists { parts.append("\(pluralized(playlistsWritten, "playlist")) written") }
        if playlistsRemoved > 0 { parts.append("\(pluralized(playlistsRemoved, "playlist")) removed") }
        if playlistsToImport > 0 {
            parts.append("\(pluralized(playlistsToImport, "playlist")) ready to import on the \(player)")
        } else if playlistsTakenOut > 0 {
            parts.append("no playlists need importing")
        }
        if playlistsWaiting > 0 {
            parts.append("\(pluralized(playlistsWaiting, "playlist")) from an earlier sync still in the \(player)'s import folder")
        }
        parts += Self.counts("cover", [(coversWritten - coversUpdated, "added"), (coversUpdated, "updated"),
                                       (coversRemoved, "removed")])
        parts += Self.counts("audiobook", [(audiobooksCopied - audiobooksUpdated, "added"), (audiobooksUpdated, "updated"),
                                           (audiobooksRemoved, "removed")])
        parts += Self.counts("podcast episode", [(podcastEpisodesCopied - podcastEpisodesUpdated, "added"),
                                                 (podcastEpisodesUpdated, "updated"), (podcastEpisodesRemoved, "removed")])
        parts += Self.counts("photo", [(photosCopied - photosUpdated, "added"), (photosUpdated, "updated"),
                                       (photosRemoved, "removed")])
        parts += Self.counts("photo album", [(photoAlbumsRenamed, "renamed")])
        if photosNotRead > 0 {
            parts.append("\(pluralized(photosNotRead, "photo")) couldn't be read from Photos (tried again next sync)")
        }
        // Deleted while the sync ran (#403): one wording for every kind.
        let deleted = [(deletedSongs, "song"), (deletedAudiobooks, "audiobook"),
                       (deletedPodcastEpisodes, "podcast episode"), (deletedPhotos, "photo")]
        if let gone = Self.list(deleted) {
            parts.append("\(gone) \(deleted.reduce(0) { $0 + $1.0 } == 1 ? "was" : "were") no longer on your Mac")
        }
        // One wording for every kind; why is in Ready to Sync.
        if saysCantSync, let cantSync = Self.list([(skipped.count, "song"), (skippedAudiobooks.count, "audiobook"),
                                                   (skippedPodcastEpisodes.count, "podcast episode")]) { parts.append("\(cantSync) can't be synced") }
        if let cantPlay = Self.list([(unplayableSongs, "song"), (unplayableAudiobooks, "audiobook"),
                                     (unplayablePodcastEpisodes, "podcast episode")]) {
            parts.append("\(cantPlay) can't play on the \(player) (\(unplayableFormatNames.joined(separator: ", ")))")
        }
        let copied = bytesCopied == 0
            ? "nothing copied"
            : "\(fileSizeText(Int64(bytesCopied))) copied"
        // Said once, not "Nothing changed · nothing copied" (#241).
        if parts.isEmpty {
            if bytesCopied > 0 { return copied.prefix(1).uppercased() + copied.dropFirst() }
            return succeeded ? "Already up to date" : "Nothing copied"
        }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst() + " · \(copied)"
    }

    /// What was done to one kind. The first names it, the rest follow it:
    /// "12 songs added", "1 updated".
    private static func counts(_ noun: String, _ counts: [(count: Int, verb: String)]) -> [String] {
        counts.filter { $0.count > 0 }.enumerated().map { index, item in
            "\(index == 0 ? pluralized(item.count, noun) : item.count.formatted()) \(item.verb)"
        }
    }

    /// "3 songs and 1 audiobook", "3 songs, 1 audiobook and 2 podcast
    /// episodes", or `nil` if there are none.
    static func list(_ kinds: [(count: Int, noun: String)]) -> String? {
        let what = kinds.filter { $0.count > 0 }.map { pluralized($0.count, $0.noun) }
        guard let last = what.last else { return nil }
        return what.count == 1 ? last : what.dropLast().joined(separator: ", ") + " and " + last
    }
}

extension DriveSyncResults {

    /// How the sync of every drive ended: as the drive that stopped it did.
    var outcome: SyncOutcome { firstProblem?.report?.outcome ?? .complete }
}

/// An automatic sync's notification, in words. What became of the
/// connection always comes before the scripts' problems, which can be long
/// enough for macOS to cut off what follows (#302).
enum SyncNotificationText {

    /// A sync that did something, however it ended.
    ///
    /// - Parameters:
    ///   - results: What every drive's sync did.
    ///   - place: Where extra files are: "the card", or "the Y2" for a
    ///     player with several drives.
    ///   - connection: Whether the player was ejected or stayed connected,
    ///     and why, if there's anything to say.
    ///   - scripts: What went wrong with its scripts (#174).
    ///   - nextSteps: Ends by pointing at the steps in the window.
    static func finished(_ results: DriveSyncResults, on place: String, connection: String? = nil,
                         scripts: [String] = [], nextSteps: Bool = false) -> String {
        let done = ["Added \(results.added.formatted()), updated \(results.updated.formatted()).", results.removalLine]
        let ending = [connection] + scripts
        switch results.outcome {
        case .complete:
            return join(done + [results.cardOnlyNotificationLine(on: place)] + results.unreadSources + ending
                        + [nextSteps ? "Open QueueSync for next steps." : nil])
        case .problems:
            return join(done + [results.problemText] + ending)
        case .stopped:
            return join([results.problemText] + ending)
        case .cancelled:
            // The title says it was cancelled; only which drive is news.
            return join([results.firstProblem?.driveName == nil ? nil : results.problemText] + done + ending)
        }
    }

    /// Nothing needed syncing. With libraries that couldn't be read, it
    /// says which, and only that nothing else did (#267).
    static func upToDate(unreadSources: [String] = [], connection: String? = nil, scripts: [String] = []) -> String {
        join(unreadSources + [unreadSources.isEmpty ? "Nothing needed syncing." : "Nothing else needed syncing.", connection]
             + scripts)
    }

    /// The parts there are, a space between them.
    static func join(_ parts: [String?]) -> String {
        parts.compactMap { $0?.nonEmpty }.joined(separator: " ")
    }
}
