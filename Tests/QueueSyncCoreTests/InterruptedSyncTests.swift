//
//  InterruptedSyncTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for a sync that's cut off while it writes covers or playlists
//  (#280): the next one must know every file as QueueSync's. An
//  interruption is made by stopping the sync at a chosen moment and putting
//  back the record that was on the card then, as if the app had been killed
//  or the card pulled out.
//
//  SAFETY
//  Temp folders only.
//

import Foundation
import Testing
import os
@testable import QueueSyncCore

/// A card, songs in albums One to Four (A to D), and syncs that can be cut off.
struct InterruptibleSync {
    let card: TestCard
    let mac: URL
    let logs: URL
    var tracks: [Track]
    /// Chosen songs that can't be copied.
    var skipped: [Track] = []
    /// The size of every album's picture, so a changed one shows.
    var pictureSize = 64
    var profile: DeviceProfile { card.profile }

    init(_ profile: DeviceProfile, albums: [String] = ["One", "Two", "Three"]) throws {
        card = try TestCard(profile: profile)
        mac = try makeTempFolder()
        logs = try makeTempFolder()
        var tracks: [Track] = []
        for (index, album) in albums.enumerated() {
            let id = ["A", "B", "C", "D"][index]
            let url = mac.appending(path: "\(id).mp3")
            try Data(repeating: UInt8(index + 1), count: 1_000 + index).write(to: url)
            tracks.append(artTrack(id, album: album, fileURL: url, size: UInt64(1_000 + index)))
        }
        self.tracks = tracks
    }

    func cleanUp() {
        card.cleanUp()
        try? FileManager.default.removeItem(at: mac)
        try? FileManager.default.removeItem(at: logs)
    }

    // MARK: Card contents

    func url(_ path: CardPath) -> URL { card.root.appending(path: path) }
    func exists(_ path: CardPath) -> Bool { FileManager.default.fileExists(atPath: url(path).path) }
    func record() throws -> SyncManifest { try SyncManifest.load(from: card.fileSystem) }
    func cover(_ album: String) -> CardPath { profile.music("Artist/\(album)/\(profile.albumCovers!.fileName)") }

    /// The playlist files on the card, by the name on the player.
    func playlistsOnCard() -> Set<String> {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url(profile.playlists!.folderName).path)) ?? []
        return Set(names.filter { $0.hasSuffix("." + profile.playlists!.format.fileExtension) }
            .map { ($0 as NSString).deletingPathExtension })
    }

    // MARK: Syncing

    /// Plans from the record that's on the card now.
    func plan(_ playlists: [Playlist] = [], covers: Bool = false, onlyChanged: Bool = false,
              music: (any AlbumArtworkProviding)? = nil) throws -> (SyncPlan, SyncManifest) {
        let manifest = try record()
        let selection = ResolvedSelection(tracksToSync: tracks, skippedTracks: skipped, playlists: playlists, missingSelectionCount: 0)
        var plan = SyncPlanner.plan(selection: selection, allSelectedIDs: Set((tracks + skipped).map(\.id)), manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                    playlistFolderFiles: profile.playlists.map {
                                        CardScanner.scan(folder: $0.folderName, on: card.fileSystem) } ?? [:],
                                    layout: CardLayout(profile: profile), albumCovers: covers ? profile.albumCovers : nil,
                                    coverWasReplaced: card.fileSystem.coverWasReplaced(at:entry:), artwork: music)
        plan.playlistPlan.applyImportSettings(onlyChanged: onlyChanged, reimportAll: false, profile: profile)
        PlaylistWriter.dropUnchangedWrites(in: &plan, manifest: manifest, profile: profile,
                                           isDamaged: card.fileSystem.playlistIsDamaged(at:stamp:)) {
            try? Data(contentsOf: card.fileSystem.urlForReading($0))
        }
        return (plan, manifest)
    }

    func run(_ planned: (SyncPlan, SyncManifest), artwork: [PersistentID: Data]? = nil, imported: Bool = false,
             removing: Bool = false, onProgress: @escaping @Sendable (SyncProgress) -> Void = { _ in }) async -> SyncReport {
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let picture = makeImage(width: pictureSize, height: pictureSize)
        executor.artwork = FakeArtwork(images: artwork ?? Dictionary(uniqueKeysWithValues: tracks.map { ($0.id, picture) }))
        var options = SyncOptions()
        options.playlistsWereImported = imported
        if removing { options.applyRemovals = true }
        return await executor.run(plan: planned.0, manifest: planned.1, options: options, onProgress: onProgress)
    }

    /// Runs `action` once, the first time `reached` is true. Whatever comes
    /// next in the sync hasn't started yet.
    func run(_ planned: (SyncPlan, SyncManifest), when reached: @escaping @Sendable () -> Bool,
             _ action: @escaping @Sendable () -> Void) async -> SyncReport {
        let done = OSAllocatedUnfairLock(initialState: false)
        return await run(planned) { _ in
            guard !done.withLock({ $0 }), reached() else { return }
            done.withLock { $0 = true }
            action()
        }
    }

    /// Cancels the sync the first time `reached` is true. In a task of its
    /// own, so the test itself isn't canceled.
    func cancel(_ planned: (SyncPlan, SyncManifest), when reached: @escaping @Sendable () -> Bool,
                atThatMoment action: @escaping @Sendable () -> Void = {}) async -> SyncReport {
        await Task {
            await run(planned, when: reached) {
                action()
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }.value
    }

    /// Cuts the sync off the first time `reached` is true: nothing more is
    /// written, and the record is the one on the card at that moment.
    func interrupt(_ planned: (SyncPlan, SyncManifest), when reached: @escaping @Sendable () -> Bool) async throws {
        let recordURL = url(SyncManifest.path(for: profile))
        let atThatMoment = OSAllocatedUnfairLock<Data?>(initialState: nil)
        let report = await cancel(planned, when: reached) {
            atThatMoment.withLock { $0 = try? Data(contentsOf: recordURL) }
        }
        #expect(report.wasCancelled)
        if let data = atThatMoment.withLock({ $0 }) {
            try data.write(to: recordURL)
        } else {
            try FileManager.default.removeItem(at: recordURL)
        }
    }
}

