//
//  LibraryMarksTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the library browser's marks (can sync / on Q2 / next sync)
//  and for the Mac-side record of a card's contents they come from.
//
//  SAFETY
//  In-memory snapshots and temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Library marks")
struct LibraryMarksTests {

    /// a1, a2 copyable; a3 cloud-only; b1 copyable; b2 protected.
    /// Playlist "Mix" lists a1 twice and a3.
    let snapshot = LibrarySnapshot(tracks: [
        makeTrack(id: "a1", artist: "Adele", albumArtist: "Adele", album: "25", genre: "Pop", track: 1),
        makeTrack(id: "a2", artist: "Adele", albumArtist: "Adele", album: "25", genre: "Pop", track: 2),
        makeTrack(id: "a3", artist: "Adele", albumArtist: "Adele", album: "25", genre: "Pop", track: 3,
                  availability: .cloudOnly),
        makeTrack(id: "b1", artist: "Band", albumArtist: "Band", album: "Live", genre: "Rock"),
        makeTrack(id: "b2", artist: "Band", albumArtist: "Band", album: "Live", genre: "Rock", track: 2,
                  availability: .drmProtected),
    ], playlists: [
        Playlist(id: "P1", name: "Mix", kind: .regular, parentID: nil, trackIDs: ["a1", "a1", "a3"]),
    ], mediaFolderURL: nil)

    func record(_ ids: [PersistentID]) -> CardContentsRecord {
        var manifest = SyncManifest()
        for id in ids {
            manifest.entries[id] = SyncManifest.Entry(path: "Music/\(id).mp3", sourceSize: 1, sourceModified: nil,
                                                      cardSize: 1, syncedAt: .now, title: id, artist: nil, album: nil)
        }
        return CardContentsRecord(volumeUUID: "ABCD-1234", manifest: manifest)
    }

    @Test("Without a Q2, only songs that can't be copied are marked")
    func noQ2() {
        let marks = LibraryMarks(snapshot: snapshot, record: nil, selection: nil)
        #expect(!marks.hasPlayer)
        #expect(marks.placement(of: "a1") == nil)
        #expect(marks.placement(of: "a3") == .cantSync)
        #expect(marks.placement(of: "b2") == .cantSync)
        #expect(marks.marks(for: ["a1", "a2", "a3"]) == GroupMarks(total: 3, syncable: 2, cantSync: 1))
    }

    @Test("On Q2, next sync and not chosen come from the record and the selection")
    func withQ2() {
        let selection = SyncSelection(isEnabled: true, mode: .entireLibrary)
        let marks = LibraryMarks(snapshot: snapshot, record: record(["a1"]), selection: selection)
        #expect(marks.hasPlayer)
        #expect(marks.placement(of: "a1") == .onPlayer)
        #expect(marks.placement(of: "a2") == .nextSync)
        #expect(marks.placement(of: "a3") == .cantSync)
        #expect(marks.marks(for: ["a1", "a2", "a3"]) == GroupMarks(total: 3, syncable: 2, onPlayer: 1, nextSync: 1, cantSync: 1))

        var none = SyncSelection(isEnabled: true)
        none.mode = .selectedItems
        let unchosen = LibraryMarks(snapshot: snapshot, record: record(["a1"]), selection: none)
        #expect(unchosen.placement(of: "a2") == .notChosen)
        #expect(unchosen.placement(of: "b1") == .notChosen)
    }

    @Test("A song on the card stays marked On Q2 even if it can't be copied any more")
    func onCardButNotCopyable() {
        let marks = LibraryMarks(snapshot: snapshot, record: record(["a3"]), selection: nil)
        #expect(marks.placement(of: "a3") == .onPlayer)
    }

