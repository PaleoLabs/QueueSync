//
//  SpaceWhileCopyingTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the space a sync needs while it copies: the warning when an
//  update doesn't fit next to its old copy (#369), and what's no longer
//  synced going before anything is copied (#383). Verify Card's part is in
//  `VerifyCardTests`.
//

import Foundation
import Testing
@testable import QueueSyncCore

private let mb: UInt64 = 1_000_000

/// A plan that copies one file of a kind, named “Dune” (a photo: “Dune.jpg”).
private func addCopy(_ kind: ContentKind, _ title: String = "Dune", bytes: UInt64, replacing old: UInt64, to plan: inout SyncPlan) {
    let source = URL(filePath: "/tmp/none.m4b")
    switch kind {
    case .music:
        plan.copies.append(CopyOperation(kind: old > 0 ? .update : .add,
                                         track: makeCopyableTrack(id: title, title: title, size: bytes),
                                         destination: "Music/\(title).mp3", obsoletePath: nil, reason: nil, replacedSize: old))
    case .audiobooks:
        plan.audiobooks.copies.append(AudiobookCopy(kind: old > 0 ? .update : .add, bookID: title, bookTitle: title,
                                                    folder: "Audiobooks/\(title)", source: source, sourceSize: bytes,
                                                    destination: "Audiobooks/\(title)/1.m4b", replacedSize: old))
    case .podcasts:
        plan.podcasts.copies.append(PodcastCopy(kind: old > 0 ? .update : .add, episodeID: title, showID: "S", showTitle: "S",
                                                title: title, source: source, sourceSize: bytes,
                                                destination: "Podcasts/S/\(title).mp3", replacedSize: old))
    case .photos:
        plan.photos.copies.append(PhotoCopy(kind: old > 0 ? .update : .add, assetID: title, albumID: nil, albumTitle: nil,
                                            destination: "Photos/\(title).jpg", modified: nil, estimatedSize: bytes,
                                            replacedSize: old))
    }
}

/// The agreed message.
private func message(_ title: String, _ size: String) -> String {
    let size = size.replacing(" ", with: "\u{00A0}")
    return "Updating “\(title)” needs about \(size) more free space: the old copy stays until the new one is copied. "
        + "Deselect about \(size) and try again."
}

@Suite("Space while copying: the warning (#369)")
struct SpaceWhileCopyingTests {