@Suite("Photos, covers, playlists and the record are flushed before they get their name (#363, #349)")
struct FlushedBeforeRenameTests {

    @Test("A file is complete in the temp folder when it's flushed, and has its real name only after")
    func order() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let path = card.profile.music("A/B/cover.jpg"), url = card.root.appending(path: path)
        try card.fileSystem.writeAtomically(Data("old".utf8), to: path)
        let seen = OSAllocatedUnfairLock<[(size: Int, atPath: Data?)]>(initialState: [])
        var fileSystem = card.fileSystem
        fileSystem.flush = { handle in
            var info = stat()
            fstat(handle.fileDescriptor, &info)
            let flushed = (Int(info.st_size), try? Data(contentsOf: url))
            seen.withLock { $0.append(flushed) }
        }
        try fileSystem.writeAtomically(Data(count: 5_000), to: path)
        let flushes = seen.withLock { $0 }
        #expect(flushes.map(\.size) == [5_000] && flushes.first?.atPath == Data("old".utf8))
        #expect(try Data(contentsOf: url) == Data(count: 5_000))
    }

    @Test("If the flush fails, the old file stays and no temp file is left")
    func failure() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let path = card.profile.music("A/B/cover.jpg"), url = card.root.appending(path: path)
        try card.fileSystem.writeAtomically(Data("old".utf8), to: path)
        var fileSystem = card.fileSystem
        fileSystem.flush = { _ in throw POSIXError(.EIO) }
        #expect(throws: POSIXError.self) { try fileSystem.writeAtomically(Data("new".utf8), to: path) }
        #expect(try Data(contentsOf: url) == Data("old".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: card.root.appending(path: fileSystem.tempFolder).path).isEmpty)
    }

    @Test("The new record is complete when it's flushed, and replaces the old one only after (#349)")
    func recordOrder() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let url = card.root.appending(path: SyncManifest.path(for: card.profile))
        var manifest = SyncManifest()
        try manifest.save(to: card.fileSystem)
        let old = try Data(contentsOf: url)
        let seen = OSAllocatedUnfairLock<[(flushed: Data?, atPath: Data?)]>(initialState: [])
        var fileSystem = card.fileSystem
        fileSystem.flush = { handle in
            let state = (Self.contents(of: handle), try? Data(contentsOf: url))
            seen.withLock { $0.append(state) }
        }
        manifest.playlistFiles["1"] = card.profile.music("Alpha.m3u8")
        try manifest.save(to: fileSystem)
        let new = try Data(contentsOf: url), flushes = seen.withLock { $0 }
        #expect(new != old && flushes.count == 1)
        #expect(flushes.first?.flushed == new && flushes.first?.atPath == old)
    }

    @Test("If the record's flush fails, the old record stays and no temp file is left (#349)")
    func recordFailure() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let url = card.root.appending(path: SyncManifest.path(for: card.profile))
        var manifest = SyncManifest()
        try manifest.save(to: card.fileSystem)
        let old = try Data(contentsOf: url)
        var fileSystem = card.fileSystem
        fileSystem.flush = { _ in throw POSIXError(.EIO) }
        manifest.playlistFiles["1"] = card.profile.music("Alpha.m3u8")
        #expect(throws: POSIXError.self) { try manifest.save(to: fileSystem) }
        #expect(try Data(contentsOf: url) == old)
        #expect(try FileManager.default.contentsOfDirectory(atPath: card.root.appending(path: fileSystem.tempFolder).path).isEmpty)
    }

    /// What's in the file now, read by its path: the handle only writes.
    private static func contents(of handle: FileHandle) -> Data? {
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(handle.fileDescriptor, F_GETPATH, &path) == 0 else { return nil }
        return try? Data(contentsOf: URL(fileURLWithFileSystemRepresentation: path, isDirectory: false, relativeTo: nil))
    }

    @Test("A sync flushes each cover and playlist once, and the record at every save", arguments: SyncProfiles.withAlbumCovers)
    func wholeSync(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let playlists = profile.playlists == nil ? [] : [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"])]
        let planned = try sync.plan(playlists, covers: true)
        let count = OSAllocatedUnfairLock(initialState: (records: 0, others: 0))
        var fileSystem = sync.card.fileSystem
        fileSystem.flush = { handle in
            let isRecord = Self.contents(of: handle)?.first == UInt8(ascii: "{")
            count.withLock { if isRecord { $0.records += 1 } else { $0.others += 1 } }
        }
        var executor = SyncExecutor(fileSystem: fileSystem, deviceName: "Test", logsDirectory: sync.logs)
        let picture = makeImage(width: 64, height: 64)
        executor.artwork = FakeArtwork(images: Dictionary(uniqueKeysWithValues: sync.tracks.map { ($0.id, picture) }))
        let report = await executor.run(plan: planned.0, manifest: planned.1, options: SyncOptions()) { _ in }
        #expect(report.succeeded && report.coversWritten == 3 && report.playlistsWritten == playlists.count)
        let flushes = count.withLock { $0 }
        #expect(flushes.others == 3 + playlists.count)
        // Before the covers, before the playlists, and at the end.
        #expect(flushes.records == (playlists.isEmpty ? 2 : 3))
        #expect(try sync.record().entries.count == 3)
    }
}

