//
//  DeletedSourceTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for files deleted from the Mac while a sync runs (#403): skipped and
//  counted, the same for every kind, while real errors and a drive that was
//  disconnected stay problems.
//
//  SAFETY
//  Temp folders and disk images only.
//

import Foundation
import os
import Testing
@testable import QueueSyncCore

/// Photos where some can't be read and some are deleted.
private struct SomePhotos: PhotoRendering {
    var deleted: Set<String> = []
    func content(for assetID: String, fitting box: PixelSize) -> PhotoImageContent? { nil }
    func isDeleted(_ assetID: String) -> Bool { deleted.contains(assetID) }
}

@Suite("Files deleted from the Mac during a sync")
struct DeletedSourceTests {

    private struct Setup {
        let card: TestCard
        let mac: URL
        var photos = SomePhotos()
        var profile: DeviceProfile { card.profile }

        init(_ profile: DeviceProfile = .q2Pod) throws {
            card = try TestCard(profile: profile)
            mac = try makeTempFolder()
        }
        func cleanUp() {
            card.cleanUp()
            try? FileManager.default.removeItem(at: mac)
        }
        func file(_ name: String, bytes: Int = 1_000, in folder: URL? = nil) throws -> URL {
            let url = (folder ?? mac).appending(path: name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 1, count: bytes).write(to: url)
            return url
        }
        func put(_ path: CardPath, _ text: String) throws {
            let url = card.root.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        func text(_ path: CardPath) -> String? { try? String(contentsOf: card.root.appending(path: path), encoding: .utf8) }
        func exists(_ path: CardPath) -> Bool { FileManager.default.fileExists(atPath: card.root.appending(path: path).path) }

        func song(_ id: String, _ url: URL, size: UInt64 = 1_000, kind: CopyOperation.Kind = .add) -> CopyOperation {
            CopyOperation(kind: kind, track: makeCopyableTrack(id: id, title: id, size: size, fileURL: url),
                          destination: profile.music("Artist/\(id)/01 \(id).mp3"), obsoletePath: nil, reason: nil)
        }
        func part(_ book: String, _ name: String, _ url: URL, kind: AudiobookCopy.Kind = .add) -> AudiobookCopy {
            AudiobookCopy(kind: kind, bookID: book, bookTitle: book, folder: profile.path(.audiobooks, book), source: url,
                          sourceSize: 1_000, destination: profile.path(.audiobooks, "\(book)/\(name)"))
        }
        func episode(_ id: String, _ url: URL, kind: PodcastCopy.Kind = .add) -> PodcastCopy {
            PodcastCopy(kind: kind, episodeID: id, showID: "S", showTitle: "S", title: id, source: url,
                        sourceSize: 1_000, destination: profile.path(.podcasts, "Show/\(id).mp3"))
        }
        func photo(_ id: String) -> PhotoCopy {
            PhotoCopy(kind: .add, assetID: id, albumID: nil, albumTitle: nil, destination: profile.path(.photos, "\(id).jpg"),
                      modified: nil, estimatedSize: 1_000)
        }

        /// - Parameter step: Called with each progress, such as to delete a
        ///   file while another is copied.
        func run(_ plan: SyncPlan, _ manifest: SyncManifest = SyncManifest(),
                 step: @escaping @Sendable (SyncProgress) -> Void = { _ in }) async -> SyncReport {
            var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test",
                                        logsDirectory: mac.appending(path: "logs"))
            executor.photoRenderer = photos
            return await executor.run(plan: plan, manifest: manifest, options: SyncOptions(), onProgress: step)
        }
        func manifest() throws -> SyncManifest { try SyncManifest.load(from: card.fileSystem) }
        func log(_ report: SyncReport) throws -> String { try String(contentsOf: #require(report.logURL), encoding: .utf8) }
    }

    @Test("Deleted while the sync runs: skipped, and the sync is complete, the same for every kind",
          arguments: SyncProfiles.withFolderCovers)
    func everyKind(profile: DeviceProfile) async throws {
        var setup = try Setup(profile); defer { setup.cleanUp() }
        let doomed = [try setup.file("a/song.mp3"), try setup.file("b/book.m4b"), try setup.file("c/episode.mp3")]
        var plan = SyncPlan()
        plan.copies = [setup.song("Kept", try setup.file("kept.mp3")), setup.song("Gone", doomed[0])]
        plan.audiobooks.copies = [setup.part("Book", "book.m4b", doomed[1])]
        plan.podcasts.copies = [setup.episode("Gone", doomed[2]), setup.episode("Here", try setup.file("here.mp3"))]
        let hasPhotos = profile.photos != nil
        if hasPhotos {
            plan.photos.copies = [setup.photo("1")]
            setup.photos.deleted = ["1"]
        }
        let last = OSAllocatedUnfairLock(initialState: SyncProgress())
        let report = await setup.run(plan) { progress in
            last.withLock { $0 = progress }
            guard progress.currentItem.contains("Kept") else { return }
            // One with its folder, as Music and Books do.
            try? FileManager.default.removeItem(at: doomed[0].deletingLastPathComponent())
            for url in doomed.dropFirst() { try? FileManager.default.removeItem(at: url) }
        }
        #expect(report.succeeded && report.outcome == .complete, "\(report.errors)")
        #expect(report.added == 1 && report.podcastEpisodesCopied == 1 && report.audiobooksCopied == 0)
        #expect(report.deletedSongs == 1 && report.deletedAudiobooks == 1 && report.deletedPodcastEpisodes == 1)
        #expect(report.deletedPhotos == (hasPhotos ? 1 : 0) && report.photosNotRead == 0)
        // Nothing made for them, on the card or in the record.
        #expect(!setup.exists(profile.music("Artist/Gone")) && !setup.exists(profile.path(.audiobooks, "Book")))
        let manifest = try setup.manifest()
        #expect(Set(manifest.entries.keys) == ["Kept"] && Set((manifest.podcasts ?? [:]).keys) == ["Here"])
        #expect((manifest.audiobooks ?? [:]).isEmpty && (manifest.photos ?? [:]).isEmpty)
        // The bar gets to its end.
        let end = last.withLock { $0 }
        #expect(end.completedOperations == end.totalOperations && end.bytesCopied == end.totalBytes)
        // The log names each as a skip.
        let log = try setup.log(report)
        for path in [profile.music("Artist/Gone/01 Gone.mp3"), profile.path(.audiobooks, "Book/book.m4b"),
                     profile.path(.podcasts, "Show/Gone.mp3")] {
            #expect(log.contains("SKIP  \(path): No longer on your Mac"))
        }
        #expect(!log.contains("ERROR"))
    }

    @Test("A mix: real errors are listed, and the deleted ones are only counted")
    func mix() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let locked = try setup.file("locked.mp3")
        chmod(locked.path, 0)
        let gone = setup.mac.appending(path: "gone.mp3")
        var plan = SyncPlan()
        plan.copies = [setup.song("Locked", locked), setup.song("Gone", gone)]
        plan.audiobooks.copies = [setup.part("Locked", "l.mp3", locked), setup.part("Gone", "g.mp3", gone)]
        plan.podcasts.copies = [setup.episode("Locked", locked), setup.episode("Gone", gone)]
        let report = await setup.run(plan)
        #expect(report.outcome == .problems && report.ranToEnd && report.errors.count == 3)
        #expect(report.errors.allSatisfy { $0.contains("Locked") })
        #expect(report.summary(profile: .q2Pod)
                == "1 song, 1 audiobook and 1 podcast episode were no longer on your Mac · nothing copied")
    }

