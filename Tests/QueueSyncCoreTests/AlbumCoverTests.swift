//
//  AlbumCoverTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for album covers (planning, the JPEG they're written as, writing
//  and removing them on a test card) and for the sync's time estimate.
//  No real library: artwork comes from a fake provider.
//

import CoreGraphics
import Foundation
import ImageIO
import Testing
import os
import UniformTypeIdentifiers
@testable import QueueSyncCore

/// Artwork from a dictionary instead of the library.
struct FakeArtwork: AlbumArtworkProviding {
    let images: [PersistentID: Data]
    func artworkData(for trackID: PersistentID) -> Data? { images[trackID] }
}

/// A test image: `width`×`height`, PNG with transparency by default.
func makeImage(width: Int, height: Int, type: UTType = .png) -> Data {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(srgbRed: 0.2, green: 0.4, blue: 0.8, alpha: 0.5))
    context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
    let output = NSMutableData()
    let destination = CGImageDestinationCreateWithData(output as CFMutableData, type.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    return output as Data
}

/// A track with artwork, in a given album.
func artTrack(_ id: String, album: String = "Album", number: Int = 1, art: Bool = true,
              fileURL: URL = URL(filePath: "/tmp/none.mp3"), size: UInt64 = 1_000) -> Track {
    var track = makeCopyableTrack(id: id, title: "Song \(id)", album: album, number: number, size: size, fileURL: fileURL)
    track.hasArtwork = art
    return track
}

@Suite("Album covers")
struct AlbumCoverTests {

    func files(_ paths: [CardPath]) -> [String: CardFile] {
        Dictionary(paths.map { (CardLayout.caseKey($0), CardFile(path: $0, size: 10)) }, uniquingKeysWith: { a, _ in a })
    }

    @Test("One cover per album folder, from the first track with artwork", arguments: SyncProfiles.withAlbumCovers)
    func onePerFolder(profile: DeviceProfile) {
        let tracks = [artTrack("B", number: 2), artTrack("A", number: 1, art: false), artTrack("C", album: "Other")]
        let paths: [PersistentID: CardPath] = ["A": profile.music("Artist/Album/01 A.mp3"), "B": profile.music("Artist/Album/02 B.mp3"),
                                               "C": profile.music("Artist/Other/01 C.mp3")]
        let writes = AlbumCovers.plan(tracks: tracks, finalPaths: paths, manifest: SyncManifest(), cardFiles: [:], covers: profile.albumCovers!)
        #expect(writes.map(\.path) == [profile.music("Artist/Album/\(profile.albumCovers!.fileName)"), profile.music("Artist/Other/\(profile.albumCovers!.fileName)")])
        #expect(writes.first?.trackID == "B") // A has no artwork
    }

    @Test("Albums without artwork get no cover", arguments: SyncProfiles.withAlbumCovers)
    func noArtwork(profile: DeviceProfile) {
        let writes = AlbumCovers.plan(tracks: [artTrack("A", art: false)], finalPaths: ["A": profile.music("X/Y/01 A.mp3")],
                                      manifest: SyncManifest(), cardFiles: [:], covers: profile.albumCovers!)
        #expect(writes.isEmpty)
    }

    @Test("Your own cover or folder image is never replaced", arguments: SyncProfiles.withAlbumCovers)
    func respectsOwnArt(profile: DeviceProfile) throws {
        let covers = try #require(profile.albumCovers)
        for name in [covers.fileName, covers.fileName.uppercased()] + covers.folderArtworkNames {
            let writes = AlbumCovers.plan(tracks: [artTrack("A")], finalPaths: ["A": profile.music("X/Y/01 A.mp3")],
                                          manifest: SyncManifest(), cardFiles: files([profile.music("X/Y/\(name)")]),
                                          covers: covers)
            #expect(writes.isEmpty, "\(name)")
        }
    }

