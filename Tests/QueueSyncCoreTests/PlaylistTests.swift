//
//  PlaylistTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for playlist file names, limits, ownership, M3U output, the
//  playlist-folder guard rule, and writing playlists during a sync.
//
//  SAFETY
//  In-memory data and temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// A playlist for tests.
func makePlaylist(_ id: String, _ name: String, _ trackIDs: [String] = [], kind: PlaylistKind = .regular) -> Playlist {
    Playlist(id: id, name: name, kind: kind, parentID: nil, trackIDs: trackIDs)
}

/// Card files in `profile`'s playlist folder, keyed the way the planner expects.
func folderFiles(_ profile: DeviceProfile, _ names: [String]) -> [String: CardFile] {
    Dictionary(names.map { name -> (String, CardFile) in
        let path = profile.playlist(name)
        return (CardLayout.caseKey(path), CardFile(path: path, size: 10))
    }, uniquingKeysWith: { a, _ in a })
}

@Suite("Playlist planning")
struct PlaylistPlanTests {

    @Test("Playlists are written as cleaned names in the playlist folder", arguments: SyncProfiles.withPlaylists)
    func names(profile: DeviceProfile) {
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "Road Trip"), makePlaylist("2", "AC/DC: Best?")],
                                       manifest: SyncManifest(), folderFiles: [:], profile: profile)
        #expect(Set(plan.writes.map(\.path)) == [profile.playlistFile("Road Trip"), profile.playlistFile("AC_DC_ Best_")])
        #expect(plan.writes.first { $0.id == "2" }?.nameWasChanged == true)
        #expect(plan.writes.first { $0.id == "1" }?.nameWasChanged == false)
    }

    @Test("A playlist QueueSync hasn't written before is new; one it has is not", arguments: SyncProfiles.withPlaylists)
    func isNew(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.playlistFiles["1"] = profile.playlistFile("Road Trip")
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "Road Trip"), makePlaylist("2", "Gym")],
                                       manifest: manifest, folderFiles: folderFiles(profile, [profile.playlistName("Road Trip")]), profile: profile)
        #expect(plan.writes.first { $0.id == "1" }?.isNew == false)
        #expect(plan.writes.first { $0.id == "2" }?.isNew == true)
    }

    @Test("Names are limited to the player's playlist name length, including numbered variants",
          arguments: SyncProfiles.withPlaylists)
    func nameLimit(profile: DeviceProfile) throws {
        let limit = try #require(profile.playlists?.maximumNameBytes)
        let long = String(repeating: "é", count: limit / 2 + 10) // 2 bytes each: past the limit
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", long), makePlaylist("2", long)],
                                       manifest: SyncManifest(), folderFiles: [:], profile: profile)
        for write in plan.writes {
            #expect(write.nameOnDevice.utf8.count <= limit)
        }
        #expect(Set(plan.writes.map(\.path)).count == 2)
    }

    @Test("A user's own playlist file is never overwritten", arguments: SyncProfiles.withPlaylists)
    func userFileKept(profile: DeviceProfile) {
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "Mix")], manifest: SyncManifest(),
                                       folderFiles: folderFiles(profile, [profile.playlistName("mix").uppercased(), "Mix.jpg"]), profile: profile)
        #expect(plan.writes.map(\.path) == [profile.playlistFile("Mix (2)")])
        #expect(plan.removals.isEmpty)
        #expect(plan.otherPlaylistFiles == 1)
    }

    @Test("Only the player's limit of playlists are written; the rest are listed", arguments: SyncProfiles.withPlaylists)
    func limit(profile: DeviceProfile) throws {
        let limit = try #require(profile.playlists?.maximumCount)
        let playlists = (1...limit + 5).map { makePlaylist("\($0)", String(format: "List %04d", $0)) }
        let plan = PlaylistWriter.plan(playlists: playlists, manifest: SyncManifest(), folderFiles: [:], profile: profile)
        #expect(plan.writes.count == limit)
        #expect(plan.overLimit.map(\.name) == (limit + 1...limit + 5).map { String(format: "List %04d", $0) })
    }

    @Test("Our file for a deselected playlist is removed; others' files never are", arguments: SyncProfiles.withPlaylists)
    func removals(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.playlistFiles["old"] = profile.playlistFile("Old")
        let plan = PlaylistWriter.plan(playlists: [], manifest: manifest,
                                       folderFiles: folderFiles(profile, [profile.playlistName("Old"), profile.playlistName("Mine")]), profile: profile)
        #expect(plan.removals.map(\.path) == [profile.playlistFile("Old")])
    }

    @Test("A renamed playlist writes the new name and removes our old file", arguments: SyncProfiles.withPlaylists)
    func rename(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.playlistFiles["1"] = profile.playlistFile("Old Name")
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "New Name")], manifest: manifest,
                                       folderFiles: folderFiles(profile, [profile.playlistName("Old Name")]), profile: profile)
        #expect(plan.writes.map(\.path) == [profile.playlistFile("New Name")])
        #expect(plan.removals.map(\.path) == [profile.playlistFile("Old Name")])
    }

    @Test("Each removed playlist gets its real reason (#321)", arguments: SyncProfiles.withPlaylists)
    func removalReasons(profile: DeviceProfile) throws {
        let limit = try #require(profile.playlists?.maximumCount)
        // The library: enough playlists to fill the player, one past its
        // limit, and one not chosen. "Gone" was deleted from Music.
        let filler = (1..<limit).map { makePlaylist("F\($0)", "List \($0)") }
        let renamed = makePlaylist("R", "A New Name"), over = makePlaylist("O", "Zz Last")
        let library = LibrarySnapshot(tracks: [], playlists: filler + [renamed, over, makePlaylist("U", "Unchosen")],
                                      mediaFolderURL: nil)
        var manifest = SyncManifest()
        manifest.playlistFiles = ["R": profile.playlistFile("Old Name"), "O": profile.playlistFile("Zz Last"),
                                  "U": profile.playlistFile("Unchosen"), "G": profile.playlistFile("Gone")]
        let files = folderFiles(profile, ["Old Name", "Zz Last", "Unchosen", "Gone"].map(profile.playlistName))
        func reasons(_ selection: SyncSelection) -> [PersistentID: PlaylistRemoval.Reason] {
            let plan = SyncPlanner.plan(
                selection: SelectionResolver.resolve(selection, in: selection.isEnabled ? library : .empty),
                allSelectedIDs: [], manifest: manifest, cardFiles: [:], playlistFolderFiles: files,
                libraryPlaylistIDs: selection.isEnabled ? Set(library.playlists.map(\.id)) : nil,
                layout: CardLayout(profile: profile), musicEnabled: selection.isEnabled)
            return Dictionary(uniqueKeysWithValues: plan.playlistPlan.removals.map { ($0.playlistID, $0.reason) })
        }
        var chosen = SyncSelection(isEnabled: true, mode: .selectedItems)
        chosen.playlistIDs = Set((filler + [renamed, over]).map(\.id) + ["G"])
        #expect(reasons(chosen) == ["R": .renamed, "O": .overLimit, "U": .notChosen, "G": .notInLibrary])
        chosen.isEnabled = false
        #expect(reasons(chosen) == ["R": .musicOff, "O": .musicOff, "U": .musicOff, "G": .musicOff])
    }

    @Test("A numbered name stays stable on later syncs", arguments: SyncProfiles.withPlaylists)
    func stable(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.playlistFiles["1"] = profile.playlistFile("Mix (2)")
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "Mix")], manifest: manifest,
                                       folderFiles: folderFiles(profile, [profile.playlistName("Mix"), profile.playlistName("Mix (2)")]), profile: profile)
        #expect(plan.writes.map(\.path) == [profile.playlistFile("Mix (2)")])
        #expect(plan.removals.isEmpty)
    }
}

