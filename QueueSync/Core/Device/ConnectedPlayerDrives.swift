//
//  ConnectedPlayerDrives.swift
//  QueueSync › Core › Device
//
//  A connected player with more than one drive (docs/PLAYERS.md §7.1,
//  step 4): which mounted drives make up the player, the order its drives
//  are synced in, what a sync of every drive did, and what an eject that
//  failed for some drives says.
//
//  A player with one drive goes through the same code with one drive, so
//  it behaves exactly as before.
//

import Foundation

/// Which mounted drives make up the connected player.
enum ConnectedPlayerDrives {

    /// The volume UUIDs of the connected player's drives that are mounted,
    /// in the definition's drive order.
    ///
    /// - Parameters:
    ///   - device: A connected drive of the player (the one connected first).
    ///   - known: Every saved card.
    ///   - mountedUUIDs: The volume UUIDs mounted now.
    ///   - storage: The player's storage facts.
    /// - Returns: `device` and its mounted sibling drives, one per drive of
    ///   the definition (`device` takes its own drive; a drive set up twice
    ///   takes the first mounted copy). A player with one drive, or a card
    ///   in no player group, gives `device` alone.
    static func uuids(device: KnownDevice, known: [KnownDevice], mountedUUIDs: Set<String>,
                      storage: StorageFacts) -> [String] {
        guard storage.hasManyDrives else { return [device.volumeUUID] }
        let candidates = [device] + known.filter { device.isSiblingDrive(of: $0) && mountedUUIDs.contains($0.volumeUUID) }
        return storage.effectiveDrives.compactMap { drive in
            candidates.first { storage.drive($0.driveID).id == drive.id }?.volumeUUID
        }
    }
}

/// The order a sync goes through the player's connected drives: one after
/// another, in the definition's order. Drives are taken from what's
/// connected at each step, so a drive that mounts during the sync (they
/// mount a moment apart) is still synced, and one that goes away is skipped.
struct DriveSyncQueue: Equatable, Sendable {

    /// The drives finished (synced, up to date, or stopped), in order.
    private(set) var done: [String] = []

    /// The drive being synced now.
    private(set) var current: String?

    /// The next drive to sync, or `nil` when every connected drive is done.
    ///
    /// - Parameter connected: The connected drives' UUIDs, in order.
    func next(connected: [String]) -> String? {
        connected.first { !done.contains($0) && $0 != current }
    }

    /// Starts on a drive, finishing the one before.
    mutating func start(_ uuid: String) {
        finishCurrent()
        current = uuid
    }

    /// The drive being synced is done.
    mutating func finishCurrent() {
        if let current, !done.contains(current) { done.append(current) }
        current = nil
    }

    /// Where the sync is, for "Built-in (1 of 2)".
    ///
    /// - Parameter connected: The connected drives' UUIDs, in order.
    /// - Returns: The current drive's number and the number of drives, or
    ///   `nil` with no current drive.
    func position(connected: [String]) -> (number: Int, count: Int)? {
        guard current != nil else { return nil }
        let waiting = connected.filter { !done.contains($0) && $0 != current }.count
        return (done.count + 1, done.count + 1 + waiting)
    }
}

/// What a sync did to one drive.
struct DriveSyncResult: Sendable, Equatable {
    /// The drive's volume UUID.
    let volumeUUID: String
    /// The drive's name ("Built-in", "Card"), or `nil` for a player with
    /// one drive.
    let driveName: String?
    /// What was done, or `nil` if the drive was up to date and nothing
    /// was applied.
    let report: SyncReport?
    /// Files on the card that aren't in the library, to review.
    let cardOnlyCount: Int
    /// What Ready to Sync warned about that didn't stop the sync, one line
    /// each, for Sync Complete after a sync without it (#247): what's also
    /// chosen for another drive, photo limits, what can't be synced.
    var notes: [String] = []
    /// The sources this sync left out because they couldn't be read
    /// (`SyncPlan.unreadSources`): shown after every sync.
    var unreadSources: [String] = []

    /// "3 songs and 1 audiobook can't be synced. To see why, click Done,
    /// then Sync.", or `nil` if every chosen one can.
    ///
    /// - Parameters:
    ///   - songs: Chosen songs that can't be synced (cloud only, protected,
    ///     missing).
    ///   - audiobooks, podcastEpisodes: The same for those (#344).
    ///   - howToReview: What to click to see them (#247).
    static func cantSyncLine(songs: Int, audiobooks: Int, podcastEpisodes: Int, howToReview: String) -> String? {
        guard let what = SyncReport.list([(songs, "song"), (audiobooks, "audiobook"),
                                          (podcastEpisodes, "podcast episode")]) else { return nil }
        return "\(what) can't be synced. To see why, \(howToReview)."
    }
}

/// What a sync of every connected drive did, together.
struct DriveSyncResults: Sendable, Equatable {

    var drives: [DriveSyncResult] = []

    /// The reports of the drives something was applied to.
    var reports: [SyncReport] { drives.compactMap(\.report) }

    /// `true` if nothing was applied: every drive was up to date.
    var isUpToDate: Bool { reports.isEmpty }

    /// `true` if every drive applied went through without an error.
    var succeeded: Bool { reports.allSatisfy(\.succeeded) }

    /// `true` if the sync got to the end of every drive it started on: not
    /// cancelled or stopped. Songs that couldn't be copied don't count.
    var ranToEnd: Bool { !drives.isEmpty && reports.allSatisfy(\.ranToEnd) }

