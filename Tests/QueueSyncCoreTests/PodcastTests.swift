//
//  PodcastTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for podcasts (issue #20): reading the Podcasts app's downloads
//  and database, the selection, the path guard's `Podcasts/` exception
//  and the planner.
//
//  SAFETY
//  Uses temporary folders and a database built here; never the real
//  Podcasts app or a real card.
//

import Foundation
import SQLite3
import Testing
@testable import QueueSyncCore

// MARK: - Helpers

/// 2024-10-07 12:00 UTC, as seconds since 2001 (`ZPUBDATE`).
private let oct7: Double = 749_995_200

private func episode(_ id: String, show: String = "show-a", showTitle: String = "The Daily",
                     title: String = "Episode", published: Double? = oct7, size: UInt64 = 10,
                     ext: String = "mp3", kind: PodcastEpisodeKind = .audio,
                     state: PodcastPlayState = .unplayed, protected: Bool = false,
                     folder: URL = URL(filePath: "/tmp/podcasts")) -> PodcastEpisode {
    PodcastEpisode(id: id, showID: show, showTitle: showTitle, title: title,
                   published: published.map { Date(timeIntervalSinceReferenceDate: $0) },
                   fileURL: folder.appending(path: "\(id).\(ext)"), fileSize: size, kind: kind,
                   playState: state, isProtected: protected)
}

private func show(_ episodes: [PodcastEpisode]) -> PodcastShow {
    PodcastShow(id: episodes[0].showID, title: episodes[0].showTitle, author: nil, episodes: episodes)
}

private let utc = TimeZone(identifier: "UTC")!
private let allShows = PodcastSelection(isEnabled: true)

private func plan(_ shows: [PodcastShow], _ selection: PodcastSelection = allShows, card: TestCard,
                  manifest: SyncManifest = SyncManifest()) -> PodcastPlan {
    PodcastPlanner.plan(shows: shows, selection: selection, manifest: manifest,
                        card: CardFolderListing.scan(folderName: card.profile.podcasts!.folderName, on: card.fileSystem),
                        folderName: card.profile.podcasts!.folderName, nameBytes: card.profile.nameRules.maximumBytes,
                        timeZone: utc)
}

