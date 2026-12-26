//
//  PhotoAlbumRenameTests.swift
//  Tests › QueueSyncCoreTests
//
//  A photo album's folder follows the album's new name (#351): the whole
//  folder is renamed, nothing is copied again, and a sync that's cut off in
//  between loses nothing. Audiobook and podcast folders keep their names.
//

import Foundation
import Testing
import os
@testable import QueueSyncCore

/// A Mac with a few albums, a book and a show, and a card.
private struct World {
    let fileSystem: CardFileSystem
    let mac: URL
    /// Album ID → title. Each album has a photo of its own.
    var albums: [String: String] = [:]
    /// Albums with a second photo.
    var withSecondPhoto: Set<String> = []
    var bookTitle: String?
    var showTitle: String?

    var root: URL { fileSystem.pathGuard.cardRoot }
    var profile: DeviceProfile { fileSystem.pathGuard.profile }

    init(_ fileSystem: CardFileSystem) throws {
        self.fileSystem = fileSystem
        mac = try makeTempFolder()
    }

    func cleanUp() { try? FileManager.default.removeItem(at: mac) }

    private func file(_ name: String) throws -> URL {
        let url = mac.appending(path: name)
        if !FileManager.default.fileExists(atPath: url.path) { try Data(repeating: 7, count: 100).write(to: url) }
        // Older than any sync, or it would look edited since.
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)],
                                              ofItemAtPath: url.path)
        return url
    }

    func plan(_ manifest: SyncManifest) throws -> SyncPlan {
        var plan = SyncPlan()
        let nameBytes = profile.nameRules.maximumBytes
        if let photos = profile.photos {
            let photosOf = { (album: String) in [album] + (withSecondPhoto.contains(album) ? ["\(album)-2"] : []) }
            let assets = albums.keys.sorted().flatMap(photosOf).map {
                PhotoAsset(id: "asset-\($0)", created: Date(timeIntervalSince1970: 1_600_000_000), modified: nil, isFavorite: false,
                           isHidden: false, pixelWidth: 40, pixelHeight: 40, originalFileName: "\($0).HEIC",
                           uniformTypeIdentifier: "public.heic")
            }
            let library = PhotoLibraryContents(assets: assets, albums: albums.sorted { $0.key < $1.key }.map {
                PhotoAlbum(id: $0.key, title: $0.value, kind: .user, folderPath: [], assetIDs: photosOf($0.key).map { "asset-\($0)" })
            })
            plan.photos = PhotoPlanner.plan(library: library, selection: PhotoSelection(isEnabled: true), manifest: manifest,
                                            card: CardFolderListing.scan(folderName: photos.folderName, on: fileSystem,
                                                                         includeLooseFiles: true),
                                            photos: photos, nameBytes: nameBytes)
        }
        if let bookTitle, let folder = profile.audiobooks?.folderName {
            let part = AudiobookPart(fileURL: try file("book.m4b"), trackNumber: 0, discNumber: 0, durationSeconds: 60, fileSize: 100)
            plan.audiobooks = AudiobookPlanner.plan(
                books: [Audiobook(id: "b", title: bookTitle, author: nil, durationSeconds: 60, parts: [part], availability: .available)],
                selection: AudiobookSelection(isEnabled: true, includesAll: true), manifest: manifest,
                card: CardFolderListing.scan(on: fileSystem), folderName: folder, nameBytes: nameBytes)
        }
        if let showTitle, let folder = profile.podcasts?.folderName {
            let episode = PodcastEpisode(id: "e", showID: "s", showTitle: showTitle, title: "Episode",
                                         published: Date(timeIntervalSince1970: 1_600_000_000), fileURL: try file("episode.mp3"),
                                         fileSize: 100, kind: .audio, playState: .unplayed, isProtected: false)
            plan.podcasts = PodcastPlanner.plan(
                shows: [PodcastShow(id: "s", title: showTitle, author: nil, episodes: [episode])],
                selection: PodcastSelection(isEnabled: true), manifest: manifest,
                card: CardFolderListing.scan(folderName: folder, on: fileSystem), folderName: folder, nameBytes: nameBytes)
        }
        return plan
    }

    @discardableResult
    func sync(onProgress: @escaping @Sendable (SyncProgress) -> Void = { _ in }) async throws -> (plan: SyncPlan, report: SyncReport) {
        let manifest = try manifest()
        let plan = try plan(manifest)
        var options = SyncOptions()
        options.applyRemovals = true
        var executor = SyncExecutor(fileSystem: fileSystem, deviceName: "Test", logsDirectory: mac)
        executor.photoRenderer = Pictures()
        return (plan, await executor.run(plan: plan, manifest: manifest, options: options, onProgress: onProgress))
    }

    func manifest() throws -> SyncManifest { try SyncManifest.load(from: fileSystem) }

    func write(_ path: CardPath) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: url)
    }

    func text(_ path: CardPath) -> String? {
        (try? Data(contentsOf: root.appending(path: path))).map { String(decoding: $0, as: UTF8.self) }
    }

    /// The folder names in a kind's folder, as the card spells them.
    func folders(_ kind: ContentKind = .photos) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root.appending(path: kind.folderName(in: profile)!).path)
            .filter { !$0.hasPrefix(".") }.map(\.precomposedStringWithCanonicalMapping).sorted()
    }

    /// Nothing left to do, every recorded file there, and Verify Card content.
    func expectSettled(sourceLocation: SourceLocation = #_sourceLocation) throws {
        let manifest = try manifest()
        let plan = try plan(manifest)
        #expect(plan.isEmpty, "\(plan.photos)", sourceLocation: sourceLocation)
        #expect(manifest.pendingFolderRenames == nil, sourceLocation: sourceLocation)
        #expect(CardVerifier.verify(manifest: manifest, fileSystem: fileSystem).problems.isEmpty, sourceLocation: sourceLocation)
    }
}

