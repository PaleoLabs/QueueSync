//
//  EmptyFileTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  An empty (0-byte) file on the Mac counts as a missing one (#283): it's
//  listed as one that can't sync, never copied, and the good copy on the
//  card stays. For songs, audiobooks and podcast episodes, in the same words.
//
//  SAFETY
//  Temporary folders only, for the Mac and the card. Never a real library.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// A Mac folder with files in it, and a card holding good copies.
private struct Setup {
    let mac: URL
    let card: TestCard
    let logs: URL

    init(_ profile: DeviceProfile) throws {
        mac = try makeTempFolder()
        logs = try makeTempFolder()
        card = try TestCard(profile: profile)
    }

    func file(_ name: String, bytes: Int) throws -> URL {
        let url = mac.appending(path: name)
        try Data(repeating: 5, count: bytes).write(to: url)
        return url
    }

    func empty(_ url: URL) throws { try Data().write(to: url) }

    func run(_ plan: SyncPlan, manifest: SyncManifest = SyncManifest(), removals: Bool = true) async -> SyncReport {
        var options = SyncOptions()
        options.applyRemovals = removals
        return await SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
            .run(plan: plan, manifest: manifest, options: options) { _ in }
    }

    func manifest() throws -> SyncManifest { try SyncManifest.load(from: card.fileSystem) }

    /// The size of a file on the card, or `nil` if it isn't there.
    func cardSize(_ path: CardPath) -> Int? {
        try? Data(contentsOf: card.root.appending(path: path)).count
    }

    func cleanUp() {
        card.cleanUp()
        try? FileManager.default.removeItem(at: mac)
        try? FileManager.default.removeItem(at: logs)
    }
}

@Suite("Empty files on the Mac: songs")
struct EmptySongTests {