private func write(_ card: TestCard, _ path: String, bytes: Int) throws {
    let url = card.root.appending(path: path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(repeating: 1, count: bytes).write(to: url)
}

private func record(_ path: String, show: String = "show-a", size: UInt64 = 10) -> PodcastEpisodeRecord {
    PodcastEpisodeRecord(path: path, showID: show, showTitle: "The Daily", title: "Episode",
                         sourceSize: size, cardSize: size, syncedAt: .now)
}

/// Builds a small `MTLibrary.sqlite` with the columns QueueSync reads.
private func makeDatabase(at url: URL, shows: [(pk: Int, uuid: String, title: String)],
                          episodes: [(uuid: String, show: Int, title: String, pub: Double?, state: Int, drm: String?)]) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    var db: OpaquePointer?
    #expect(sqlite3_open(url.path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    func exec(_ sql: String) { #expect(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK, "\(sql)") }
    func quoted(_ s: String?) -> String { s.map { "'\($0.replacingOccurrences(of: "'", with: "''"))'" } ?? "NULL" }
    exec("CREATE TABLE ZMTPODCAST (Z_PK INTEGER PRIMARY KEY, ZUUID VARCHAR, ZTITLE VARCHAR, ZAUTHOR VARCHAR)")
    exec("CREATE TABLE ZMTEPISODE (Z_PK INTEGER PRIMARY KEY, ZUUID VARCHAR, ZTITLE VARCHAR, ZPUBDATE TIMESTAMP, ZPLAYSTATE INTEGER, ZDRMKEYURI VARCHAR, ZPODCAST INTEGER, ZPLAYCOUNT INTEGER)")
    for s in shows {
        exec("INSERT INTO ZMTPODCAST VALUES (\(s.pk), \(quoted(s.uuid)), \(quoted(s.title)), 'Author')")
    }
    for e in episodes {
        exec("INSERT INTO ZMTEPISODE (ZUUID, ZTITLE, ZPUBDATE, ZPLAYSTATE, ZDRMKEYURI, ZPODCAST, ZPLAYCOUNT) VALUES (\(quoted(e.uuid)), \(quoted(e.title)), \(e.pub.map { String($0) } ?? "NULL"), \(e.state), \(quoted(e.drm)), \(e.show), 0)")
    }
}

// MARK: - Reading

@Suite("Podcasts: reading the Podcasts app")
struct PodcastReaderTests {

    @Test("An episode's length is read from its downloaded file; unreadable reads as 0 (#110)")
    func length() async throws {
        let rows = [PodcastEpisodeRow(episodeID: "E1", showID: "S1", showTitle: "One"),
                    PodcastEpisodeRow(episodeID: "E2", showID: "S1", showTitle: "One")]
        let files = ["E1", "E2"].map { PodcastDownload(id: $0, url: URL(filePath: "/tmp/\($0).mp3"), size: 1, kind: .audio) }
        let episodes = PodcastLibrary.shows(files: files, rows: rows, durations: ["E1": 2_700]).flatMap(\.episodes)
        #expect(Dictionary(uniqueKeysWithValues: episodes.map { ($0.id, $0.durationSeconds) }) == ["E1": 2_700, "E2": 0])

        // Through the source: a real 2-second WAV, and a file that isn't audio.
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let cache = folder.appending(path: ApplePodcastsSource.downloadsPath)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        try silentWAV(seconds: 2).write(to: cache.appending(path: "E1.wav"))
        try Data(repeating: 0, count: 3).write(to: cache.appending(path: "E2.mp3"))
        try makeDatabase(at: folder.appending(path: ApplePodcastsSource.databasePath),
                         shows: [(1, "S-A", "Show")],
                         episodes: [("E1", 1, "One", oct7, 2, nil), ("E2", 1, "Two", oct7, 2, nil)])
        let shows = try await ApplePodcastsSource(folder: folder).loadPodcasts()
        let lengths = Dictionary(uniqueKeysWithValues: shows.flatMap(\.episodes).map { ($0.id, $0.durationSeconds) })
        #expect(abs((lengths["E1"] ?? 0) - 2) < 0.1)
        #expect(lengths["E2"] == 0)
    }

    /// A mono 8 kHz 16-bit PCM WAV of silence.
    private func silentWAV(seconds: Int) -> Data {
        let rate: UInt32 = 8_000
        let dataBytes = rate * 2 * UInt32(seconds)
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + dataBytes))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16))
        append(UInt16(1)); append(UInt16(1)); append(rate); append(rate * 2); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(dataBytes)
        data.append(Data(repeating: 0, count: Int(dataBytes)))
        return data
    }

    @Test("The read counts each episode whose length is read; files without a row aren't counted (#235)")
    func readCount() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let cache = folder.appending(path: ApplePodcastsSource.downloadsPath)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        for name in ["E1.mp3", "E2.mp3", "E3.mp3"] {
            try Data(repeating: 0, count: 3).write(to: cache.appending(path: name))
        }
        try makeDatabase(at: folder.appending(path: ApplePodcastsSource.databasePath),
                         shows: [(1, "S-A", "Show")],
                         // E3 has no row: never opened, so not counted.
                         episodes: [("E1", 1, "One", oct7, 2, nil), ("E2", 1, "Two", oct7, 2, nil)])
        let log = ReportLog<PodcastReadProgress>()
        _ = try await ApplePodcastsSource(folder: folder).loadPodcasts(progress: log.add)
        #expect(log.values.map(\.done) == [1, 2])
        #expect(log.values.allSatisfy { $0.total == 2 })
    }

    @Test("Downloads are joined with the database; shows sorted, newest episode first")
    func readsLibrary() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let cache = folder.appending(path: ApplePodcastsSource.downloadsPath)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        for (name, bytes) in [("E1.mp3", 3), ("E2.mp3", 5), ("E3.m4v", 7), ("E4.mp3", 2), ("notes.txt", 1), (".E5.mp3", 1)] {
            try Data(repeating: 0, count: bytes).write(to: cache.appending(path: name))
        }
        try makeDatabase(at: folder.appending(path: ApplePodcastsSource.databasePath),
                         shows: [(1, "S-B", "Zebra Talk"), (2, "S-A", "art of things")],
                         episodes: [("E1", 1, "Old", oct7, 0, nil),
                                    ("E2", 1, "New", oct7 + 86_400, 1, nil),
                                    ("E3", 2, "A video", oct7, 2, nil),
                                    // E4 has no row: left out. E9 isn't downloaded: left out.
                                    ("E9", 2, "Not downloaded", oct7, 2, nil)])

        let shows = try await ApplePodcastsSource(folder: folder).loadPodcasts()
        #expect(shows.map(\.title) == ["art of things", "Zebra Talk"])
        #expect(shows[0].episodes.map(\.kind) == [.video])
        let zebra = shows[1]
        #expect(zebra.id == "S-B" && zebra.author == "Author")
        #expect(zebra.episodes.map(\.title) == ["New", "Old"])
        #expect(zebra.episodes.map(\.playState) == [.inProgress, .played])
        #expect(zebra.episodes.map(\.fileSize) == [5, 3])
        #expect(zebra.episodes[1].published == Date(timeIntervalSinceReferenceDate: oct7))
        #expect(zebra.totalSize == 8)
    }

    @Test("A protected episode is marked and can't sync")
    func protectedEpisode() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let cache = folder.appending(path: ApplePodcastsSource.downloadsPath)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        try Data([1]).write(to: cache.appending(path: "P1.mp3"))
        try makeDatabase(at: folder.appending(path: ApplePodcastsSource.databasePath),
                         shows: [(1, "S", "Show")], episodes: [("P1", 1, "Bonus", nil, 2, "skd://key")])
        let shows = try await ApplePodcastsSource(folder: folder).loadPodcasts()
        let only = try #require(shows.first?.episodes.first)
        #expect(only.isProtected && !only.canSync)
        #expect(only.published == nil)
    }

    @Test("Nothing downloaded is an empty list, even without a database")
    func nothingDownloaded() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        #expect(try await ApplePodcastsSource(folder: folder).loadPodcasts().isEmpty)
    }

    @Test("Downloads but no database is an error")
    func noDatabase() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let cache = folder.appending(path: ApplePodcastsSource.downloadsPath)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        try Data([1]).write(to: cache.appending(path: "E1.mp3"))
        await #expect(throws: PodcastError.noDatabase) { try await ApplePodcastsSource(folder: folder).loadPodcasts() }
    }

    @Test("The database is opened read-only")
    func readOnly() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "db.sqlite")
        try makeDatabase(at: url, shows: [(1, "S", "Show")], episodes: [("E1", 1, "One", oct7, 2, nil)])
        let before = try Data(contentsOf: url)
        let rows = try PodcastDatabase.rows(at: url, episodeIDs: ["E1", "nope"])
        #expect(rows.count == 1 && rows[0].showTitle == "Show" && rows[0].playState == 2)
        #expect(try Data(contentsOf: url) == before)
    }

    @Test("A link in the downloads folder is never read")
    func links() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let outside = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: outside) }
        let cache = folder.appending(path: ApplePodcastsSource.downloadsPath)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        try Data([1]).write(to: outside.appending(path: "secret.mp3"))
        try FileManager.default.createSymbolicLink(at: cache.appending(path: "L1.mp3"),
                                                   withDestinationURL: outside.appending(path: "secret.mp3"))
        try Data([1]).write(to: cache.appending(path: "E1.mp3"))
        #expect(try PodcastDownloads.list(in: cache, folder: folder).map(\.id) == ["E1"])
    }

    @Test("Play states and kinds")
    func states() {
        #expect(PodcastPlayState(databaseValue: 0) == .played)
        #expect(PodcastPlayState(databaseValue: 1) == .inProgress)
        #expect(PodcastPlayState(databaseValue: 2) == .unplayed)
        #expect(PodcastPlayState(databaseValue: nil) == .unplayed)
        #expect(PodcastEpisodeKind(fileExtension: "MP3") == .audio)
        #expect(PodcastEpisodeKind(fileExtension: "m4a") == .audio)
        #expect(PodcastEpisodeKind(fileExtension: "mp4") == .video)
        #expect(PodcastEpisodeKind(fileExtension: "txt") == nil)
    }

    @Test("Search matches shows, authors and episode titles")
    func search() {
        let daily = show([episode("1", title: "Elections"), episode("2", title: "Weather")])
        #expect(PodcastSearch.filter([daily], matching: "daily").first?.episodes.count == 2)
        #expect(PodcastSearch.filter([daily], matching: "élect").first?.episodes.map(\.id) == ["1"])
        #expect(PodcastSearch.filter([daily], matching: "sports").isEmpty)
        #expect(PodcastSearch.filter([daily], matching: " ").count == 1)
    }
}

