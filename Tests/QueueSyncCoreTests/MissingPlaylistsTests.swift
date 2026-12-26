//
//  MissingPlaylistsTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the stop when Music shows no playlists at all and a sync would
//  take playlists, or songs chosen through them, off the player.
//
//  SAFETY
//  In-memory data and temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Music shows no playlists")
struct MissingPlaylistsTests {

    let songs = [makeCopyableTrack(id: "A", title: "Alpha"), makeCopyableTrack(id: "B", title: "Beta", number: 2)]

    func library(_ playlists: [Playlist] = []) -> LibrarySnapshot {
        LibrarySnapshot(tracks: songs, playlists: playlists, mediaFolderURL: nil)
    }

    func ticking(_ playlistIDs: Set<PersistentID>, albums: Set<String> = []) -> SyncSelection {
        var selection = SyncSelection(isEnabled: true)
        selection.mode = .selectedItems
        selection.playlistIDs = playlistIDs
        selection.albumIDs = albums
        return selection
    }

    var everything: SyncSelection {
        var selection = SyncSelection(isEnabled: true)
        selection.mode = .entireLibrary
        return selection
    }

    /// A card with both songs, and the playlist "Mix" (P) if the player gets playlists.
    func syncedCard(_ profile: DeviceProfile) -> SyncManifest {
        var manifest = SyncManifest()
        manifest.entries["A"] = makeEntry(profile.music("Artist/Album/01 Alpha.mp3"))
        manifest.entries["B"] = makeEntry(profile.music("Artist/Album/02 Beta.mp3"))
        if profile.playlists != nil { manifest.playlistFiles["P"] = profile.playlistFile("Mix") }
        return manifest
    }

    /// Plans as a sync does, and checks the plan.
    func check(_ profile: DeviceProfile, _ selection: SyncSelection, in snapshot: LibrarySnapshot,
               manifest: SyncManifest? = nil, playlistFileOnCard: Bool = true) -> MissingPlaylists? {
        let manifest = manifest ?? syncedCard(profile)
        let chosen = SelectionResolver.resolve(selection, in: snapshot)
        let card = manifest.entries.values.map { CardFile(path: $0.path, size: $0.cardSize) }
        let hasFile = playlistFileOnCard && !manifest.playlistFiles.isEmpty
        let plan = SyncPlanner.plan(
            selection: chosen, allSelectedIDs: Set((chosen.tracksToSync + chosen.skippedTracks).map(\.id)),
            manifest: manifest,
            cardFiles: Dictionary(card.map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { a, _ in a }),
            playlistFolderFiles: hasFile ? folderFiles(profile, [profile.playlistName("Mix")]) : [:],
            libraryIDs: Set(snapshot.tracks.map(\.id)), layout: CardLayout(profile: profile))
        return MissingPlaylists.check(plan: plan, selection: selection, snapshot: snapshot,
                                      manifest: manifest, profile: profile)
    }

    @Test("All music: the playlist files would go, though no song does", arguments: SyncProfiles.withPlaylists)
    func entireLibrary(profile: DeviceProfile) {
        #expect(check(profile, everything, in: library()) == .files(1))
    }

    @Test("A ticked playlist: its file would go", arguments: SyncProfiles.withPlaylists)
    func ticked(profile: DeviceProfile) {
        #expect(check(profile, ticking(["P"]), in: library()) == .files(1))
    }

    @Test("Its file already taken out after an import: its songs would still go", arguments: SyncProfiles.withPlaylists)
    func importedPlaylist(profile: DeviceProfile) {
        #expect(check(profile, ticking(["P"]), in: library(), playlistFileOnCard: false) == .songs)
    }

    @Test("A player without playlist files: songs chosen through one would go",
          arguments: SyncProfiles.all.filter { $0.playlists == nil })
    func noPlaylistFeature(profile: DeviceProfile) {
        #expect(check(profile, ticking(["P"]), in: library()) == .songs)
        // All music, or nothing chosen through a playlist: nothing to do with playlists.
        #expect(check(profile, everything, in: library()) == nil)
        #expect(check(profile, ticking([]), in: library()) == nil)
    }

    @Test("Music has playlists: a deleted or unticked one goes as usual", arguments: SyncProfiles.withPlaylists)
    func otherPlaylistsLeft(profile: DeviceProfile) {
        let snapshot = library([makePlaylist("Other", "Gym", ["A"])])
        #expect(check(profile, everything, in: snapshot) == nil)
        #expect(check(profile, ticking(["P"]), in: snapshot) == nil)
        #expect(check(profile, ticking([]), in: snapshot) == nil)
    }

    @Test("A playlist folder alone isn't a playlist", arguments: SyncProfiles.withPlaylists)
    func onlyFolders(profile: DeviceProfile) {
        #expect(check(profile, everything, in: library([makePlaylist("F", "Folder", kind: .folder)])) == .files(1))
    }