    @Test("A song on the card that can't be copied anymore doesn't hide one still to come (#376)")
    func groupWithSongOnlyOnPlayer() {
        let all = SyncSelection(isEnabled: true, mode: .entireLibrary)
        // a3 can't be copied anymore, a2 is still to come.
        let waiting = LibraryMarks(snapshot: snapshot, record: record(["a1", "a3"]), selection: all)
            .marks(for: ["a1", "a2", "a3"])
        #expect(waiting == GroupMarks(total: 3, syncable: 2, onPlayer: 2, onPlayerOnly: 1, nextSync: 1))
        #expect(waiting.standing == .partlyOnPlayer && waiting.possible == 3)
        #expect(PlayerWording.groupTip(waiting, player: "Q2", asOf: "") == "2 of 3 on your Q2; 1 more at the next sync.")
        // Once a2 is copied, the group is complete.
        let done = LibraryMarks(snapshot: snapshot, record: record(["a1", "a2", "a3"]), selection: all)
            .marks(for: ["a1", "a2", "a3"])
        #expect(done.standing == .allOnPlayer && done.cantSync == 0)
        #expect(PlayerWording.groupTip(done, player: "Q2", asOf: "") == "On your Q2.")
        // Only a3 on the card: not complete either.
        let only = LibraryMarks(snapshot: snapshot, record: record(["a3"]), selection: all).marks(for: ["a1", "a3"])
        #expect(only.standing == .partlyOnPlayer && only.possible == 2)
    }

    @Test("Books and episodes are counted by the same rule (#371, #376)")
    func countingItems() {
        var marks = GroupMarks()
        marks.count(.onPlayer, canSync: true)
        marks.count(.onPlayer, canSync: false)
        marks.count(.nextSync, canSync: true)
        marks.count(.notChosen, canSync: true)
        marks.count(.cantSync, canSync: false)
        marks.count(.cantSync, canSync: false, isUnchecked: true)
        #expect(marks == GroupMarks(total: 6, syncable: 3, onPlayer: 2, onPlayerOnly: 1, nextSync: 1, cantSync: 1))
        #expect(marks.standing == .partlyOnPlayer && marks.possible == 4)
    }

    @Test("Duplicate playlist entries count once")
    func duplicates() {
        let marks = LibraryMarks(snapshot: snapshot, record: record(["a1"]), selection: nil)
        #expect(marks.marks(for: ["a1", "a1", "a3"]) == GroupMarks(total: 2, syncable: 1, onPlayer: 1, cantSync: 1))
    }
}

@Suite("Card contents record")
struct CardContentsStoreTests {

    func tempStore() -> CardContentsStore {
        CardContentsStore(directory: FileManager.default.temporaryDirectory
            .appending(path: "CardContents-\(UUID().uuidString)", directoryHint: .isDirectory))
    }

    @Test("Saves, loads and removes a record")
    func roundTrip() throws {
        let store = tempStore()
        defer { try? FileManager.default.removeItem(at: store.directory) }
        var manifest = SyncManifest()
        manifest.updatedAt = Date(timeIntervalSince1970: 1_000_000)
        manifest.entries["X1"] = SyncManifest.Entry(path: "Music/x.mp3", sourceSize: 1, sourceModified: nil,
                                                    cardSize: 1, syncedAt: .now, title: "X", artist: nil, album: nil)
        let record = CardContentsRecord(volumeUUID: "0A1B-2C3D", manifest: manifest,
                                        checkedAt: Date(timeIntervalSince1970: 2_000_000))
        store.save(record)
        #expect(store.load(volumeUUID: "0A1B-2C3D") == record)
        store.remove(volumeUUID: "0A1B-2C3D")
        #expect(store.load(volumeUUID: "0A1B-2C3D") == nil)
    }

