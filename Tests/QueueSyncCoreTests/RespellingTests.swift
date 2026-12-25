//
//  RespellingTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for folder and file names on the card that follow Music when only
//  their capitals change (#289).
//
//  SAFETY
//  Temp folders only (which, like FAT and exFAT, ignore capitals).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Capitals that change in Music")
struct RespellingTests {

    /// A card and songs that can be renamed in Music.
    private struct Setup {
        var sync: InterruptibleSync
        var profile: DeviceProfile { sync.profile }

        init(_ profile: DeviceProfile, _ songs: [(id: String, artist: String, album: String, title: String)]) throws {
            sync = try InterruptibleSync(profile, albums: [])
            sync.tracks = try songs.enumerated().map { index, song in
                let url = sync.mac.appending(path: "\(song.id).mp3")
                try Data(repeating: UInt8(index + 1), count: 1_000 + index).write(to: url)
                return Self.track(song.id, song.artist, song.album, song.title, number: index + 1, url: url, size: UInt64(1_000 + index))
            }
        }

        static func track(_ id: String, _ artist: String, _ album: String, _ title: String, number: Int, url: URL, size: UInt64) -> Track {
            var track = makeCopyableTrack(id: id, title: title, album: album, artist: artist, number: number, size: size, fileURL: url)
            track.hasArtwork = true
            return track
        }

        /// Changes a song's tags in Music, which also writes them in its file
        /// unless `inFile` is false.
        mutating func rename(_ id: String, artist: String? = nil, album: String? = nil, title: String? = nil, inFile: Bool = true) throws {
            let index = sync.tracks.firstIndex { $0.id == id }!, old = sync.tracks[index]
            if inFile { try Data(repeating: 9, count: Int(old.fileSize) + 50).write(to: old.fileURL!) }
            sync.tracks[index] = Self.track(id, artist ?? old.artist!, album ?? old.album!, title ?? old.title,
                                            number: old.trackNumber, url: old.fileURL!, size: old.fileSize + (inFile ? 50 : 0))
        }

        /// Every file in the Music folder, spelled as it is on the card.
        func files() -> [String] {
            let music = profile.musicFolderName + "/"
            return CardScanner.scan(folder: profile.musicFolderName, on: sync.card.fileSystem).values
                .map { String($0.path.dropFirst(music.count)) }.sorted()
        }

        func songs() throws -> [PersistentID: String] {
            try sync.record().entries.mapValues { String($0.path.dropFirst(profile.musicFolderName.count + 1)) }
        }

        @discardableResult
        func run(_ playlists: [Playlist] = [], covers: Bool = false) async throws -> (SyncPlan, SyncReport) {
            let planned = try sync.plan(playlists, covers: covers)
            return (planned.0, await sync.run(planned))
        }
    }

    private let theory = [("A", "Theory of A Deadman", "Gasoline", "Better Off"), ("B", "Theory of A Deadman", "Gasoline", "No Way Out"),
                          ("C", "Theory of A Deadman", "Savages", "Drown")]

