//
//  PlaylistRecordTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for what the card's record says about playlists: entries without a
//  file (#333, #335), a renamed playlist's fingerprint (#332) and old file
//  (#334), and the playlists of a sync that was stopped (#299).
//
//  SAFETY
//  Temp folders only.
//

import Foundation
import Testing
import os
@testable import QueueSyncCore

@Suite("The record's playlists")
struct PlaylistRecordTests {

    typealias Fixture = PlaylistImportTests.Fixture

    private func fixture(_ profile: DeviceProfile) throws -> Fixture { try PlaylistImportTests().makeFixture(profile) }
    private func list(_ id: String, _ name: String, _ songs: [PersistentID] = ["A"]) -> Playlist { makePlaylist(id, name, songs) }
    private func record(_ f: Fixture) throws -> SyncManifest { try SyncManifest.load(from: f.card.fileSystem) }
    private func url(_ f: Fixture, _ name: String) -> URL { f.card.root.appending(path: f.profile.playlistFile(name)) }
    private func delete(_ f: Fixture, _ name: String) throws { try FileManager.default.removeItem(at: url(f, name)) }

    // MARK: Entries without a file (#333, #335)

    @Test("A playlist no longer synced and without a file is forgotten, which counts as work, once", arguments: SyncProfiles.withPlaylists)
    func forgotten(profile: DeviceProfile) async throws {
        let f = try fixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([list("1", "Alpha"), list("2", "Beta")], onlyChanged: false)
        try delete(f, "Beta")
        let (plan, report) = try await f.sync([list("1", "Alpha")], onlyChanged: false)
        #expect(plan.playlistPlan.forgotten == ["2"] && plan.playlistPlan.removals.isEmpty && !plan.isEmpty)
        #expect(PreviewSummary.notes(for: plan).map(\.text) == ["1 playlist to forget"])
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), on: "card") == .apply)
        #expect(report.succeeded && report.playlistsRemoved == 0)
        #expect(try record(f).playlistFiles.keys.sorted() == ["1"] && record(f).playlistDigests?["2"] == nil)

        // A file of that name the user adds is theirs.
        try Data("mine".utf8).write(to: url(f, "Beta"))
        let (next, _) = try await f.sync([list("1", "Alpha")], onlyChanged: false)
        #expect(next.isEmpty && next.playlistPlan.otherPlaylistFiles == 1)
        #expect(try Data(contentsOf: url(f, "Beta")) == Data("mine".utf8))
    }

    @Test("A playlist still synced keeps its entry without a file", arguments: SyncProfiles.importingPlaylists)
    func keptWhileSynced(profile: DeviceProfile) async throws {
        let f = try fixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([list("1", "Alpha")])
        #expect(try await f.sync([list("1", "Alpha")]).1.playlistsTakenOut == 1)
        #expect(try await f.sync([list("1", "Alpha")]).0.isEmpty)
        #expect(try record(f).playlistFiles["1"] == profile.playlistFile("Alpha") && record(f).playlistDigests?["1"] != nil)
    }

    @Test("Music shows no playlists: nothing is forgotten; with Music off, or some playlists, it is", arguments: SyncProfiles.withPlaylists)
    func failedRead(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.playlistFiles = ["1": profile.playlistFile("Alpha")]
        func forgotten(_ ids: Set<PersistentID>?, music: Bool = true) -> [PersistentID] {
            PlaylistWriter.plan(playlists: [], manifest: manifest, folderFiles: [:], profile: profile,
                                libraryPlaylistIDs: ids, musicEnabled: music).forgotten
        }
        #expect(forgotten([]).isEmpty)
        #expect(forgotten(["9"]) == ["1"] && forgotten(nil, music: false) == ["1"])
    }

    @Test("Two with the same name after one was taken out as imported: two files (#333)", arguments: SyncProfiles.importingPlaylists)
    func sameName(profile: DeviceProfile) async throws {
        let f = try fixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([list("1", "Mix")])
        _ = try await f.sync([list("1", "Mix")]) // Imported, so taken out.
        _ = try await f.sync([list("2", "Mix", ["B"])])
        #expect(try record(f).playlistFiles == ["2": profile.playlistFile("Mix")])
        let (_, report) = try await f.sync([list("1", "Mix"), list("2", "Mix", ["B"])], imported: false)
        #expect(report.succeeded)
        #expect(try Set(record(f).playlistFiles.values) == [profile.playlistFile("Mix"), profile.playlistFile("Mix (2)")])
        #expect(f.inImportFolder() == [profile.playlistName("Mix"), profile.playlistName("Mix (2)")])
    }

    @Test("A record that already has two under one name is put right", arguments: SyncProfiles.withPlaylists)
    func alreadyShared(profile: DeviceProfile) async throws {
        let f = try fixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([list("1", "Mix")], onlyChanged: false)
        var manifest = try record(f)
        manifest.playlistFiles["2"] = profile.playlistFile("Mix")
        manifest.playlistFiles["3"] = profile.playlistFile("Mix")
        try manifest.save(to: f.card.fileSystem)
        // 3 isn't synced: forgotten, and its file, now another's, stays.
        let (plan, report) = try await f.sync([list("1", "Mix"), list("2", "Mix", ["B"])], onlyChanged: false)
        #expect(plan.playlistPlan.forgotten == ["3"] && plan.playlistPlan.removals.isEmpty && report.succeeded)
        #expect(try record(f).playlistFiles.count == 2)
        #expect(f.inImportFolder() == [profile.playlistName("Mix"), profile.playlistName("Mix (2)")])
        #expect(try await f.sync([list("1", "Mix"), list("2", "Mix", ["B"])], onlyChanged: false).0.isEmpty)
    }

    // MARK: Up for import under its name (#332)

    @Test("A renamed playlist goes up for import, also if it had been taken out as imported",
          arguments: SyncProfiles.importingPlaylists, [false, true])
    func renamedGoesUp(profile: DeviceProfile, takenOut: Bool) async throws {
        let f = try fixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([list("1", "One")])
        if takenOut { #expect(try await f.sync([list("1", "One")]).1.playlistsTakenOut == 1) }
        let (_, report) = try await f.sync([list("1", "Two")], imported: false)
        #expect(report.succeeded && report.playlistsWritten == 1 && report.playlistsToImport == 1)
        #expect(f.inImportFolder() == [profile.playlistName("Two")])
        // Imported under its new name: taken out, and then nothing to do.
        #expect(try await f.sync([list("1", "Two")]).1.playlistsTakenOut == 1)
        #expect(try await f.sync([list("1", "Two")]).0.isEmpty)
    }

    @Test("Unchecked and checked again, unchanged: it goes up again", arguments: SyncProfiles.importingPlaylists, [false, true])
    func checkedAgain(profile: DeviceProfile, takenOut: Bool) async throws {
        let f = try fixture(profile); defer { f.cleanUp() }
        let other = list("9", "Other", ["B"])
        _ = try await f.sync([list("1", "One"), other])
        if takenOut { _ = try await f.sync([list("1", "One"), other]) }
        _ = try await f.sync([other], imported: false)
        #expect(try record(f).playlistDigests?.keys.sorted() == ["9"])
        #expect(try await f.sync([list("1", "One"), other], imported: false).1.playlistsWritten == 1)
        #expect(f.inImportFolder().contains(profile.playlistName("One")))
    }

    // MARK: An old file that can't be deleted (#334)

    @Test("Its old file can't be deleted: the playlist keeps its name until it can, with one problem", arguments: SyncProfiles.withPlaylists)
    func undeletableRename(profile: DeviceProfile) async throws {
        let f = try fixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([list("1", "One")], onlyChanged: false)
        let old = url(f, "One").path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: old)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: old) }
        // Its songs changed too, and another playlist wants its old name.
        let after = [list("1", "Two", ["A", "B"]), list("2", "One", ["B"])]
        let (plan, report) = try await f.sync(after, onlyChanged: false)
        #expect(plan.playlistPlan.removals.map(\.reason) == [.renamed])
        #expect(report.errors.count == 1 && report.ranToEnd, "\(report.errors)")
        #expect(try record(f).playlistFiles == ["1": profile.playlistFile("One"), "2": profile.playlistFile("One (2)")])
        #expect(f.inImportFolder() == [profile.playlistName("One"), profile.playlistName("One (2)")])

        // Once it can, the next sync renames it.
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: old)
        let (_, second) = try await f.sync(after, onlyChanged: false)
        #expect(second.succeeded && second.playlistsRemoved == 1)
        #expect(try record(f).playlistFiles["1"] == profile.playlistFile("Two") && !f.inImportFolder().contains(profile.playlistName("One")))
        #expect(try await f.sync(after, onlyChanged: false).0.isEmpty)
    }

    // MARK: A stopped sync (#299)

    /// Songs A and B synced with playlists "Alpha" (A) and "Beta" (B), then A
    /// to C renamed in Music, so each moves on the card.
    private func renamedSongs(_ profile: DeviceProfile, onlyChanged: Bool = false) async throws -> (InterruptibleSync, [Playlist]) {
        var sync = try InterruptibleSync(profile)
        let playlists = [list("1", "Alpha"), list("2", "Beta", ["B"]), list("3", "Gone", ["A"])]
        #expect(await sync.run(try sync.plan(playlists, onlyChanged: onlyChanged)).succeeded)
        sync.tracks = sync.tracks.map { old in
            makeCopyableTrack(id: old.id, title: "New \(old.id)", album: old.album!, size: old.fileSize, fileURL: old.fileURL!)
        }
        return (sync, playlists)
    }

    private func text(_ sync: InterruptibleSync, _ name: String) throws -> String {
        try String(contentsOf: sync.url(sync.profile.playlistFile(name)), encoding: .utf8)
    }

    @Test("Cancelled after a song was renamed: only the playlists naming it are written again", arguments: SyncProfiles.withPlaylists)
    func cancelled(profile: DeviceProfile) async throws {
        let (sync, playlists) = try await renamedSongs(profile); defer { sync.cleanUp() }
        let beta = try text(sync, "Beta")
        try FileManager.default.removeItem(at: sync.url(profile.playlistFile("Gone")))
        let extra = list("4", "Extra")
        let moved = profile.music("Artist/One/01 New A.mp3")
        let planned = try sync.plan(playlists.dropLast() + [playlists[2], extra])
        #expect(planned.0.moves.count == 3)
        let report = await sync.cancel(planned) { sync.exists(moved) }
        #expect(report.wasCancelled && report.moved == 1 && report.playlistsWritten == 0 && report.errors.isEmpty)
        #expect(try text(sync, "Alpha").contains("New A.mp3") && !text(sync, "Alpha").contains("Song A.mp3"))
        // Not the ones that name no renamed song, have no file, or are new.
        #expect(try text(sync, "Beta") == beta)
        #expect(sync.playlistsOnCard() == ["Alpha", "Beta"])
        // The next sync does the rest.
        #expect(await sync.run(try sync.plan(playlists + [extra])).succeeded)
        #expect(try text(sync, "Beta").contains("New B.mp3") && sync.playlistsOnCard() == ["Alpha", "Beta", "Gone", "Extra"])
        #expect(try sync.plan(playlists + [extra]).0.isEmpty)
    }

    @Test("It's still put up for import by the next sync, with or without a fingerprint",
          arguments: SyncProfiles.importingPlaylists, [false, true])
    func stillUpForImport(profile: DeviceProfile, hasDigest: Bool) async throws {
        let (sync, playlists) = try await renamedSongs(profile, onlyChanged: true); defer { sync.cleanUp() }
        if !hasDigest {
            var manifest = try sync.record()
            manifest.playlistDigests = nil
            try manifest.save(to: sync.card.fileSystem)
        }
        let moved = profile.music("Artist/One/01 New A.mp3")
        _ = await sync.cancel(try sync.plan(playlists, onlyChanged: true)) { sync.exists(moved) }
        #expect(try text(sync, "Alpha").contains("New A.mp3"))
        let report = await sync.run(try sync.plan(playlists, onlyChanged: true), imported: true)
        #expect(report.succeeded && report.playlistsToImport == 3 && report.playlistsTakenOut == 0)
        #expect(sync.playlistsOnCard() == ["Alpha", "Beta", "Gone"])
    }

    @Test("Which playlists: a song under another path now, not a removed, new or unchanged one")
    func which() {
        let profile = DeviceProfile.q2Pod
        var manifest = SyncManifest()
        manifest.entries = ["A": makeEntry("Music/A.m4a"), "B": makeEntry("Music/B.mp3"), "D": makeEntry("Music/D.mp3")]
        manifest.playlistFiles = ["1": profile.playlistFile("One"), "2": profile.playlistFile("Two"), "3": profile.playlistFile("Three")]
        let before = ["A": makeEntry("Music/A.mp3"), "B": makeEntry("Music/B.mp3"), "C": makeEntry("Music/C.mp3")]
        var plan = PlaylistPlan()
        // "One" is being renamed: its file is still under the old name.
        plan.writes = [list("1", "Uno"), list("2", "Two", ["B", "C", "D"]), list("4", "New")].map {
            PlannedPlaylist(playlist: $0, path: profile.playlistFile($0.name), nameWasChanged: false)
        }
        let found = PlaylistWriter.namingChangedSongs(in: plan, before: before, manifest: manifest)
        #expect(found.map(\.path) == [profile.playlistFile("One")])
    }

    @Test("One that can't be written is only logged: the sync still ends as cancelled")
    func locked() async throws {
        let (sync, playlists) = try await renamedSongs(.q2Pod); defer { sync.cleanUp() }
        let alpha = sync.url(sync.profile.playlistFile("Alpha")).path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: alpha)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: alpha) }
        let moved = sync.profile.music("Artist/One/01 New A.mp3")
        let report = await sync.cancel(try sync.plan(playlists)) { sync.exists(moved) }
        #expect(report.outcome == .cancelled && report.errors.isEmpty && report.abortReason == nil)
        #expect(try String(contentsOf: #require(report.logURL), encoding: .utf8).contains("still names songs by their old names"))
    }
}