    @Test("QueueSync's own cover is kept, rewritten if missing or its source changed", arguments: SyncProfiles.withAlbumCovers)
    func ownCover(profile: DeviceProfile) {
        let track = artTrack("A")
        var manifest = SyncManifest()
        manifest.albumCovers = [profile.music("X/Y/\(profile.albumCovers!.fileName)"): .init(sourceKey: AlbumCovers.sourceKey(for: track), writtenAt: .now)]
        let paths: [PersistentID: CardPath] = ["A": profile.music("X/Y/01 A.mp3")]
        #expect(AlbumCovers.plan(tracks: [track], finalPaths: paths, manifest: manifest,
                                 cardFiles: files([profile.music("X/Y/\(profile.albumCovers!.fileName)")]), covers: profile.albumCovers!).isEmpty)
        #expect(AlbumCovers.plan(tracks: [track], finalPaths: paths, manifest: manifest, cardFiles: [:], covers: profile.albumCovers!).count == 1)
        manifest.albumCovers?[profile.music("X/Y/\(profile.albumCovers!.fileName)")]?.sourceKey = "OTHER@0"
        #expect(AlbumCovers.plan(tracks: [track], finalPaths: paths, manifest: manifest,
                                 cardFiles: files([profile.music("X/Y/\(profile.albumCovers!.fileName)")]), covers: profile.albumCovers!).count == 1)
    }

    @Test("The planner adds covers only when asked, and counts them as work", arguments: SyncProfiles.withAlbumCovers)
    func plannerOption(profile: DeviceProfile) {
        let tracks = [artTrack("A")]
        let selection = resolved(tracks)
        let off = SyncPlanner.plan(selection: selection, allSelectedIDs: ["A"], manifest: SyncManifest(),
                                   cardFiles: [:], layout: CardLayout(profile: profile))
        #expect(off.coverWrites.isEmpty)
        let on = SyncPlanner.plan(selection: selection, allSelectedIDs: ["A"], manifest: SyncManifest(),
                                  cardFiles: [:], layout: CardLayout(profile: profile), albumCovers: profile.albumCovers!)
        #expect(on.coverWrites.map(\.path) == [profile.music("Artist/Album/\(profile.albumCovers!.fileName)")])
        #expect(!on.isEmpty)
    }

    @Test("Covers are baseline RGB JPEGs no bigger than the player's limit", arguments: SyncProfiles.withAlbumCovers)
    func jpegFormat(profile: DeviceProfile) throws {
        let jpeg = try #require(CoverImage.makeJPEG(from: makeImage(width: 2400, height: 1200), maxPixels: profile.albumCovers!.maximumPixels))
        #expect(jpeg.starts(with: [0xFF, 0xD8]))
        let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
        let props = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let side = min(2400, profile.albumCovers!.maximumPixels)
        #expect(props[kCGImagePropertyPixelWidth] as? Int == side)
        #expect(props[kCGImagePropertyPixelHeight] as? Int == side / 2)
        #expect(props[kCGImagePropertyColorModel] as? String == "RGB")
        // Baseline JPEGs have an SOF0 marker (FF C0); progressive ones SOF2 (FF C2).
        let bytes = [UInt8](jpeg)
        let hasSOF0 = zip(bytes, bytes.dropFirst()).contains { $0 == 0xFF && $1 == 0xC0 }
        let hasSOF2 = zip(bytes, bytes.dropFirst()).contains { $0 == 0xFF && $1 == 0xC2 }
        #expect(hasSOF0 && !hasSOF2)
        // Artwork within the limit keeps its size; junk gives nothing.
        let small = try #require(CoverImage.makeJPEG(from: makeImage(width: 300, height: 300, type: .jpeg), maxPixels: profile.albumCovers!.maximumPixels))
        let smallProps = CGImageSourceCopyPropertiesAtIndex(CGImageSourceCreateWithData(small as CFData, nil)!, 0, nil)
            as? [CFString: Any]
        #expect(smallProps?[kCGImagePropertyPixelWidth] as? Int == min(300, profile.albumCovers!.maximumPixels))
        #expect(CoverImage.makeJPEG(from: Data("not an image".utf8), maxPixels: profile.albumCovers!.maximumPixels) == nil)
    }

    @Test("Syncing writes covers, records them, and removes them with their album", arguments: SyncProfiles.withAlbumCovers)
    func executorWritesAndRemoves(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let source = mac.appending(path: "a.mp3")
        try Data(repeating: 7, count: 2_000).write(to: source)
        let track = artTrack("A", fileURL: source, size: 2_000)
        let layout = CardLayout(profile: profile)

        // Sync with covers on.
        var manifest = try SyncManifest.load(from: card.fileSystem)
        var plan = SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: ["A"], manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                    layout: layout, albumCovers: profile.albumCovers!)
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        executor.artwork = FakeArtwork(images: ["A": makeImage(width: 600, height: 600)])
        let seen = OSAllocatedUnfairLock(initialState: [SyncProgress]())
        var report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { progress in
            seen.withLock { $0.append(progress) }
        }
        #expect(report.succeeded && report.coversWritten == 1 && report.albumCoversChanged == 1)
        // One song is one item; the cover is named on its own (#115).
        let progress = seen.withLock { $0 }
        #expect(progress.allSatisfy { $0.itemsTotal == 1 && $0.itemsDone <= 1 && $0.coversTotal == 1 })
        let cover = card.root.appending(path: profile.music("Artist/Album/\(profile.albumCovers!.fileName)"))
        #expect(FileManager.default.fileExists(atPath: cover.path))
        manifest = try SyncManifest.load(from: card.fileSystem)
        #expect(manifest.albumCovers?[profile.music("Artist/Album/\(profile.albumCovers!.fileName)")] != nil)

        // A repeat sync has nothing to do.
        plan = SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: ["A"], manifest: manifest,
                                cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                layout: layout, albumCovers: profile.albumCovers!)
        #expect(plan.isEmpty)

        // Deselect the album and apply removals: the cover and folder go too.
        plan = SyncPlanner.plan(selection: resolved([]), allSelectedIDs: [], manifest: manifest,
                                cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                layout: layout, albumCovers: profile.albumCovers!)
        var options = SyncOptions(); options.applyRemovals = true
        let removing = ProgressRecorder()
        report = await executor.run(plan: plan, manifest: manifest, options: options) { removing.add($0) }
        #expect(report.succeeded && report.coversRemoved == 1)
        // #177: the cover isn't in the plan (its folder emptied), yet it
        // gets its own step and count, which then ends.
        #expect(plan.coverRemovals.isEmpty)
        // Ready to Sync still counts it, from the plan (preview only).
        #expect(EmptiedFolderCovers.find(plan: plan, manifest: manifest) { _ in true }
            == [profile.music("Artist/Album/\(profile.albumCovers!.fileName)")])
        #expect(removing.all.contains { $0.isRemovingCovers && $0.coverRemovalsTotal == 1
            && $0.currentItem == "Removing covers…" })
        #expect(removing.all.last?.isRemovingCovers == false)
        #expect(removing.all.last?.coverRemovalsDone == 1)
        #expect(!FileManager.default.fileExists(atPath: cover.path))
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: profile.music("Artist/Album")).path))
        #expect(try SyncManifest.load(from: card.fileSystem).albumCovers?.isEmpty ?? true)
    }

    @Test("Ready to Sync counts the covers whose album leaves, as the sync removes them", arguments: SyncProfiles.withAlbumCovers)
    func previewCountsEmptiedFolderCovers(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let sources = ["A", "B", "C"].map { mac.appending(path: "\($0).mp3") }
        for source in sources { try Data(repeating: 3, count: 1_200).write(to: source) }
        // One and Two each hold a song; Three holds two.
        let a = artTrack("A", album: "One", fileURL: sources[0], size: 1_200)
        let b = artTrack("B", album: "Two", fileURL: sources[1], size: 1_200)
        let c1 = artTrack("C", album: "Three", number: 1, fileURL: sources[2], size: 1_200)
        let c2 = artTrack("D", album: "Three", number: 2, fileURL: sources[2], size: 1_200)
        let covers = try #require(profile.albumCovers)
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        executor.artwork = FakeArtwork(images: Dictionary(uniqueKeysWithValues: ["A", "B", "C", "D"].map {
            ($0, makeImage(width: 64, height: 64)) }))
        func plan(_ tracks: [Track], covers on: Bool = true) throws -> (SyncPlan, SyncManifest) {
            let manifest = try SyncManifest.load(from: card.fileSystem)
            let plan = SyncPlanner.plan(selection: resolved(tracks), allSelectedIDs: Set(tracks.map(\.id)), manifest: manifest,
                                        cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                        layout: CardLayout(profile: profile), albumCovers: on ? covers : nil)
            return (plan, manifest)
        }
        var options = SyncOptions(); options.applyRemovals = true

        let (first, firstManifest) = try plan([a, b, c1, c2])
        #expect(await executor.run(plan: first, manifest: firstManifest, options: options) { _ in }.coversWritten == 3)

        // Stop syncing One, and one of Three's two songs: only One's cover
        // goes, and the preview says so before the sync does it.
        let (second, manifest) = try plan([b, c1])
        let oneCover = profile.music("Artist/One/\(covers.fileName)")
        #expect(second.coverRemovals.isEmpty)
        #expect(EmptiedFolderCovers.find(plan: second, manifest: manifest) { _ in true } == [oneCover])
        let report = await executor.run(plan: second, manifest: manifest, options: options) { _ in }
        #expect(report.succeeded && report.coversRemoved == 1)
        #expect(try SyncManifest.load(from: card.fileSystem).albumCovers?.keys.sorted()
            == [profile.music("Artist/Three/\(covers.fileName)"), profile.music("Artist/Two/\(covers.fileName)")])

        // Covers turned off: already in coverRemovals, never counted twice.
        let (off, offManifest) = try plan([b], covers: false)
        #expect(off.coverRemovals.count == 2)
        #expect(EmptiedFolderCovers.find(plan: off, manifest: offManifest) { _ in true }.isEmpty)
    }

    @Test("A cover whose file is gone isn't listed or counted, and leaves the record (#341)",
          arguments: SyncProfiles.withAlbumCovers, [false, true])
    func goneCover(profile: DeviceProfile, turnedOff: Bool) async throws {
        var sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        #expect(await sync.run(try sync.plan(covers: true)).coversWritten == 3)
        let one = sync.cover("One")
        try FileManager.default.removeItem(at: sync.url(one))
        let isOnCard = { [sync] (path: CardPath) in sync.exists(path) }
        // Covers off, or album One left out with its song already gone.
        if !turnedOff {
            try FileManager.default.removeItem(at: sync.url(sync.profile.music("Artist/One")))
            sync.tracks.removeFirst()
        }
        var (plan, manifest) = try sync.plan(covers: !turnedOff)
        plan.forgetMissingCovers(isOnCard: isOnCard)
        plan.coversInEmptiedFolders = EmptiedFolderCovers.find(plan: plan, manifest: manifest, isOnCard: isOnCard)
        #expect(plan.coversInEmptiedFolders.isEmpty)
        #expect(plan.coverRemovals == (turnedOff ? [sync.cover("Three"), sync.cover("Two")] : []))
        #expect(plan.forgottenCovers == (turnedOff ? [one] : []))
        #expect(!plan.isEmpty)
        let report = await sync.run((plan, manifest))
        #expect(report.succeeded && report.coversRemoved == (turnedOff ? 2 : 0))
        #expect(report.albumCoversChanged == (turnedOff ? 2 : 0))
        #expect(try sync.record().albumCovers?[one] == nil)
        // A picture the user puts there later is theirs.
        if turnedOff {
            try Data("mine".utf8).write(to: sync.url(one))
            #expect(try sync.plan().0.isEmpty)
        }
    }

    @Test("Turning covers on adds them; turning them off removes only QueueSync's", arguments: SyncProfiles.withAlbumCovers)
    func toggling(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let sourceA = mac.appending(path: "a.mp3"), sourceB = mac.appending(path: "b.mp3")
        try Data(repeating: 1, count: 1_500).write(to: sourceA)
        try Data(repeating: 2, count: 1_600).write(to: sourceB)
        let tracks = [artTrack("A", album: "One", fileURL: sourceA, size: 1_500),
                      artTrack("B", album: "Two", fileURL: sourceB, size: 1_600)]
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        executor.artwork = FakeArtwork(images: ["A": makeImage(width: 64, height: 64),
                                                "B": makeImage(width: 64, height: 64)])
        func sync(covers: Bool) async throws -> (SyncPlan, SyncReport) {
            let manifest = try SyncManifest.load(from: card.fileSystem)
            let plan = SyncPlanner.plan(selection: resolved(tracks), allSelectedIDs: ["A", "B"], manifest: manifest,
                                        cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                        layout: CardLayout(profile: profile), albumCovers: covers ? profile.albumCovers! : nil)
            let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
            return (plan, report)
        }
        let coverOne = card.root.appending(path: profile.music("Artist/One/\(profile.albumCovers!.fileName)"))
        let ownCover = card.root.appending(path: profile.music("Artist/Two/folder.jpg"))

        // Off: songs only, no covers.
        var (plan, report) = try await sync(covers: false)
        #expect(plan.coverWrites.isEmpty && plan.coverRemovals.isEmpty && report.added == 2)
        #expect(!FileManager.default.fileExists(atPath: coverOne.path))
        // The user adds their own art to album Two.
        try Data("mine".utf8).write(to: ownCover)

        // Turned on later: covers for the songs already on the card (not Two).
        (plan, report) = try await sync(covers: true)
        #expect(plan.copies.isEmpty && plan.coverWrites.map(\.path) == [profile.music("Artist/One/\(profile.albumCovers!.fileName)")])
        #expect(report.coversWritten == 1 && FileManager.default.fileExists(atPath: coverOne.path))

        // Turned off again: QueueSync's cover goes; songs and the user's art stay.
        (plan, report) = try await sync(covers: false)
        #expect(plan.coverRemovals == [profile.music("Artist/One/\(profile.albumCovers!.fileName)")])
        #expect(report.succeeded && report.coversRemoved == 1)
        #expect(!FileManager.default.fileExists(atPath: coverOne.path))
        #expect(FileManager.default.fileExists(atPath: card.root.appending(path: profile.music("Artist/One/01 Song A.mp3")).path))
        #expect(try Data(contentsOf: ownCover) == Data("mine".utf8))
        #expect(try SyncManifest.load(from: card.fileSystem).albumCovers?.isEmpty ?? true)

        // And nothing left to do while off.
        (plan, _) = try await sync(covers: false)
        #expect(plan.isEmpty)
    }

    @Test("A user's own file with the cover's name is never touched by syncing", arguments: SyncProfiles.withAlbumCovers)
    func executorLeavesUserCover(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let folder = card.root.appending(path: profile.music("Artist/Album"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: folder.appending(path: profile.albumCovers!.fileName))
        try Data(repeating: 1, count: 1_000).write(to: folder.appending(path: "01 Song A.mp3"))
        let track = artTrack("A")
        let manifest = try SyncManifest.load(from: card.fileSystem)
        let plan = SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: ["A"], manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                    layout: CardLayout(profile: profile), albumCovers: profile.albumCovers!)
        #expect(plan.coverWrites.isEmpty)
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        executor.artwork = FakeArtwork(images: ["A": makeImage(width: 100, height: 100)])
        _ = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(try Data(contentsOf: folder.appending(path: profile.albumCovers!.fileName)) == Data("mine".utf8))
    }

    @Test("A user's cover added after the preview is kept, and stays theirs (#153)",
          arguments: SyncProfiles.withAlbumCovers, [false, true])
    func coverAddedAfterPreview(profile: DeviceProfile, recordedBefore: Bool) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let source = mac.appending(path: "a.mp3")
        try Data(repeating: 7, count: 2_000).write(to: source)
        let track = artTrack("A", fileURL: source, size: 2_000)
        let path = profile.music("Artist/Album/\(profile.albumCovers!.fileName)")
        let cover = card.root.appending(path: path)
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        executor.artwork = FakeArtwork(images: ["A": makeImage(width: 100, height: 100)])
        func makePlan() throws -> (SyncPlan, SyncManifest) {
            let manifest = try SyncManifest.load(from: card.fileSystem)
            let plan = SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: ["A"], manifest: manifest,
                                        cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                        layout: CardLayout(profile: profile), albumCovers: profile.albumCovers!)
            return (plan, manifest)
        }
        if recordedBefore {
            // QueueSync wrote a cover here once, and it was deleted by hand.
            let (first, manifest) = try makePlan()
            #expect(await executor.run(plan: first, manifest: manifest, options: SyncOptions()) { _ in }.coversWritten == 1)
            try FileManager.default.removeItem(at: cover)
        }

        let (plan, manifest) = try makePlan()
        #expect(plan.coverWrites.map(\.path) == [path])
        try FileManager.default.createDirectory(at: cover.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: cover)
        let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.coversWritten == 0 && report.errors.count == 1 && report.ranToEnd)
        #expect(try Data(contentsOf: cover) == Data("mine".utf8))
        #expect(try SyncManifest.load(from: card.fileSystem).albumCovers?[path] == nil)

        // The next sync sees the user's picture and leaves it alone.
        let (next, _) = try makePlan()
        #expect(next.isEmpty)
    }

    @Test("A changed cover still replaces QueueSync's own", arguments: SyncProfiles.withAlbumCovers)
    func changedCoverReplacesOwn(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let source = mac.appending(path: "a.mp3")
        try Data(repeating: 7, count: 2_000).write(to: source)
        let track = artTrack("A", fileURL: source, size: 2_000)
        let path = profile.music("Artist/Album/\(profile.albumCovers!.fileName)")
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        for isUpdate in [false, true] {
            executor.artwork = FakeArtwork(images: ["A": makeImage(width: isUpdate ? 80 : 100, height: 100)])
            var manifest = try SyncManifest.load(from: card.fileSystem)
            // As if the album's artwork had changed since.
            if isUpdate { manifest.albumCovers?[path] = SyncManifest.CoverEntry(sourceKey: "old", writtenAt: .now) }
            let plan = SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: ["A"], manifest: manifest,
                                        cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                        layout: CardLayout(profile: profile), albumCovers: profile.albumCovers!)
            #expect(plan.coverWrites.map(\.isUpdate) == [isUpdate])
            let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
            #expect(report.succeeded && report.coversWritten == 1 && report.coversUpdated == (isUpdate ? 1 : 0))
        }
    }
}