    @Test("Unchanged songs: their folder is renamed, they're listed under Rename, and the record follows", arguments: SyncProfiles.all)
    func unchangedSongs(profile: DeviceProfile) async throws {
        var setup = try Setup(profile, theory); defer { setup.sync.cleanUp() }
        try await setup.run()
        for id in ["A", "B", "C"] { try setup.rename(id, artist: "Theory of a Deadman", inFile: false) }
        let (plan, report) = try await setup.run()
        #expect(plan.copies.isEmpty && plan.unchangedCount == 0 && !plan.isEmpty)
        #expect(plan.folderRenames == [FolderRename(from: profile.music("Theory of A Deadman"), to: profile.music("Theory of a Deadman"))])
        #expect(plan.moves.map(\.from).sorted().first == profile.music("Theory of A Deadman/Gasoline/01 Better Off.mp3"))
        #expect(plan.moves.map(\.to).sorted().first == profile.music("Theory of a Deadman/Gasoline/01 Better Off.mp3"))
        #expect(plan.summary(applyRemovals: true, on: "card").contains("rename 3 songs"))
        #expect(report.succeeded && report.moved == 3 && report.bytesCopied == 0)
        let expected = ["Theory of a Deadman/Gasoline/01 Better Off.mp3", "Theory of a Deadman/Gasoline/02 No Way Out.mp3",
                        "Theory of a Deadman/Savages/03 Drown.mp3"]
        #expect(setup.files() == expected)
        #expect(try setup.songs().values.sorted() == expected)
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("Updated songs: folder and file follow in the same sync, and stay so", arguments: SyncProfiles.all)
    func updatedSongs(profile: DeviceProfile) async throws {
        var setup = try Setup(profile, theory); defer { setup.sync.cleanUp() }
        try await setup.run()
        for id in ["A", "B", "C"] { try setup.rename(id, artist: "Theory of a Deadman") }
        try setup.rename("A", album: "GASOLINE", title: "better off")
        try setup.rename("B", album: "GASOLINE")
        let (plan, report) = try await setup.run()
        #expect(plan.moves.isEmpty && plan.copies.count == 3 && plan.folderRenames.count == 2)
        #expect(report.succeeded && report.updated == 3 && report.moved == 0)
        let expected = ["Theory of a Deadman/GASOLINE/01 better off.mp3", "Theory of a Deadman/GASOLINE/02 No Way Out.mp3",
                        "Theory of a Deadman/Savages/03 Drown.mp3"]
        #expect(setup.files() == expected)
        #expect(try setup.songs().values.sorted() == expected)
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("Two spellings in Music: the folder keeps the one it has, sync after sync")
    func twoSpellings() async throws {
        var setup = try Setup(.q2Pod, [("A", "AC/DC", "One", "x"), ("B", "Ac/Dc", "Two", "y")]); defer { setup.sync.cleanUp() }
        try await setup.run()
        let before = setup.files()
        #expect(Set(before.map { $0.split(separator: "/")[0] }).count == 1)
        #expect(try setup.songs().values.sorted() == before)
        #expect(try setup.sync.plan().0.isEmpty)
        // The other one is edited, and a third spelling comes along.
        try setup.rename("B", title: "Y")
        let (plan, report) = try await setup.run()
        #expect(plan.folderRenames.isEmpty && report.updated == 1)
        #expect(setup.files().map { $0.split(separator: "/")[0] } == before.map { $0.split(separator: "/")[0] })
        #expect(try setup.sync.plan().0.isEmpty)
        // Both agree: now it follows.
        try setup.rename("A", artist: "ac/dc", inFile: false)
        try setup.rename("B", artist: "ac/dc", inFile: false)
        #expect(try await setup.run().1.moved == 2)
        #expect(setup.files().allSatisfy { $0.hasPrefix("ac") })
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("A song that can't be copied now has a say, and goes along when they agree")
    func skippedSong() async throws {
        var setup = try Setup(.q2Pod, theory); defer { setup.sync.cleanUp() }
        try await setup.run()
        try setup.rename("A", artist: "THEORY of A Deadman", inFile: false)
        try setup.rename("B", artist: "THEORY of A Deadman", inFile: false)
        var gone = setup.sync.tracks.removeLast()
        gone.availability = .cloudOnly
        setup.sync.skipped = [gone]
        #expect(try setup.sync.plan().0.folderRenames.isEmpty)
        // It has the new spelling too.
        var agreed = Setup.track("C", "THEORY of A Deadman", "Savages", "Drown", number: 3, url: gone.fileURL!, size: gone.fileSize)
        agreed.availability = .cloudOnly
        setup.sync.skipped = [agreed]
        #expect(try await setup.run().1.moved == 2)
        #expect(try setup.songs()["C"] == "THEORY of A Deadman/Savages/03 Drown.mp3")
        #expect(setup.files().contains("THEORY of A Deadman/Savages/03 Drown.mp3"))
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("A name with (2) keeps its number")
    func numbered() async throws {
        var setup = try Setup(.q2Pod, [("A", "Artist", "Album", "Intro")]); defer { setup.sync.cleanUp() }
        let a = setup.sync.tracks[0]
        let url = setup.sync.mac.appending(path: "B.mp3")
        try Data(repeating: 7, count: 2_000).write(to: url)
        setup.sync.tracks.append(Setup.track("B", "Artist", "Album", "Intro", number: a.trackNumber, url: url, size: 2_000))
        try await setup.run()
        #expect(setup.files() == ["Artist/Album/01 Intro (2).mp3", "Artist/Album/01 Intro.mp3"])
        let two = try #require(try setup.songs().first { $0.value.contains("(2)") }?.key)
        try setup.rename(two, title: "INTRO", inFile: false)
        let (plan, report) = try await setup.run()
        #expect(plan.folderRenames.isEmpty && plan.moves.count == 1 && report.moved == 1)
        #expect(try setup.songs()[two] == "Artist/Album/01 INTRO (2).mp3")
        #expect(setup.files() == ["Artist/Album/01 INTRO (2).mp3", "Artist/Album/01 Intro.mp3"])
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("Covers and playlists follow the folder", arguments: SyncProfiles.withAlbumCovers.filter { $0.playlists != nil })
    func coversAndPlaylists(profile: DeviceProfile) async throws {
        var setup = try Setup(profile, theory); defer { setup.sync.cleanUp() }
        let playlists = [makePlaylist("1", "Mix", ["A", "C"])]
        try await setup.run(playlists, covers: true)
        for id in ["A", "B", "C"] { try setup.rename(id, artist: "Theory of a Deadman", inFile: false) }
        let (plan, report) = try await setup.run(playlists, covers: true)
        #expect(plan.coverWrites.isEmpty && plan.coverRemovals.isEmpty && report.succeeded && report.playlistsWritten == 1)
        let covers = try #require(setup.sync.record().albumCovers)
        #expect(covers.count == 2 && covers.keys.allSatisfy { $0.contains("Theory of a Deadman/") })
        let text = try String(contentsOf: setup.sync.url(profile.playlistFile("Mix")), encoding: .utf8)
        #expect(text.contains("Theory of a Deadman") && !text.contains("Theory of A Deadman"))
        #expect(try setup.sync.plan(playlists, covers: true).0.isEmpty)
        // Turned off in the same sync as another change: they still all go.
        for id in ["A", "B", "C"] { try setup.rename(id, artist: "THEORY OF A DEADMAN", inFile: false) }
        #expect(try await setup.run(playlists).1.coversRemoved == 2)
        #expect(try setup.sync.record().albumCovers?.isEmpty ?? true)
    }

    @Test("Cut off after the folder was renamed: the next sync finishes, and everything works")
    func interrupted() async throws {
        var setup = try Setup(.q2Pod, theory); defer { setup.sync.cleanUp() }
        let playlists = [makePlaylist("1", "Mix", ["A", "C"])]
        try await setup.run(playlists)
        let before = try setup.sync.record()
        for id in ["A", "B", "C"] { try setup.rename(id, artist: "Theory of a Deadman", title: "New \(id)".uppercased(), inFile: false) }
        for id in ["A", "B", "C"] { try setup.rename(id, title: ["A": "BETTER OFF", "B": "NO WAY OUT", "C": "DROWN"][id]!, inFile: false) }
        let sync = setup.sync
        let half = ProgressRecorder()
        let report = await sync.cancel(try sync.plan(playlists)) { half.add(SyncProgress()); return half.all.count > 1 }
        #expect(report.wasCancelled && report.moved < 3)
        // As if the app had been killed before it saved anything.
        try { var old = before; try old.save(to: sync.card.fileSystem) }()
        #expect(try sync.record().entries.values.allSatisfy { sync.exists($0.path) })
        let (plan, second) = try await setup.run(playlists)
        #expect(plan.copies.isEmpty && plan.removals.isEmpty && second.succeeded)
        #expect(setup.files() == ["Theory of a Deadman/Gasoline/01 BETTER OFF.mp3", "Theory of a Deadman/Gasoline/02 NO WAY OUT.mp3",
                                  "Theory of a Deadman/Savages/03 DROWN.mp3"])
        #expect(try setup.songs().values.sorted() == setup.files())
        #expect(try setup.sync.plan(playlists).0.isEmpty)
    }

    @Test("A folder that can't be renamed: one problem, nothing lost, and the next sync tries again")
    func lockedFolder() async throws {
        var setup = try Setup(.q2Pod, theory); defer { setup.sync.cleanUp() }
        try await setup.run()
        let folder = setup.sync.url("Music/Theory of A Deadman").path
        for id in ["A", "B", "C"] { try setup.rename(id, artist: "Theory of a Deadman", inFile: false) }
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: folder) }
        let (_, report) = try await setup.run()
        #expect(report.errors.count == 1 && report.moved == 0 && report.ranToEnd, "\(report.errors)")
        #expect(setup.files().allSatisfy { $0.hasPrefix("Theory of A Deadman/") })
        #expect(try setup.sync.record().entries.values.allSatisfy { setup.sync.exists($0.path) })
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: folder)
        #expect(try await setup.run().1.moved == 3)
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("Only a song going to another folder, or a real rename: as before")
    func realRename() async throws {
        var setup = try Setup(.q2Pod, theory); defer { setup.sync.cleanUp() }
        try await setup.run()
        try setup.rename("C", artist: "Theory of a Deadman", album: "GASOLINE", inFile: false)
        let (plan, report) = try await setup.run()
        // It joins an album whose other songs keep their spelling.
        #expect(plan.folderRenames.isEmpty && plan.moves.count == 1 && report.moved == 1)
        #expect(try setup.songs()["C"] == "Theory of A Deadman/Gasoline/03 Drown.mp3")
        #expect(setup.files().count == 3 && !setup.sync.exists("Music/Theory of A Deadman/Savages"))
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("A song copied by hand in other capitals is adopted and renamed")
    func adopted() async throws {
        var setup = try Setup(.q2Pod, [("A", "Artist", "Album", "Song")]); defer { setup.sync.cleanUp() }
        let theirs = setup.sync.url("Music/ARTIST/album/01 song.mp3")
        try FileManager.default.createDirectory(at: theirs.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: setup.sync.tracks[0].fileURL!, to: theirs)
        let (plan, report) = try await setup.run()
        #expect(plan.copies.isEmpty && plan.adoptions.count == 1 && plan.moves.count == 1 && report.succeeded)
        #expect(setup.files() == ["Artist/Album/01 Song.mp3"])
        #expect(try setup.songs()["A"] == "Artist/Album/01 Song.mp3")
        #expect(try setup.sync.plan().0.isEmpty)
    }

    @Test("Accented names", arguments: SyncProfiles.all.prefix(3))
    func accents(profile: DeviceProfile) async throws {
        var setup = try Setup(profile, [("A", "Émile Été", "Où", "Ça"), ("B", "Émile Été", "Où", "Là")]); defer { setup.sync.cleanUp() }
        try await setup.run()
        for id in ["A", "B"] { try setup.rename(id, artist: "émile été", album: "OÙ", inFile: false) }
        try setup.rename("A", title: "ÇA", inFile: false)
        #expect(try await setup.run().1.succeeded)
        #expect(setup.files() == ["émile été/OÙ/01 ÇA.mp3", "émile été/OÙ/02 Là.mp3"])
        #expect(try setup.sync.plan().0.isEmpty)
    }

    // MARK: Safety

    @Test("Other capitals are allowed only for the same item, never over another file")
    func neverOverAnotherFile() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let folder = card.root.appending(path: "Music/A/B")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("one".utf8).write(to: folder.appending(path: "one.mp3"))
        try Data("two".utf8).write(to: folder.appending(path: "two.mp3"))
        #expect(throws: (any Error).self) { try card.fileSystem.move("Music/A/B/one.mp3", to: "Music/A/B/TWO.mp3") }
        try card.fileSystem.move("Music/A/B/one.mp3", to: "Music/A/B/ONE.mp3")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["ONE.mp3", "two.mp3"])
        #expect(try Data(contentsOf: folder.appending(path: "two.mp3")) == Data("two".utf8))
        // Folders: only capitals, only folders, only in the managed areas.
        #expect(throws: (any Error).self) { try card.fileSystem.renameFolder(FolderRename(from: "Music/A", to: "Music/C")) }
        #expect(throws: (any Error).self) { try card.fileSystem.renameFolder(FolderRename(from: "Music/A/B/ONE.mp3", to: "Music/A/B/one.mp3")) }
        #expect(throws: (any Error).self) { try card.fileSystem.renameFolder(FolderRename(from: "Music", to: "MUSIC")) }
        try card.fileSystem.renameFolder(FolderRename(from: "Music/A", to: "Music/a"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: card.root.appending(path: "Music").path) == ["a"])
    }

    @Test("A path spelled as Music has it now")
    func respelledPaths() {
        func respelled(_ path: String, _ preferred: String) -> String? { CardLayout.respelled(path, as: preferred, maximumBytes: 255) }
        #expect(respelled("Music/a/b/01 x.mp3", "Music/A/B/01 X.mp3") == "Music/A/B/01 X.mp3")
        #expect(respelled("Music/a/b/01 x (3).mp3", "Music/A/B/01 X.mp3") == "Music/A/B/01 X (3).mp3")
        #expect(respelled("Music/a/b/01 y.mp3", "Music/A/B/01 X.mp3") == nil)
        let rename = FolderRename(from: "Music/a", to: "Music/A")
        #expect(rename.applied(to: "Music/a/b/x.mp3") == "Music/A/b/x.mp3")
        #expect(rename.applied(to: "Music/ab/x.mp3") == "Music/ab/x.mp3")
    }
}
