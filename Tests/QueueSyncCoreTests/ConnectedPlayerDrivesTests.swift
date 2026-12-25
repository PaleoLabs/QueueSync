//
//  ConnectedPlayerDrivesTests.swift
//  QueueSyncCoreTests
//
//  A connected player with more than one drive (docs/PLAYERS.md §7.1,
//  step 4): which drives make up the player, the sync order, what a sync
//  of every drive did, the shared log, and the eject message.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A connected player's drives")
struct ConnectedPlayerDrivesTests {

    private let storage = DriveTests.twoDrives.storage

    private func card(_ uuid: String, drive: DriveID? = nil, group: UUID? = nil,
                      player: PlayerID = .shanlingQ2) -> KnownDevice {
        var device = KnownDevice(volumeUUID: uuid, name: "Vol-\(uuid)", playerID: player, firmwareID: .q2Pod,
                                 bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        device.driveID = drive
        device.playerGroupID = group
        return device
    }

    // MARK: Which drives

    @Test("A player with one drive is that drive alone")
    func oneDrive() {
        let uuids = ConnectedPlayerDrives.uuids(device: card("A"), known: [card("A"), card("B")],
                                                mountedUUIDs: ["A", "B"],
                                                storage: BuiltInPlayers.shanlingQ2.storage)
        #expect(uuids == ["A"])
    }

    @Test("Mounted siblings join, in the definition's order")
    func siblingsJoin() {
        let group = UUID()
        let cardDrive = card("A", drive: .card, group: group)
        let builtIn = card("B", drive: "internal", group: group)
        let uuids = ConnectedPlayerDrives.uuids(device: cardDrive, known: [cardDrive, builtIn],
                                                mountedUUIDs: ["A", "B"], storage: storage)
        #expect(uuids == ["B", "A"])
    }

    @Test("A sibling that isn't mounted, another player's drive, or a drive with no group stays out")
    func onlyMountedSiblings() {
        let group = UUID()
        let cardDrive = card("A", drive: .card, group: group)
        let away = card("B", drive: "internal", group: group)
        let other = card("C", drive: "internal", group: group, player: .hibyR1)
        let ungrouped = card("D", drive: "internal")
        let uuids = ConnectedPlayerDrives.uuids(device: cardDrive, known: [cardDrive, away, other, ungrouped],
                                                mountedUUIDs: ["A", "C", "D"], storage: storage)
        #expect(uuids == ["A"])
    }

    @Test("The connected drive keeps its place; a second copy of the same drive stays out")
    func oneCopyPerDrive() {
        let group = UUID()
        let cardDrive = card("A", drive: .card, group: group)
        let oldCard = card("B", drive: .card, group: group)
        let uuids = ConnectedPlayerDrives.uuids(device: cardDrive, known: [oldCard, cardDrive],
                                                mountedUUIDs: ["A", "B"], storage: storage)
        #expect(uuids == ["A"])
    }

    // MARK: Sync order

    @Test("Drives are synced one after another, each once")
    func queueOrder() {
        var queue = DriveSyncQueue()
        #expect(queue.position(connected: ["B", "A"]) == nil)
        #expect(queue.next(connected: ["B", "A"]) == "B")
        queue.start("B")
        #expect(queue.position(connected: ["B", "A"])! == (1, 2))
        #expect(queue.next(connected: ["B", "A"]) == "A")
        queue.start("A")
        #expect(queue.position(connected: ["B", "A"])! == (2, 2))
        #expect(queue.next(connected: ["B", "A"]) == nil)
        queue.finishCurrent()
        #expect(queue.done == ["B", "A"])
        #expect(queue.next(connected: ["B", "A"]) == nil)
    }

    @Test("A drive mounted during the sync is synced too; one that went away is skipped")
    func queueFollowsConnectedDrives() {
        var queue = DriveSyncQueue()
        queue.start("A")
        #expect(queue.position(connected: ["A"])! == (1, 1))
        // The built-in drive mounts a moment later.
        #expect(queue.position(connected: ["B", "A"])! == (1, 2))
        #expect(queue.next(connected: ["B", "A"]) == "B")
        // ...and goes again before its turn.
        #expect(queue.next(connected: ["A"]) == nil)
    }

    // MARK: Results

    private func report(added: Int = 0, updated: Int = 0, errors: [String] = [],
                        cancelled: Bool = false) -> SyncReport {
        var report = SyncReport()
        report.added = added
        report.updated = updated
        report.errors = errors
        report.wasCancelled = cancelled
        return report
    }

    @Test("Every drive up to date is up to date")
    func allUpToDate() {
        let results = DriveSyncResults(drives: [
            DriveSyncResult(volumeUUID: "B", driveName: "Built-in", report: nil, cardOnlyCount: 0),
            DriveSyncResult(volumeUUID: "A", driveName: "Card", report: nil, cardOnlyCount: 0),
        ])
        #expect(results.isUpToDate)
        #expect(results.succeeded)
        #expect(results.problemText == nil)
    }

    @Test("Counts add up over the drives; a drive up to date doesn't count")
    func countsAddUp() {
        let results = DriveSyncResults(drives: [
            DriveSyncResult(volumeUUID: "B", driveName: "Built-in", report: report(added: 3, updated: 1), cardOnlyCount: 2),
            DriveSyncResult(volumeUUID: "C", driveName: nil, report: nil, cardOnlyCount: 0),
            DriveSyncResult(volumeUUID: "A", driveName: "Card", report: report(added: 4), cardOnlyCount: 1),
        ])
        #expect(!results.isUpToDate)
        #expect(results.succeeded)
        #expect(results.added == 7)
        #expect(results.updated == 1)
        #expect(results.cardOnlyCount == 3)
    }

    @Test("An unread library or an extra file leaves something to review, so auto-sync doesn't eject (#267)")
    func leavesNothingToReview() {
        func results(cardOnly: Int = 0, unread: [String] = []) -> DriveSyncResults {
            DriveSyncResults(drives: [
                DriveSyncResult(volumeUUID: "B", driveName: "Built-in", report: report(added: 1), cardOnlyCount: 0),
                DriveSyncResult(volumeUUID: "A", driveName: "Card", report: nil, cardOnlyCount: cardOnly,
                                unreadSources: unread),
            ])
        }
        #expect(results().leavesNothingToReview)
        #expect(!results(cardOnly: 1).leavesNothingToReview)
        #expect(!results(unread: ["Podcasts couldn't be read."]).leavesNothingToReview)
    }

    @Test("What can't be synced gets one line on Sync Complete, every kind in it (#247, #344)")
    func cantSyncLine() {
        func line(_ songs: Int, _ audiobooks: Int, _ episodes: Int) -> String? {
            DriveSyncResult.cantSyncLine(songs: songs, audiobooks: audiobooks, podcastEpisodes: episodes,
                                         howToReview: "click Done, then Sync")
        }
        #expect(line(3, 1, 0) == "3 songs and 1 audiobook can't be synced. To see why, click Done, then Sync.")
        #expect(line(1, 0, 0) == "1 song can't be synced. To see why, click Done, then Sync.")
        #expect(line(0, 2, 1) == "2 audiobooks and 1 podcast episode can't be synced. To see why, click Done, then Sync.")
        #expect(line(3, 1, 2) == "3 songs, 1 audiobook and 2 podcast episodes can't be synced. To see why, click Done, then Sync.")
        #expect(line(0, 0, 0) == nil)
    }

    @Test("Every drive's notes, in order (#247)")
    func notesInOrder() {
        let results = DriveSyncResults(drives: [
            DriveSyncResult(volumeUUID: "B", driveName: "Built-in", report: report(added: 1), cardOnlyCount: 0,
                            notes: ["Also on Card: 1 album (3 songs). The Y2 will list them twice."]),
            DriveSyncResult(volumeUUID: "A", driveName: "Card", report: nil, cardOnlyCount: 0),
            DriveSyncResult(volumeUUID: "C", driveName: "Card 2", report: report(added: 1), cardOnlyCount: 0,
                            notes: ["Card 2: 1 song can't be synced. To see why, click Done, then Sync."]),
        ])
        #expect(results.notes == ["Also on Card: 1 album (3 songs). The Y2 will list them twice.",
                                  "Card 2: 1 song can't be synced. To see why, click Done, then Sync."])
    }

    @Test("Photo limits, one line each, from the player's numbers (#247)")
    func photoLimitLines() {
        var photos = PhotoPlan()
        #expect(photos.limitLines(profile: .q2Pod).isEmpty)
        photos.overLimit = [PhotoLimitWarning(albumTitle: "Holiday", count: 812),
                            PhotoLimitWarning(albumTitle: nil, count: 1200)]
        photos.tooManyAlbums = 250
        #expect(photos.limitLines(profile: .q2Pod) == [
            "“Holiday” has 812 photos: the Q2 shows only the first 500. All are copied.",
            "All Photos has 1,200 photos: the Q2 shows only the first 500. All are copied.",
            "250 albums: the Q2 lists only the first 200.",
        ])
    }

    @Test("Files left to review get a line; moved or deleted ones don't count (#226)")
    func cardOnlyReviewLine() {
        func results(_ counts: [Int], moved: Int = 0, removed: Int = 0) -> DriveSyncResults {
            DriveSyncResults(drives: counts.enumerated().map { index, count in
                var done = report(added: 1)
                if index == 0 {
                    done.cardOnlyMovedToMac = moved
                    done.cardOnlyRemoved = removed
                }
                return DriveSyncResult(volumeUUID: "\(index)", driveName: nil, report: done, cardOnlyCount: count)
            })
        }
        #expect(results([1]).cardOnlyReviewLine(on: "the card")
                == "The card has 1 extra file. To review it, click Done, then Sync.")
        #expect(results([2, 1]).cardOnlyReviewLine(on: "the Y2")
                == "The Y2 has 3 extra files. To review them, click Done, then Sync.")
        #expect(results([3], moved: 1, removed: 1).cardOnlyReviewLine(on: "the built-in memory")
                == "The built-in memory has 1 extra file. To review it, click Done, then Sync.")
        #expect(results([2], moved: 1, removed: 1).cardOnlyReviewLine(on: "the card") == nil)
        #expect(results([0]).cardOnlyReviewLine(on: "the card") == nil)

        #expect(results([1]).cardOnlyNotificationLine(on: "the card")
                == "The card has 1 extra file; open QueueSync to review it.")
        #expect(results([2, 1]).cardOnlyNotificationLine(on: "the Y2")
                == "The Y2 has 3 extra files; open QueueSync to review them.")
        #expect(results([0]).cardOnlyNotificationLine(on: "the card") == nil)
    }

    @Test("A problem names its drive when the player has several")
    func problemNamesDrive() {
        let several = DriveSyncResults(drives: [
            DriveSyncResult(volumeUUID: "B", driveName: "Built-in", report: report(added: 3), cardOnlyCount: 0),
            DriveSyncResult(volumeUUID: "A", driveName: "Card", report: report(cancelled: true), cardOnlyCount: 0),
        ])
        #expect(!several.succeeded)
        #expect(several.firstProblem?.volumeUUID == "A")
        #expect(several.problemText == "Card: It was cancelled.")

        let one = DriveSyncResults(drives: [
            DriveSyncResult(volumeUUID: "A", driveName: nil, report: report(errors: ["x", "y"]), cardOnlyCount: 0),
        ])
        #expect(one.problemText == "2 items had problems.")
        let single = DriveSyncResults(drives: [
            DriveSyncResult(volumeUUID: "A", driveName: nil, report: report(errors: ["x"]), cardOnlyCount: 0),
        ])
        #expect(single.problemText == "1 item had a problem.")
    }

    // MARK: Log

    @Test("The next drive carries on in the same log, under its own heading")
    func sharedLog() throws {
        let folder = try makeTempFolder()
        let first = SyncLog(title: "Sync", deviceName: "Y2", directory: folder)
        first.writeSection("Built-in (“WALKMAN”)")
        first.write("ADD one")
        let url = first.fileURL
        let second = SyncLog(continuing: url, section: "Card (“NO NAME”)")
        second.write("ADD two")
        let text = try String(contentsOf: url, encoding: .utf8)
        let builtIn = try #require(text.range(of: "== Built-in (“WALKMAN”) =="))
        let one = try #require(text.range(of: "ADD one"))
        let cardHeading = try #require(text.range(of: "== Card (“NO NAME”) =="))
        let two = try #require(text.range(of: "ADD two"))
        #expect(builtIn.lowerBound < one.lowerBound)
        #expect(one.lowerBound < cardHeading.lowerBound)
        #expect(cardHeading.lowerBound < two.lowerBound)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 1)
    }

    // MARK: Eject

    @Test("An eject that failed names the drive still mounted")
    func ejectMessage() {
        #expect(DriveEjectFailure.message(failedNames: ["Q2-64"], driveCount: 1, detail: "busy")
                == "The card couldn't be ejected. Close any windows or apps using it and try again. (busy)")
        #expect(DriveEjectFailure.message(failedNames: ["Built-in"], driveCount: 1, drive: "built-in memory", detail: "busy")
                == "The built-in memory couldn't be ejected. Close any windows or apps using it and try again. (busy)")
        #expect(DriveEjectFailure.message(failedNames: ["Card"], driveCount: 2, detail: "busy")
                == "“Card” couldn't be ejected; the player's other drive was. Close any windows or apps using it and try again. (busy)")
        #expect(DriveEjectFailure.message(failedNames: ["Built-in", "Card"], driveCount: 2, detail: "busy")
                == "“Built-in” and “Card” couldn't be ejected. Close any windows or apps using it and try again. (busy)")
    }
}