@Suite("Playlist rendering")
struct PlaylistRenderTests {

    let profile = DeviceProfile.q2Pod

    func entry(_ path: String, title: String = "T", artist: String? = "A") -> SyncManifest.Entry {
        SyncManifest.Entry(path: path, sourceSize: 1, sourceModified: nil, cardSize: 1, syncedAt: .now,
                           title: title, artist: artist, album: nil)
    }

    @Test("M3U output: header, EXTINF, device paths, CRLF, order and duplicates kept")
    func output() {
        let entries = ["a": entry("Music/A/B/01 One.m4a", title: "One"),
                       "b": entry("Music/A/B/02 Two.m4a", title: "Two")]
        var track = makeCopyableTrack(id: "a", title: "One", artist: "A")
        track = Track(id: track.id, title: track.title, artist: "A", albumArtist: "A", album: "B", genre: nil,
                      trackNumber: 1, discNumber: 1, discCount: 1, isCompilation: false, durationSeconds: 356.6,
                      fileSize: 1, fileURL: nil, fileKind: nil, modifiedDate: nil, availability: .available)
        let rendered = PlaylistWriter.render(makePlaylist("p", "Mix", ["b", "a", "cloud", "b"]),
                                             entries: entries, tracks: ["a": track], profile: profile)
        let text = String(decoding: rendered.data, as: UTF8.self)
        #expect(text == "#EXTM3U\r\n"
            + "#EXTINF:0,A - Two\r\n/mnt/mmc/Music/A/B/02 Two.m4a\r\n"
            + "#EXTINF:357,A - One\r\n/mnt/mmc/Music/A/B/01 One.m4a\r\n"
            + "#EXTINF:0,A - Two\r\n/mnt/mmc/Music/A/B/02 Two.m4a\r\n")
        #expect(rendered.songCount == 3)
        #expect(rendered.missingCount == 1)
        #expect(!rendered.data.starts(with: [0xEF, 0xBB, 0xBF]), "No byte-order mark")
    }

    @Test("Every comment line contains #EXT, and titles can't break lines")
    func commentLines() {
        let entries = ["a": entry("Music/x.mp3", title: "Line\nBreak #hash")]
        let rendered = PlaylistWriter.render(makePlaylist("p", "P", ["a"]), entries: entries, tracks: [:], profile: profile)
        let lines = String(decoding: rendered.data, as: UTF8.self).components(separatedBy: "\r\n").filter { !$0.isEmpty }
        #expect(lines.count == 3)
        for line in lines where line.hasPrefix("#") { #expect(line.contains("#EXT")) }
    }

    @Test("Non-ASCII names are written as NFC UTF-8")
    func unicode() {
        let entries = ["a": entry("Music/Beyonce\u{0301}/x.mp3")]
        let rendered = PlaylistWriter.render(makePlaylist("p", "P", ["a"]), entries: entries, tracks: [:], profile: profile)
        #expect(String(decoding: rendered.data, as: UTF8.self).contains("/mnt/mmc/Music/Beyonc\u{00E9}/x.mp3"))
    }

    @Test("Each player's playlists use its header, line ending, byte-order mark and path style",
          arguments: SyncProfiles.withPlaylists)
    func eachFormat(profile: DeviceProfile) throws {
        let feature = try #require(profile.playlists)
        let format = feature.format
        let entries = ["a": entry(profile.music("Beyonce\u{0301}/01 One.m4a"), title: "One")]
        let rendered = PlaylistWriter.render(makePlaylist("p", "Mix", ["a", "cloud"]), entries: entries, tracks: [:],
                                             profile: profile)
        let bom: [UInt8] = [0xEF, 0xBB, 0xBF]
        #expect(rendered.data.starts(with: bom) == format.includesByteOrderMark)
        let text = String(decoding: rendered.data.dropFirst(format.includesByteOrderMark ? bom.count : 0), as: UTF8.self)
        let path = PlaylistWriter.devicePath(for: profile.music("Beyonc\u{00E9}/01 One.m4a"), style: format.pathStyle,
                                             playlistFolder: feature.folderName, usesBackslashes: format.usesBackslashes)
        let lines = format.includesExtendedInfo ? ["#EXTM3U", "#EXTINF:0,A - One", path] : [path]
        #expect(text == lines.map { $0 + format.lineEnding }.joined())
        #expect(rendered.songCount == 1 && rendered.missingCount == 1)
    }

    @Test("A relative playlist reaches the songs from its own folder")
    func relativePlaylist() {
        let profile = SamplePlayers.minimalProfile
        let rendered = PlaylistWriter.render(makePlaylist("p", "Mix", ["a"]),
                                             entries: ["a": entry("Music/A/B/01 One.m4a")], tracks: [:], profile: profile)
        #expect(String(decoding: rendered.data, as: UTF8.self) == "../Music/A/B/01 One.m4a\n")
    }

    @Test("Windows-drive path style")
    func windowsStyle() {
        #expect(PlaylistWriter.devicePath(for: "Music/A/01 X.mp3", style: .windowsDrive(letter: "A"),
                                          playlistFolder: "Lists") == #"A:\Music\A\01 X.mp3"#)
    }

    @Test("Relative path style climbs out of a nested playlist folder")
    func relativeStyle() {
        #expect(PlaylistWriter.devicePath(for: "Music/A/01 X.mp3", style: .relative, playlistFolder: "Lists/Mine")
                == "../../Music/A/01 X.mp3")
    }
}