@Suite("Covers after an interrupted sync")
struct InterruptedCoverTests {

    @Test("Every cover is known as QueueSync's (#280)", arguments: SyncProfiles.withAlbumCovers)
    func newCovers(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let all = ["One", "Three", "Two"].map(sync.cover)
        let first = try sync.plan(covers: true)
        #expect(first.0.coverWrites.map(\.path) == all)
        try await sync.interrupt(first) { sync.exists(all[0]) }
        #expect(all.map(sync.exists) == [true, false, false])
        #expect(try sync.record().albumCovers?.keys.sorted() == all)

        // The next sync writes the missing ones only.
        let next = try sync.plan(covers: true)
        #expect(next.0.coverWrites.map(\.path) == Array(all.dropFirst()))
        #expect(next.0.coverWrites.allSatisfy { !$0.isUpdate })
        let report = await sync.run(next)
        #expect(report.succeeded && report.coversWritten == 2)
        #expect(try sync.plan(covers: true).0.isEmpty)

        // Turned off, every one of them goes.
        #expect(await sync.run(try sync.plan()).coversRemoved == 3)
        #expect(!all.contains(where: sync.exists))
    }

    @Test("Covers turned off right after the interruption all go", arguments: SyncProfiles.withAlbumCovers)
    func turnedOff(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let all = ["One", "Three", "Two"].map(sync.cover)
        try await sync.interrupt(try sync.plan(covers: true)) { sync.exists(all[1]) }
        let report = await sync.run(try sync.plan())
        #expect(report.succeeded)
        #expect(!all.contains(where: sync.exists))
        #expect(try sync.record().albumCovers?.isEmpty ?? true)
    }