@Suite("Time remaining")
struct TimeRemainingTests {

    @Test("Waits for enough data, then estimates from the copying speed")
    func estimates() {
        var estimator = TimeRemainingEstimator()
        let total: UInt64 = 1_000_000_000
        #expect(estimator.update(bytesCopied: 0, totalBytes: total, at: 0) == nil)
        #expect(estimator.update(bytesCopied: 10_000_000, totalBytes: total, at: 100) == nil) // starts here
        #expect(estimator.update(bytesCopied: 40_000_000, totalBytes: total, at: 105) == nil) // too soon
        // 10 MB/s steady: 200 MB copied 20 s after starting at 10 MB.
        let remaining = estimator.update(bytesCopied: 210_000_000, totalBytes: total, at: 120)
        #expect(remaining.map { abs($0 - 79) < 1 } == true)
    }

    /// Feeds 10 MB/s for two minutes (starting at 10 MB), then returns
    /// the estimator and the bytes copied so far.
    private static func steadyTwoMinutes(total: UInt64) -> (TimeRemainingEstimator, UInt64) {
        var estimator = TimeRemainingEstimator()
        var bytes: UInt64 = 10_000_000
        for second in stride(from: 0, through: 120, by: 10) {
            bytes = 10_000_000 + UInt64(second) * 10_000_000
            _ = estimator.update(bytesCopied: bytes, totalBytes: total, at: TimeInterval(second))
        }
        return (estimator, bytes)
    }