@Suite("Playlist folder guard and sync")
struct PlaylistSyncTests {

    @Test("Only the player's playlist files directly in the playlist folder may be written or deleted",
          arguments: SyncProfiles.withPlaylists)
    func guardRule(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let folder = try #require(profile.playlists?.folderName)
        _ = try card.pathGuard.check(profile.playlistFile("Mix"), for: .write)
        _ = try card.pathGuard.check(profile.playlist(profile.playlistName("Mix").uppercased()), for: .delete)
        // Playlists inside the music folder (#180) share its rules: the
        // planner removes only playlist files from the manifest.
        guard !profile.playlistsInMusicFolder else { return }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(profile.playlist("Mix.jpg"), for: .delete) }
        // At the top of the card (#163) there's no folder to make or delete,
        // and "sub/x.m3u" would be in a folder QueueSync doesn't own.
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(profile.playlist("sub/" + profile.playlistName("x")), for: .write) }
        guard !folder.isEmpty else { return }
        _ = try card.pathGuard.check(folder, for: .createDirectory)
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(folder, for: .delete) }
    }

    @Test("A sync writes playlists of the songs on the card, then reports them unchanged",
          arguments: SyncProfiles.withPlaylists)
    func endToEnd(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let feature = try #require(profile.playlists)
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let source = mac.appending(path: "a.mp3")
        try Data(count: 100).write(to: source)
        let track = makeCopyableTrack(id: "A", title: "Alpha", size: 100, fileURL: source)
        let cloud = makeCopyableTrack(id: "C", title: "Cloud", availability: .cloudOnly)
        let selection = ResolvedSelection(tracksToSync: [track], skippedTracks: [cloud],
                                          playlists: [makePlaylist("P", "Mix", ["A", "C"])], missingSelectionCount: 0)

        func makePlan() throws -> (SyncPlan, SyncManifest) {
            let manifest = try SyncManifest.load(from: card.fileSystem)
            var plan = SyncPlanner.plan(selection: selection, allSelectedIDs: ["A", "C"], manifest: manifest,
                                        cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                        playlistFolderFiles: CardScanner.scan(folder: feature.folderName, on: card.fileSystem),
                                        layout: CardLayout(profile: profile))
            PlaylistWriter.dropUnchangedWrites(in: &plan, manifest: manifest, profile: profile,
                                               isDamaged: card.fileSystem.playlistIsDamaged(at:stamp:)) {
                try? Data(contentsOf: card.fileSystem.urlForReading($0))
            }
            return (plan, manifest)
        }

        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let (plan, manifest) = try makePlan()
        let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.succeeded)
        #expect(report.playlistsWritten == 1)
        #expect(report.playlistSongsMissing == 1)

        let text = try String(contentsOf: card.root.appending(path: profile.playlistFile("Mix")), encoding: .utf8)
        #expect(text.contains(PlaylistWriter.devicePath(for: profile.music("Artist/Album/01 Alpha.mp3"),
                                                        style: feature.format.pathStyle, playlistFolder: feature.folderName,
                                                        usesBackslashes: feature.format.usesBackslashes)))
        #expect(!text.contains("Cloud"))
        #expect(try SyncManifest.load(from: card.fileSystem).playlistFiles["P"] == profile.playlistFile("Mix"))

        // Nothing changed: the second plan is empty ("Already Up to Date").
        let (second, _) = try makePlan()
        #expect(second.isEmpty)
    }

    @Test("A playlist file added after the preview is kept, and the playlist is written beside it (#153, #323)",
          arguments: SyncProfiles.withPlaylists)
    func fileAddedAfterPreview(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let feature = try #require(profile.playlists)
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let source = mac.appending(path: "a.mp3")
        try Data(count: 100).write(to: source)
        let track = makeCopyableTrack(id: "A", title: "Alpha", size: 100, fileURL: source)
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        func sync(trackIDs: [String], beforeRun: () throws -> Void = {}) async throws -> SyncReport {
            let selection = ResolvedSelection(tracksToSync: [track], skippedTracks: [],
                                              playlists: [makePlaylist("P", "Mix", trackIDs)], missingSelectionCount: 0)
            let manifest = try SyncManifest.load(from: card.fileSystem)
            let plan = SyncPlanner.plan(selection: selection, allSelectedIDs: ["A"], manifest: manifest,
                                        cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                        playlistFolderFiles: CardScanner.scan(folder: feature.folderName, on: card.fileSystem),
                                        layout: CardLayout(profile: profile))
            try beforeRun()
            return await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        }
        let theirs = card.root.appending(path: profile.playlistFile("Mix"))
        let first = try await sync(trackIDs: ["A"]) {
            try FileManager.default.createDirectory(at: theirs.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("mine".utf8).write(to: theirs)
        }
        #expect(first.succeeded && first.playlistsWritten == 1)
        #expect(try SyncManifest.load(from: card.fileSystem).playlistFiles["P"] == profile.playlistFile("Mix (2)"))
        #expect(try Data(contentsOf: theirs) == Data("mine".utf8))

        let second = try await sync(trackIDs: ["A"])
        #expect(second.succeeded && second.playlistsWritten == 0 && second.playlistsUnchanged == 1)

        // A changed playlist still replaces its own file.
        let third = try await sync(trackIDs: ["A", "A"])
        #expect(third.succeeded && third.playlistsWritten == 1)
        #expect(try Data(contentsOf: theirs) == Data("mine".utf8))
    }
}

