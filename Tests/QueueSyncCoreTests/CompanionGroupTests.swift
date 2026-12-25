//
//  CompanionGroupTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests that a sync deletes the `._` files beside the covers, playlists and
//  photos it writes together, once each kind is done or the sync stops
//  (#287). The end-of-sync sweep would delete them too, but it says so in
//  the log ("TIDY"), so a log without that line shows it had nothing to do.
//
//  HOW IT WORKS
//  macOS makes no `._` files in a temp folder, so `CompanionPlanter` puts
//  one beside each file as soon as the sync has written it.
//
//  SAFETY
//  Temp folders only.
//

import Foundation
import Testing
import os
@testable import QueueSyncCore

/// Puts a `._` file beside each of `files` once it's on the card, and notes
/// which of them are there at each step of the sync.
final class CompanionPlanter: Sendable {
    let root: URL
    let files: [CardPath]
    private let planted = OSAllocatedUnfairLock<Set<CardPath>>(initialState: [])
    private let steps = OSAllocatedUnfairLock<[(item: String, present: Set<CardPath>)]>(initialState: [])

    init(root: URL, files: [CardPath]) {
        self.root = root
        self.files = files
    }

    func companion(_ path: CardPath) -> URL {
        let url = root.appending(path: path)
        return url.deletingLastPathComponent().appending(path: "._" + url.lastPathComponent)
    }

    /// The files whose companion is on the card now.
    var present: Set<CardPath> { Set(files.filter { FileManager.default.fileExists(atPath: companion($0).path) }) }
    /// The files that got one.
    var all: Set<CardPath> { planted.withLock { $0 } }
    /// The most companions there were at one step.
    var most: Int { steps.withLock { $0.map(\.present.count).max() ?? 0 } }

    /// The companions that were there while `item` was the current item.
    func present(during item: String) -> [Set<CardPath>] {
        steps.withLock { $0.filter { $0.item == item }.map(\.present) }
    }

    /// Call at each step of the sync (`onProgress`).
    func step(_ progress: SyncProgress) {
        for path in files where FileManager.default.fileExists(atPath: root.appending(path: path).path) {
            guard planted.withLock({ $0.insert(path).inserted }) else { continue }
            plant(path)
        }
        let now = present
        steps.withLock { $0.append((progress.currentItem, now)) }
    }

    func plant(_ path: CardPath) {
        try? Data(PathGuard.appleDoubleMagic + [UInt8](repeating: 0, count: 4_092)).write(to: companion(path))
    }
}

/// `true` if the end-of-sync sweep found `._` files to delete.
func sweepFoundFiles(_ report: SyncReport) throws -> Bool {
    try String(contentsOf: #require(report.logURL), encoding: .utf8).contains("TIDY")
}

@Suite("The ._ files of covers and playlists go together")
struct CompanionGroupTests {

    static let profiles = SyncProfiles.withAlbumCovers.filter { $0.playlists != nil }

    private func planter(_ sync: InterruptibleSync, playlists: [String] = []) -> CompanionPlanter {
        CompanionPlanter(root: sync.card.root,
                         files: ["One", "Three", "Two"].map(sync.cover) + playlists.map(sync.profile.playlistFile))
    }

    @Test("Covers' when the last cover is written, playlists' after the last playlist", arguments: profiles)
    func finished(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let planter = planter(sync, playlists: ["Alpha", "Beta"])
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"])]
        let report = await sync.run(try sync.plan(playlists, covers: true)) { planter.step($0) }
        #expect(report.succeeded && report.coversWritten == 3 && report.playlistsWritten == 2)
        #expect(planter.all == Set(planter.files))
        #expect(planter.most == 3, "Covers' stay until the last one")
        let first = planter.present(during: "Writing playlist “Alpha”"), last = planter.present(during: "Writing playlist “Beta”")
        #expect(first.first?.isEmpty == true, "Covers' are gone before the first playlist")
        #expect(last.contains(Set(["Alpha", "Beta"].map(profile.playlistFile))), "Playlists' stay until the last one, too")
        #expect(planter.present.isEmpty)
        #expect(try !sweepFoundFiles(report))
    }

    @Test("When the sync is canceled among the covers", arguments: SyncProfiles.withAlbumCovers)
    func canceledCovers(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let planter = planter(sync)
        let planned = try sync.plan(covers: true)
        let report = await Task {
            await sync.run(planned) {
                planter.step($0)
                if planter.all.count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }.value
        #expect(report.wasCancelled && report.coversWritten == 2 && planter.most == 2)
        #expect(planter.present.isEmpty)
        #expect(try !sweepFoundFiles(report))
    }

    @Test("When the sync is canceled among the playlists", arguments: SyncProfiles.withPlaylists)
    func canceledPlaylists(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let planter = CompanionPlanter(root: sync.card.root, files: ["Alpha", "Beta"].map(profile.playlistFile))
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["B"])]
        let planned = try sync.plan(playlists)
        let report = await Task {
            await sync.run(planned) {
                planter.step($0)
                if planter.all.count == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }.value
        #expect(report.wasCancelled && report.playlistsWritten == 1 && planter.most == 1)
        #expect(planter.present.isEmpty)
        #expect(try !sweepFoundFiles(report))
    }

    @Test("When the sync fails among the covers", arguments: SyncProfiles.withAlbumCovers)
    func failed(profile: DeviceProfile) async throws {
        let sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let outside = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: outside) }
        let planter = planter(sync)
        // The second album's folder leads off the card: the guard stops the sync.
        let folder = sync.url(profile.music("Artist/Three"))
        let report = await sync.run(try sync.plan(covers: true)) {
            planter.step($0)
            guard planter.all.count == 1, (try? FileManager.default.destinationOfSymbolicLink(atPath: folder.path)) == nil else { return }
            try? FileManager.default.removeItem(at: folder)
            try? FileManager.default.createSymbolicLink(at: folder, withDestinationURL: outside)
        }
        #expect(report.abortReason != nil && !report.wasCancelled && report.coversWritten == 1 && planter.most == 1)
        #expect(planter.present.isEmpty)
        #expect(try !sweepFoundFiles(report))
    }

    @Test("After playlists are written again because the sync was canceled (#299)", arguments: SyncProfiles.withPlaylists)
    func rewrittenPlaylists(profile: DeviceProfile) async throws {
        var sync = try InterruptibleSync(profile); defer { sync.cleanUp() }
        let playlists = [makePlaylist("1", "Alpha", ["A"]), makePlaylist("2", "Beta", ["A", "B"])]
        #expect(await sync.run(try sync.plan(playlists)).succeeded)
        sync.tracks = sync.tracks.map {
            makeCopyableTrack(id: $0.id, title: "New \($0.id)", album: $0.album!, size: $0.fileSize, fileURL: $0.fileURL!)
        }
        // Nothing reports progress while they're written, so these are there before.
        let planter = CompanionPlanter(root: sync.card.root, files: ["Alpha", "Beta"].map(profile.playlistFile))
        planter.files.forEach(planter.plant)
        let moved = profile.music("Artist/One/01 New A.mp3")
        let report = await sync.cancel(try sync.plan(playlists)) { [sync] in sync.exists(moved) }
        #expect(report.wasCancelled && report.moved == 1)
        #expect(try String(contentsOf: sync.url(planter.files[0]), encoding: .utf8).contains("New A.mp3"))
        #expect(planter.present.isEmpty)
        #expect(try !sweepFoundFiles(report))
    }
}