    @Test("A burst into the write cache barely lowers the estimate (#148)")
    func cacheBurst() throws {
        let total: UInt64 = 10_000_000_000
        var (estimator, bytes) = Self.steadyTwoMinutes(total: total)
        bytes += 600_000_000 // a large file "copied" in 5 s
        let estimate = estimator.update(bytesCopied: bytes, totalBytes: total, at: 125)
        let remaining = try #require(estimate)
        let fromAverage = Double(total - bytes) / (Double(bytes - 10_000_000) / 125)
        #expect(remaining >= 0.8 * fromAverage)
        #expect(remaining <= fromAverage)
    }

    @Test("A flush with no progress barely raises the estimate (#148)")
    func flushStall() throws {
        let total: UInt64 = 10_000_000_000
        var (estimator, bytes) = Self.steadyTwoMinutes(total: total)
        bytes += 1_000_000 // a minute flushing, then the next chunk
        let estimate = estimator.update(bytesCopied: bytes, totalBytes: total, at: 180)
        let remaining = try #require(estimate)
        let fromAverage = Double(total - bytes) / (Double(bytes - 10_000_000) / 180)
        #expect(remaining >= fromAverage)
        #expect(remaining <= 1.2 * fromAverage)
    }

    @Test("An out-of-order (smaller) sample is ignored instead of crashing")
    func outOfOrder() {
        var estimator = TimeRemainingEstimator()
        let total: UInt64 = 1_000_000_000
        _ = estimator.update(bytesCopied: 50_000_000, totalBytes: total, at: 100)
        _ = estimator.update(bytesCopied: 80_000_000, totalBytes: total, at: 105)
        #expect(estimator.update(bytesCopied: 20_000_000, totalBytes: total, at: 106) == nil)
        #expect(estimator.update(bytesCopied: 250_000_000, totalBytes: total, at: 120) != nil)
    }

