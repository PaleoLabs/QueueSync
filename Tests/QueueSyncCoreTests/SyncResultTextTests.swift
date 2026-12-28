//
//  SyncResultTextTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for how a sync's end is worded: the title the window and the
//  notification share (#282), the window's summary (#273, #281), the
//  notification's text (#302), and a full drive (#273).
//

import AVFoundation
import Foundation
import Testing
@testable import QueueSyncCore

@Suite("How a sync ended, in words")
struct SyncResultTextTests {

    private func report(_ change: (inout SyncReport) -> Void) -> SyncReport {
        var report = SyncReport()
        change(&report)
        return report
    }

    private func results(_ reports: SyncReport..., names: [String?] = [], cardOnly: Int = 0,
                         unread: [String] = []) -> DriveSyncResults {
        DriveSyncResults(drives: reports.enumerated().map { index, report in
            DriveSyncResult(volumeUUID: "\(index)", driveName: names.isEmpty ? nil : names[index], report: report,
                            cardOnlyCount: cardOnly, unreadSources: unread)
        })
    }

    // MARK: Titles

    @Test("Stopped only for a sync that stopped; some errors are problems (#282)")
    func titles() {
        #expect(report { _ in }.outcome.title == "Sync Complete")
        #expect(report { $0.errors = ["x"] }.outcome.title == "Sync Finished with Problems")
        #expect(report { $0.abortReason = "Full." }.outcome.title == "Sync Stopped")
        #expect(report { $0.abortReason = "Full."; $0.errors = ["x"] }.outcome.title == "Sync Stopped")
        #expect(report { $0.wasCancelled = true; $0.errors = ["x"] }.outcome.title == "Sync Cancelled")
        // Unplugged: the copy is canceled too, but nobody chose that.
        #expect(report { $0.wasCancelled = true; $0.abortReason = "Disconnected." }.outcome.title == "Sync Stopped")
        // Every drive together: as the one that didn't go through.
        #expect(results(report { $0.added = 1 }, report { $0.errors = ["x"] }).outcome == .problems)
        #expect(results(report { $0.added = 1 }, report { _ in }).outcome == .complete)
        #expect(DriveSyncResults().outcome == .complete)
    }

    // MARK: Summary