    @Test("Holds only song IDs and dates, no titles or paths")
    func noPersonalDetails() throws {
        let store = tempStore()
        defer { try? FileManager.default.removeItem(at: store.directory) }
        var manifest = SyncManifest()
        manifest.entries["X1"] = SyncManifest.Entry(path: "Music/Secret Song.mp3", sourceSize: 1, sourceModified: nil,
                                                    cardSize: 1, syncedAt: .now, title: "Secret Song",
                                                    artist: "Someone", album: nil)
        store.save(CardContentsRecord(volumeUUID: "ABCD", manifest: manifest))
        let text = try String(contentsOf: store.directory.appending(path: "ABCD.json"), encoding: .utf8)
        #expect(!text.contains("Secret"))
        #expect(!text.contains("Someone"))
    }

    @Test("A record saved before books, episodes and photos were recorded still loads, with none known")
    func oldRecordLoads() throws {
        let store = tempStore()
        defer { try? FileManager.default.removeItem(at: store.directory) }
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        let old = #"{"checkedAt":"2026-11-20T10:00:00Z","trackIDs":["A1"],"volumeUUID":"ABCD"}"#
        try Data(old.utf8).write(to: store.directory.appending(path: "ABCD.json"))

        let loaded = try #require(store.load(volumeUUID: "ABCD"))
        #expect(loaded.trackIDs == ["A1"])
        #expect(loaded.audiobookIDs == nil && loaded.podcastEpisodeIDs == nil && loaded.photoAssetIDs == nil)
        // Nothing known, so no browser marks anything as on the player.
        #expect(!AudiobookMarks(record: loaded, selection: AudiobookSelection(isEnabled: true)).hasPlayer)
        #expect(!PodcastMarks(record: loaded, selection: PodcastSelection(isEnabled: true), shows: []).hasPlayer)
        let photos = PhotoMarks(record: loaded, selection: PhotoSelection(isEnabled: true),
                                library: PhotoLibraryContents(assets: [], albums: []))
        #expect(!photos.hasPlayer)
    }

    @Test("A UUID that isn't hex and dashes can't name a file")
    func rejectsOddUUIDs() {
        let store = tempStore()
        defer { try? FileManager.default.removeItem(at: store.directory) }
        var manifest = SyncManifest()
        manifest.updatedAt = .now
        for bad in ["../evil", "", "ABCD/EF", "nope"] {
            store.save(CardContentsRecord(volumeUUID: bad, manifest: manifest))
            #expect(store.load(volumeUUID: bad) == nil)
        }
        #expect(!FileManager.default.fileExists(atPath: store.directory.path))
    }
}

@Suite("Song list CSV and missing-file reasons")
struct SongListCSVTests {

    @Test("Fields with commas, quotes or line breaks are quoted")
    func escaping() {
        #expect(SongListCSV.escape("plain") == "plain")
        #expect(SongListCSV.escape("a, b") == "\"a, b\"")
        #expect(SongListCSV.escape("say \"hi\"") == "\"say \"\"hi\"\"\"")
    }

    @Test("Durations read like a player")
    func durations() {
        #expect(SongListCSV.duration(225) == "3:45")
        #expect(SongListCSV.duration(3723) == "1:02:03")
    }

    @Test("Only songs on the Q2 or chosen for it are listed, with their status")
    func rows() {
        let snapshot = LibrarySnapshot(tracks: [
            makeTrack(id: "a", title: "One, Two", album: "A", track: 1),
            makeTrack(id: "b", title: "Next", album: "A", track: 2),
            makeTrack(id: "c", title: "Skipped", album: "A", track: 3),
        ], playlists: [Playlist(id: "P", name: "Next", kind: .regular, parentID: nil, trackIDs: ["b"])],
                                    mediaFolderURL: nil)
        var manifest = SyncManifest()
        manifest.entries["a"] = SyncManifest.Entry(path: "Music/a.m4a", sourceSize: 1, sourceModified: nil,
                                                   cardSize: 1, syncedAt: .now, title: "a", artist: nil, album: nil)
        var selection = SyncSelection(isEnabled: true)
        selection.mode = .selectedItems
        selection.playlistIDs = ["P"]
        let marks = LibraryMarks(snapshot: snapshot, record: CardContentsRecord(volumeUUID: "ABCD-1234", manifest: manifest),
                                 selection: selection)
        let lines = SongListCSV.make(snapshot: snapshot, marks: marks, player: "Q2").split(separator: "\r\n")
        #expect(lines.count == 3)
        #expect(lines[1].hasPrefix("On Q2,\"One, Two\""))
        #expect(lines[2].hasPrefix("Next sync,Next"))
        // No player known: the status says so, as the browsers' column does.
        let unnamed = SongListCSV.make(snapshot: snapshot, marks: marks, player: nil).split(separator: "\r\n")
        #expect(unnamed[1].hasPrefix("On Player,"))
    }