    private func assess(_ plan: SyncPlan, free: UInt64, reserve: UInt64 = 200 * mb, removals: Bool = true,
                        leftover: UInt64 = 0) -> SafetyAssessment {
        SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false, availableBytes: Int64(free),
                          reservedFreeBytes: Int64(reserve), includeRemovals: removals, leftoverBytes: Int64(leftover),
                          on: "card")
    }

    @Test("An update that doesn't fit next to its old copy stops the sync, in the same words for every kind",
          arguments: ContentKind.allCases)
    func updateDoesNotFit(kind: ContentKind) {
        var plan = SyncPlan()
        addCopy(kind, bytes: 390 * mb, replacing: 390 * mb, to: &plan)
        let result = assess(plan, free: 200 * mb)
        #expect(result.projectedFreeBytes == Int64(200 * mb)) // Afterwards it fits.
        #expect(result.blockers == [message(kind == .photos ? "Dune.jpg" : "Dune", "190 MB")])
        #expect(!result.canApply)
    }

    @Test("With just enough room it goes ahead, using the space that's kept free", arguments: ContentKind.allCases)
    func justEnough(kind: ContentKind) {
        var plan = SyncPlan()
        addCopy(kind, bytes: 390 * mb, replacing: 390 * mb, to: &plan)
        #expect(assess(plan, free: 390 * mb).canApply) // Nothing is left while it's copied.
        #expect(!assess(plan, free: 390 * mb - 1).canApply)
    }

    @Test("Several updates in a row: each leaves the next one what it gave back, and the worst is named")
    func severalUpdates() {
        var plan = SyncPlan()
        addCopy(.music, "A", bytes: 200 * mb, replacing: 180 * mb, to: &plan) // 250 → 230
        addCopy(.audiobooks, "B", bytes: 240 * mb, replacing: 200 * mb, to: &plan) // 10 short, 230 → 190
        addCopy(.podcasts, "C", bytes: 220 * mb, replacing: 220 * mb, to: &plan) // 30 short
        addCopy(.photos, "D", bytes: mb, replacing: mb, to: &plan)
        #expect(plan.copyShortages(freeBytes: Int64(250 * mb)).map(\.missingBytes) == [Int64(10 * mb), Int64(30 * mb)])
        #expect(assess(plan, free: 250 * mb, reserve: 0).blockers == [message("C", "30 MB")])
        // What it says is enough.
        #expect(assess(plan, free: 280 * mb, reserve: 0).canApply)
    }

    @Test("When the selection doesn't fit at all, only that is said")
    func doesNotFitAtAll() {
        var plan = SyncPlan()
        addCopy(.audiobooks, bytes: 390 * mb, replacing: 100 * mb, to: &plan)
        let result = assess(plan, free: 200 * mb)
        #expect(result.blockers.count == 1 && result.blockers[0].hasPrefix("Your selection doesn't fit"))
    }

    @Test("What's removed makes room before the copies; an updated book's renamed files only before the books")
    func whatIsFreedWhen() {
        var plan = SyncPlan()
        addCopy(.music, bytes: 390 * mb, replacing: 390 * mb, to: &plan)
        plan.podcasts.removals = [PodcastRemoval(episodeID: "E", showTitle: "S", title: "E", path: "Podcasts/S/E.mp3",
                                                 cardSize: 190 * mb, reason: .notTicked)]
        #expect(assess(plan, free: 200 * mb).canApply)
        #expect(!assess(plan, free: 200 * mb, removals: false).canApply)
        plan.podcasts.removals = []
        plan.audiobooks.removals = [AudiobookRemoval(bookID: "B", bookTitle: "B", path: "Audiobooks/B/1.m4b",
                                                     cardSize: 190 * mb, isReplaced: true)]
        #expect(assess(plan, free: 200 * mb).blockers == [message("Dune", "190 MB")])
        plan.copies = []
        addCopy(.audiobooks, bytes: 390 * mb, replacing: 390 * mb, to: &plan)
        #expect(assess(plan, free: 200 * mb).canApply)
    }

    @Test("An interrupted sync's temp files count as free here: the sync deletes them first")
    func leftovers() throws {
        var plan = SyncPlan()
        addCopy(.audiobooks, bytes: 390 * mb, replacing: 390 * mb, to: &plan)
        #expect(!assess(plan, free: 200 * mb).canApply)
        #expect(assess(plan, free: 200 * mb, leftover: 190 * mb).canApply)

        let card = try TestCard(); defer { card.cleanUp() }
        #expect(card.fileSystem.leftoverTempBytes() == 0)
        try putOnCard(card, "\(card.profile.appStateFolderName)/tmp/x.part", bytes: 700)
        #expect(card.fileSystem.leftoverTempBytes() == 700)
        card.fileSystem.cleanTempFolder()
        #expect(card.fileSystem.leftoverTempBytes() == 0)
    }

    @Test("New files before an update that makes room: the update is named, with room for them all")
    func newFilesBeforeUpdate() {
        var plan = SyncPlan()
        addCopy(.music, "New", bytes: 300 * mb, replacing: 0, to: &plan)
        addCopy(.audiobooks, bytes: 100 * mb, replacing: 400 * mb, to: &plan)
        #expect(assess(plan, free: 250 * mb).blockers == [message("Dune", "150 MB")])
        #expect(assess(plan, free: 400 * mb).canApply)
    }

    @Test("A new song that's only short until a book's renamed old file goes isn't an update: no message for it")
    func newFile() {
        var plan = SyncPlan()
        addCopy(.music, "New", bytes: 300 * mb, replacing: 0, to: &plan)
        addCopy(.audiobooks, bytes: 100 * mb, replacing: 0, to: &plan)
        plan.audiobooks.removals = [AudiobookRemoval(bookID: "Dune", bookTitle: "Dune", path: "Audiobooks/Dune/old.m4b",
                                                     cardSize: 400 * mb, isReplaced: true)]
        #expect(plan.copyShortages(freeBytes: Int64(250 * mb)).map(\.step.title) == ["New"])
        #expect(assess(plan, free: 250 * mb).blockers.isEmpty)
    }

    @Test("Each updated song knows the size of its old copy, also when its file gets another name")
    func songSizes() {
        let profile = DeviceProfile.q2Pod
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("Artist/Album/01 One.mp3"), size: 700)
        manifest.entries["2"] = makeEntry(profile.music("Artist/Album/01 Old Name.mp3"), size: 800)
        manifest.entries["3"] = makeEntry(profile.music("Artist/Album/01 Gone.mp3"), size: 900)
        let result = plan(profile, [makeCopyableTrack(id: "1", title: "One"), makeCopyableTrack(id: "2", title: "Two"),
                                    makeCopyableTrack(id: "3", title: "Gone"), makeCopyableTrack(id: "4", title: "New")],
                          manifest: manifest,
                          card: [CardFile(path: profile.music("Artist/Album/01 One.mp3"), size: 700),
                                 CardFile(path: profile.music("Artist/Album/01 Old Name.mp3"), size: 800)])
        #expect(Dictionary(uniqueKeysWithValues: result.copies.map { ($0.track.id, $0.replacedSize) })
                == ["1": 700, "2": 800, "3": 0, "4": 0])
        #expect(result.bytesFreedByUpdates == 1_500)
    }

    @Test("Sync Now and an automatic sync stop at it", arguments: [false, true])
    func stopsUnreviewed(startedByYou: Bool) {
        var plan = SyncPlan()
        addCopy(.audiobooks, bytes: 390 * mb, replacing: 390 * mb, to: &plan)
        func decide(free: UInt64) -> AutoSyncDecision {
            AutoSyncPolicy.decide(plan: plan, assessment: assess(plan, free: free), hasRecord: true,
                                  startedByYou: startedByYou, on: "card")
        }
        #expect(decide(free: 200 * mb) == .needsReview([message("Dune", "190 MB")]))
        #expect(decide(free: 390 * mb) == .apply)
    }
}