@Suite("Playlist names on the card")
struct PlaylistNamingTests {

    func playlist(_ id: String, _ name: String, kind: PlaylistKind = .regular, in parent: String? = nil) -> Playlist {
        Playlist(id: id, name: name, kind: kind, parentID: parent, trackIDs: [])
    }

    @Test("Same-named playlists in a folder are named after it")
    func folderPrefix() {
        let folders = [playlist("F", "Decades", kind: .folder)]
        let named = PlaylistNaming.disambiguate([
            playlist("A", "1980's Music", kind: .smart, in: "F"),
            playlist("B", "1980's Music"),
            playlist("C", "Workout", in: "F"),          // unique: unchanged
            playlist("D", "100 Most Played", kind: .smart),
            playlist("E", "100 Most Played"),           // both top level: unchanged
        ], folders: folders)
        #expect(named.map(\.name) == ["Decades - 1980's Music", "1980's Music", "Workout",
                                      "100 Most Played", "100 Most Played"])
    }

    @Test("A renamed playlist's old (2) file is replaced by the new name", arguments: SyncProfiles.withPlaylists)
    func replacesOldFile(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.playlistFiles = ["A": profile.playlistFile("1980's Music (2)"), "B": profile.playlistFile("1980's Music")]
        let files = Dictionary(manifest.playlistFiles.values.map { (CardLayout.caseKey($0), CardFile(path: $0, size: 100)) },
                               uniquingKeysWith: { a, _ in a })
        let playlists = PlaylistNaming.disambiguate(
            [playlist("A", "1980's Music", kind: .smart, in: "F"), playlist("B", "1980's Music")],
            folders: [playlist("F", "Decades", kind: .folder)])
        let plan = PlaylistWriter.plan(playlists: playlists, manifest: manifest, folderFiles: files, profile: profile)
        #expect(Set(plan.writes.map(\.path)) == [profile.playlistFile("Decades - 1980's Music"),
                                                  profile.playlistFile("1980's Music")])
        #expect(plan.removals.map(\.path) == [profile.playlistFile("1980's Music (2)")])
    }
}

/// Names of our own files that the same sync removes (#323, #327), with
/// real files. Every case ends with a second sync that finds nothing to do.
@Suite("Playlist names freed by the sync")
struct PlaylistFreedNameTests {

    typealias Fixture = PlaylistImportTests.Fixture

    /// A playlist of song A or B, so its file shows whose it is.
    func playlist(_ id: String, _ name: String, _ song: String = "A", in parent: String? = nil) -> Playlist {
        Playlist(id: id, name: name, kind: .regular, parentID: parent, trackIDs: [song])
    }

    /// The song each playlist file on the card has, by the name on the player.
    func songs(_ f: Fixture) throws -> [String: String] {
        var result: [String: String] = [:]
        for file in f.inImportFolder() {
            let text = try String(contentsOf: f.card.root.appending(path: f.profile.playlist(file)), encoding: .utf8)
            result[(file as NSString).deletingPathExtension] = text.contains("Song A") ? "A" : text.contains("Song B") ? "B" : text
        }
        return result
    }

    /// The record's playlist files, by the name on the player.
    func record(_ f: Fixture) throws -> [PersistentID: String] {
        try SyncManifest.load(from: f.card.fileSystem).playlistFiles
            .mapValues { (($0 as NSString).lastPathComponent as NSString).deletingPathExtension }
    }