    @Test("A changed picture not written yet is still written by the next sync", arguments: SyncProfiles.withAlbumCovers)
    func update(profile: DeviceProfile) async throws {
        // "Zero" is new in the second sync, so there's a cover to list.
        var sync = try InterruptibleSync(profile, albums: ["One", "Three", "Two", "Zero"]); defer { sync.cleanUp() }
        #expect(await sync.run(try sync.plan(covers: true)).coversWritten == 4)
        try FileManager.default.removeItem(at: sync.url(sync.cover("Zero")))
        var manifest = try sync.record()
        manifest.albumCovers?[sync.cover("Zero")] = nil
        // As if the other albums' artwork had changed since.
        let changed = ["One", "Three", "Two"].map(sync.cover)
        for path in changed { manifest.albumCovers?[path]?.sourceKey = "old" }
        try manifest.save(to: sync.card.fileSystem)
        let old = try Data(contentsOf: sync.url(changed[0]))
        sync.pictureSize = 48

        let second = try sync.plan(covers: true)
        #expect(second.0.coverWrites.map(\.isUpdate) == [true, true, true, false])
        try await sync.interrupt(second) { [sync] in (try? Data(contentsOf: sync.url(changed[0]))) != old }
        #expect(try Data(contentsOf: sync.url(changed[2])) == old)
        #expect(try sync.record().albumCovers?[sync.cover("Zero")] != nil)

        let next = try sync.plan(covers: true)
        #expect(Set(next.0.coverWrites.map(\.path)).isSuperset(of: [changed[1], changed[2], sync.cover("Zero")]))
        #expect(await sync.run(next).succeeded)
        let new = try Data(contentsOf: sync.url(sync.cover("Zero")))
        #expect(new != old)
        for path in changed { #expect(try Data(contentsOf: sync.url(path)) == new) }
        #expect(try sync.plan(covers: true).0.isEmpty)
    }

    @Test("Covers a canceled sync didn't reach aren't in the record", arguments: SyncProfiles.withAlbumCovers)
    func canceled(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let report = await sync.cancel(try sync.plan(covers: true)) { sync.exists(sync.cover("One")) }
        #expect(report.wasCancelled && report.coversWritten == 1)
        #expect(try sync.record().albumCovers?.keys.sorted() == [sync.cover("One")])
    }

    @Test("Albums without a usable picture aren't in the record", arguments: SyncProfiles.withAlbumCovers)
    func noPicture(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        // One's picture is junk, Two and Three have none.
        let report = await sync.run(try sync.plan(covers: true), artwork: ["A": Data("not an image".utf8)])
        #expect(report.succeeded && report.coversWritten == 0)
        #expect(try sync.record().albumCovers == nil)

        // One that was written before and deleted by hand keeps its entry.
        #expect(await sync.run(try sync.plan(covers: true)).coversWritten == 3)
        let before = try sync.record().albumCovers
        try FileManager.default.removeItem(at: sync.url(sync.cover("One")))
        var manifest = try sync.record()
        manifest.albumCovers?[sync.cover("One")]?.sourceKey = "old"
        #expect(await sync.run((try sync.plan(covers: true).0, manifest), artwork: [:]).coversWritten == 0)
        #expect(try sync.record().albumCovers?[sync.cover("One")]?.sourceKey == "old")
        #expect(try sync.record().albumCovers?.keys.sorted() == before?.keys.sorted())
    }

    @Test("A user's cover is never replaced, listed or recorded, whenever it appears",
          arguments: SyncProfiles.withAlbumCovers, [false, true])
    func usersCover(profile: DeviceProfile, afterListing: Bool) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let theirs = sync.cover("Three")
        let theirsURL = sync.url(theirs)
        let first = try sync.plan(covers: true)
        if !afterListing {
            try FileManager.default.createDirectory(at: theirsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("mine".utf8).write(to: theirsURL)
        }
        let listed = OSAllocatedUnfairLock<[CardPath]>(initialState: [])
        let report = await sync.run(first, when: { sync.exists(sync.cover("One")) }) {
            listed.withLock { $0 = (try? sync.record().albumCovers?.keys.sorted()) ?? [] }
            if afterListing { try? Data("mine".utf8).write(to: theirsURL) }
        }
        #expect(listed.withLock { $0 }.contains(theirs) == afterListing)
        #expect(report.coversWritten == 2 && report.errors.count == 1 && report.ranToEnd)
        #expect(try Data(contentsOf: theirsURL) == Data("mine".utf8))
        #expect(try sync.record().albumCovers?.keys.sorted() == [sync.cover("One"), sync.cover("Two")])
        // Covers off: theirs stays.
        #expect(await sync.run(try sync.plan()).coversRemoved == 2)
        #expect(try Data(contentsOf: theirsURL) == Data("mine".utf8))
    }
}

@Suite("Playlists after an interrupted sync")
struct InterruptedPlaylistTests {

