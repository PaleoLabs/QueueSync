//
//  SyncEngineTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the sync planner (diffing), the safety checks and the
//  executor (real copies between two temp folders: a fake "Mac" and a
//  fake "card").
//
//  SAFETY
//  Only temp folders. The fake Mac files are checked afterwards to prove
//  they were never modified.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// Builds a copyable track whose file is `fileURL`.
func makeCopyableTrack(id: String, title: String, album: String = "Album", artist: String = "Artist",
                       number: Int = 1, size: UInt64 = 1_000, modified: Date? = nil, seconds: Double = 100,
                       fileURL: URL = URL(filePath: "/tmp/none.mp3"),
                       availability: TrackAvailability = .available) -> Track {
    Track(id: id, title: title, artist: artist, albumArtist: artist, album: album, genre: "Rock",
          trackNumber: number, discNumber: 1, discCount: 1, isCompilation: false, durationSeconds: seconds,
          fileSize: size, fileURL: fileURL, fileKind: nil, modifiedDate: modified, availability: availability)
}

/// A manifest entry for tests.
func makeEntry(_ path: CardPath, size: UInt64 = 1_000, modified: Date? = nil) -> SyncManifest.Entry {
    SyncManifest.Entry(path: path, sourceSize: size, sourceModified: modified, cardSize: size,
                       syncedAt: .now, title: "T", artist: nil, album: nil)
}

/// Shorthand for a resolved selection of tracks.
func resolved(_ tracks: [Track], skipped: [Track] = []) -> ResolvedSelection {
    ResolvedSelection(tracksToSync: tracks, skippedTracks: skipped, playlists: [], missingSelectionCount: 0)
}

/// Plans for `profile` with every given track counted as selected.
func plan(_ profile: DeviceProfile, _ tracks: [Track], skipped: [Track] = [], manifest: SyncManifest = SyncManifest(),
          card: [CardFile] = []) -> SyncPlan {
    SyncPlanner.plan(selection: resolved(tracks, skipped: skipped),
                     allSelectedIDs: Set((tracks + skipped).map(\.id)),
                     manifest: manifest,
                     cardFiles: Dictionary(card.map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { a, _ in a }),
                     layout: CardLayout(profile: profile))
}

@Suite("Sync planner")
struct SyncPlannerTests {

    let date = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("New songs are added at their preferred path", arguments: SyncProfiles.all)
    func add(profile: DeviceProfile) {
        let result = plan(profile, [makeCopyableTrack(id: "1", title: "One")])
        #expect(result.copies.map(\.destination) == [profile.music("Artist/Album/01 One.mp3")])
        #expect(result.copies.first?.kind == .add)
    }