    /// Syncs `before`, then `after`, and checks the second sync: the names
    /// Ready to Sync shows, the files, the record, and a third sync with
    /// nothing to do.
    func check(_ profile: DeviceProfile, _ before: [Playlist], _ after: [Playlist], gives names: [PersistentID: String],
               onlyChanged: Bool = false) async throws {
        let f = try PlaylistImportTests().makeFixture(profile); defer { f.cleanUp() }
        #expect(try await f.sync(before, onlyChanged: onlyChanged, imported: false).1.succeeded)
        let (plan, report) = try await f.sync(after, onlyChanged: onlyChanged, imported: false)
        #expect(report.succeeded)
        let shown = plan.playlistPlan.writes.map { ($0.id, $0.nameOnDevice) }
        #expect(shown.allSatisfy { names[$0.0] == $0.1 }, "Ready to Sync shows the real names")
        #expect(try record(f) == names)
        let expected = Dictionary(uniqueKeysWithValues: after.map { (names[$0.id]!, $0.trackIDs[0]) })
        #expect(try songs(f) == expected)
        let (next, _) = try await f.sync(after, onlyChanged: onlyChanged, imported: false)
        #expect(next.playlistPlan.writes.isEmpty && next.playlistPlan.removals.isEmpty)
        if !onlyChanged { #expect(next.isEmpty) }
    }

    @Test("Deleted in Music and made again: the plain name", arguments: SyncProfiles.withPlaylists)
    func madeAgain(profile: DeviceProfile) async throws {
        try await check(profile, [playlist("Old", "Mix")], [playlist("New", "Mix", "B")], gives: ["New": "Mix"])
        // The same songs, too: on a player that imports playlists, the new
        // one goes up for import, whatever the old one's record says.
        try await check(profile, [playlist("Old", "Mix")], [playlist("New", "Mix")], gives: ["New": "Mix"], onlyChanged: true)
    }

    @Test("A rebuilt or different library: every playlist keeps its name", arguments: SyncProfiles.withPlaylists)
    func everyIDNew(profile: DeviceProfile) async throws {
        try await check(profile, [playlist("1", "One"), playlist("2", "Two", "B"), playlist("3", "Three")],
                        [playlist("X", "One"), playlist("Y", "Two", "B"), playlist("Z", "Three")],
                        gives: ["X": "One", "Y": "Two", "Z": "Three"])
    }

    @Test("Renamed to a name another playlist gives up", arguments: SyncProfiles.withPlaylists)
    func givenUpName(profile: DeviceProfile) async throws {
        // Given up by a rename, and by a playlist that's gone.
        try await check(profile, [playlist("1", "One"), playlist("2", "Two", "B")],
                        [playlist("1", "Two"), playlist("2", "Three", "B")], gives: ["1": "Two", "2": "Three"])
        try await check(profile, [playlist("1", "One"), playlist("2", "Two", "B")],
                        [playlist("1", "Two")], gives: ["1": "Two"])
    }

    @Test("Two playlists swap names", arguments: SyncProfiles.withPlaylists)
    func swap(profile: DeviceProfile) async throws {
        try await check(profile, [playlist("1", "One"), playlist("2", "Two", "B")],
                        [playlist("1", "Two"), playlist("2", "One", "B")], gives: ["1": "Two", "2": "One"])
    }

    @Test("Two with the same name while an old one goes: plain and (2), not (3)", arguments: SyncProfiles.withPlaylists)
    func twins(profile: DeviceProfile) async throws {
        try await check(profile, [playlist("Old", "Mix")], [playlist("X", "Mix"), playlist("Y", "Mix", "B")],
                        gives: ["X": "Mix", "Y": "Mix (2)"])
    }

    @Test("A playlist named after its folder leaves its plain name to the other (#327)", arguments: SyncProfiles.withPlaylists)
    func folderName(profile: DeviceProfile) async throws {
        let folders = [Playlist(id: "F", name: "Decades", kind: .folder, parentID: nil, trackIDs: [])]
        let first = playlist("1", "Mix", in: "F")
        try await check(profile, [first],
                        PlaylistNaming.disambiguate([first, playlist("2", "Mix", "B")], folders: folders),
                        gives: ["1": "Decades - Mix", "2": "Mix"])
    }

    @Test("An existing (2) is kept when the plain name comes free", arguments: SyncProfiles.withPlaylists)
    func numberKept(profile: DeviceProfile) async throws {
        try await check(profile, [playlist("1", "Mix"), playlist("2", "Mix", "B")], [playlist("2", "Mix", "B")],
                        gives: ["2": "Mix (2)"])
        // A third one made in the same sync gets the plain name.
        try await check(profile, [playlist("1", "Mix"), playlist("2", "Mix", "B")],
                        [playlist("2", "Mix", "B"), playlist("3", "Mix")], gives: ["2": "Mix (2)", "3": "Mix"])
    }

    @Test("A file QueueSync didn't write keeps its name and contents", arguments: SyncProfiles.withPlaylists)
    func othersFile(profile: DeviceProfile) async throws {
        let f = try PlaylistImportTests().makeFixture(profile); defer { f.cleanUp() }
        let theirs = f.card.root.appending(path: profile.playlistFile("Mix"))
        try FileManager.default.createDirectory(at: theirs.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: theirs)
        _ = try await f.sync([playlist("Old", "Mix")], onlyChanged: false)
        #expect(try record(f) == ["Old": "Mix (2)"])
        // Ours goes and is made again: only our own "(2)" was freed.
        let (plan, report) = try await f.sync([playlist("New", "Mix", "B")], onlyChanged: false)
        #expect(report.succeeded && plan.playlistPlan.removals.map(\.path) == [profile.playlistFile("Mix (2)")])
        #expect(try record(f) == ["New": "Mix (2)"])
        #expect(try songs(f) == ["Mix": "mine", "Mix (2)": "B"])
        #expect(try await f.sync([playlist("New", "Mix", "B")], onlyChanged: false).0.isEmpty)
    }

    @Test("The old file can't be deleted: a free (n) name, and nothing is overwritten", arguments: SyncProfiles.withPlaylists)
    func undeletable(profile: DeviceProfile) async throws {
        let f = try PlaylistImportTests().makeFixture(profile); defer { f.cleanUp() }
        _ = try await f.sync([playlist("Old", "Mix")], onlyChanged: false)
        let old = f.card.root.appending(path: profile.playlistFile("Mix")).path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: old)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: old) }

        // Two of that name: the one that would have had "Mix" passes "(2)",
        // which is the other's.
        let after = [playlist("X", "Mix", "B"), playlist("Y", "Mix", "B")]
        let (plan, report) = try await f.sync(after, onlyChanged: false)
        #expect(plan.playlistPlan.writes.map(\.nameOnDevice).sorted() == ["Mix", "Mix (2)"])
        #expect(report.errors.count == 1 && report.ranToEnd && report.playlistsWritten == 2)
        #expect(try record(f) == ["Old": "Mix", "X": "Mix (3)", "Y": "Mix (2)"])
        #expect(try songs(f) == ["Mix": "A", "Mix (2)": "B", "Mix (3)": "B"])
        let log = try String(contentsOf: #require(report.logURL), encoding: .utf8)
        #expect(log.contains("NAME KEPT  \(profile.playlistFile("Mix (3)")): a file is still at \(profile.playlistFile("Mix"))"))
        #expect(log.contains("PLAYLIST  \(profile.playlistFile("Mix (3)"))  ("))

        // Once it can be deleted, the next sync does so; the names stay.
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: old)
        #expect(try await f.sync(after, onlyChanged: false).1.playlistsRemoved == 1)
        #expect(try record(f) == ["X": "Mix (3)", "Y": "Mix (2)"])
        #expect(try await f.sync(after, onlyChanged: false).0.isEmpty)
    }

    @Test("Final names pass over names in the record that have no file", arguments: SyncProfiles.withPlaylists)
    func reservedNames(profile: DeviceProfile) {
        // "Mix (2)" was imported and taken out of the folder: still in use.
        var manifest = SyncManifest()
        manifest.playlistFiles["2"] = profile.playlistFile("Mix (2)")
        let planned = [PlannedPlaylist(playlist: playlist("1", "Mix"), path: profile.playlistFile("Mix"), nameWasChanged: false)]
        func names(filesAt paths: [CardPath]) -> [CardPath] {
            PlaylistWriter.finalNames(for: planned, manifest: manifest, profile: profile) { paths.contains($0) }.map(\.path)
        }
        #expect(names(filesAt: []) == [profile.playlistFile("Mix")])
        #expect(names(filesAt: [profile.playlistFile("Mix")]) == [profile.playlistFile("Mix (3)")])
        // Its own file at that name isn't in the way.
        manifest.playlistFiles["1"] = profile.playlistFile("Mix")
        #expect(names(filesAt: [profile.playlistFile("Mix")]) == [profile.playlistFile("Mix")])
    }
}