    func names(_ manifest: SyncManifest) -> [PersistentID: String] {
        manifest.playlistFiles.mapValues { (($0 as NSString).lastPathComponent as NSString).deletingPathExtension }
    }

    @Test("Every new playlist is on the card once, with its plain name (#280)", arguments: SyncProfiles.withPlaylists)
    func newPlaylists(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"]), makePlaylist("3", "Gamma", ["C"])]
        try await sync.interrupt(try sync.plan(playlists)) { sync.exists(profile.playlistFile("Alpha")) }
        #expect(sync.playlistsOnCard() == ["Alpha"])
        #expect(try names(sync.record()) == ["1": "Alpha", "2": "Beta", "3": "Gamma"])

        #expect(await sync.run(try sync.plan(playlists)).succeeded)
        #expect(sync.playlistsOnCard() == ["Alpha", "Beta", "Gamma"])
        #expect(try names(sync.record()) == ["1": "Alpha", "2": "Beta", "3": "Gamma"])
        #expect(try sync.plan(playlists).0.isEmpty)
    }

    @Test("Renamed playlists have their new name once, and no old file", arguments: SyncProfiles.withPlaylists)
    func renamed(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        #expect(await sync.run(try sync.plan([makePlaylist("1", "One", ["A"]), makePlaylist("2", "Two", ["B"])])).succeeded)
        let after = [makePlaylist("1", "Uno", ["A"]), makePlaylist("2", "Dos", ["B"])]
        try await sync.interrupt(try sync.plan(after)) { sync.exists(profile.playlistFile("Dos")) }
        #expect(sync.playlistsOnCard() == ["Dos"])

        #expect(await sync.run(try sync.plan(after)).succeeded)
        #expect(sync.playlistsOnCard() == ["Uno", "Dos"])
        #expect(try names(sync.record()) == ["1": "Uno", "2": "Dos"])
        #expect(try sync.plan(after).0.isEmpty)
    }

    @Test("Playlists a canceled sync didn't reach aren't in the record", arguments: SyncProfiles.withPlaylists)
    func canceled(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"])]
        let report = await sync.cancel(try sync.plan(playlists)) { sync.exists(profile.playlistFile("Alpha")) }
        #expect(report.wasCancelled && report.playlistsWritten == 1)
        #expect(try names(sync.record()) == ["1": "Alpha"])
    }