// MARK: - Selection

@Suite("Podcasts: selection")
struct PodcastSelectionTests {

    /// Episodes "1"…"n" one day apart, "1" oldest, with these states.
    func dated(_ states: [PodcastPlayState], show id: String = "show-a") -> PodcastShow {
        show(states.enumerated().map { i, state in
            episode(String(i + 1), show: id, published: oct7 + Double(i) * 86_400, state: state)
        })
    }

    func chosen(_ rule: PodcastRule, _ shows: [PodcastShow]) -> [String] {
        PodcastSelection(isEnabled: true, rule: rule).chosenIDs(in: shows).sorted()
    }

    @Test("Finder's menu: 23 rules with Finder's wording")
    func menu() {
        #expect(PodcastRule.menu.count == 23)
        #expect(Set(PodcastRule.menu).count == 23)
        #expect(PodcastRule.menu.first?.title == "all")
        #expect(PodcastRule(.all, count: 3).title == "3 most recent")
        #expect(PodcastRule.allUnplayed.title == "all unplayed")
        #expect(PodcastRule(.new, count: 5, mostRecent: false).title == "5 least recent new")
    }

    @Test("All, unplayed and new: unplayed keeps episodes in progress, new doesn't")
    func kinds() {
        let shows = [dated([.played, .inProgress, .unplayed])]
        #expect(chosen(.all, shows) == ["1", "2", "3"])
        #expect(chosen(.allUnplayed, shows) == ["2", "3"])
        #expect(chosen(.allNew, shows) == ["3"])
    }