@Suite("Only changed playlists up for import")
struct PlaylistImportTests {

    /// A card with two songs synced, and a helper that syncs playlists.
    struct Fixture {
        let card: TestCard
        var profile: DeviceProfile { card.profile }
        var folder: String { profile.playlists!.folderName }
        let mac: URL
        let logs: URL
        let tracks: [Track]

        func cleanUp() {
            card.cleanUp()
            try? FileManager.default.removeItem(at: mac)
            try? FileManager.default.removeItem(at: logs)
        }

        func sync(_ playlists: [Playlist], onlyChanged: Bool = true, reimportAll: Bool = false,
                  imported: Bool = true) async throws
            -> (SyncPlan, SyncReport) {
            let manifest = try SyncManifest.load(from: card.fileSystem)
            let selection = ResolvedSelection(tracksToSync: tracks, skippedTracks: [], playlists: playlists,
                                              missingSelectionCount: 0)
            var plan = SyncPlanner.plan(selection: selection, allSelectedIDs: Set(tracks.map(\.id)), manifest: manifest,
                                        cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                        playlistFolderFiles: CardScanner.scan(folder: folder, on: card.fileSystem),
                                        layout: CardLayout(profile: profile))
            plan.playlistPlan.applyImportSettings(onlyChanged: onlyChanged, reimportAll: reimportAll, profile: profile)
            PlaylistWriter.dropUnchangedWrites(in: &plan, manifest: manifest, profile: profile,
                                               isDamaged: card.fileSystem.playlistIsDamaged(at:stamp:)) { path in
                try? Data(contentsOf: card.fileSystem.urlForReading(path))
            }
            var options = SyncOptions()
            options.playlistsWereImported = imported
            let report = await SyncExecutor(fileSystem: card.fileSystem, deviceName: "T", logsDirectory: logs)
                .run(plan: plan, manifest: manifest, options: options) { _ in }
            return (plan, report)
        }

        func inImportFolder() -> Set<String> {
            let url = card.root.appending(path: folder)
            let ext = "." + profile.playlists!.format.fileExtension
            return Set(((try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []).filter { $0.hasSuffix(ext) })
        }
    }

    func makeFixture(_ profile: DeviceProfile) throws -> Fixture {
        let card = try TestCard(profile: profile), mac = try makeTempFolder(), logs = try makeTempFolder()
        var tracks: [Track] = []
        for (index, id) in ["A", "B"].enumerated() {
            let url = mac.appending(path: "\(id).mp3")
            try Data(repeating: UInt8(index + 1), count: 1_000 + index).write(to: url)
            tracks.append(makeCopyableTrack(id: id, title: "Song \(id)", number: index + 1,
                                            size: UInt64(1_000 + index), fileURL: url))
        }
        return Fixture(card: card, mac: mac, logs: logs, tracks: tracks)
    }