    @Test("Unchanged songs are left alone", arguments: SyncProfiles.all)
    func unchanged(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("Artist/Album/01 One.mp3"), modified: date)
        let result = plan(profile, [makeCopyableTrack(id: "1", title: "One", modified: date)], manifest: manifest,
                          card: [CardFile(path: profile.music("Artist/Album/01 One.mp3"), size: 1_000)])
        #expect(result.isEmpty)
        #expect(result.unchangedCount == 1)
    }

    @Test("Changed in the library, missing from the card, or changed on the card → update", arguments: SyncProfiles.all)
    func updates(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("Artist/Album/01 One.mp3"), modified: date)
        manifest.entries["2"] = makeEntry(profile.music("Artist/Album/02 Two.mp3"))
        manifest.entries["3"] = makeEntry(profile.music("Artist/Album/03 Three.mp3"))
        let result = plan(profile, [
            makeCopyableTrack(id: "1", title: "One", modified: date.addingTimeInterval(60)),
            makeCopyableTrack(id: "2", title: "Two", number: 2),
            makeCopyableTrack(id: "3", title: "Three", number: 3),
        ], manifest: manifest, card: [
            CardFile(path: profile.music("Artist/Album/01 One.mp3"), size: 1_000),
            CardFile(path: profile.music("Artist/Album/03 Three.mp3"), size: 7),
        ])
        #expect(result.copies.count == 3)
        #expect(result.copies.allSatisfy { $0.kind == .update })
        #expect(Set(result.copies.compactMap(\.reason)) ==
                ["Changed in your library", "Missing from the \(PlayerWording.drive(profile))",
                 "Changed on the \(PlayerWording.drive(profile))"])
    }

    @Test("A retagged but unchanged song is moved, not re-copied", arguments: SyncProfiles.all)
    func move(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("Old Name/Album/01 One.mp3"))
        let result = plan(profile, [makeCopyableTrack(id: "1", title: "One", artist: "New Name")], manifest: manifest,
                          card: [CardFile(path: profile.music("Old Name/Album/01 One.mp3"), size: 1_000)])
        #expect(result.moves.map(\.to) == [profile.music("New Name/Album/01 One.mp3")])
        #expect(result.copies.isEmpty)
    }

    @Test("Deselected managed songs are planned for removal; vanished ones are just forgotten", arguments: SyncProfiles.all)
    func removals(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.entries["gone"] = makeEntry(profile.music("A/B/01 Gone.mp3"))
        manifest.entries["vanished"] = makeEntry(profile.music("A/B/02 Vanished.mp3"))
        let result = plan(profile, [], manifest: manifest, card: [CardFile(path: profile.music("A/B/01 Gone.mp3"), size: 1_000)])
        #expect(result.removals.map(\.trackID) == ["gone"])
        #expect(result.forgottenEntries == ["vanished"])
    }

    @Test("A selected song that's temporarily uncopyable stays on the card", arguments: SyncProfiles.all)
    func skippedKept(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("A/B/01 One.mp3"))
        let missing = makeCopyableTrack(id: "1", title: "One", availability: .fileMissing)
        let result = plan(profile, [], skipped: [missing], manifest: manifest,
                          card: [CardFile(path: profile.music("A/B/01 One.mp3"), size: 1_000)])
        #expect(result.removals.isEmpty)
        #expect(result.skipped.map(\.id) == ["1"])
    }

    @Test("Unmanaged files are never overwritten: the new song gets a numbered name", arguments: SyncProfiles.all)
    func noOverwrite(profile: DeviceProfile) {
        let result = plan(profile, [makeCopyableTrack(id: "1", title: "One", size: 5_000)],
                          card: [CardFile(path: profile.music("artist/album/01 ONE.mp3").lowercased(), size: 1_234)])
        #expect(result.copies.map(\.destination) == [profile.music("Artist/Album/01 One (2).mp3")])
        #expect(result.removals.isEmpty)
    }

    @Test("An identical unmanaged file is adopted instead of copied, only once", arguments: SyncProfiles.all)
    func adopt(profile: DeviceProfile) {
        let result = plan(profile, [makeCopyableTrack(id: "1", title: "One"), makeCopyableTrack(id: "2", title: "One")],
                          card: [CardFile(path: profile.music("Artist/Album/01 One.mp3"), size: 1_000)])
        #expect(result.adoptions.map(\.track.id) == ["1"])
        #expect(result.copies.map(\.destination) == [profile.music("Artist/Album/01 One (2).mp3")])
    }

    @Test("Two new songs with the same name (ignoring case) get distinct paths", arguments: SyncProfiles.all)
    func caseCollision(profile: DeviceProfile) {
        let result = plan(profile, [makeCopyableTrack(id: "1", title: "Intro"), makeCopyableTrack(id: "2", title: "INTRO")])
        let keys = Set(result.copies.map { CardLayout.caseKey($0.destination) })
        #expect(keys.count == 2)
    }

    @Test("A numbered path stays stable on the next sync", arguments: SyncProfiles.all)
    func stableVariant(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.entries["2"] = makeEntry(profile.music("Artist/Album/01 One (2).mp3"))
        let result = plan(profile, [makeCopyableTrack(id: "2", title: "One")], manifest: manifest,
                          card: [CardFile(path: profile.music("Artist/Album/01 One (2).mp3"), size: 1_000)])
        #expect(result.isEmpty)
    }
}

@Suite("Safety checks")
struct SyncSafetyTests {

    func planWithRemovals(_ count: Int, of total: Int) -> SyncPlan {
        var plan = SyncPlan()
        plan.managedSongsOnCard = total
        plan.removals = (0..<count).map { RemoveOperation(trackID: "\($0)", entry: makeEntry("Music/\($0).mp3")) }
        return plan
    }

    @Test("An unhealthy library blocks the sync")
    func unhealthy() {
        let result = SyncSafety.assess(plan: SyncPlan(), health: .unsafe("No songs"), isFirstSync: false,
                                       availableBytes: 10_000_000_000, includeRemovals: false, on: "card")
        #expect(!result.canApply)
        #expect(result.blockers == ["No songs"])
    }

    @Test("The first sync is flagged but can still be applied by hand")
    func firstSync() {
        let result = SyncSafety.assess(plan: SyncPlan(), health: .healthy, isFirstSync: true,
                                       availableBytes: 10_000_000_000, includeRemovals: false, on: "card")
        #expect(result.isFirstSync)
        #expect(result.canApply)
    }