    @Test("Most and least recent count per show, after the kind")
    func counts() {
        let a = dated([.unplayed, .played, .unplayed, .unplayed, .played])
        let b = show([episode("b1", show: "show-b", published: oct7), episode("b2", show: "show-b", published: nil)])
        #expect(chosen(PodcastRule(.all, count: 1), [a, b]) == ["5", "b1"])
        #expect(chosen(PodcastRule(.all, count: 3), [a]) == ["3", "4", "5"])
        #expect(chosen(PodcastRule(.unplayed, count: 2), [a]) == ["3", "4"])
        #expect(chosen(PodcastRule(.unplayed, count: 2, mostRecent: false), [a]) == ["1", "3"])
        #expect(chosen(PodcastRule(.all, count: 10), [a]) == ["1", "2", "3", "4", "5"])
        // Undated episodes count as oldest.
        #expect(chosen(PodcastRule(.all, count: 1, mostRecent: false), [b]) == ["b2"])
    }

    @Test("The rule counts only episodes that can be copied")
    func countsCopyable() {
        let s = show([episode("old", published: oct7), episode("audio", published: oct7 + 10),
                      episode("video", published: oct7 + 20, ext: "m4v", kind: .video),
                      episode("drm", published: oct7 + 30, protected: true)])
        #expect(chosen(PodcastRule(.all, count: 2), [s]) == ["audio", "old"])
        #expect(PodcastSelection(isEnabled: true).skipped(from: [s]).map(\.id) == ["video", "drm"])
    }

    @Test("Hand ticks are copied in any show, with the rule on or off")
    func handTicks() {
        let a = dated([.played, .unplayed])
        let b = dated([.played], show: "show-b")
        var selection = PodcastSelection(isEnabled: true, rule: .allUnplayed, includesAll: false,
                                         showIDs: ["show-a"], episodeIDs: ["1"])
        #expect(selection.chosenIDs(in: [a, b]) == ["1", "2"])
        selection.setTicked(true, episodes: ["1x"])
        #expect(selection.episodeIDs == ["1", "1x"])
        selection.autoCopy = false
        #expect(selection.chosenIDs(in: [a, b]) == ["1"])
        #expect(!selection.choosesNothing)
        selection.setTicked(false, episodes: ["1", "1x"])
        #expect(selection.chosenIDs(in: [a, b]).isEmpty)
        #expect(selection.choosesNothing)
        // A hand-ticked video can't go, but is listed as skipped.
        let v = show([episode("v", show: "show-c", kind: .video)])
        selection.episodeIDs = ["v"]
        #expect(selection.chosenIDs(in: [v]).isEmpty)
        #expect(selection.skipped(from: [v]).map(\.id) == ["v"])
        selection.isEnabled = false
        #expect(selection.chosenIDs(in: [a, b]).isEmpty && selection.skipped(from: [v]).isEmpty)
    }

    @Test("Nothing chosen: podcasts on, and neither the rule nor a hand tick picks an episode (#311)")
    func choosesNothingInShows() {
        let played = [dated([.played, .played])]
        let shows = [dated([.played, .unplayed])]
        #expect(PodcastSelection(isEnabled: true, includesAll: false).choosesNothing(in: shows))
        #expect(PodcastSelection(isEnabled: true, includesAll: false, showIDs: ["gone"], episodeIDs: ["gone"])
            .choosesNothing(in: shows))
        #expect(PodcastSelection(isEnabled: true, autoCopy: false).choosesNothing(in: shows))
        // The rule picks episodes though nothing is ticked, or fits none.
        #expect(!PodcastSelection(isEnabled: true).choosesNothing(in: shows))
        #expect(!PodcastSelection(isEnabled: true, rule: .allUnplayed).choosesNothing(in: shows))
        #expect(PodcastSelection(isEnabled: true, rule: .allUnplayed).choosesNothing(in: played))
        #expect(!PodcastSelection(isEnabled: true, includesAll: false, showIDs: ["show-a"]).choosesNothing(in: shows))
        #expect(!PodcastSelection(isEnabled: true, autoCopy: false, episodeIDs: ["1"]).choosesNothing(in: shows))
        #expect(!PodcastSelection(autoCopy: false).choosesNothing(in: shows)) // off
    }

    @Test("Unticked shows and podcasts off choose nothing")
    func exclusions() {
        let on = PodcastSelection(isEnabled: true, includesAll: false, showIDs: ["show-a"])
        let shows = [show([episode("1")]), show([episode("2", show: "show-b")])]
        #expect(on.chosenIDs(in: shows) == ["1"])
        #expect(PodcastSelection().chosenIDs(in: shows).isEmpty)
        #expect(PodcastSelection(isEnabled: true, includesAll: false).choosesNothing)
        #expect(PodcastSelection(isEnabled: true, autoCopy: false).choosesNothing)
        #expect(!on.choosesNothing)
    }

    @Test("Old saved settings decode with defaults; Unplayed only becomes all unplayed")
    func decoding() throws {
        func decode(_ json: String) throws -> PodcastSelection {
            try JSONDecoder().decode(PodcastSelection.self, from: Data(json.utf8))
        }
        #expect(try decode(#"{"isEnabled":true}"#) == PodcastSelection(isEnabled: true))
        let old = try decode(#"{"isEnabled":true,"includesAll":false,"showIDs":["a"],"unplayedOnly":true}"#)
        #expect(old == PodcastSelection(isEnabled: true, autoCopy: true, rule: .allUnplayed,
                                        includesAll: false, showIDs: ["a"]))
        #expect(try decode(#"{"unplayedOnly":false}"#).rule == .all)
        let full = PodcastSelection(isEnabled: true, autoCopy: false, rule: PodcastRule(.new, count: 3, mostRecent: false),
                                    includesAll: false, showIDs: ["a"], episodeIDs: ["e"])
        #expect(try JSONDecoder().decode(PodcastSelection.self, from: JSONEncoder().encode(full)) == full)
    }
}