    func playlist(_ id: String, _ name: String, _ songs: [PersistentID]) -> Playlist {
        Playlist(id: id, name: name, kind: .regular, parentID: nil, trackIDs: songs)
    }

    @Test("Only new or changed playlists stay in the import folder", arguments: SyncProfiles.importingPlaylists)
    func cycle(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"]), two = playlist("P2", "Two", ["B"])

        // First sync: both are new, both up for import.
        var (plan, report) = try await f.sync([one, two])
        #expect(report.succeeded && report.playlistsToImport == 2)
        #expect(f.inImportFolder() == [profile.playlistName("One"), profile.playlistName("Two")])

        // Next sync, nothing changed: both were imported, so they're taken out.
        (plan, report) = try await f.sync([one, two])
        #expect(plan.playlistPlan.leavingImport.count == 2 && plan.playlistPlan.writes.isEmpty)
        #expect(report.playlistsTakenOut == 2 && report.playlistsToImport == 0)
        #expect(f.inImportFolder().isEmpty)

        // And then there's nothing to do.
        (plan, _) = try await f.sync([one, two])
        #expect(plan.isEmpty)

        // One playlist changes: only it goes up.
        let changed = playlist("P1", "One", ["A", "B"])
        (plan, report) = try await f.sync([changed, two])
        #expect(plan.playlistPlan.writes.map(\.playlist.id) == ["P1"])
        #expect(report.playlistsToImport == 1 && f.inImportFolder() == [profile.playlistName("One")])

        // A full re-import puts everything up.
        (_, report) = try await f.sync([changed, two], reimportAll: true)
        #expect(f.inImportFolder() == [profile.playlistName("One"), profile.playlistName("Two")] && report.playlistsToImport == 2)

        // Turned off: every playlist is kept in the folder.
        (_, _) = try await f.sync([changed, two])
        #expect(f.inImportFolder().isEmpty)
        (_, report) = try await f.sync([changed, two], onlyChanged: false)
        #expect(f.inImportFolder() == [profile.playlistName("One"), profile.playlistName("Two")])
    }

    @Test("A sync with no Import in between keeps the playlists in the folder", arguments: SyncProfiles.importingPlaylists)
    func skippedImport(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"]), two = playlist("P2", "Two", ["B"])

        // First sync puts both up for import.
        var (plan, report) = try await f.sync([one, two], imported: false)
        #expect(report.succeeded && f.inImportFolder() == [profile.playlistName("One"), profile.playlistName("Two")])

        // Synced again without importing on the player: the sync window asks,
        // the user doesn't tick it, and nothing is taken out.
        (plan, report) = try await f.sync([one, two], imported: false)
        #expect(plan.playlistPlan.waitingForImport == 2)
        #expect(report.playlistsWaiting == 2 && report.summary(profile: profile)
            == "2 playlists from an earlier sync still in the \(profile.playerShortName)'s import folder · nothing copied")
        #expect(report.playlistsTakenOut == 0 && f.inImportFolder() == [profile.playlistName("One"), profile.playlistName("Two")])

        // Once they say they imported them, the unchanged ones come out.
        (plan, report) = try await f.sync([one, two], imported: true)
        #expect(report.playlistsTakenOut == 2 && report.playlistsWaiting == 0 && f.inImportFolder().isEmpty)
        (plan, _) = try await f.sync([one, two], imported: false)
        #expect(plan.playlistPlan.waitingForImport == 0)
    }