private struct Pictures: PhotoRendering {
    func content(for assetID: String, fitting box: PixelSize) -> PhotoImageContent? {
        .data(makeImage(width: 40, height: 40))
    }
}

@Suite("Renamed photo albums (#351)")
struct PhotoAlbumRenameTests {

    @Test("The folder follows, nothing is copied again, and the user's own files move along",
          arguments: SyncProfiles.holding(.photos))
    func follows(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["a": "Old"]
        #expect(try await world.sync().report.succeeded)
        try world.expectSettled()
        let before = try world.manifest()
        try world.write(profile.path(.photos, "Old/notes.txt"))

        world.albums = ["a": "New"]
        let (plan, report) = try await world.sync()
        #expect(report.succeeded && report.photoAlbumsRenamed == 1)
        #expect(plan.photos.folderRenames.count == 1 && plan.photos.copies.isEmpty && plan.photos.removals.isEmpty)
        #expect(try world.folders().contains("New") && !world.folders().contains("Old"))
        #expect(world.text(profile.path(.photos, "New/notes.txt")) == "mine")
        // Same files, same stamps, new title.
        let after = try world.manifest()
        #expect(after.photos?.mapValues(\.stamp) == before.photos?.mapValues(\.stamp))
        #expect(after.photos?.values.first { $0.albumID == "a" }?.albumTitle == "New")
        try world.expectSettled()
    }