// MARK: - Path guard

@Suite("Podcasts on the card: path guard")
struct PodcastGuardTests {

    @Test("Show folders and audio files directly inside them are allowed", arguments: SyncProfiles.holding(.podcasts))
    func allowed(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let g = card.pathGuard
        let shows = try #require(profile.podcasts?.folderName)
        _ = try g.check(shows, for: .createDirectory)
        _ = try g.check("\(shows)/The Daily", for: .createDirectory)
        _ = try g.check("\(shows)/The Daily/2024-10-07 - The Election.mp3", for: .write)
        _ = try g.check("\(shows)/The Daily/2024-10-07 - The Election.mp3", for: .delete)
        _ = try g.check("\(shows)/The Daily", for: .delete)
    }

    @Test("Anything else in the podcasts folder is refused", arguments: SyncProfiles.holding(.podcasts))
    func refused(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let shows = try #require(profile.podcasts?.folderName)
        let cover = profile.albumCovers?.fileName ?? "cover.jpg"
        let otherImage = cover.lowercased() == "cover.jpg" ? "folder.jpg" : "cover.jpg"
        let cases: [(CardPath, PathGuard.Operation)] = [
            ("\(shows)/Loose.mp3", .write),
            ("\(shows)/Show/Sub/Episode.mp3", .write),
            ("\(shows)/Show/Sub", .createDirectory),
            ("\(shows)/Show/\(otherImage)", .write),
            ("\(shows)/Show/Sub/\(cover)", .write),
            ("\(shows)/Show/video.m4v", .write),
            ("\(shows)/Show/.hidden.mp3", .write),
            (shows, .delete),
            ("\(shows)/Show/Episode.mp3", .deleteConfirmedByUser),
        ]
        for (path, operation) in cases {
            #expect(throws: PathGuard.Violation.self, "\(path)") { try card.pathGuard.check(path, for: operation) }
        }
    }

    @Test("A loose file directly in the podcasts or audiobooks folder can't be deleted; an empty show folder can",
          arguments: SyncProfiles.holding(.podcasts))
    func looseFiles(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let loose = [profile.path(.podcasts, "ep.mp3")] + (profile.audiobooks.map { ["\($0.folderName)/Loose.m4b"] } ?? [])
        for path in loose { try write(card, path, bytes: 1) }
        try FileManager.default.createDirectory(at: card.root.appending(path: profile.path(.podcasts, "Empty Show")),
                                                withIntermediateDirectories: true)
        for path in loose {
            #expect(throws: PathGuard.Violation.self, "\(path)") { try card.pathGuard.check(path, for: .delete) }
        }
        _ = try card.pathGuard.check(profile.path(.podcasts, "Empty Show"), for: .delete)
    }

    @Test("A firmware without podcasts keeps the folder off limits",
          arguments: SyncProfiles.all.filter { $0.podcasts == nil })
    func noPodcasts(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check("Podcasts/Show/E.mp3", for: .write) }
    }

    @Test("Scanning the card leaves the podcasts folder out of music", arguments: SyncProfiles.holding(.podcasts))
    func cardScan(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let shows = try #require(profile.podcasts?.folderName)
        try write(card, "\(shows)/Show/E.mp3", bytes: 4)
        #expect(CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem).isEmpty)
        let found = CardOnlyFinder.find(allCardFiles: CardScanner.scan(folder: "", on: card.fileSystem),
                                        manifest: SyncManifest(), profile: profile)
        #expect(found.isEmpty)
        let listing = CardFolderListing.scan(folderName: shows, on: card.fileSystem)
        #expect(listing.files[CardLayout.caseKey("\(shows)/Show/E.mp3")]?.size == 4)
    }
}

// MARK: - Planning

@Suite("Podcasts on the card: planning")
struct PodcastPlannerTests {