    /// Changes a byte of a playlist's file, and its date by `seconds`:
    /// storage that goes bad doesn't touch the date, saving the file does.
    private func change(_ name: String, on f: Fixture, date seconds: TimeInterval = 0) throws -> Data {
        let url = f.card.root.appending(path: f.profile.playlistFile(name))
        let date = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date)
        var data = try Data(contentsOf: url)
        data[data.count / 2] ^= 0xFF
        try data.write(to: url)
        try FileManager.default.setAttributes([.modificationDate: date.addingTimeInterval(seconds)], ofItemAtPath: url.path)
        return data
    }

    @Test("A damaged playlist still waiting for import is written again (#364)",
          arguments: SyncProfiles.importingPlaylists, [false, true])
    func damaged(profile: DeviceProfile, songsChange: Bool) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        // Without its last song at first, if songs are to change.
        let before = songsChange ? Fixture(card: f.card, mac: f.mac, logs: f.logs, tracks: [f.tracks[0]]) : f
        let one = playlist("P1", "One", ["A"]), two = playlist("P2", "Two", ["A", "A"])
        _ = try await before.sync([one, two], imported: false)
        let url = f.card.root.appending(path: profile.playlistFile("One"))
        let good = try Data(contentsOf: url)
        _ = try change("One", on: f)

        let (plan, report) = try await f.sync([one, two], imported: false)
        #expect(plan.playlistPlan.damagedInImport == ["P1"])
        // Ready to Sync shows only that one as an update.
        #expect(plan.playlistPlan.writes.map(\.playlist.id).filter { !plan.playlistPlan.unchangedWrites.contains($0) } == ["P1"])
        #expect(report.succeeded && report.playlistsWritten == 1)
        // Counted as an updated playlist; the other one is still waiting.
        #expect(report.playlistsToImport == 1 && report.playlistsWaiting == 1 && report.playlistsTakenOut == 0)
        #expect(try Data(contentsOf: url) == good)
        #expect(try f.makePlan([one, two], onlyChanged: true).0.playlistPlan.writes.isEmpty)
    }

    @Test("A damaged playlist that can't be read is written again too (#364)", arguments: SyncProfiles.importingPlaylists)
    func unreadable(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"])
        _ = try await f.sync([one], imported: false)
        let url = f.card.root.appending(path: profile.playlistFile("One"))
        let good = try Data(contentsOf: url)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        let report = try await f.sync([one], imported: false).1
        #expect(report.playlistsWritten == 1)
        // The only thing the sync did: not "from an earlier sync" (#364).
        #expect(report.summary(profile: profile) == "1 playlist ready to import on the \(profile.playerShortName) · nothing copied")
        #expect(try Data(contentsOf: url) == good)
    }

    @Test("A playlist somebody changed, or without a stamp, is left alone (#364)", arguments: SyncProfiles.importingPlaylists)
    func notDamaged(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"])
        _ = try await f.sync([one], imported: false)
        let url = f.card.root.appending(path: profile.playlistFile("One"))
        // Saved exactly an hour later: not taken for daylight saving.
        let theirs = try change("One", on: f, date: 3_600)
        #expect(try await f.sync([one], imported: false).1.playlistsWritten == 0)
        #expect(try Data(contentsOf: url) == theirs)

        // Damaged, but the record can't say what was written.
        try FileManager.default.removeItem(at: url)
        _ = try await f.sync([one], reimportAll: true, imported: false)
        var manifest = try SyncManifest.load(from: f.card.fileSystem)
        manifest.playlistStamps = nil
        try manifest.save(to: f.card.fileSystem)
        let unknown = try change("One", on: f)
        #expect(try await f.sync([one], imported: false).1.playlistsWritten == 0)
        #expect(try Data(contentsOf: url) == unknown)
    }

    @Test("A playlist that was imported doesn't go up again (#364)", arguments: SyncProfiles.importingPlaylists)
    func damagedButImported(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"])
        _ = try await f.sync([one], imported: false)
        _ = try change("One", on: f)
        // Ticked as imported: Ready to Sync drops the update, and it's taken out.
        let (plan, manifest) = try f.makePlan([one], onlyChanged: true)
        var options = SyncOptions()
        #expect(PlaylistWriter.unchangedWrites(in: plan, manifest: manifest, profile: profile, options: options).isEmpty)
        options.playlistsWereImported = true
        #expect(PlaylistWriter.unchangedWrites(in: plan, manifest: manifest, profile: profile, options: options) == ["P1"])
        let report = try await f.sync([one], imported: true).1
        #expect(report.playlistsTakenOut == 1 && report.playlistsWritten == 0 && f.inImportFolder().isEmpty)
        // Its file is gone: nothing to do.
        #expect(try f.makePlan([one], onlyChanged: true).0.isEmpty)
    }

    @Test("Ready to Sync counts a damaged playlist as already imported too (#364)", arguments: SyncProfiles.importingPlaylists)
    func damagedCountsAsImported(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"]), two = playlist("P2", "Two", ["B"])
        _ = try await f.sync([one, two], imported: false)
        _ = try change("One", on: f)
        // The number shown is the number taken out.
        let (plan, report) = try await f.sync([one, two], imported: true)
        #expect(plan.playlistPlan.leavingImport.count == 1 && plan.playlistPlan.alreadyImported == 2)
        #expect(report.playlistsTakenOut == 2)
    }

    @Test("Upgrading: identical files already on the card count as imported", arguments: SyncProfiles.importingPlaylists)
    func upgrade(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"])
        // A sync from before this existed: files written, no fingerprints.
        _ = try await f.sync([one], onlyChanged: false)
        var manifest = try SyncManifest.load(from: f.card.fileSystem)
        manifest.playlistDigests = nil
        try manifest.save(to: f.card.fileSystem)

        let (plan, report) = try await f.sync([one])
        #expect(plan.playlistPlan.leavingImport.count == 1)
        #expect(report.playlistsTakenOut == 1 && f.inImportFolder().isEmpty)
    }

    @Test("A player that reads playlists directly keeps every playlist in its folder",
          arguments: SyncProfiles.withPlaylists.filter { !$0.importsPlaylists })
    func directKeepsAll(profile: DeviceProfile) async throws {
        let f = try makeFixture(profile); defer { f.cleanUp() }
        let one = playlist("P1", "One", ["A"]), two = playlist("P2", "Two", ["B"])
        var (plan, report) = try await f.sync([one, two], reimportAll: true)
        #expect(report.succeeded && report.playlistsToImport == 0)
        #expect(!plan.playlistPlan.reimportAll)
        (plan, report) = try await f.sync([one, two])
        #expect(plan.isEmpty && report.playlistsTakenOut == 0)
        #expect(f.inImportFolder() == [profile.playlistName("One"), profile.playlistName("Two")])
    }

    @Test("The rule itself")
    func rule() {
        let data = Data("#EXTM3U\r\n".utf8)
        let digest = PlaylistImportRule.digest(data)
        #expect(!PlaylistImportRule.needsImport(data, previousDigest: digest, fileOnCard: nil, reimportAll: false))
        #expect(PlaylistImportRule.needsImport(data, previousDigest: "other", fileOnCard: data, reimportAll: false))
        #expect(PlaylistImportRule.needsImport(data, previousDigest: digest, fileOnCard: nil, reimportAll: true))
        #expect(!PlaylistImportRule.needsImport(data, previousDigest: nil, fileOnCard: data, reimportAll: false))
        #expect(PlaylistImportRule.needsImport(data, previousDigest: nil, fileOnCard: nil, reimportAll: false))
    }
}