    @Test("A photo that can't be read isn't counted as deleted")
    func unreadPhoto() async throws {
        var setup = try Setup(); defer { setup.cleanUp() }
        setup.photos.deleted = ["1"]
        var plan = SyncPlan()
        plan.photos.copies = [setup.photo("1"), setup.photo("2")]
        let report = await setup.run(plan)
        #expect(report.succeeded && report.deletedPhotos == 1 && report.photosNotRead == 1)
    }

    @Test("An update whose file is gone keeps the old copy and its record")
    func updateKeepsOldCopy() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let gone = setup.mac.appending(path: "gone.mp3")
        let song = setup.song("A", gone, kind: .update), episode = setup.episode("E", gone, kind: .update)
        // A book whose file got another name: the old one would go first.
        let book = setup.part("B", "new.mp3", gone)
        let oldPart = setup.profile.path(.audiobooks, "B/old.mp3")
        for path in [song.destination, episode.destination, oldPart] { try setup.put(path, "old") }
        var manifest = SyncManifest()
        manifest.entries["A"] = makeEntry(song.destination, size: 3)
        manifest.podcasts = ["E": PodcastEpisodeRecord(path: episode.destination, showID: "S", showTitle: "S", title: "E",
                                                       sourceSize: 3, cardSize: 3, syncedAt: .now)]
        manifest.audiobooks = ["B": AudiobookRecord(folder: book.folder, title: "B", files: [
            AudiobookFileRecord(path: oldPart, sourceSize: 3, cardSize: 3, syncedAt: .now)])]
        var plan = SyncPlan()
        plan.copies = [song]
        plan.podcasts.copies = [episode]
        plan.audiobooks.copies = [book]
        plan.audiobooks.removals = [AudiobookRemoval(bookID: "B", bookTitle: "B", path: oldPart, cardSize: 3, isReplaced: true)]
        let report = await setup.run(plan, manifest)
        #expect(report.succeeded && report.updated == 0 && report.audiobooksUpdated == 0)
        for path in [song.destination, episode.destination, oldPart] { #expect(setup.text(path) == "old", "\(path)") }
        let after = try setup.manifest()
        #expect(after.entries["A"]?.cardSize == 3 && after.podcasts?["E"]?.cardSize == 3)
        #expect(after.audiobooks?["B"]?.files.map(\.path) == [oldPart])
    }