    @Test("Music that doesn't fit blocks the sync")
    func doesNotFit() {
        var plan = SyncPlan()
        plan.copies = [CopyOperation(kind: .add, track: makeCopyableTrack(id: "1", title: "Big", size: 5_000_000_000),
                                     destination: "Music/x.mp3", obsoletePath: nil, reason: nil)]
        let result = SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false,
                                       availableBytes: 1_000_000_000, includeRemovals: false, on: "card")
        #expect(!result.canApply)
        #expect(result.projectedFreeBytes < 0)
        // The words fit every kind (#314).
        #expect(result.blockers == ["Your selection doesn't fit on the card. Deselect about 4.2 GB and try again."])
    }

    @Test("Books and episodes copied over their own older file count its space as freed (#337)")
    func updatesFreeOldFiles() {
        func free(_ change: (inout SyncPlan) -> Void) -> Int64 {
            var plan = SyncPlan()
            change(&plan)
            return SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false, availableBytes: 1_000,
                                     reservedFreeBytes: 0, includeRemovals: true, on: "card").projectedFreeBytes
        }
        func book(_ kind: AudiobookCopy.Kind, replacing old: UInt64) -> AudiobookCopy {
            AudiobookCopy(kind: kind, bookID: "B", bookTitle: "B", folder: "Audiobooks/B", source: URL(filePath: "/tmp/b.m4b"),
                          sourceSize: 900, destination: "Audiobooks/B/b.m4b", replacedSize: old)
        }
        #expect(free { $0.audiobooks.copies = [book(.add, replacing: 0)] } == 100)
        #expect(free { $0.audiobooks.copies = [book(.update, replacing: 800)] } == 900)
        #expect(free {
            $0.podcasts.copies = [PodcastCopy(kind: .update, episodeID: "E", showID: "S", showTitle: "S", title: "E",
                                              source: URL(filePath: "/tmp/e.mp3"), sourceSize: 900,
                                              destination: "Podcasts/S/e.mp3", replacedSize: 700)]
        } == 800)
        // A part under another name is counted once, by its own removal.
        #expect(free {
            $0.audiobooks.copies = [book(.add, replacing: 0)]
            $0.audiobooks.removals = [AudiobookRemoval(bookID: "B", bookTitle: "B", path: "Audiobooks/B/old.m4b", cardSize: 600,
                                                       isReplaced: true)]
        } == 700)
    }

    @Test("Removing every song you unchecked runs without a stop, in every kind of sync (#322)",
          arguments: [AutoSyncAnswers(), .withoutReview])
    func largeRemoval(answers: AutoSyncAnswers) {
        let plan = planWithRemovals(100, of: 100)
        let options = answers.options(cardOnly: [])
        #expect(options.applyRemovals)
        let result = SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false,
                                       availableBytes: 10_000_000_000, includeRemovals: true, on: "card")
        #expect(result.canApply)
        #expect(plan.libraryStopLines(on: "card").isEmpty)
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: result, answers: answers, on: "card") == .apply)
    }

    @Test("Removals, deletes and moves to the Mac free space; leaving or copying doesn't")
    func freedSpace() {
        var plan = planWithRemovals(1, of: 10)
        plan.cardOnly = [CardOnlyItem(path: "x.mp3", size: 300)]
        let removalSize = Int64(plan.bytesFreedByRemovals)
        func free(removals: Bool, cardOnly action: CardOnlyAction) -> Int64 {
            SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false, availableBytes: 1_000,
                              includeRemovals: removals,
                              cardOnlyActions: ["x.mp3": action], on: "card").projectedFreeBytes
        }
        #expect(free(removals: false, cardOnly: .leave) == 1_000)
        #expect(free(removals: true, cardOnly: .leave) == 1_000 + removalSize)
        #expect(free(removals: false, cardOnly: .delete) == 1_300)
        #expect(free(removals: false, cardOnly: .moveToMac) == 1_300)
    }
}

@Suite("Sync executor")
struct SyncExecutorTests {

    /// Writes a fake song on the fake Mac.
    func makeSource(_ folder: URL, _ name: String, bytes: Int) throws -> URL {
        let url = folder.appending(path: name)
        try Data((0..<bytes).map { UInt8($0 % 251) }).write(to: url)
        return url
    }

    /// Makes a track for a real temp source file.
    func track(_ id: String, _ title: String, _ url: URL, number: Int = 1) throws -> Track {
        let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as! NSNumber
        return makeCopyableTrack(id: id, title: title, number: number, size: size.uint64Value, fileURL: url)
    }

    /// Plans against the real temp card.
    func planOnCard(_ tracks: [Track], card: TestCard) throws -> (SyncPlan, SyncManifest) {
        let manifest = try SyncManifest.load(from: card.fileSystem)
        let files = CardScanner.scan(folder: card.profile.musicFolderName, on: card.fileSystem)
        let plan = SyncPlanner.plan(selection: resolved(tracks), allSelectedIDs: Set(tracks.map(\.id)),
                                    manifest: manifest, cardFiles: files, layout: CardLayout(profile: card.profile))
        return (plan, manifest)
    }

    @Test("Songs copied after the last manifest save are adopted next time, not copied again", arguments: SyncProfiles.all)
    func unsavedCopiesAdopted(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let tracks = [try track("A", "Alpha", try makeSource(mac, "a.mp3", bytes: 100)),
                      try track("B", "Beta", try makeSource(mac, "b.mp3", bytes: 120), number: 2)]
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let (plan, manifest) = try planOnCard(tracks, card: card)
        _ = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }

        // As if the app had been killed before saving B: B's file is on the
        // card, but the manifest doesn't know it.
        var saved = try SyncManifest.load(from: card.fileSystem)
        saved.entries["B"] = nil
        try saved.save(to: card.fileSystem)

        let (next, _) = try planOnCard(tracks, card: card)
        #expect(next.copies.isEmpty)
        #expect(next.adoptions.map(\.track.id) == ["B"])
    }

    @Test("A full sync copies, verifies, records, then a repeat sync does nothing", arguments: SyncProfiles.all)
    func fullSync(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }

        let sourceA = try makeSource(mac, "a.mp3", bytes: 3_000_000) // > one chunk
        let sourceB = try makeSource(mac, "b.m4a", bytes: 1_234)
        let beforeA = try Data(contentsOf: sourceA)
        let datesBefore = try FileManager.default.attributesOfItem(atPath: sourceA.path)[.modificationDate] as? Date
        let tracks = [try track("A", "Alpha", sourceA), try track("B", "Beta", sourceB, number: 2)]

        let (firstPlan, manifest) = try planOnCard(tracks, card: card)
        #expect(firstPlan.copies.count == 2)

        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: firstPlan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.succeeded)
        #expect(report.added == 2)

        // Copies are byte-identical; the Mac file is untouched.
        let copied = card.root.appending(path: profile.music("Artist/Album/01 Alpha.mp3"))
        #expect(try Data(contentsOf: copied) == beforeA)
        #expect(try Data(contentsOf: sourceA) == beforeA)
        let datesAfter = try FileManager.default.attributesOfItem(atPath: sourceA.path)[.modificationDate] as? Date
        #expect(datesBefore == datesAfter)

        // No temp files are left; the manifest and log exist.
        let temp = card.root.appending(path: "\(profile.appStateFolderName)/tmp")
        #expect((try? FileManager.default.contentsOfDirectory(atPath: temp.path))?.isEmpty ?? true)
        #expect(try SyncManifest.load(from: card.fileSystem).entries.count == 2)
        let log = try String(contentsOf: try #require(report.logURL), encoding: .utf8)
        #expect(log.contains("ADD  " + profile.music("Artist/Album/01 Alpha.mp3")))

        // Repeat sync: nothing to do.
        let (secondPlan, _) = try planOnCard(tracks, card: card)
        #expect(secondPlan.isEmpty)
        #expect(secondPlan.unchangedCount == 2)
    }

    @Test("Removals happen only when chosen, and delete the file (no card trash)", arguments: SyncProfiles.all)
    func removalDeletes(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let tracks = [try track("A", "Alpha", try makeSource(mac, "a.mp3", bytes: 100)),
                      try track("B", "Beta", try makeSource(mac, "b.mp3", bytes: 100), number: 2)]
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)

        let (plan1, manifest1) = try planOnCard(tracks, card: card)
        _ = await executor.run(plan: plan1, manifest: manifest1, options: SyncOptions()) { _ in }

        // Deselect B. Without applyRemovals, nothing is removed.
        let (plan2, manifest2) = try planOnCard([tracks[0]], card: card)
        #expect(plan2.removals.count == 1)
        let kept = await executor.run(plan: plan2, manifest: manifest2, options: SyncOptions()) { _ in }
        #expect(kept.removed == 0)
        #expect(FileManager.default.fileExists(atPath: card.root.appending(path: profile.music("Artist/Album/02 Beta.mp3")).path))

        // With applyRemovals: deleted, no trash folder.
        let options = SyncOptions(applyRemovals: true)
        let (plan3, manifest3) = try planOnCard([tracks[0]], card: card)
        let updates = ProgressRecorder()
        let report = await executor.run(plan: plan3, manifest: manifest3, options: options) { updates.add($0) }
        #expect(report.removed == 1)
        // #62: the removal step reports its own count, then ends.
        #expect(updates.all.contains { $0.isRemoving && $0.removalsTotal == 1 })
        #expect(updates.all.last?.isRemoving == false)
        #expect(updates.all.last?.removalsDone == 1)
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: profile.music("Artist/Album/02 Beta.mp3")).path))
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: "\(profile.appStateFolderName)/Trash").path))
        #expect(try SyncManifest.load(from: card.fileSystem).entries.keys.sorted() == ["A"])
    }

    @Test("The executor removes everything planned, songs, books, episodes and photos, however much it is (#322)",
          arguments: SyncProfiles.all)
    func removesEverything(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        func put(_ kind: ContentKind) throws -> CardPath? {
            guard profile.contentKinds.contains(kind) else { return nil }
            let path = profile.path(kind, "Folder/\(kind).\(kind == .photos ? "jpg" : "mp3")")
            try putOnCard(card, path)
            return path
        }
        let song = try #require(try put(.music))
        var manifest = SyncManifest()
        manifest.entries["K"] = makeEntry(song, size: 100)
        var plan = SyncPlanner.plan(selection: resolved([]), allSelectedIDs: [], manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                    layout: CardLayout(profile: profile))
        let book = try put(.audiobooks), episode = try put(.podcasts), photo = try put(.photos)
        if let book {
            plan.audiobooks.removals = [AudiobookRemoval(bookID: "b", bookTitle: "B", path: book, cardSize: 100,
                                                         isReplaced: false)]
        }
        if let episode {
            plan.podcasts.removals = [PodcastRemoval(episodeID: "e", showTitle: "S", title: "E", path: episode,
                                                     cardSize: 100, reason: .notTicked)]
        }
        if let photo {
            plan.photos.removals = [PhotoRemoval(key: "p", assetID: "p", albumTitle: "A", path: photo, cardSize: 100,
                                                 reason: .photosOff)]
        }
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: plan, manifest: manifest, options: .removingWhatsNoLongerSynced) { _ in }
        #expect(report.succeeded && report.removed == 1)
        for path in [song, book, episode, photo].compactMap({ $0 }) {
            #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: path).path), "\(path)")
        }
    }

    @Test("Cancelling stops cleanly: no temp files, accurate manifest", arguments: SyncProfiles.all)
    func cancel(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let tracks = try (1...5).map { try track("\($0)", "Song \($0)", try makeSource(mac, "\($0).mp3", bytes: 500), number: $0) }
        let (plan, manifest) = try planOnCard(tracks, card: card)
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)

        let task = Task { await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in } }
        task.cancel()
        let report = await task.value
        #expect(report.wasCancelled)
        #expect(!report.ranToEnd) // A cancelled sync doesn't count as the first sync.
        let temp = card.root.appending(path: "\(profile.appStateFolderName)/tmp")
        #expect((try? FileManager.default.contentsOfDirectory(atPath: temp.path))?.isEmpty ?? true)
        // Whatever was copied before cancelling is recorded, nothing more.
        let saved = try SyncManifest.load(from: card.fileSystem)
        let onCard = CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem)
        #expect(saved.entries.count == onCard.count)
    }

    @Test("A card pulled mid-sync stops it, and says it was disconnected")
    func pulledMidSync() async throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let tracks = try (1...3).map { try track("\($0)", "Song \($0)", try makeSource(mac, "\($0).mp3", bytes: 500), number: $0) }
        let (plan, manifest) = try planOnCard(tracks, card: card)
        let first = card.root.appending(path: try #require(plan.copies.first).destination).path
        // Once the first song is there, the path answers for another disk,
        // as it does for a moment after a card is pulled.
        let pulled = try PathGuard(cardRoot: card.root, expectedVolumeUUID: TestCard.uuid, profile: card.profile,
                                   homeMusicFolder: fakeHomeMusic,
                                   volumeInfo: { _ in
                                       makeVolume(uuid: FileManager.default.fileExists(atPath: first) ? "OTHER" : TestCard.uuid)
                                   })
        let executor = SyncExecutor(fileSystem: CardFileSystem(pathGuard: pulled), deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.abortReason == "The card was disconnected.")
        #expect(!report.errors.contains { $0.contains("different drive") })
        #expect(!report.ranToEnd)
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: plan.copies[1].destination).path))
    }

    @Test("An unreadable Mac file is reported; the rest still sync", arguments: SyncProfiles.all)
    func perSongError(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let good = try track("G", "Good", try makeSource(mac, "g.mp3", bytes: 10))
        let missing = makeCopyableTrack(id: "M", title: "Missing", number: 2, size: 10,
                                        fileURL: mac.appending(path: "not-there.mp3"))
        let (plan, manifest) = try planOnCard([good, missing], card: card)
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.added == 1)
        #expect(report.errors.count == 1)
        #expect(!report.succeeded)
        // It still ran to the end, so it counts as the card's first sync.
        #expect(report.ranToEnd)
    }

    @Test("A damaged manifest stops planning instead of guessing", arguments: SyncProfiles.all)
    func damagedManifest(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try FileManager.default.createDirectory(at: card.root.appending(path: profile.appStateFolderName), withIntermediateDirectories: true)
        try Data("{broken".utf8).write(to: card.root.appending(path: "\(profile.appStateFolderName)/manifest.json"))
        #expect(throws: ManifestError.self) { try SyncManifest.load(from: card.fileSystem) }
    }

    @Test("The card scanner skips reserved items", arguments: SyncProfiles.all)
    func scannerSkipsReserved(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        // A reserved root folder of this firmware's.
        let reserved = try #require(profile.reservedItems.reservedRootNames.sorted().first)
        for path in [profile.music("a.mp3"), profile.music("._a.mp3"), ".rockbox/x.mp3", "\(reserved)/p.mp3", "Old/b.mp3"] {
            let url = card.root.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("x".utf8).write(to: url)
        }
        let found = Set(CardScanner.scan(folder: "", on: card.fileSystem).values.map(\.path))
        #expect(found == [profile.music("a.mp3"), "Old/b.mp3"])
    }

    // MARK: Names freed by this sync (issue #61)

    /// A song whose plain name is held by an older 50-byte file on the
    /// card: a synced song gone from Music, or (with `action`) a file
    /// QueueSync didn't put there. Plans the sync and runs it.
    func syncOverOldFile(copiedByHand action: CardOnlyAction? = nil, copier: Bool = true)
        async throws -> (card: TestCard, plain: CardPath, plan: SyncPlan, report: SyncReport, manifest: SyncManifest) {
        let card = try TestCard()
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let song = try track("NEW", "Wildflowers", try makeSource(mac, "new.m4a", bytes: 100))
        let layout = CardLayout(profile: .q2Pod)
        let plain = layout.preferredPath(for: song)
        try putOnCard(card, plain, bytes: 50)

        var manifest = SyncManifest()
        if action == nil { manifest.entries["OLD"] = makeEntry(plain, size: 50) }
        var plan = SyncPlanner.plan(selection: resolved([song]), allSelectedIDs: ["NEW"], manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: "Music", on: card.fileSystem),
                                    libraryIDs: ["NEW"], layout: layout)
        var options = SyncOptions.removingWhatsNoLongerSynced
        if let action {
            plan.cardOnly = [CardOnlyItem(path: plain, size: 50)]
            options.cardOnlyActions = [plain: action]
        }

        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        if copier {
            executor.recoveryCopier = RecoveryCopier(stagingFolder: try makeTempFolder(),
                                                     protectedFolders: [try makeTempFolder()])
        }
        let report = await executor.run(plan: plan, manifest: manifest, options: options) { _ in }
        return (card, plain, plan, report, try SyncManifest.load(from: card.fileSystem))
    }

    @Test("A song replaced by a better version in Music: only the new one is left, with the plain name")
    func replacedSongKeepsName() async throws {
        let (card, plain, plan, report, manifest) = try await syncOverOldFile()
        defer { card.cleanUp() }
        let variant = CardLayout.variant(of: plain, number: 2, maximumBytes: TestQ2.nameBytes)
        #expect(plan.removals.map(\.reason) == [.notInLibrary])
        #expect(plan.copies.first?.destination == variant, "Planned while the old file has the name: \" (2)\"")
        #expect(plan.reclaimedNames(freed: plan.pathsFreed(by: .removingWhatsNoLongerSynced)) == ["NEW": plain],
                "The preview shows the plain name")
        #expect(report.succeeded && report.removed == 1 && report.added == 1)
        // The old file was deleted first, then the new song copied to its name.
        #expect(card.fileSystem.fileSize(at: plain) == 100)
        #expect(!card.fileSystem.fileExists(at: variant))
        #expect(manifest.entries["NEW"]?.path == plain)
        #expect(manifest.entries["OLD"] == nil)
    }

    @Test("Several songs replacing deleted ones in one sync all get the plain names", arguments: [true, false])
    func replacedAlbumKeepsNames(synced: Bool) async throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let songs = try (1...4).map { try track("NEW\($0)", "Song \($0)", try makeSource(mac, "\($0).m4a", bytes: 100 + $0), number: $0) }
        let layout = CardLayout(profile: .q2Pod)
        var manifest = SyncManifest()
        var items: [CardOnlyItem] = []
        for song in songs {
            let path = layout.preferredPath(for: song)
            let url = card.root.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 1, count: 50).write(to: url)
            // Synced and gone from Music, or copied by hand and set to Delete.
            if synced { manifest.entries["OLD\(song.id)"] = makeEntry(path, size: 50) }
            else { items.append(CardOnlyItem(path: path, size: 50)) }
        }
        let ids = Set(songs.map(\.id))
        var plan = SyncPlanner.plan(selection: resolved(songs), allSelectedIDs: ids, manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: "Music", on: card.fileSystem),
                                    libraryIDs: ids, layout: layout)
        plan.cardOnly = items
        let options = SyncOptions(applyRemovals: true,
                                  cardOnlyActions: Dictionary(uniqueKeysWithValues: items.map { ($0.path, .delete) }))
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: plan, manifest: manifest, options: options) { _ in }
        #expect(report.succeeded && report.added == 4)
        let files = CardScanner.scan(folder: "Music", on: card.fileSystem).values.map(\.path).sorted()
        #expect(files == songs.map(layout.preferredPath).sorted(), "No \" (2)\" names")
    }

    @Test("A song gets a \" (2)\" name when the user leaves a file copied by hand")
    func fileLeftKeepsVariant() async throws {
        let (card, plain, plan, report, manifest) = try await syncOverOldFile(copiedByHand: .leave)
        defer { card.cleanUp() }
        let variant = CardLayout.variant(of: plain, number: 2, maximumBytes: TestQ2.nameBytes)
        #expect(plan.reclaimedNames(freed: plan.pathsFreed(by: .removingWhatsNoLongerSynced)).isEmpty)
        #expect(report.succeeded)
        #expect(card.fileSystem.fileSize(at: plain) == 50, "The kept file is never overwritten")
        #expect(card.fileSystem.fileSize(at: variant) == 100)
        #expect(manifest.entries["NEW"]?.path == variant)
    }

    @Test("A song takes the plain name of an extra card copy the user deletes")
    func extraCopyDeletedFreesName() async throws {
        let (card, plain, _, report, manifest) = try await syncOverOldFile(copiedByHand: .delete)
        defer { card.cleanUp() }
        #expect(report.succeeded)
        #expect(card.fileSystem.fileSize(at: plain) == 100)
        #expect(!card.fileSystem.fileExists(at: CardLayout.variant(of: plain, number: 2, maximumBytes: TestQ2.nameBytes)))
        #expect(manifest.entries["NEW"]?.path == plain)
    }

    @Test("A song keeps its \" (2)\" name when Move to Mac can't copy the old file, so it stays")
    func failedMoveKeepsVariant() async throws {
        let (card, plain, _, report, manifest) = try await syncOverOldFile(copiedByHand: .moveToMac, copier: false)
        defer { card.cleanUp() }
        let variant = CardLayout.variant(of: plain, number: 2, maximumBytes: TestQ2.nameBytes)
        #expect(report.cardOnlyMovedToMac == 0)
        #expect(card.fileSystem.fileSize(at: plain) == 50, "The file left on the card is never overwritten")
        #expect(card.fileSystem.fileSize(at: variant) == 100)
        #expect(manifest.entries["NEW"]?.path == variant)
    }

    @Test("A file copied to a song's name after the preview is kept, and the next sync copies the song", arguments: SyncProfiles.all)
    func fileAddedAfterPreview(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let tracks = [try track("A", "Alpha", try makeSource(mac, "a.mp3", bytes: 100)),
                      try track("B", "Beta", try makeSource(mac, "b.mp3", bytes: 120), number: 2)]
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let (plan, manifest) = try planOnCard(tracks, card: card)
        let taken = profile.music("Artist/Album/01 Alpha.mp3")
        let url = card.root.appending(path: taken)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 9, count: 55).write(to: url)

        let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.added == 1 && report.errors.count == 1 && report.ranToEnd)
        #expect(try Data(contentsOf: url) == Data(repeating: 9, count: 55))
        #expect(try SyncManifest.load(from: card.fileSystem).entries["A"] == nil)

        let (next, saved) = try planOnCard(tracks, card: card)
        let again = await executor.run(plan: next, manifest: saved, options: SyncOptions()) { _ in }
        #expect(again.succeeded && again.added == 1)
        #expect(try Data(contentsOf: url) == Data(repeating: 9, count: 55))
    }

    @Test("A changed song still replaces its own copy under its own name, never a \" (2)\"", arguments: SyncProfiles.all)
    func updateKeepsName(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        for bytes in [100, 200] {
            let song = try track("A", "Alpha", try makeSource(mac, "a.mp3", bytes: bytes))
            let (plan, manifest) = try planOnCard([song], card: card)
            let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
            #expect(report.succeeded)
        }
        let files = CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem).values
        #expect(files.map(\.path) == [profile.music("Artist/Album/01 Alpha.mp3")])
        #expect(files.first?.size == 200)
    }

    @Test("Names are freed by removals and by files set to Delete, however many; never by files left")
    func freedPaths() {
        var plan = SyncPlan()
        plan.managedSongsOnCard = 1
        plan.removals = [RemoveOperation(trackID: "OLD", entry: makeEntry("Music/A/B/1.m4a"), reason: .notInLibrary)]
        plan.cardOnly = [CardOnlyItem(path: "Music/A/B/2.m4a", size: 1), CardOnlyItem(path: "Music/A/B/3.m4a", size: 1)]
        #expect(plan.pathsFreed(by: SyncOptions()).isEmpty)
        #expect(plan.pathsFreed(by: SyncOptions(applyRemovals: true, cardOnlyActions: ["Music/A/B/2.m4a": .delete]))
                == ["music/a/b/1.m4a", "music/a/b/2.m4a"])
    }

    @Test("When two songs want the same freed name, only the first gets it")
    func freedNameGoesToOneSong() {
        let a = makeCopyableTrack(id: "A", title: "One"), b = makeCopyableTrack(id: "B", title: "One")
        var plan = SyncPlan()
        plan.copies = [CopyOperation(kind: .add, track: a, destination: "Music/x (2).m4a", obsoletePath: nil,
                                     reason: nil, preferred: "Music/x.m4a"),
                       CopyOperation(kind: .add, track: b, destination: "Music/x (3).m4a", obsoletePath: nil,
                                     reason: nil, preferred: "Music/x.m4a")]
        #expect(plan.reclaimedNames(freed: [CardLayout.caseKey("Music/x.m4a")]) == ["A": "Music/x.m4a"])
    }
}