    private func planSongs(_ tracks: [Track], _ setup: Setup) throws -> SyncPlan {
        let profile = setup.card.profile
        return SyncPlanner.plan(selection: resolved(tracks.filter(\.isCopyable), skipped: tracks.filter { !$0.isCopyable }),
                                allSelectedIDs: Set(tracks.map(\.id)), manifest: try setup.manifest(),
                                cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: setup.card.fileSystem),
                                layout: CardLayout(profile: profile))
    }

    @Test("Listed under Can't Sync, not copied, and the good copy stays; the real file syncs again",
          arguments: SyncProfiles.all)
    func goodCopyStays(profile: DeviceProfile) async throws {
        let setup = try Setup(profile); defer { setup.cleanUp() }
        let url = try setup.file("a.mp3", bytes: 500)
        let music = makeCopyableTrack(id: "A", title: "One", size: 500, fileURL: url)
        let first = try planSongs([music.withCurrentFileFacts()], setup)
        let path = try #require(first.copies.first?.destination)
        #expect(await setup.run(first).succeeded)
        #expect(setup.cardSize(path) == 500)

        try setup.empty(url)
        let empty = music.withCurrentFileFacts()
        #expect(empty.availability == .fileEmpty && empty.unavailableReason == "Empty file")
        let second = try planSongs([empty], setup)
        #expect(second.skipped.map(\.id) == ["A"])
        #expect(second.copies.isEmpty && second.removals.isEmpty)
        #expect(await setup.run(second, manifest: try setup.manifest()).succeeded)
        #expect(setup.cardSize(path) == 500)

        // The file is put back, changed: it's an update like any other.
        _ = try setup.file("a.mp3", bytes: 700)
        let whole = empty.withCurrentFileFacts()
        #expect(whole.isCopyable)
        #expect(try planSongs([whole], setup).copies.map(\.kind) == [.update])
    }

    @Test("A song that becomes empty after the sync was planned isn't copied either")
    func emptyAfterPlanning() async throws {
        let setup = try Setup(.q2Pod); defer { setup.cleanUp() }
        let url = try setup.file("a.mp3", bytes: 500)
        let music = makeCopyableTrack(id: "A", title: "One", size: 500, fileURL: url)
        let first = try planSongs([music.withCurrentFileFacts()], setup)
        let path = try #require(first.copies.first?.destination)
        _ = await setup.run(first)

        _ = try setup.file("a.mp3", bytes: 700)
        let update = try planSongs([music.withCurrentFileFacts()], setup)
        #expect(update.copies.count == 1)
        try setup.empty(url)
        let report = await setup.run(update, manifest: try setup.manifest())
        #expect(report.errors.count == 1 && report.updated == 0)
        #expect(report.errors.first?.contains(TrackAvailability.emptyFileExplanation) == true)
        #expect(setup.cardSize(path) == 500)
    }

    @Test("Verify Card's repair never copies a file that's empty now")
    func repair() throws {
        let setup = try Setup(.q2Pod); defer { setup.cleanUp() }
        let url = try setup.file("a.mp3", bytes: 0)
        let track = makeCopyableTrack(id: "A", title: "One", size: 500, fileURL: url)
        let problem = VerifyProblem(trackID: "A", path: "Music/a.mp3", title: "One", kind: .damaged)
        #expect(CardVerifier.repairPlan(for: [problem], tracks: ["A": track], on: "card").copies.isEmpty)
    }

    @Test("Empty songs count with missing ones toward the stop for too many")
    func healthCheck() {
        func library(empty: Int, missing: Int) -> LibrarySnapshot {
            LibrarySnapshot(tracks: (0..<90).map { makeTrack(id: "ok\($0)") }
                                + (0..<empty).map { makeTrack(id: "e\($0)", availability: .fileEmpty) }
                                + (0..<missing).map { makeTrack(id: "m\($0)", availability: .fileMissing) },
                            playlists: [], mediaFolderURL: nil)
        }
        #expect(LibraryHealthCheck.evaluate(library(empty: 10, missing: 0)).isHealthy)
        #expect(LibraryHealthCheck.evaluate(library(empty: 0, missing: 10)).isHealthy)
        #expect(!LibraryHealthCheck.evaluate(library(empty: 6, missing: 6)).isHealthy)
        #expect(LibraryHealthCheck.evaluate(library(empty: 20, missing: 0))
                == .unsafe("18% of your songs' files are missing or empty. "
                           + "If your music is on an external drive, connect it and try again."))
    }
}

@Suite("Empty files on the Mac: audiobooks")
struct EmptyAudiobookTests {

    /// A Books folder with one book per entry: its parts' sizes, `nil` for
    /// a part whose file isn't there.
    private func load(_ books: [(id: String, parts: [Int?])], protected: Set<String> = []) async throws -> [Audiobook] {
        let folder = try makeTempFolder().appending(path: "Books", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let list = try books.map { book -> [String: Any] in
            let home = folder.appending(path: "Audiobooks/\(book.id)", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
            let parts = try book.parts.enumerated().map { index, bytes -> [String: Any] in
                let url = home.appending(path: "\(index + 1).m4b")
                if let bytes { try Data(repeating: 1, count: bytes).write(to: url) }
                return ["path": url.path, "BKTrackNumber": index + 1]
            }
            return ["BKBookType": "audiobook", "BKGeneratedItemId": book.id, "itemName": book.id, "BKParts": parts]
        }
        let data = try PropertyListSerialization.data(fromPropertyList: ["Books": list], format: .binary, options: 0)
        try data.write(to: folder.appending(path: AppleBooksSource.listFileName))
        // As with the real one, an empty file can't be read as audio.
        let source = AppleBooksSource(folder: folder, isProtected: { url in
            guard (try? Data(contentsOf: url))?.isEmpty == false else { return nil }
            return protected.contains(url.deletingLastPathComponent().lastPathComponent)
        }, hasArtwork: { _ in false })
        return try await source.loadAudiobooks()
    }

    @Test("An empty book has its own reason, not only in iCloud or can't be read")
    func reason() async throws {
        let books = try await load([("allEmpty", [0, 0]), ("cloud", [nil, nil]), ("emptyAndMissing", [0, nil]),
                                    ("half", [10, nil]), ("oneEmpty", [10, 0]), ("whole", [10]),
                                    ("locked", [10, 0])], protected: ["locked"])
        let kinds = Dictionary(uniqueKeysWithValues: books.map { ($0.id, $0.availability) })
        #expect(kinds == ["allEmpty": .fileEmpty, "cloud": .cloudOnly, "emptyAndMissing": .fileEmpty,
                          "half": .fileMissing, "oneEmpty": .fileEmpty, "whole": .available, "locked": .drmProtected])
    }