    @Test("A book with one file gone is skipped whole, and never counted as added", arguments: [false, true])
    func partOfABook(duringTheBook: Bool) async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let first = try setup.file("1.mp3"), second = try setup.file("2.mp3")
        var plan = SyncPlan()
        plan.audiobooks.copies = [setup.part("B", "1.mp3", first), setup.part("B", "2.mp3", second),
                                  setup.part("C", "1.mp3", first)]
        if !duringTheBook { try FileManager.default.removeItem(at: second) }
        let report = await setup.run(plan) { progress in
            if duringTheBook, progress.completedOperations == 1 { try? FileManager.default.removeItem(at: second) }
        }
        #expect(report.succeeded && report.audiobooksCopied == 1 && report.deletedAudiobooks == 1)
        // What was copied before is in the record, so the next sync knows it.
        let files = try setup.manifest().audiobooks?["B"]?.files.map(\.path) ?? []
        #expect(files == (duringTheBook ? [setup.profile.path(.audiobooks, "B/1.mp3")] : []))
        #expect(setup.exists(setup.profile.path(.audiobooks, "B/1.mp3")) == duringTheBook)
    }

    @Test("A playlist leaves out a song that was skipped, and is still written")
    func playlist() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        var plan = SyncPlan()
        plan.copies = [setup.song("A", try setup.file("a.mp3")), setup.song("Gone", setup.mac.appending(path: "gone.mp3"))]
        plan.tracksByID = Dictionary(uniqueKeysWithValues: plan.copies.map { ($0.track.id, $0.track) })
        plan.playlistPlan.writes = [PlannedPlaylist(playlist: makePlaylist("1", "Mix", ["A", "Gone"]),
                                                    path: setup.profile.playlistFile("Mix"), nameWasChanged: false)]
        let report = await setup.run(plan)
        #expect(report.succeeded && report.playlistsWritten == 1 && report.playlistSongsMissing == 1)
        let text = try #require(setup.text(setup.profile.playlistFile("Mix")))
        #expect(text.contains("01 A.mp3") && !text.contains("01 Gone.mp3"))
    }

    @Test("A folder missing on the card doesn't make a file that's on the Mac count as deleted")
    func sourceStillThere() throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let source = try setup.file("a.mp3")
        #expect(!DeletedSources(noting: [source]).isDeleted(source))
    }

    @Test("A drive that isn't connected, or a link to one, isn't a deleted file")
    func notConnected() throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let drive = URL(filePath: "/Volumes/QueueSync No Such Drive/Music/a.mp3")
        #expect(!DeletedSources(noting: [drive]).isDeleted(drive))
        let link = setup.mac.appending(path: "Music")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: drive.deletingLastPathComponent())
        let song = link.appending(path: "Album/a.mp3")
        #expect(!DeletedSources(noting: [song]).isDeleted(song))
    }

    @Test("A drive disconnected during the sync stays a problem, for every kind; a file deleted from it is skipped",
          arguments: [false, true])
    func disconnectedDrive(isDisconnected: Bool) async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        guard let drive = try ExFATImage.make() else { return } // hdiutil can't run here.
        defer { drive.cleanUp() }
        let kept = try setup.file("kept.mp3")
        let sources = try ["song.mp3", "book.mp3", "episode.mp3"].map { try setup.file("Library/\($0)", in: drive.mountPoint) }
        var plan = SyncPlan()
        plan.copies = [setup.song("Kept", kept), setup.song("A", sources[0])]
        plan.audiobooks.copies = [setup.part("B", "b.mp3", sources[1])]
        plan.podcasts.copies = [setup.episode("E", sources[2])]
        let mountPoint = drive.mountPoint
        let done = OSAllocatedUnfairLock(initialState: false)
        let report = await setup.run(plan) { progress in
            guard progress.currentItem.contains("Kept"), done.withLock({ let was = $0; $0 = true; return !was }) else { return }
            if isDisconnected {
                // The empty folder it was mounted on stays.
                _ = ExFATImage.run(["detach", "-force", mountPoint.path])
            } else {
                for url in sources { try? FileManager.default.removeItem(at: url) }
            }
        }
        #expect(!FileManager.default.fileExists(atPath: sources[0].path))
        #expect(report.added == 1 && report.ranToEnd)
        #expect(report.errors.count == (isDisconnected ? 3 : 0), "\(report.errors)")
        #expect(report.deletedSongs + report.deletedAudiobooks + report.deletedPodcastEpisodes == (isDisconnected ? 0 : 3))
    }
}