    @Test("Episodes are copied as <show folder>/<date> - <title>.<ext>", arguments: SyncProfiles.holding(.podcasts))
    func copies(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let p = plan([show([episode("1", title: "The Election"), episode("2", title: "No date", published: nil, ext: "m4a")])],
                     card: card)
        #expect(Set(p.copies.map(\.destination)) == [profile.path(.podcasts, "The Daily/2024-10-07 - The Election.mp3"),
                                                     profile.path(.podcasts, "The Daily/No date.m4a")])
        #expect(p.copies.allSatisfy { $0.kind == .add })
        #expect(p.bytesToCopy == 20 && p.episodesToAdd == 2)
    }

    @Test("Video and protected episodes are skipped, not copied", arguments: SyncProfiles.holding(.podcasts))
    func skipped(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let p = plan([show([episode("1"), episode("2", ext: "m4v", kind: .video), episode("3", title: "B", protected: true)])],
                     card: card)
        #expect(p.copies.map(\.episodeID) == ["1"])
        #expect(Set(p.skipped.map(\.id)) == ["2", "3"])
    }

    @Test("A file already at the episode's name (q2-podcasts) isn't copied or recorded", arguments: SyncProfiles.holding(.podcasts))
    func alreadyOnCard(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.path(.podcasts, "The Daily/2024-10-07 - The Election.mp3"), bytes: 99)
        let p = plan([show([episode("1", title: "The Election")])], card: card)
        #expect(p.copies.isEmpty && p.alreadyOnCard == 1 && p.removals.isEmpty)
    }

    @Test("Two episodes with the same date and title get (2)", arguments: SyncProfiles.holding(.podcasts))
    func sameName(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let p = plan([show([episode("a", title: "Rerun"), episode("b", title: "Rerun")])], card: card)
        let names = Dictionary(uniqueKeysWithValues: p.copies.map { ($0.episodeID, $0.destination) })
        #expect(names == ["a": profile.path(.podcasts, "The Daily/2024-10-07 - Rerun.mp3"),
                          "b": profile.path(.podcasts, "The Daily/2024-10-07 - Rerun (2).mp3")])
    }

    @Test("Recorded episodes on the card unchanged are left; changed ones are updated in place", arguments: SyncProfiles.holding(.podcasts))
    func existing(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.path(.podcasts, "The Daily/old name.mp3"), bytes: 10)
        try write(card, profile.path(.podcasts, "The Daily/two.mp3"), bytes: 10)
        var manifest = SyncManifest()
        manifest.podcasts = ["1": record(profile.path(.podcasts, "The Daily/old name.mp3")),
                             "2": record(profile.path(.podcasts, "The Daily/two.mp3"))]
        let p = plan([show([episode("1", title: "Renamed"), episode("2", title: "Two", size: 12)])],
                     card: card, manifest: manifest)
        #expect(p.unchangedEpisodes == 1)
        #expect(p.copies.map(\.destination) == [profile.path(.podcasts, "The Daily/two.mp3")])
        #expect(p.copies.first?.kind == .update)
        // Its old file's size, if it's still there (#337).
        #expect(p.copies.first?.replacedSize == p.copies.first.flatMap { card.fileSystem.fileSize(at: $0.destination) } ?? 0)
    }

    @Test("A new episode of a recorded show goes in that show's folder", arguments: SyncProfiles.holding(.podcasts))
    func recordedFolder(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.path(.podcasts, "Daily Show/one.mp3"), bytes: 10)
        var manifest = SyncManifest()
        manifest.podcasts = ["1": record(profile.path(.podcasts, "Daily Show/one.mp3"))]
        let p = plan([show([episode("1"), episode("2", title: "New")])], card: card, manifest: manifest)
        #expect(p.copies.map(\.destination) == [profile.path(.podcasts, "Daily Show/2024-10-07 - New.mp3")])
    }

    @Test("Two shows with the same title get separate folders", arguments: SyncProfiles.holding(.podcasts))
    func sameShowTitle(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.path(.podcasts, "The Daily/one.mp3"), bytes: 10)
        var manifest = SyncManifest()
        manifest.podcasts = ["1": record(profile.path(.podcasts, "The Daily/one.mp3"), show: "show-a")]
        let p = plan([show([episode("1")]), show([episode("2", show: "show-b", title: "Other")])],
                     card: card, manifest: manifest)
        #expect(p.copies.map(\.destination) == [profile.path(.podcasts, "The Daily (2)/2024-10-07 - Other.mp3")])
    }

    @Test("Removals: no longer downloaded, played with Unplayed only, show unticked, podcasts off", arguments: SyncProfiles.holding(.podcasts))
    func removals(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        for name in ["gone", "played", "other", "kept"] { try write(card, profile.path(.podcasts, "The Daily/\(name).mp3"), bytes: 10) }
        var manifest = SyncManifest()
        manifest.podcasts = ["gone": record(profile.path(.podcasts, "The Daily/gone.mp3")),
                             "played": record(profile.path(.podcasts, "The Daily/played.mp3")),
                             "other": record(profile.path(.podcasts, "The Daily/other.mp3"), show: "show-b"),
                             "kept": record(profile.path(.podcasts, "The Daily/kept.mp3")),
                             "missing": record(profile.path(.podcasts, "The Daily/missing.mp3"))]
        let shows = [show([episode("played", state: .played), episode("kept", state: .inProgress)]),
                     show([episode("other", show: "show-b")])]
        let selection = PodcastSelection(isEnabled: true, rule: .allUnplayed, includesAll: false, showIDs: ["show-a"])
        let p = plan(shows, selection, card: card, manifest: manifest)
        let reasons = Dictionary(uniqueKeysWithValues: p.removals.map { ($0.episodeID, $0.reason) })
        #expect(reasons == ["gone": .notDownloaded, "played": .notCovered, "other": .notTicked])
        #expect(p.forgotten == ["missing"])
        #expect(p.unchangedEpisodes == 1)
        #expect(p.bytesFreedByRemovals == 30)

        let off = plan(shows, PodcastSelection(), card: card, manifest: manifest)
        #expect(off.removals.count == 4 && off.removals.allSatisfy { $0.reason == .podcastsOff })
    }

    @Test("Removal reason for an unticked episode with Automatically copy off", arguments: SyncProfiles.holding(.podcasts))
    func removalAutoCopyOff(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.path(.podcasts, "The Daily/one.mp3"), bytes: 10)
        var manifest = SyncManifest()
        manifest.podcasts = ["1": record(profile.path(.podcasts, "The Daily/one.mp3"))]
        let selection = PodcastSelection(isEnabled: true, autoCopy: false)
        let p = plan([show([episode("1")])], selection, card: card, manifest: manifest)
        #expect(p.removals.map(\.reason) == [.autoCopyOff])
    }

    @Test("A recorded episode that's now protected stays on the card", arguments: SyncProfiles.holding(.podcasts))
    func keepSkipped(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.path(.podcasts, "The Daily/one.mp3"), bytes: 10)
        var manifest = SyncManifest()
        manifest.podcasts = ["1": record(profile.path(.podcasts, "The Daily/one.mp3"))]
        let p = plan([show([episode("1", protected: true)])], card: card, manifest: manifest)
        #expect(p.isEmpty)
    }

    @Test("Files QueueSync didn't copy are never removed", arguments: SyncProfiles.holding(.podcasts))
    func othersFilesStay(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.path(.podcasts, "The Daily/from q2-podcasts.mp3"), bytes: 10)
        let p = plan([], PodcastSelection(), card: card)
        #expect(p.isEmpty)
    }

    @Test("The date in the name follows the time zone", arguments: SyncProfiles.holding(.podcasts))
    func timeZone(profile: DeviceProfile) {
        let late = episode("1", title: "Late", published: oct7 + 13 * 3600) // 2024-10-08 01:00 UTC
        #expect(PodcastPlanner.fileName(for: late, nameBytes: profile.nameRules.maximumBytes, timeZone: utc) == "2024-10-08 - Late.mp3")
        let pacific = TimeZone(identifier: "America/Los_Angeles")!
        #expect(PodcastPlanner.fileName(for: late, nameBytes: profile.nameRules.maximumBytes, timeZone: pacific) == "2024-10-07 - Late.mp3")
    }
}