    @Test("A book's or show's new title renames and copies nothing: players store the place by path",
          arguments: SyncProfiles.holding(.audiobooks) + SyncProfiles.holding(.podcasts).filter { $0.audiobooks == nil })
    func spokenFoldersStay(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.bookTitle = "Old Book"; world.showTitle = "Old Show"
        #expect(try await world.sync().report.succeeded)
        world.bookTitle = "New Book"; world.showTitle = "New Show"
        #expect(try world.plan(world.manifest()).isEmpty)
        try await world.sync()
        if profile.audiobooks != nil { #expect(try world.folders(.audiobooks).contains("Old Book")) }
        if profile.podcasts != nil { #expect(try world.folders(.podcasts).contains("Old Show")) }
        try world.expectSettled()
    }

    /// The card as it is right before each rename: as if cut off there.
    @Test("Cut off before a rename, and after it but before the record: nothing is copied again")
    func cutOff() async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["1": "One", "2": "Two"]
        try await world.sync()
        world.albums = ["1": "Uno", "2": "Dos"]
        let copies = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: copies) }
        let seen = OSAllocatedUnfairLock(initialState: [String]())
        let root = card.root
        try await world.sync(onProgress: { progress in
            guard progress.currentItem.hasPrefix("Renaming"), progress.currentItem != seen.withLock({ $0.last }) else { return }
            seen.withLock { $0.append(progress.currentItem) }
            try? FileManager.default.copyItem(at: root, to: copies.appending(path: "\(seen.withLock { $0.count })"))
        })
        #expect(seen.withLock { $0.count } == 2)
        for (cut, renames) in [("1", 2), ("2", 1)] {
            try FileManager.default.removeItem(at: root)
            try FileManager.default.moveItem(at: copies.appending(path: cut), to: root)
            // The record on the card still has the old paths, and the note.
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let saved = try decoder.decode(SyncManifest.self, from: Data(contentsOf: root.appending(path: SyncManifest.path(for: .q2Pod))))
            #expect(saved.pendingFolderRenames?.count == 2)
            #expect(Set(saved.photos!.values.map(\.folder)) == [card.profile.path(.photos, "One"), card.profile.path(.photos, "Two")])
            let (plan, report) = try await world.sync()
            #expect(plan.photos.copies.isEmpty && plan.photos.removals.isEmpty && plan.photos.forgotten.isEmpty)
            #expect(plan.photos.folderRenames.count == renames && report.succeeded)
            #expect(try world.folders() == ["Dos", "Uno"])
            try world.expectSettled()
        }
    }

    @Test("Other capitals and other accents, also on a real exFAT card", arguments: [false, true])
    func capitalsAndAccents(exFAT: Bool) async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        let image = exFAT ? try ExFATImage.make() : nil; defer { image?.cleanUp() }
        if exFAT, image == nil { return } // hdiutil can't run here.
        var world = try World(image?.fileSystem ?? card.fileSystem); defer { world.cleanUp() }
        for title in ["the cafe", "The Cafe", "The Café", "THE CAFÉ", "What? A/B: \"C\"", "Ends with a dot."] {
            world.albums = ["a": title]
            let (plan, report) = try await world.sync()
            #expect(report.succeeded, "\(report.errors)")
            if title != "the cafe" { #expect(plan.photos.folderRenames.count == 1 && plan.photos.copies.isEmpty) }
            #expect(try world.folders() == [FilenameSanitizer.sanitizeComponent(title, fallback: "x", maximumBytes: 255)])
            try world.expectSettled()
        }
    }

    @Test("A taken name gets “ (2)”, never a merge, and stays")
    func taken() async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["a": "Old"]
        try await world.sync()
        try world.write(card.profile.path(.photos, "New/theirs.txt"))
        world.albums = ["a": "New"]
        #expect(try await world.sync().report.succeeded)
        #expect(try world.folders() == ["New", "New (2)"])
        #expect(world.text(card.profile.path(.photos, "New/theirs.txt")) == "mine")
        try world.expectSettled()
        // Only other capitals: the number stays.
        world.albums = ["a": "NEW"]
        try await world.sync()
        #expect(try world.folders() == ["NEW (2)", "New"])
        try world.expectSettled()
    }

    @Test("A title that itself ends in “ (2)” isn't a taken name; a blank one changes nothing")
    func oddTitles() async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["a": "Summer (2)"]
        try await world.sync()
        world.albums = ["a": "Summer"]
        try await world.sync()
        #expect(try world.folders() == ["Summer"])
        try world.expectSettled()
        world.albums = ["a": " "]
        #expect(try world.plan(world.manifest()).photos.folderRenames.isEmpty)
    }

    @Test("Two albums that swap names are never merged, and settle")
    func swap() async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["1": "A", "2": "B"]
        try await world.sync()
        world.albums = ["1": "B", "2": "A"]
        let (plan, report) = try await world.sync()
        #expect(report.succeeded && plan.photos.copies.isEmpty)
        #expect(try world.folders() == ["A (2)", "B (2)"])
        try world.expectSettled()
    }

    @Test("A rename that fails is reported, keeps the old name, and is tried again")
    func fails() async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["a": "Old"]
        try await world.sync()
        world.albums = ["a": "New"]
        let parent = card.root.appending(path: card.profile.photos!.folderName).path
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: parent)
        let failed = try await world.sync().report
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: parent)
        #expect(failed.errors.count == 1 && failed.abortReason == nil && failed.photoAlbumsRenamed == 0)
        let manifest = try world.manifest()
        #expect(manifest.pendingFolderRenames == nil)
        #expect(manifest.photos?.values.map(\.folder) == [card.profile.path(.photos, "Old")])
        #expect(manifest.photos?.values.map(\.albumTitle) == ["Old"])
        let (plan, report) = try await world.sync()
        #expect(plan.photos.copies.isEmpty && report.succeeded)
        try world.expectSettled()
    }

    @Test("Renamed with a new photo, renamed and removed, and a new album with the old or the new name")
    func withOtherChanges() async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["1": "One", "2": "Two"]
        try await world.sync()
        world.albums = ["1": "Uno", "3": "One", "4": "Uno"]; world.withSecondPhoto = ["1"]
        let (plan, report) = try await world.sync()
        #expect(report.succeeded && plan.photos.folderRenames.map(\.albumID) == ["1"])
        #expect(try world.folders() == ["One (2)", "Uno", "Uno (2)"])
        let photos = try world.manifest().photos!.values
        #expect(photos.filter { $0.albumID == "1" }.map(\.folder) == Array(repeating: card.profile.path(.photos, "Uno"), count: 2))
        try world.expectSettled()
        // Renamed, then gone before the next sync: only removed.
        world.albums = ["1": "Third"]
        let removed = try await world.sync()
        #expect(removed.plan.photos.folderRenames.count == 1)
        #expect(try world.folders() == ["Third"])
        try world.expectSettled()
    }

    @Test("A folder that two albums share keeps its name")
    func sharedByTwo() async throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var world = try World(card.fileSystem); defer { world.cleanUp() }
        world.albums = ["1": "One", "2": "Two"]
        try await world.sync()
        var manifest = try world.manifest()
        let key = try #require(manifest.photos?.first { $0.value.albumID == "2" }?.key)
        manifest.photos?[key]?.path = card.profile.path(.photos, "One/x.jpg")
        world.albums = ["1": "Uno", "2": "Dos"]
        #expect(try world.plan(manifest).photos.folderRenames.isEmpty)
    }

    @Test("A sync with only a renamed album says so, before and after, and needs no review")
    func wordingAndAutomatic() {
        var plan = SyncPlan()
        plan.photos.folderRenames = [PhotoAlbumRename(albumID: "a", title: "New",
                                                      folder: FolderRename(from: "Photos/Old", to: "Photos/New"))]
        #expect(!plan.isEmpty && plan.summary(applyRemovals: false, on: "card").contains("rename 1 photo album"))
        // Automatic syncs, and Sync Now.
        for answers in [AutoSyncAnswers(), .withoutReview(plan: plan, manifest: SyncManifest())] {
            #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: answers, on: "card") == .apply)
        }
        var report = SyncReport()
        report.photoAlbumsRenamed = 2
        #expect(report.summary(profile: .q2Pod).contains("2 photo albums renamed"))
    }
}
