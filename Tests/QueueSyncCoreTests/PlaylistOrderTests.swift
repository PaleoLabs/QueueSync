//
//  PlaylistOrderTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the Playlists browser's Order column (#227): each song's place
//  in its playlist, whole, searched, with repeats and with songs missing
//  from the library.
//
//  SAFETY
//  In-memory snapshots only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Playlist order")
struct PlaylistOrderTests {

    @Test("A whole playlist is numbered 1, 2, 3 in its own order")
    func wholePlaylist() {
        #expect(PlaylistOrder.places(of: ["c", "a", "b"], in: ["c", "a", "b"]) == [1, 2, 3])
    }

    @Test("Some of a playlist keep their real places")
    func someSongs() {
        let whole = ["a", "b", "c", "d", "e", "f"]
        #expect(PlaylistOrder.places(of: ["b", "e", "f"], in: whole) == [2, 5, 6])
    }

    @Test("A repeated song gets each of its places")
    func repeats() {
        let whole = ["a", "b", "a", "c", "a"]
        #expect(PlaylistOrder.places(of: whole, in: whole) == [1, 2, 3, 4, 5])
        #expect(PlaylistOrder.places(of: ["a", "a", "a"], in: whole) == [1, 3, 5])
        // A search keeps every copy of a matching song, so this is what
        // searching for "a" and "c" lists.
        #expect(PlaylistOrder.places(of: ["a", "a", "c", "a"], in: whole) == [1, 3, 4, 5])
    }

    @Test("A song not in the playlist is left blank")
    func notFound() {
        #expect(PlaylistOrder.places(of: ["a", "x", "b"], in: ["a", "b"]) == [1, 0, 2])
        #expect(PlaylistOrder.places(of: [], in: ["a"]) == [])
    }

    @Test("A song missing from the library is left out without moving the others")
    func missingFromLibrary() {
        let snapshot = LibrarySnapshot(tracks: [makeTrack(id: "a"), makeTrack(id: "c")],
                                       playlists: [], mediaFolderURL: nil)
        let group = TrackGroup(id: "playlist:P", title: "Mix", subtitle: nil, trackIDs: ["a", "gone", "c"])
        let placed = snapshot.placedSongs(group.trackIDs, in: group)
        #expect(placed.tracks.map(\.id) == ["a", "c"])
        #expect(placed.places == [1, 3])
    }

    @Test("Under a search, found songs keep their places in the playlist")
    func search() throws {
        let snapshot = LibrarySnapshot(tracks: [
            makeTrack(id: "h1", title: "Harvest Moon", track: 9),
            makeTrack(id: "w1", title: "White Freightliner", track: 3),
            makeTrack(id: "h2", title: "Harvest Moon (Live)", track: 1),
        ], playlists: [], mediaFolderURL: nil)
        let group = TrackGroup(id: "playlist:P", title: "Practice", subtitle: nil,
                               trackIDs: ["w1", "h1", "w1", "h2"])
        let query = try #require(LibrarySearch("harvest"))
        let results = query.results(in: [group], of: snapshot, includingSubtitles: false)
        let placed = snapshot.placedSongs(results.trackIDs(for: group), in: group)
        #expect(placed.tracks.map(\.id) == ["h1", "h2"])
        #expect(placed.places == [2, 4])
    }
}