    @Test("Album covers get their own estimate, counted in covers")
    func covers() {
        var estimator = TimeRemainingEstimator.forCovers()
        #expect(estimator.update(bytesCopied: 1, totalBytes: 601, at: 0) == nil) // starts here
        #expect(estimator.update(bytesCopied: 10, totalBytes: 601, at: 3) == nil) // too soon
        // 2 covers a second: 600 left after 10 more seconds → about 5 minutes.
        let remaining = estimator.update(bytesCopied: 21, totalBytes: 601, at: 10)
        #expect(remaining.map { abs($0 - 290) < 1 } == true)
    }

    @Test("The progress bar follows the covers during the cover step")
    func coverFraction() {
        var progress = SyncProgress(totalOperations: 10, totalBytes: 100, coversTotal: 4)
        progress.bytesCopied = 100
        #expect(progress.fractionComplete == 1)
        progress.isAddingCovers = true
        progress.coversDone = 1
        #expect(progress.fractionComplete == 0.25)
    }

    @Test("The progress bar follows the covers while they're removed (#177)")
    func coverRemovalFraction() {
        var progress = SyncProgress(totalOperations: 10, totalBytes: 100)
        progress.bytesCopied = 100
        progress.coverRemovalsTotal = 4
        progress.isRemovingCovers = true
        progress.coverRemovalsDone = 1
        #expect(progress.fractionComplete == 0.25)
        progress.isRemovingCovers = false
        #expect(progress.fractionComplete == 1)
    }

