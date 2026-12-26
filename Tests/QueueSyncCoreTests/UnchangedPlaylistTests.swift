//
//  UnchangedPlaylistTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Ready to Sync leaves out the playlists whose file comes out the same
//  when songs change too (#273). Each test compares what it would show with
//  what the sync then really wrote.
//
//  SAFETY
//  Temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Playlists that come out the same when songs change")
struct UnchangedPlaylistTests {

    /// What Ready to Sync shows as added or updated.
    private func shown(_ plan: SyncPlan) -> [PersistentID] {
        plan.playlistPlan.writes.map(\.playlist.id).filter { !plan.playlistPlan.unchangedWrites.contains($0) }.sorted()
    }

    /// The playlists a sync wrote, by the log.
    private func written(_ report: SyncReport, _ playlists: [Playlist], profile: DeviceProfile) throws -> [PersistentID] {
        let log = try String(contentsOf: #require(report.logURL), encoding: .utf8)
        return playlists.filter { log.contains("PLAYLIST  \(profile.playlistFile($0.name))  (") }.map(\.id).sorted()
    }

    private func song(_ id: String, _ title: String, in mac: URL, size: Int) throws -> Track {
        let url = mac.appending(path: "\(id)-\(size).mp3")
        try Data(repeating: 1, count: size).write(to: url)
        return makeCopyableTrack(id: id, title: title, size: UInt64(size), fileURL: url)
    }

    @Test("Shown is what's written, with songs added, updated, renamed and removed", arguments: SyncProfiles.withPlaylists)
    func shownIsWritten(profile: DeviceProfile) async throws {
        let f = try PlaylistImportTests().makeFixture(profile); defer { f.cleanUp() }
        func fixture(_ tracks: [Track]) -> PlaylistImportTests.Fixture {
            PlaylistImportTests.Fixture(card: f.card, mac: f.mac, logs: f.logs, tracks: tracks)
        }
        let playlists = [makePlaylist("P1", "One", ["A"]), makePlaylist("P2", "Two", ["B"]), makePlaylist("P3", "Three", ["B", "C"])]
        let a = f.tracks[0], b = f.tracks[1]
        let c = try song("C", "Song C", in: f.mac, size: 1_500)

        func check(_ tracks: [Track], expect: [PersistentID], _ step: Comment) async throws {
            var options = SyncOptions(); options.applyRemovals = true
            let (plan, manifest) = try fixture(tracks).makePlan(playlists)
            #expect(shown(plan) == expect, step)
            #expect(plan.playlistPlan.writes.count == 3, "The plan itself keeps every playlist")
            let report = await SyncExecutor(fileSystem: f.card.fileSystem, deviceName: "T", logsDirectory: f.logs)
                .run(plan: plan, manifest: manifest, options: options) { _ in }
            #expect(report.succeeded && report.playlistsWritten == expect.count, step)
            #expect(try written(report, playlists, profile: profile) == expect, step)
        }
        try await check([a, b], expect: ["P1", "P2", "P3"], "First sync: all new")
        try await check([a, b, c], expect: ["P3"], "C added")
        let updated = try song("A", "Song A", in: f.mac, size: 3_000)
        try await check([updated, b, c], expect: [], "A updated in place")
        let renamed = makeCopyableTrack(id: "B", title: "New Name", number: 2, size: b.fileSize, fileURL: try #require(b.fileURL))
        try await check([updated, renamed, c], expect: ["P2", "P3"], "B renamed")
        try await check([updated, renamed], expect: ["P3"], "C removed")
        // Nothing but playlists: as before, the plan itself drops them.
        #expect(try fixture([updated, renamed]).makePlan(playlists).0.isEmpty)
    }

    @Test("With only changed playlists up for import, an imported one isn't an update", arguments: SyncProfiles.importingPlaylists)
    func importing(profile: DeviceProfile) async throws {
        let f = try PlaylistImportTests().makeFixture(profile); defer { f.cleanUp() }
        let playlists = [makePlaylist("P1", "One", ["A"]), makePlaylist("P2", "Two", ["B"])]
        _ = try await f.sync(playlists)
        _ = try await f.sync(playlists) // Imported, and taken out of the folder.
        #expect(f.inImportFolder().isEmpty)

        let c = try song("C", "Song C", in: f.mac, size: 1_500)
        let more = PlaylistImportTests.Fixture(card: f.card, mac: f.mac, logs: f.logs, tracks: f.tracks + [c])
        #expect(shown(try more.makePlan(playlists, onlyChanged: true).0).isEmpty)
        #expect(shown(try more.makePlan(playlists, onlyChanged: true, reimportAll: true).0) == ["P1", "P2"])
        // Without that setting, the files are written again.
        #expect(shown(try more.makePlan(playlists).0) == ["P1", "P2"])
        let report = try await more.sync(playlists).1
        #expect(report.succeeded && report.playlistsWritten == 0 && report.playlistsToImport == 0)
    }

    @Test("Deleting an extra file gives a song its plain name back, so its playlist changes", arguments: SyncProfiles.withPlaylists)
    func plainNameBack(profile: DeviceProfile) throws {
        let plain = profile.music("Artist/Album/01 X.mp3"), second = profile.music("Artist/Album/01 X (2).mp3")
        let track = makeCopyableTrack(id: "X", title: "X")
        let list = makePlaylist("P", "Mix", ["X"])
        var manifest = SyncManifest()
        manifest.playlistFiles["P"] = profile.playlistFile("Mix")
        var plan = SyncPlan()
        plan.tracksByID = ["X": track]
        plan.copies = [CopyOperation(kind: .add, track: track, destination: second, obsoletePath: nil, reason: nil, preferred: plain)]
        plan.cardOnly = [CardOnlyItem(path: plain, size: 5)]
        plan.playlistPlan.writes = [PlannedPlaylist(playlist: list, path: profile.playlistFile("Mix"), nameWasChanged: false)]
        // On the card: the playlist with the " (2)" name.
        let onCard = PlaylistWriter.render(list, entries: ["X": makeEntry(second)], tracks: plan.tracksByID, profile: profile).data
        PlaylistWriter.dropUnchangedWrites(in: &plan, manifest: manifest, profile: profile, isDamaged: { _, _ in false }) { _ in onCard }
        #expect(plan.playlistPlan.unchangedWrites == ["P"])
        var options = SyncOptions.removingWhatsNoLongerSynced
        options.cardOnlyActions = [plain: .delete]
        #expect(PlaylistWriter.unchangedWrites(in: plan, manifest: manifest, profile: profile, options: options).isEmpty)
    }

    @Test("A renamed playlist and its old file are two rows (#336)", arguments: SyncProfiles.withPlaylists)
    func renamedPlaylistRows(profile: DeviceProfile) async throws {
        let f = try PlaylistImportTests().makeFixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([makePlaylist("P", "Run 180", ["A"])])
        let plan = try f.makePlan([makePlaylist("P", "Run 190", ["A"])]).0.playlistPlan
        #expect(plan.writes.count == 1 && plan.removals.map(\.reason) == [.renamed])
        #expect(plan.removals.map(\.id) == [profile.playlistFile("Run 180")])
        #expect(Set(plan.writes.map(\.id)).isDisjoint(with: plan.removals.map(\.id)))
    }
}

extension PlaylistImportTests.Fixture {

    /// A plan from the record on the card now, as `sync` makes it.
    func makePlan(_ playlists: [Playlist], onlyChanged: Bool = false, reimportAll: Bool = false) throws -> (SyncPlan, SyncManifest) {
        let manifest = try SyncManifest.load(from: card.fileSystem)
        let selection = ResolvedSelection(tracksToSync: tracks, skippedTracks: [], playlists: playlists, missingSelectionCount: 0)
        var plan = SyncPlanner.plan(selection: selection, allSelectedIDs: Set(tracks.map(\.id)), manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                    playlistFolderFiles: CardScanner.scan(folder: folder, on: card.fileSystem),
                                    layout: CardLayout(profile: profile))
        plan.playlistPlan.applyImportSettings(onlyChanged: onlyChanged, reimportAll: reimportAll, profile: profile)
        PlaylistWriter.dropUnchangedWrites(in: &plan, manifest: manifest, profile: profile,
                                           isDamaged: card.fileSystem.playlistIsDamaged(at:stamp:)) { path in
            try? Data(contentsOf: card.fileSystem.urlForReading(path))
        }
        return (plan, manifest)
    }
}