// MARK: - Executing, capacity, settings

/// Runs a sync made only of this podcast plan.
private func run(_ podcasts: PodcastPlan, manifest: SyncManifest, card: TestCard,
                 removals: Bool = false) async throws -> SyncReport {
    let logs = try makeTempFolder()
    var syncPlan = SyncPlan()
    syncPlan.podcasts = podcasts
    var options = SyncOptions()
    options.applyRemovals = removals
    let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
    return await executor.run(plan: syncPlan, manifest: manifest, options: options) { _ in }
}

/// An episode whose file really exists on the "Mac".
private func realEpisode(_ id: String, title: String, in mac: URL, bytes: Int = 6,
                         state: PodcastPlayState = .unplayed) throws -> PodcastEpisode {
    try Data(repeating: 7, count: bytes).write(to: mac.appending(path: "\(id).mp3"))
    return episode(id, title: title, size: UInt64(bytes), state: state, folder: mac)
}

@Suite("Podcasts on the card: syncing")
struct PodcastExecutorTests {

    @Test("Copies and records episodes; a repeat sync does nothing; removals need Remove Them", arguments: SyncProfiles.holding(.podcasts))
    func roundTrip(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        try write(card, profile.path(.podcasts, "The Daily/from q2-podcasts.mp3"), bytes: 3)
        let one = try realEpisode("1", title: "One", in: mac)
        let two = try realEpisode("2", title: "Two", in: mac)

        let first = plan([show([one, two])], card: card)
        var report = try await run(first, manifest: SyncManifest(), card: card)
        #expect(report.errors.isEmpty && report.podcastEpisodesCopied == 2)
        var manifest = try SyncManifest.load(from: card.fileSystem)
        #expect(manifest.podcasts?.count == 2)
        let onePath = try #require(manifest.podcasts?["1"]?.path)
        #expect(FileManager.default.fileExists(atPath: card.root.appending(path: onePath).path))

        #expect(plan([show([one, two])], card: card, manifest: manifest).isEmpty)

        // The copy of "Two" is damaged: copied again, as an update.
        #expect(report.podcastEpisodesUpdated == 0)
        try write(card, try #require(manifest.podcasts?["2"]?.path), bytes: 1)
        report = try await run(plan([show([one, two])], card: card, manifest: manifest), manifest: manifest, card: card)
        #expect(report.podcastEpisodesCopied == 1 && report.podcastEpisodesUpdated == 1)
        manifest = try SyncManifest.load(from: card.fileSystem)

        // "One" is played; with "all unplayed" it's planned for removal.
        let played = try realEpisode("1", title: "One", in: mac, state: .played)
        let selection = PodcastSelection(isEnabled: true, rule: .allUnplayed)
        let second = plan([show([played, two])], selection, card: card, manifest: manifest)
        #expect(second.removals.map(\.episodeID) == ["1"])
        report = try await run(second, manifest: manifest, card: card, removals: false)
        #expect(report.podcastEpisodesRemoved == 0)
        #expect(FileManager.default.fileExists(atPath: card.root.appending(path: onePath).path))

        report = try await run(second, manifest: manifest, card: card, removals: true)
        #expect(report.podcastEpisodesRemoved == 1)
        manifest = try SyncManifest.load(from: card.fileSystem)
        #expect(manifest.podcasts?.keys.sorted() == ["2"])
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: onePath).path))
        #expect(FileManager.default.fileExists(atPath: card.root.appending(path: profile.path(.podcasts, "The Daily/from q2-podcasts.mp3")).path))
    }

    @Test("A show folder emptied by removals goes; the podcasts folder itself stays", arguments: SyncProfiles.holding(.podcasts))
    func emptyFolder(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let one = try realEpisode("1", title: "One", in: mac)
        _ = try await run(plan([show([one])], card: card), manifest: SyncManifest(), card: card)
        let manifest = try SyncManifest.load(from: card.fileSystem)
        let report = try await run(plan([], card: card, manifest: manifest), manifest: manifest, card: card, removals: true)
        #expect(report.podcastEpisodesRemoved == 1)
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: profile.path(.podcasts, "The Daily")).path))
        #expect(FileManager.default.fileExists(atPath: card.root.appending(path: profile.podcasts!.folderName).path))
    }

    @Test("Auto-sync removes episodes no longer synced without stopping (#244)", arguments: SyncProfiles.holding(.podcasts))
    func autoSync(profile: DeviceProfile) {
        var syncPlan = SyncPlan()
        syncPlan.podcasts.removals = [PodcastRemoval(episodeID: "1", showTitle: "S", title: "T", path: profile.path(.podcasts, "S/T.mp3"),
                                                     cardSize: 1, reason: .notCovered)]
        #expect(AutoSyncPolicy.decide(plan: syncPlan, assessment: SafetyAssessment(), on: "card") == .apply)
        #expect(syncPlan.summary(applyRemovals: true, on: "card").contains("remove 1 podcast episode"))
    }

    @Test("Capacity: synced episodes are podcasts, unsynced ones count as removable, new ones as to add", arguments: SyncProfiles.holding(.podcasts))
    func capacity(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.podcasts = ["1": record(profile.path(.podcasts, "The Daily/1.mp3"), size: 100),
                             "2": record(profile.path(.podcasts, "The Daily/2.mp3"), size: 50)]
        let shows = [show([episode("1", size: 100), episode("2", size: 50, state: .played), episode("3", size: 30)])]
        let estimate = CapacityEstimate.compute(totalBytes: 10_000_000_000, freeBytes: 9_000_000_000, manifest: manifest,
                                                selection: nil,
                                                podcasts: (shows, PodcastSelection(isEnabled: true, rule: .allUnplayed)))
        #expect(estimate.podcastBytes == 100)
        #expect(estimate.deselectedMusicBytes == 50)
        #expect(estimate.toAddBytes == 30)
    }

    @Test("Podcast settings are part of a card's settings and choosesNothing")
    func settings() {
        var settings = DeviceSyncSettings(music: SyncSelection(isEnabled: true))
        settings.podcasts = PodcastSelection(isEnabled: true)
        #expect(!settings.podcasts.choosesNothing && !settings.choosesNothing)
        #expect(settings.contentChoices.count == 4)
    }
}