    @Test("Removals get their own estimate, counted in files (#62)")
    func removals() {
        var estimator = TimeRemainingEstimator.forRemovals()
        #expect(estimator.update(bytesCopied: 0, totalBytes: 3_000, at: 0) == nil) // nothing yet
        #expect(estimator.update(bytesCopied: 1, totalBytes: 3_000, at: 1) == nil) // starts here
        #expect(estimator.update(bytesCopied: 50, totalBytes: 3_000, at: 4) == nil) // too soon
        // 50 files a second: 2,500 left → about 50 seconds.
        let remaining = estimator.update(bytesCopied: 501, totalBytes: 3_000, at: 11)
        #expect(remaining.map { abs($0 - 50) < 1 } == true)
    }

    @Test("The progress bar follows the removals during the removal step (#62)")
    func removalFraction() {
        var progress = SyncProgress(totalOperations: 10, totalBytes: 100, removalsTotal: 8)
        progress.isRemoving = true
        progress.removalsDone = 2
        #expect(progress.fractionComplete == 0.25)
        progress.isRemoving = false
        #expect(progress.fractionComplete == 0) // copying starts from empty
    }

    @Test("No copying, no estimate")
    func nothingToCopy() {
        var estimator = TimeRemainingEstimator()
        #expect(estimator.update(bytesCopied: 0, totalBytes: 0, at: 50) == nil)
    }