    @Test("A missing file says where it went")
    func missingReasons() throws {
        let trash = URL(filePath: "/Users/x/.Trash/song.mp3")
        #expect(Track.missingFileReason(for: trash) == "In the Trash")

        let drive = URL(filePath: "/Volumes/NoSuchDrive-QueueSync/Music/song.mp3")
        #expect(Track.missingFileReason(for: drive).contains("NoSuchDrive-QueueSync"))
        #expect(Track.missingFileReason(for: drive).contains("isn't connected"))

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(Track.missingFileReason(for: folder.appending(path: "gone.mp3")).hasPrefix("Moved or renamed"))
        #expect(Track.missingFileReason(for: folder.appending(path: "no/gone.mp3")).hasPrefix("Moved or deleted"))
        #expect(Track.missingFileReason(for: nil) == "File not found on disk")
    }

    @Test("The On Q2 column sorts on the Q2 first, then next sync, not chosen, can't sync, no record")
    func placementOrder() {
        let places: [TrackPlacement?] = [nil, .cantSync, .notChosen, .nextSync, .onPlayer]
        let sorted = places.sorted { TrackPlacement.order($0, $1) == .orderedAscending }
        #expect(sorted == [.onPlayer, .nextSync, .notChosen, .cantSync, nil])
        #expect(TrackPlacement.order(.onPlayer, .onPlayer) == .orderedSame)
    }

    @Test func groupMarksSortInTheOnPlayerColumnOrder() {
        let all = GroupMarks(total: 3, syncable: 2, onPlayer: 2, nextSync: 0)
        let partly = GroupMarks(total: 3, syncable: 3, onPlayer: 1, nextSync: 1)
        let next = GroupMarks(total: 2, syncable: 2, onPlayer: 0, nextSync: 2)
        let notChosen = GroupMarks(total: 2, syncable: 2, onPlayer: 0, nextSync: 0)
        let cantSync = GroupMarks(total: 2, syncable: 0, onPlayer: 0, nextSync: 0)
        let marks: [GroupMarks?] = [nil, cantSync, notChosen, next, partly, all]
        let sorted = marks.sorted { GroupMarks.order($0, $1) == .orderedAscending }
        #expect(sorted == [all, partly, next, notChosen, cantSync, nil])
        #expect(GroupMarks.order(all, all) == .orderedSame)
    }

    @Test func groupListSortsByAColumnKeepingNameOrderForTies() {
        // The digit is the count to sort by; the list arrives in name order.
        let groups = ["b3", "a1", "c3", "d2"]
        let byNumber: (String, String) -> ComparisonResult = { a, b in
            let x = Int(a.dropFirst())!, y = Int(b.dropFirst())!
            return x < y ? .orderedAscending : x > y ? .orderedDescending : .orderedSame
        }
        #expect(GroupListSort.sorted(groups, ascending: true, by: nil) == groups)
        #expect(GroupListSort.sorted(groups, ascending: false, by: nil) == ["d2", "c3", "a1", "b3"])
        #expect(GroupListSort.sorted(groups, ascending: true, by: byNumber) == ["a1", "d2", "b3", "c3"])
        // Ties (b3, c3) keep name order descending too.
        #expect(GroupListSort.sorted(groups, ascending: false, by: byNumber) == ["b3", "c3", "d2", "a1"])
    }
}