    @Test("A renamed playlist not written keeps its old file's entry", arguments: SyncProfiles.withPlaylists)
    func oldEntryBack(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        #expect(await sync.run(try sync.plan([makePlaylist("1", "One", ["A"])])).succeeded)
        let old = sync.url(profile.playlistFile("One")).path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: old)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: old) }

        let after = [makePlaylist("2", "Alpha", ["B"]), makePlaylist("1", "Uno", ["A"])]
        let report = await sync.cancel(try sync.plan(after)) { sync.exists(profile.playlistFile("Alpha")) }
        #expect(report.wasCancelled && report.errors.count == 1)
        #expect(try names(sync.record()) == ["1": "One", "2": "Alpha"])

        // So the next sync removes the old file, once it can.
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: old)
        #expect(await sync.run(try sync.plan(after)).succeeded)
        #expect(sync.playlistsOnCard() == ["Alpha", "Uno"])
    }

    @Test("A user's playlist added after the preview is kept, also when the sync is interrupted",
          arguments: SyncProfiles.withPlaylists)
    func addedAfterPreview(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"])]
        let first = try sync.plan(playlists)
        let theirs = sync.url(profile.playlistFile("Beta"))
        try FileManager.default.createDirectory(at: theirs.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: theirs)
        try await sync.interrupt(first) { sync.exists(profile.playlistFile("Alpha")) }
        #expect(try names(sync.record()) == ["1": "Alpha", "2": "Beta (2)"])

        #expect(await sync.run(try sync.plan(playlists)).succeeded)
        #expect(sync.playlistsOnCard() == ["Alpha", "Beta", "Beta (2)"])
        #expect(try Data(contentsOf: theirs) == Data("mine".utf8))
        #expect(try names(sync.record()) == ["1": "Alpha", "2": "Beta (2)"])
    }

    @Test("A user's playlist added while the playlists are written is kept, and isn't in the record",
          arguments: SyncProfiles.withPlaylists)
    func addedAfterListing(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"])]
        let theirs = sync.url(profile.playlistFile("Beta"))
        let report = await sync.run(try sync.plan(playlists), when: { sync.exists(profile.playlistFile("Alpha")) }) {
            try? Data("mine".utf8).write(to: theirs)
        }
        #expect(report.playlistsWritten == 1 && report.errors.count == 1 && report.ranToEnd)
        #expect(try Data(contentsOf: theirs) == Data("mine".utf8))
        #expect(try names(sync.record()) == ["1": "Alpha"])
    }

    @Test("A file added while the playlists are written is never taken out as imported",
          arguments: SyncProfiles.importingPlaylists)
    func addedAfterListingNotTakenOut(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        // The same songs, so Alpha's file is exactly what Beta's would be.
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["A"])]
        let alpha = sync.url(profile.playlistFile("Alpha")), theirs = sync.url(profile.playlistFile("Beta"))
        let copied = OSAllocatedUnfairLock(initialState: false)
        let report = await sync.run(try sync.plan(playlists, onlyChanged: true), imported: true) { _ in
            guard !copied.withLock({ $0 }), sync.exists(profile.playlistFile("Alpha")) else { return }
            copied.withLock { $0 = true }
            try? FileManager.default.copyItem(at: alpha, to: theirs)
        }
        #expect(copied.withLock { $0 } && report.succeeded && report.playlistsTakenOut == 0)
        #expect(sync.playlistsOnCard() == ["Alpha", "Beta"])
    }

    @Test("No extra save when there's nothing new to list",
          arguments: SyncProfiles.withAlbumCovers.filter { $0.playlists != nil })
    func nothingNew(profile: DeviceProfile) async throws {
        var sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        #expect(await sync.run(try sync.plan([makePlaylist("1", "Alpha", ["A"])], covers: true)).succeeded)
        sync.pictureSize = 48
        // A changed picture and a changed playlist: both replace their own file.
        var manifest = try sync.record()
        manifest.albumCovers?[sync.cover("One")]?.sourceKey = "old"
        try manifest.save(to: sync.card.fileSystem)
        // Every save puts a new file in place, with a number of its own.
        let recordURL = sync.url(SyncManifest.path(for: profile))
        let before = try FileManager.default.attributesOfItem(atPath: recordURL.path)[.systemFileNumber] as? UInt64
        let seen = OSAllocatedUnfairLock<[UInt64?]>(initialState: [])
        let report = await sync.run(try sync.plan([makePlaylist("1", "Alpha", ["A", "B"])], covers: true)) { _ in
            let now = (try? FileManager.default.attributesOfItem(atPath: recordURL.path))?[.systemFileNumber] as? UInt64
            seen.withLock { $0.append(now) }
        }
        #expect(report.succeeded && report.coversWritten == 1 && report.playlistsWritten == 1)
        // Only the last progress comes after the save at the end.
        let numbers = seen.withLock { $0 }
        #expect(numbers.count > 2 && numbers.dropLast().allSatisfy { $0 == before })
        #expect(numbers.last != before)
    }

    @Test("With only new or changed playlists on, they stay up for import until the user says they imported them",
          arguments: SyncProfiles.importingPlaylists)
    func waitingForImport(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"])]
        try await sync.interrupt(try sync.plan(playlists, onlyChanged: true)) { sync.exists(profile.playlistFile("Alpha")) }
        // Alpha is one Ready to Sync asks about; Beta is written now.
        let next = try sync.plan(playlists, onlyChanged: true)
        #expect(next.0.playlistPlan.waitingForImport == 1)
        #expect(next.0.playlistPlan.writes.map(\.nameOnDevice) == ["Beta"])
        #expect(await sync.run(next).succeeded)
        #expect(sync.playlistsOnCard() == ["Alpha", "Beta"])
        #expect(try sync.plan(playlists, onlyChanged: true).0.playlistPlan.waitingForImport == 2)
    }
}