    static let wordings: [(Double, String)] = [
        (30, "Less than a minute remaining"), (89, "About 1 minute remaining"),
        (720, "About 12 minutes remaining"), (3600, "About 1 hour remaining"),
        (4920, "About 1 hour 20 minutes remaining"), (10680, "About 3 hours remaining"),
    ]

    @Test("Friendly wording", arguments: wordings)
    func wording(seconds: Double, text: String) {
        #expect(TimeRemainingEstimator.describe(seconds) == text)
        #expect(TimeRemainingEstimator.describe(seconds, bytesPerSecond: nil) == text)
        #expect(TimeRemainingEstimator.describe(seconds, bytesPerSecond: 38_200_000) == "\(text) · 38 MB/s")
    }

    // MARK: The copying speed (#399)

    @Test("The speed is known when the time is, and fits what was copied")
    func speed() throws {
        var estimator = TimeRemainingEstimator()
        _ = estimator.update(bytesCopied: 10_000_000, totalBytes: 1_000_000_000, at: 100)
        _ = estimator.update(bytesCopied: 60_000_000, totalBytes: 1_000_000_000, at: 105)
        #expect(estimator.shownSpeed == nil)
        _ = estimator.update(bytesCopied: 210_000_000, totalBytes: 1_000_000_000, at: 120)
        #expect(abs(try #require(estimator.shownSpeed) - 10_000_000) < 1_000)
    }