private struct OnePhoto: PhotoRendering {
    let data: Data
    func content(for assetID: String, fitting box: PixelSize) -> PhotoImageContent? { .data(data) }
}

/// A card with a song, a book with its cover, an episode and a photo that are
/// no longer synced, and a sync that copies one new file of each kind and
/// updates a book whose file got another name.
private struct SwapSetup {
    let card: TestCard
    let mac: URL
    var plan = SyncPlan()
    var manifest = SyncManifest()
    /// What goes because it's no longer synced: song, book, episode, photo.
    let unwanted: [CardPath]
    let replaced: CardPath
    let bookCover: CardPath

    init() throws {
        card = try TestCard()
        mac = try makeTempFolder()
        let profile = card.profile
        let song = profile.music("Old/Album/01 Old.mp3"), book = profile.path(.audiobooks, "Old Book/1.m4b")
        let episode = profile.path(.podcasts, "Old Show/Old.mp3"), photo = profile.path(.photos, "Old Album/old.jpg")
        unwanted = [song, book, episode, photo]
        replaced = profile.path(.audiobooks, "Kept/old name.m4b")
        bookCover = profile.path(.audiobooks, "Old Book/cover.jpg")
        for path in unwanted + [replaced, bookCover] { try putOnCard(card, path, bytes: 1_000) }

        manifest.entries["old"] = makeEntry(song)
        func file(_ path: CardPath) -> AudiobookFileRecord {
            AudiobookFileRecord(path: path, sourceSize: 1_000, cardSize: 1_000, syncedAt: .now)
        }
        manifest.audiobooks = [
            "old": AudiobookRecord(folder: profile.path(.audiobooks, "Old Book"), title: "Old Book", files: [file(book)]),
            "kept": AudiobookRecord(folder: profile.path(.audiobooks, "Kept"), title: "Kept", files: [file(replaced)]),
        ]
        manifest.podcasts = ["old": PodcastEpisodeRecord(path: episode, showID: "s", showTitle: "Old Show", title: "Old",
                                                         sourceSize: 1_000, cardSize: 1_000, syncedAt: .now)]
        let record = PhotoRecord(path: photo, assetID: "old", albumID: "a", albumTitle: "Old Album", modified: nil,
                                 fullResolution: false, cardSize: 1_000, syncedAt: .now)
        manifest.photos = [record.key: record]
        manifest.albumCovers = [bookCover: SyncManifest.CoverEntry(sourceKey: "k", writtenAt: .now)]
        try manifest.save(to: card.fileSystem)

        plan.removals = [RemoveOperation(trackID: "old", entry: manifest.entries["old"]!)]
        plan.audiobooks.removals = [
            AudiobookRemoval(bookID: "kept", bookTitle: "Kept", path: replaced, cardSize: 1_000, isReplaced: true),
            AudiobookRemoval(bookID: "old", bookTitle: "Old Book", path: book, cardSize: 1_000, isReplaced: false),
        ]
        plan.podcasts.removals = [PodcastRemoval(episodeID: "old", showTitle: "Old Show", title: "Old", path: episode,
                                                 cardSize: 1_000, reason: .notTicked)]
        plan.photos.removals = [PhotoRemoval(key: record.key, assetID: "old", albumTitle: "Old Album", path: photo,
                                             cardSize: 1_000, reason: .albumNotChosen)]

        let source = mac.appending(path: "new.mp3")
        try Data(repeating: 7, count: 2_000).write(to: source)
        plan.copies = [CopyOperation(kind: .add, track: makeCopyableTrack(id: "new", title: "New", size: 2_000, fileURL: source),
                                     destination: profile.music("New/Album/01 New.mp3"), obsoletePath: nil, reason: nil)]
        plan.audiobooks.copies = [AudiobookCopy(kind: .add, bookID: "kept", bookTitle: "Kept",
                                                folder: profile.path(.audiobooks, "Kept"), source: source, sourceSize: 2_000,
                                                destination: profile.path(.audiobooks, "Kept/new name.mp3"))]
        plan.podcasts.copies = [PodcastCopy(kind: .add, episodeID: "new", showID: "n", showTitle: "New Show", title: "New",
                                            source: source, sourceSize: 2_000,
                                            destination: profile.path(.podcasts, "New Show/New.mp3"))]
        plan.photos.copies = [PhotoCopy(kind: .add, assetID: "new", albumID: nil, albumTitle: nil,
                                        destination: profile.path(.photos, "new.jpg"), modified: nil, estimatedSize: 2_000)]
    }