    private func planBooks(_ books: [Audiobook], _ selection: AudiobookSelection, _ setup: Setup) throws -> SyncPlan {
        var plan = SyncPlan()
        plan.audiobooks = AudiobookPlanner.plan(
            books: books, selection: selection, manifest: try setup.manifest(),
            card: AudiobookCardListing.scan(on: setup.card.fileSystem),
            folderName: try #require(setup.card.profile.audiobooks?.folderName),
            nameBytes: setup.card.profile.nameRules.maximumBytes)
        return plan
    }

    @Test("Listed under Can't Sync, not copied, and the good copy stays; off, it goes",
          arguments: SyncProfiles.holding(.audiobooks))
    func goodCopyStays(profile: DeviceProfile) async throws {
        let setup = try Setup(profile); defer { setup.cleanUp() }
        let url = try setup.file("Emma.m4b", bytes: 300)
        func book(_ size: UInt64, _ availability: TrackAvailability) -> Audiobook {
            Audiobook(id: "b", title: "Emma", author: nil, durationSeconds: 60,
                      parts: [AudiobookPart(fileURL: url, trackNumber: 0, discNumber: 0, durationSeconds: 60, fileSize: size)],
                      availability: availability)
        }
        let on = AudiobookSelection(isEnabled: true, includesAll: true)
        let first = try planBooks([book(300, .available)], on, setup)
        let path = try #require(first.audiobooks.copies.first?.destination)
        _ = await setup.run(first)
        #expect(setup.cardSize(path) == 300)

        try setup.empty(url)
        let second = try planBooks([book(0, .fileEmpty)], on, setup).audiobooks
        #expect(second.skipped.map(\.id) == ["b"])
        #expect(second.copies.isEmpty && second.removals.isEmpty)

        let off = try planBooks([book(0, .fileEmpty)], AudiobookSelection(), setup).audiobooks
        #expect(off.skipped.isEmpty && off.removals.map(\.reason) == [.audiobooksOff])

        // Empty only after the sync was planned.
        let late = try planBooks([book(400, .available)], on, setup)
        #expect(late.audiobooks.copies.count == 1)
        let report = await setup.run(late, manifest: try setup.manifest())
        #expect(report.errors.count == 1 && setup.cardSize(path) == 300)
    }
}

@Suite("Empty files on the Mac: podcast episodes")
struct EmptyEpisodeTests {

    private func episode(_ id: String, day: Double, size: UInt64, url: URL = URL(filePath: "/tmp/e.mp3"),
                         state: PodcastPlayState = .unplayed, kind: PodcastEpisodeKind = .audio,
                         protected: Bool = false) -> PodcastEpisode {
        PodcastEpisode(id: id, showID: "s", showTitle: "Show", title: id,
                       published: Date(timeIntervalSinceReferenceDate: 800_000_000 + day * 86_400),
                       fileURL: url, fileSize: size, kind: kind, playState: state, isProtected: protected)
    }

    private func show(_ episodes: [PodcastEpisode]) -> PodcastShow {
        PodcastShow(id: "s", title: "Show", author: nil, episodes: episodes)
    }

    @Test("An empty episode can't sync, with the shared reason; video and protected keep theirs")
    func reason() {
        #expect(!episode("e", day: 0, size: 0).canSync)
        #expect(episode("e", day: 0, size: 0).unsyncableReason == TrackAvailability.emptyFileExplanation)
        #expect(!episode("e", day: 0, size: 1).isEmptyFile)
        #expect(!episode("v", day: 0, size: 0, kind: .video).isEmptyFile)
        #expect(episode("v", day: 0, size: 0, kind: .video).unsyncableReason == "Video podcasts aren't synced.")
        #expect(episode("p", day: 0, size: 0, protected: true).unsyncableReason == "Protected episodes can't be copied.")
    }