    @Test("Added and updated are counted apart, the same way for every kind (#281)")
    func addedAndUpdated() {
        let done = report {
            $0.added = 12; $0.updated = 1
            $0.coversWritten = 3; $0.coversUpdated = 1; $0.coversRemoved = 2
            $0.audiobooksCopied = 1; $0.audiobooksUpdated = 1
            $0.podcastEpisodesCopied = 3; $0.podcastEpisodesUpdated = 1
            $0.photosCopied = 2; $0.photosRemoved = 4
        }
        #expect(done.summary(profile: .q2Pod)
                == "12 songs added, 1 updated, 2 covers added, 1 updated, 2 removed, 1 audiobook updated, "
                + "2 podcast episodes added, 1 updated, 2 photos added, 4 removed · nothing copied")
        // The notification counts the same kinds together.
        let all = results(done)
        #expect(all.added == 16 && all.updated == 3)
    }

    @Test("A line can't end between a size's number and its unit (#381)")
    func sizeStaysTogether() {
        #expect(report { $0.added = 3; $0.bytesCopied = 7_000_000 }.summary(profile: .q2Pod)
                == "3 songs added · 7\u{00A0}MB copied")
    }

    @Test("Only covers removed isn't already up to date (#273)")
    func removedCovers() {
        #expect(report { $0.coversRemoved = 19 }.summary(profile: .q2Pod) == "19 covers removed · nothing copied")
        #expect(report { _ in }.summary(profile: .q2Pod) == "Already up to date")
        #expect(report { $0.abortReason = "x" }.summary(profile: .q2Pod) == "Nothing copied")
    }

    @Test("Playlists are counted once on a player that imports them, and as written on the others (#276)")
    func playlistsCountedOnce() throws {
        #expect(report { $0.added = 12; $0.playlistsWritten = 6; $0.playlistsToImport = 6 }.summary(profile: .q2Pod)
                == "12 songs added, 6 playlists ready to import on the Q2 · nothing copied")
        let rockbox = try #require(PlayerCatalog.builtIn.profile(player: "apple.ipod-video", firmware: .rockbox))
        #expect(report { $0.playlistsWritten = 6 }.summary(profile: rockbox) == "6 playlists written · nothing copied")
    }

    @Test("What can't be synced is said once, in one wording (#281)")
    func cantSync() {
        let done = report {
            $0.skipped = [makeCopyableTrack(id: "A", title: "A"), makeCopyableTrack(id: "B", title: "B")]
            $0.skippedAudiobooks = [Audiobook(id: "c", title: "Contact", author: nil, durationSeconds: 0, parts: [], availability: .available)]
            $0.skippedPodcastEpisodes = [PodcastEpisode(id: "e", showID: "s", showTitle: "Show", title: "Video", published: nil,
                                                        fileURL: URL(filePath: "/tmp/e.mp4"), fileSize: 1, kind: .video,
                                                        playState: .unplayed, isProtected: false)]
        }
        #expect(done.summary(profile: .q2Pod)
                == "2 songs, 1 audiobook and 1 podcast episode can't be synced · nothing copied")
        // A note under the summary says it already, for every kind (#344).
        #expect(done.summary(profile: .q2Pod, saysCantSync: false) == "Already up to date")
    }

    @Test("Deleted from the Mac during the sync: one wording for every kind, and still complete (#403)")
    func deletedDuringSync() {
        func text(_ change: (inout SyncReport) -> Void) -> String { report(change).summary(profile: .q2Pod) }
        #expect(text { $0.deletedSongs = 1 } == "1 song was no longer on your Mac · nothing copied")
        #expect(text { $0.deletedSongs = 3 } == "3 songs were no longer on your Mac · nothing copied")
        #expect(text { $0.deletedAudiobooks = 1 } == "1 audiobook was no longer on your Mac · nothing copied")
        #expect(text { $0.deletedAudiobooks = 3 } == "3 audiobooks were no longer on your Mac · nothing copied")
        #expect(text { $0.deletedPodcastEpisodes = 1 } == "1 podcast episode was no longer on your Mac · nothing copied")
        #expect(text { $0.deletedPodcastEpisodes = 3 } == "3 podcast episodes were no longer on your Mac · nothing copied")
        #expect(text { $0.deletedPhotos = 1 } == "1 photo was no longer on your Mac · nothing copied")
        #expect(text { $0.deletedPhotos = 3 } == "3 photos were no longer on your Mac · nothing copied")
        #expect(text { $0.deletedSongs = 1; $0.deletedPhotos = 1 }
                == "1 song and 1 photo were no longer on your Mac · nothing copied")
        let done = results(report { $0.podcastEpisodesCopied = 13; $0.deletedPodcastEpisodes = 3 })
        #expect(done.outcome == .complete && done.succeeded && done.leavesNothingToReview)
        #expect(SyncNotificationText.finished(done, on: "the card") == "Added 13, updated 0.")
    }

    // MARK: Notification

    @Test("A complete sync: the connection comes before the scripts (#302)")
    func completeNotification() {
        let done = results(report { $0.added = 3; $0.updated = 1; $0.removed = 2 })
        #expect(SyncNotificationText.finished(done, on: "the card", connection: "It stayed connected.",
                                              scripts: ["“A” failed.", "“B” failed."], nextSteps: true)
                == "Added 3, updated 1. Removed 2 no longer chosen. It stayed connected. “A” failed. “B” failed. Open QueueSync for next steps.")
        // How a countdown that ended another way reads (#300).
        #expect(SyncNotificationText.finished(done, on: "the card") == "Added 3, updated 1. Removed 2 no longer chosen.")
        let review = results(report { $0.added = 1 }, cardOnly: 2, unread: ["Photos couldn't be read."])
        #expect(SyncNotificationText.finished(review, on: "the Y2")
                == "Added 1, updated 0. The Y2 has 2 extra files; open QueueSync to review them. Photos couldn't be read.")
    }

    @Test("Problems say what was done; stopped says why; cancelled isn't said twice (#282)")
    func otherNotifications() {
        func text(_ results: DriveSyncResults) -> String {
            SyncNotificationText.finished(results, on: "the card", connection: "The card is still connected.", scripts: ["“A” failed."])
        }
        #expect(text(results(report { $0.audiobooksCopied = 2; $0.errors = ["x", "y"] }))
                == "Added 2, updated 0. 2 items had problems. The card is still connected. “A” failed.")
        #expect(text(results(report { $0.added = 2; $0.abortReason = "There isn't enough space on the card." }))
                == "There isn't enough space on the card. The card is still connected. “A” failed.")
        #expect(text(results(report { $0.added = 2; $0.wasCancelled = true }))
                == "Added 2, updated 0. The card is still connected. “A” failed.")
        #expect(text(results(report { $0.added = 2 }, report { $0.wasCancelled = true }, names: ["Built-in", "Card"]))
                == "Card: It was cancelled. Added 2, updated 0. The card is still connected. “A” failed.")
    }

    @Test("Up to date, with the connection before the scripts")
    func upToDateNotification() {
        #expect(SyncNotificationText.upToDate(connection: "Ejected.", scripts: ["“A” failed."])
                == "Nothing needed syncing. Ejected. “A” failed.")
        #expect(SyncNotificationText.upToDate(unreadSources: ["Photos couldn't be read."])
                == "Photos couldn't be read. Nothing else needed syncing.")
    }
}