@Suite("Sync summary")
struct SyncSummaryTests {

    @Test("Nothing to do says so")
    func upToDate() {
        #expect(SyncPlan().summary(applyRemovals: false, on: "card") == "Everything you chose is already on the card.")
    }

    @Test("Nothing to sync, but a library couldn't be read: never says up to date (#267)")
    func nothingToSyncWithUnreadLibrary() {
        var plan = SyncPlan()
        #expect(SyncPlan.nothingToSyncTitle(unreadSources: plan.unreadSources) == "Already Up to Date")
        plan.unreadSources = [ContentKind.photos.noAccessNote]
        #expect(SyncPlan.nothingToSyncTitle(unreadSources: plan.unreadSources) == "Can't Check Everything")
        #expect(plan.summary(applyRemovals: false, on: "card") == "Everything else you chose is already on the card.")
        plan.skipped = [makeCopyableTrack(id: "s", title: "Cloud", availability: .cloudOnly)]
        #expect(plan.summary(applyRemovals: false, on: "card")
                == "Everything else you chose is already on the card, except 1 song that can't sync.")
    }

    @Test("Up to date with something that can't sync names the exception")
    func upToDateWithCantSync() {
        var plan = SyncPlan()
        plan.skipped = [makeCopyableTrack(id: "s", title: "Cloud", availability: .cloudOnly),
                        makeCopyableTrack(id: "t", title: "Cloud 2", availability: .cloudOnly)]
        #expect(plan.summary(applyRemovals: false, on: "card")
                == "Everything you chose is already on the card, except 2 songs that can't sync.")
    }

    @Test("Lists changes in order, with the size after the copies")
    func changes() {
        var plan = SyncPlan()
        plan.copies = [CopyOperation(kind: .add, track: makeCopyableTrack(id: "1", title: "A", size: 2_000_000),
                                     destination: "Music/a.mp3", obsoletePath: nil, reason: nil)]
        plan.unchangedCount = 5
        let summary = plan.summary(applyRemovals: false, on: "card")
        #expect(summary.hasPrefix("This sync will add 1 song ("))
        #expect(summary.hasSuffix(" Everything else you chose is already on the card."))
    }

    @Test("Work that copies nothing is still named, never \"already on the card\"")
    func housekeeping() {
        var plan = SyncPlan()
        plan.forgottenEntries = ["X"]
        #expect(!plan.isEmpty)
        #expect(plan.summary(applyRemovals: false, on: "card") == "This sync will forget 1 song no longer on the card.")
    }

    @Test("Removals are mentioned only when chosen")
    func removals() {
        var plan = SyncPlan()
        plan.removals = [RemoveOperation(trackID: "T", entry: makeEntry("Music/x.mp3"))]
        #expect(plan.summary(applyRemovals: false, on: "card") == "Everything you chose is already on the card.")
        #expect(plan.summary(applyRemovals: true, on: "card") == "This sync will remove 1 song.")
    }

    @Test("New playlists and covers are added, changed ones updated")
    func addedAndUpdated() {
        func playlist(_ id: String, isNew: Bool) -> PlannedPlaylist {
            PlannedPlaylist(playlist: makePlaylist(id, id), path: "Playlists/\(id).m3u", nameWasChanged: false, isNew: isNew)
        }
        func cover(_ name: String, isUpdate: Bool) -> CoverWrite {
            CoverWrite(path: "Music/\(name)/cover.jpg", source: .track("T"), sourceKey: name, albumName: name, isUpdate: isUpdate)
        }
        var plan = SyncPlan()
        plan.playlistPlan.writes = [playlist("A", isNew: true)]
        plan.coverWrites = [cover("A", isUpdate: true)]
        #expect(plan.summary(applyRemovals: false, on: "card") == "This sync will add 1 playlist and update 1 cover.")

        plan.playlistPlan.writes += [playlist("B", isNew: false), playlist("C", isNew: false)]
        plan.coverWrites += [cover("B", isUpdate: false), cover("C", isUpdate: false)]
        #expect(plan.summary(applyRemovals: false, on: "card")
            == "This sync will add 1 playlist, update 2 playlists, add 2 covers and update 1 cover.")
    }
}

/// Collects the executor's progress updates (sent from a background thread).
final class ProgressRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var updates: [SyncProgress] = []
    func add(_ update: SyncProgress) { lock.withLock { updates.append(update) } }
    var all: [SyncProgress] { lock.withLock { updates } }
}