    /// Songs, audiobooks, episodes and photos added, and updated, on every
    /// drive: the kinds `removed` counts.
    var added: Int {
        reports.reduce(0) {
            $0 + $1.added + $1.audiobooksCopied - $1.audiobooksUpdated
                + $1.podcastEpisodesCopied - $1.podcastEpisodesUpdated + $1.photosCopied - $1.photosUpdated
        }
    }
    var updated: Int {
        reports.reduce(0) { $0 + $1.updated + $1.audiobooksUpdated + $1.podcastEpisodesUpdated + $1.photosUpdated }
    }

    /// Card-only files on every drive, before the sync.
    var cardOnlyCount: Int { drives.reduce(0) { $0 + $1.cardOnlyCount } }

    /// Songs, audiobook files, episodes and photos no longer chosen that
    /// were removed, on every drive.
    var removed: Int {
        reports.reduce(0) { $0 + $1.removed + $1.audiobooksRemoved + $1.podcastEpisodesRemoved + $1.photosRemoved }
    }

    /// Card-only files moved to the Mac, and deleted, on every drive.
    var cardOnlyMovedToMac: Int { reports.reduce(0) { $0 + $1.cardOnlyMovedToMac } }
    var cardOnlyRemoved: Int { reports.reduce(0) { $0 + $1.cardOnlyRemoved } }

    /// Every drive's unread sources, each said once.
    var unreadSources: [String] {
        drives.flatMap(\.unreadSources).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    /// `true` if nothing is left for the user to look at: no card-only files,
    /// and every library could be read (#267). Only then may an automatic
    /// sync eject the player (#105).
    var leavesNothingToReview: Bool { cardOnlyLeft == 0 && unreadSources.isEmpty }

    /// Every drive's notes, in order.
    var notes: [String] { drives.flatMap(\.notes) }

    /// Card-only files still on the player after the sync.
    var cardOnlyLeft: Int { max(0, cardOnlyCount - cardOnlyMovedToMac - cardOnlyRemoved) }

    /// Sync Complete's line after an automatic sync that left files to look
    /// at, e.g. "The card has 1 extra file. To review it, click Done, then
    /// Sync.", or `nil` if there are none (#226).
    ///
    /// "Extra", since some may be copies of songs that are in the library.
    ///
    /// - Parameters:
    ///   - place: Where they are: "the card", or "the Y2" for a player with
    ///     several drives.
    ///   - howToReview: What to click to see them, "click Done, then Sync"
    ///     (#247: it depends on how syncs offer Ready to Sync).
    func cardOnlyReviewLine(on place: String, howToReview: String = "click Done, then Sync") -> String? {
        extraFiles(on: place).map { "\($0). To review \(cardOnlyLeft == 1 ? "it" : "them"), \(howToReview)." }
    }

    /// The same for the notification: "The card has 1 extra file; open
    /// QueueSync to review it."
    func cardOnlyNotificationLine(on place: String) -> String? {
        extraFiles(on: place).map { "\($0); open QueueSync to review \(cardOnlyLeft == 1 ? "it" : "them")." }
    }

    /// "The card has 1 extra file", or `nil` if there are none.
    private func extraFiles(on place: String) -> String? {
        guard cardOnlyLeft > 0 else { return nil }
        return "\(place.prefix(1).uppercased() + place.dropFirst()) has \(pluralized(cardOnlyLeft, "extra file"))"
    }

    /// What an automatic sync removed for you, e.g. "Removed 12. Moved 3
    /// to your Mac.", or `nil` if nothing (#99).
    var removalLine: String? {
        var parts: [String] = []
        if removed > 0 { parts.append("Removed \(removed) no longer chosen.") }
        if cardOnlyMovedToMac > 0 { parts.append("Moved \(pluralized(cardOnlyMovedToMac, "file")) to your Mac.") }
        if cardOnlyRemoved > 0 { parts.append("Deleted \(pluralized(cardOnlyRemoved, "file")) not in your library.") }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// The first drive that didn't go through, if any.
    var firstProblem: DriveSyncResult? {
        drives.first { $0.report.map { !$0.succeeded } ?? false }
    }

    /// Why the sync stopped, or how many items had problems, in words,
    /// naming the drive when there are several ("Card: It was cancelled.").
    /// "Items": an error can be about anything a sync writes.
    var problemText: String? {
        guard let problem = firstProblem, let report = problem.report else { return nil }
        let reason = report.abortReason ?? (report.wasCancelled
            ? "It was cancelled."
            : report.errors.count == 1 ? "1 item had a problem." : "\(report.errors.count.formatted()) items had problems.")
        return problem.driveName.map { "\($0): \(reason)" } ?? reason
    }
}

/// What an eject that failed for some of the player's drives says.
enum DriveEjectFailure {

    /// The error message.
    ///
    /// - Parameters:
    ///   - failedNames: The drives that are still mounted ("Card"), or
    ///     their volume names for a player with one drive.
    ///   - driveCount: How many drives were being ejected.
    ///   - drive: With one drive, what it is, as `PlayerWording.drive`
    ///     says it ("card", "built-in memory").
    ///   - detail: The system's reason.
    static func message(failedNames: [String], driveCount: Int, drive: String = "card",
                        detail: String) -> String {
        let fix = "Close any windows or apps using it and try again. (\(detail))"
        guard driveCount > 1, !failedNames.isEmpty else {
            return "The \(drive) couldn't be ejected. " + fix
        }
        let names = failedNames.map { "“\($0)”" }.joined(separator: " and ")
        let what = failedNames.count == driveCount
            ? "\(names) couldn't be ejected."
            : "\(names) couldn't be ejected; the player's other drive was."
        return what + " " + fix
    }
}