    func isOnCard(_ path: CardPath) -> Bool { card.fileSystem.fileExists(at: path) }

    func run(_ options: SyncOptions = .removingWhatsNoLongerSynced, on fileSystem: CardFileSystem? = nil,
             onProgress: @escaping @Sendable (SyncProgress) -> Void = { _ in }) async -> SyncReport {
        await SyncExecutor(fileSystem: fileSystem ?? card.fileSystem, deviceName: "T",
                           photoRenderer: OnePhoto(data: makeImage(width: 30, height: 20)),
                           logsDirectory: mac.appending(path: "logs"))
            .run(plan: plan, manifest: manifest, options: options, onProgress: onProgress)
    }

    /// The log's changes in order, such as "REMOVE" and "ADD AUDIOBOOK".
    func steps(_ report: SyncReport) throws -> [String] {
        let known = ["REMOVE AUDIOBOOK FILE", "REMOVE PODCAST EPISODE", "REMOVE PHOTO", "REMOVE COVER", "REMOVE",
                     "ADD AUDIOBOOK", "ADD PODCAST EPISODE", "ADD PHOTO", "ADD"]
        return try String(contentsOf: try #require(report.logURL), encoding: .utf8).components(separatedBy: .newlines)
            .compactMap { line in known.first { line.contains("\($0)  ") } }
    }

    func cleanUp() {
        card.cleanUp()
        try? FileManager.default.removeItem(at: mac)
    }
}

/// What was still on the card at the first copy.
private final class FirstCopy: @unchecked Sendable {
    private let lock = NSLock()
    private var found: [CardPath]?
    func note(_ paths: [CardPath]) { lock.withLock { if found == nil { found = paths } } }
    var stillThere: [CardPath]? { lock.withLock { found } }
}

@Suite("Everything no longer synced goes before anything is copied (#383)")
struct RemovalOrderTests {