    @Test("Unticked by the user, or Music off: their choice", arguments: SyncProfiles.withPlaylists)
    func ownChoice(profile: DeviceProfile) {
        #expect(check(profile, ticking([]), in: library()) == nil)
        var off = everything
        off.isEnabled = false
        #expect(check(profile, off, in: LibrarySnapshot(tracks: [], playlists: [], mediaFolderURL: nil)) == nil)
    }

    @Test("A new card, or nothing to remove: no stop", arguments: SyncProfiles.withPlaylists)
    func nothingToLose(profile: DeviceProfile) {
        #expect(check(profile, everything, in: library(), manifest: SyncManifest()) == nil)
        #expect(check(profile, ticking(["P"]), in: library(), manifest: SyncManifest()) == nil)
    }

    @Test("Once the playlists are gone from the card, an old tick doesn't stop later syncs",
          arguments: SyncProfiles.withPlaylists)
    func askedOnce(profile: DeviceProfile) {
        var manifest = syncedCard(profile)
        manifest.playlistFiles = [:]
        #expect(check(profile, ticking(["P"]), in: library(), manifest: manifest) == nil)
    }

    @Test("Songs deleted from Music along with the last playlist: only the playlist's file counts (#322)",
          arguments: SyncProfiles.withPlaylists)
    func deletedSongs(profile: DeviceProfile) {
        // Alpha is gone from Music too; Beta was chosen by its album.
        let left = LibrarySnapshot(tracks: [songs[1]], playlists: [], mediaFolderURL: nil)
        let chosen = ticking(["P"], albums: Set(left.albumGroups.map(\.id)))
        #expect(check(profile, chosen, in: left) == .files(1))
        #expect(check(profile, chosen, in: left, playlistFileOnCard: false) == nil)
    }

    @Test("It stops every sync nobody reviews, whatever the answers")
    func stops() {
        var delete = AutoSyncAnswers()
        delete.cardOnly = .delete
        var plan = SyncPlan()
        plan.playlistPlan.removals = [PlaylistRemoval(playlistID: "P", path: "Playlists/Mix.m3u")]
        for (answers, startedByYou) in [(AutoSyncAnswers(), false), (AutoSyncAnswers(), true), (delete, false)] {
            // Without the check, the removal goes ahead unasked.
            plan.missingPlaylists = nil
            #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: answers,
                                          startedByYou: startedByYou, on: "card") == .apply)
            plan.missingPlaylists = .files(1)
            #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: answers,
                                          startedByYou: startedByYou, on: "card")
                    == .needsReview(["Music shows no playlists, so this sync would remove 1 playlist from the card."]))
        }
    }

    @Test("The line names the drive and counts the playlists")
    func wording() {
        #expect(MissingPlaylists.files(6).line(on: "iPod")
                == "Music shows no playlists, so this sync would remove 6 playlists from the iPod.")
        #expect(MissingPlaylists.songs.line(on: "card")
                == "Music shows no playlists, so this sync may remove songs you chose through them.")
    }

    /// What the check is for: a real sync, then a read with no playlists.
    @Test("A sync that goes ahead really does remove the playlist's file", arguments: SyncProfiles.withPlaylists)
    func removalIsReal(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let feature = try #require(profile.playlists)
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let source = mac.appending(path: "a.mp3")
        try Data(count: 100).write(to: source)
        let track = makeCopyableTrack(id: "A", title: "Alpha", size: 100, fileURL: source)
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)

        func sync(_ playlists: [Playlist]) async throws -> (report: SyncReport, missing: MissingPlaylists?) {
            let snapshot = LibrarySnapshot(tracks: [track], playlists: playlists, mediaFolderURL: nil)
            let manifest = try SyncManifest.load(from: card.fileSystem)
            let plan = SyncPlanner.plan(
                selection: SelectionResolver.resolve(everything, in: snapshot), allSelectedIDs: ["A"], manifest: manifest,
                cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                playlistFolderFiles: CardScanner.scan(folder: feature.folderName, on: card.fileSystem),
                layout: CardLayout(profile: profile))
            let missing = MissingPlaylists.check(plan: plan, selection: everything, snapshot: snapshot,
                                                 manifest: manifest, profile: profile)
            return (await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }, missing)
        }

        let file = card.root.appending(path: profile.playlistFile("Mix"))
        let first = try await sync([makePlaylist("P", "Mix", ["A"])])
        #expect(first.report.succeeded && first.missing == nil)
        #expect(FileManager.default.fileExists(atPath: file.path))

        let second = try await sync([])
        #expect(second.missing == .files(1))
        #expect(second.report.playlistsRemoved == 1)
        #expect(!FileManager.default.fileExists(atPath: file.path))

        // The next good read puts it back, without a stop.
        let third = try await sync([makePlaylist("P", "Mix", ["A"])])
        #expect(third.missing == nil)
        #expect(FileManager.default.fileExists(atPath: file.path))
    }
}