    @Test("An empty episode is listed if it would sync were it whole: by the rule or by hand")
    func listed() {
        let shows = [show([episode("new", day: 3, size: 9), episode("empty", day: 2, size: 0),
                           episode("mid", day: 1, size: 9), episode("oldEmpty", day: 0, size: 0, state: .played)])]
        func skipped(_ selection: PodcastSelection) -> [String] { selection.skipped(from: shows).map(\.id) }
        #expect(skipped(PodcastSelection(isEnabled: true)) == ["empty", "oldEmpty"])
        let two = PodcastSelection(isEnabled: true, rule: PodcastRule(.all, count: 2))
        #expect(skipped(two) == ["empty"])
        // The rule still picks two that can be copied.
        #expect(two.chosenIDs(in: shows) == ["new", "mid"])
        #expect(skipped(PodcastSelection(isEnabled: true, rule: .allUnplayed)) == ["empty"])
        #expect(skipped(PodcastSelection(isEnabled: true, autoCopy: false, episodeIDs: ["oldEmpty"])) == ["oldEmpty"])
        #expect(skipped(PodcastSelection(isEnabled: true, includesAll: false)).isEmpty)
        #expect(skipped(PodcastSelection()).isEmpty)
    }

    @Test("The good copy stays; podcasts off or no longer covered, it goes",
          arguments: SyncProfiles.holding(.podcasts))
    func goodCopyStays(profile: DeviceProfile) async throws {
        let setup = try Setup(profile); defer { setup.cleanUp() }
        let url = try setup.file("e.mp3", bytes: 300)
        let folderName = try #require(profile.podcasts?.folderName)
        func planned(_ size: UInt64, _ selection: PodcastSelection, state: PodcastPlayState = .unplayed) throws -> SyncPlan {
            var plan = SyncPlan()
            plan.podcasts = PodcastPlanner.plan(
                shows: [show([episode("e", day: 0, size: size, url: url, state: state)])], selection: selection,
                manifest: try setup.manifest(),
                card: CardFolderListing.scan(folderName: folderName, on: setup.card.fileSystem),
                folderName: folderName, nameBytes: profile.nameRules.maximumBytes)
            return plan
        }
        let on = PodcastSelection(isEnabled: true, rule: .allUnplayed)
        let first = try planned(300, on)
        let path = try #require(first.podcasts.copies.first?.destination)
        _ = await setup.run(first)
        #expect(setup.cardSize(path) == 300)

        try setup.empty(url)
        let second = try planned(0, on).podcasts
        #expect(second.skipped.map(\.id) == ["e"])
        #expect(second.copies.isEmpty && second.removals.isEmpty)

        #expect(try planned(0, PodcastSelection()).podcasts.removals.map(\.reason) == [.podcastsOff])
        #expect(try planned(0, on, state: .played).podcasts.removals.map(\.reason) == [.notCovered])

        // Empty only after the sync was planned.
        let late = try planned(400, on)
        #expect(late.podcasts.copies.count == 1)
        let report = await setup.run(late, manifest: try setup.manifest())
        #expect(report.errors.count == 1 && setup.cardSize(path) == 300)
    }

    @Test("An empty download is read as an episode, not left out")
    func readFromFolder() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        try Data().write(to: folder.appending(path: "E1.mp3"))
        let files = try PodcastDownloads.list(in: folder, folder: folder)
        #expect(files.map(\.id) == ["E1"] && files.first?.size == 0)
        let shows = PodcastLibrary.shows(files: files, rows: [PodcastEpisodeRow(episodeID: "E1", title: "One", showID: "s")])
        #expect(shows.first?.episodes.first?.isEmptyFile == true)
    }
}