    @Test("The speed on screen changes every five seconds at most")
    func speedHeld() throws {
        var (estimator, bytes) = Self.steadyTwoMinutes(total: 10_000_000_000)
        let before = try #require(estimator.shownSpeed)
        bytes += 200_000_000
        _ = estimator.update(bytesCopied: bytes, totalBytes: 10_000_000_000, at: 122)
        #expect(estimator.shownSpeed == before)
        _ = estimator.update(bytesCopied: bytes + 1_000_000, totalBytes: 10_000_000_000, at: 125)
        #expect(try #require(estimator.shownSpeed) > before)
    }

    @Test("Bursts into the write cache and flushes don't swing the speed (#148)")
    func speedSteady() throws {
        var (estimator, bytes) = Self.steadyTwoMinutes(total: 10_000_000_000)
        bytes += 600_000_000 // a large file "copied" in 5 s
        _ = estimator.update(bytesCopied: bytes, totalBytes: 10_000_000_000, at: 125)
        let burst = try #require(estimator.shownSpeed), average = Double(bytes - 10_000_000) / 125
        #expect(burst >= average && burst <= 1.25 * average)
        // A minute of flushing, then the next chunk.
        _ = estimator.update(bytesCopied: bytes + 1_000_000, totalBytes: 10_000_000_000, at: 185.5)
        let flush = try #require(estimator.shownSpeed), after = Double(bytes - 9_000_000) / 185.5
        #expect(flush >= 0.87 * after && flush <= after)
    }

    static let speeds: [(Double, String)] = [
        (300, "1 KB/s"), (640_000, "640 KB/s"), (999_400, "999 KB/s"), (999_700, "1 MB/s"),
        (1_600_000, "2 MB/s"), (38_400_000, "38 MB/s"), (420_000_000, "420 MB/s"),
    ]

    @Test("Speeds are whole numbers", arguments: speeds)
    func speedWording(speed: Double, text: String) {
        #expect(TimeRemainingEstimator.describeSpeed(speed) == text)
    }

    @Test("The speed shows only while files are copied, not for removals, covers or the end")
    func onlyWhileCopying() {
        var progress = SyncProgress(totalOperations: 10, totalBytes: 100, coversTotal: 4, removalsTotal: 8)
        progress.bytesCopied = 50
        #expect(progress.isCopyingFiles)
        progress.isRemoving = true
        #expect(!progress.isCopyingFiles)
        progress.isRemoving = false
        progress.isRemovingCovers = true
        #expect(!progress.isCopyingFiles)
        progress.isRemovingCovers = false
        progress.isAddingCovers = true
        #expect(!progress.isCopyingFiles)
        progress.isAddingCovers = false
        progress.bytesCopied = 100
        #expect(!progress.isCopyingFiles)
        #expect(!SyncProgress(totalOperations: 3, totalBytes: 0).isCopyingFiles)
    }
}