@Suite("A full drive, in words")
struct OutOfSpaceTests {

    private let card = URL(filePath: "/Volumes/Q2", directoryHint: .isDirectory)
    private let noSpace = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))

    private func message(_ error: Error, cardFree: Int64 = 1_000, macFree: Int64 = 1_000_000_000) -> String {
        OutOfSpace.message(for: error, cardRoot: card, drive: "card") { $0 == card ? cardFree : macFree }
    }

    /// As macOS words it for each way of writing (seen on a full disk image).
    private func cocoa(path: String?) -> NSError {
        var info: [String: Any] = [NSUnderlyingErrorKey: noSpace]
        if let path { info[NSFilePathErrorKey] = path }
        return NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError, userInfo: info)
    }

    @Test("Every way of filling the card reads the same, and never names a temp file (#273)")
    func sameWords() {
        let plain = "There isn't enough space on the card."
        #expect(message(cocoa(path: "/Volumes/Q2/.queuesync/tmp/F65B4B42.part")) == plain)
        #expect(message(cocoa(path: nil)) == plain)
        #expect(message(noSpace) == plain)
        #expect(message(POSIXError(.ENOSPC)) == plain)
        #expect(message(ConversionError.outOfSpace) == plain)
        #expect(message(CardFileError.outOfSpace) == plain)
        #expect(message(NSError(domain: AVFoundationErrorDomain, code: AVError.Code.diskFull.rawValue)) == plain)
    }

    @Test("A full Mac isn't blamed on the card")
    func fullMac() {
        #expect(message(cocoa(path: "/Users/sam/Downloads/a.mp3")) == "There isn't enough space on your Mac.")
        #expect(message(cocoa(path: "/Volumes/Q2-64/a.mp3")) == "There isn't enough space on your Mac.")
        #expect(message(cocoa(path: nil), cardFree: 1_000_000_000, macFree: 1_000) == "There isn't enough space on your Mac.")
    }

    @Test("Other errors keep their own words")
    func otherErrors() {
        #expect(message(CardFileError.nameTaken) == CardFileError.nameTaken.localizedDescription)
        #expect(message(CocoaError(.fileNoSuchFile)) == CocoaError(.fileNoSuchFile).localizedDescription)
    }

    @Test("Converting onto a full drive is told apart, and still stops only that song")
    func converting() {
        let full = NSError(domain: AVFoundationErrorDomain, code: AVError.Code.diskFull.rawValue)
        #expect(ConversionError.writing(full, otherwise: "failed") == .outOfSpace)
        #expect(ConversionError.writing(nil, otherwise: "failed") == .writerFailed("failed"))
        #expect(SyncExecutor.isPerSongError(ConversionError.outOfSpace))
        #expect(SyncExecutor.isPerSongError(CardFileError.outOfSpace), "As when the file couldn't be created before")
        #expect(!SyncExecutor.isPerSongError(cocoa(path: nil)))
    }
}