    @Test("Songs, books, episodes and photos go first; an updated book's old file right before the books")
    func order() async throws {
        let setup = try SwapSetup(); defer { setup.cleanUp() }
        let first = FirstCopy(), updates = ProgressRecorder()
        let fileSystem = setup.card.fileSystem, watched = setup.unwanted + [setup.replaced]
        let report = await setup.run { progress in
            updates.add(progress)
            if progress.currentItem.hasPrefix("Copying") { first.note(watched.filter(fileSystem.fileExists(at:))) }
        }
        #expect(report.succeeded, "\(report.errors) \(report.abortReason ?? "")")
        #expect(first.stillThere == [setup.replaced])
        #expect(try setup.steps(report) == [
            "REMOVE", "REMOVE AUDIOBOOK FILE", "REMOVE PODCAST EPISODE", "REMOVE PHOTO",
            "ADD", "REMOVE AUDIOBOOK FILE", "ADD AUDIOBOOK", "ADD PODCAST EPISODE", "ADD PHOTO", "REMOVE COVER",
        ])
        #expect(report.removed == 1 && report.audiobooksRemoved == 1 && report.podcastEpisodesRemoved == 1
                && report.photosRemoved == 1 && report.coversRemoved == 1)
        // The emptied folders went, the book's once its cover had.
        for path in setup.unwanted {
            #expect(!setup.isOnCard((path as NSString).deletingLastPathComponent), "\(path)")
        }
        // The record has what's on the card now.
        let saved = try SyncManifest.load(from: setup.card.fileSystem)
        #expect(saved.entries.keys.sorted() == ["new"] && saved.podcasts?.keys.sorted() == ["new"])
        #expect(saved.audiobooks?.mapValues { $0.files.map(\.path) }
                == ["kept": [setup.card.profile.path(.audiobooks, "Kept/new name.mp3")]])
        #expect(saved.photos?.values.map(\.assetID) == ["new"] && saved.albumCovers?.isEmpty == true)
        // One removal step, for all kinds, over before the first copy.
        #expect(updates.all.contains { $0.isRemoving && $0.removalsTotal == 4 })
        #expect(updates.all.allSatisfy { !($0.isRemoving && $0.currentItem.hasPrefix("Copying")) })
        let last = try #require(updates.all.last)
        #expect(last.removalsDone == 4 && last.itemsTotal == 9 && last.itemsDone == 9)
    }

    @Test("Songs swapped for a podcast, book or photo of the same size: what the check allows is what the sync does",
          arguments: [ContentKind.audiobooks, .podcasts, .photos])
    func swap(kind: ContentKind) async throws {
        var setup = try SwapSetup(); defer { setup.cleanUp() }
        // Only the new song, and only this kind's removal, which makes room for it.
        setup.plan.removals = []
        setup.plan.audiobooks = AudiobookPlan(removals: kind == .audiobooks ? setup.plan.audiobooks.bookRemovals : [])
        setup.plan.podcasts = PodcastPlan(removals: kind == .podcasts ? setup.plan.podcasts.removals : [])
        setup.plan.photos = PhotoPlan(removals: kind == .photos ? setup.plan.photos.removals : [])
        let assessment = SyncSafety.assess(plan: setup.plan, health: .healthy, isFirstSync: false, availableBytes: 1_000,
                                           reservedFreeBytes: 0, includeRemovals: true, on: "card")
        #expect(assessment.canApply && assessment.projectedFreeBytes == 0)
        let old = setup.unwanted[kind == .audiobooks ? 1 : kind == .podcasts ? 2 : 3]
        let first = FirstCopy(), fileSystem = setup.card.fileSystem
        let report = await setup.run { progress in
            if progress.currentItem.hasPrefix("Copying") { first.note([old].filter(fileSystem.fileExists(at:))) }
        }
        #expect(report.succeeded && report.added == 1)
        #expect(first.stillThere == [])
    }

    @Test("Without removals, only the updated book's old file goes")
    func removalsOff() async throws {
        let setup = try SwapSetup(); defer { setup.cleanUp() }
        let updates = ProgressRecorder()
        let report = await setup.run(SyncOptions()) { updates.add($0) }
        #expect(report.succeeded)
        #expect(setup.unwanted.allSatisfy(setup.isOnCard) && !setup.isOnCard(setup.replaced))
        #expect(updates.all.allSatisfy { !$0.isRemoving && $0.removalsTotal == 0 && $0.itemsTotal == 5 })
        #expect(report.audiobooksRemoved == 0 && report.podcastEpisodesRemoved == 0 && report.photosRemoved == 0)
        let saved = try SyncManifest.load(from: setup.card.fileSystem)
        #expect(saved.entries.count == 2 && saved.audiobooks?.count == 2 && saved.podcasts?.count == 2 && saved.photos?.count == 2)
    }

    @Test("Cancelled after the removals: they're done and recorded, and nothing else changed")
    func cancelled() async throws {
        let setup = try SwapSetup(); defer { setup.cleanUp() }
        // Runs inside the sync's own task.
        let report = await setup.run { progress in
            if progress.currentItem.hasPrefix("Copying") { withUnsafeCurrentTask { $0?.cancel() } }
        }
        #expect(report.wasCancelled && report.added == 0)
        #expect(report.removed == 1 && report.audiobooksRemoved == 1 && report.podcastEpisodesRemoved == 1
                && report.photosRemoved == 1)
        #expect(setup.unwanted.allSatisfy { !setup.isOnCard($0) })
        #expect(setup.isOnCard(setup.replaced))
        let saved = try SyncManifest.load(from: setup.card.fileSystem)
        #expect(saved.entries.isEmpty && saved.podcasts?.isEmpty == true && saved.photos?.isEmpty == true)
        #expect(saved.audiobooks?.keys.sorted() == ["kept"])
        // The cover waits for the next sync, still known as QueueSync's.
        #expect(setup.isOnCard(setup.bookCover) && saved.albumCovers?.keys.sorted() == [setup.bookCover])
    }

    @Test("A card pulled after the removals: the next sync only forgets what's gone")
    func pulled() async throws {
        let setup = try SwapSetup(); defer { setup.cleanUp() }
        let lastRemoved = setup.card.root.appending(path: setup.unwanted[3]).path
        let pathGuard = try PathGuard(cardRoot: setup.card.root, expectedVolumeUUID: TestCard.uuid, profile: setup.card.profile,
                                      homeMusicFolder: fakeHomeMusic,
                                      volumeInfo: { _ in
                                          makeVolume(uuid: FileManager.default.fileExists(atPath: lastRemoved) ? TestCard.uuid : "OTHER")
                                      })
        let report = await setup.run(on: CardFileSystem(pathGuard: pathGuard))
        #expect(report.abortReason == "The card was disconnected." && report.added == 0)
        // The record on the card is the one from before.
        let saved = try SyncManifest.load(from: setup.card.fileSystem)
        #expect(saved.audiobooks?.count == 2 && saved.podcasts?.count == 1 && saved.photos?.count == 1)
        let fileSystem = setup.card.fileSystem, profile = setup.card.profile
        let books = AudiobookPlanner.plan(books: [], selection: AudiobookSelection(), manifest: saved,
                                          card: CardFolderListing.scan(on: fileSystem),
                                          folderName: try #require(profile.audiobooks?.folderName), nameBytes: 255)
        #expect(books.forgotten == ["old"])
        let podcasts = PodcastPlanner.plan(shows: [], selection: PodcastSelection(), manifest: saved,
                                           card: CardFolderListing.scan(folderName: profile.podcasts?.folderName, on: fileSystem),
                                           folderName: try #require(profile.podcasts?.folderName), nameBytes: 255)
        #expect(podcasts.forgotten == ["old"] && podcasts.removals.isEmpty)
    }
}
