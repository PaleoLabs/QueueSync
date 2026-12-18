//
//  PlaylistOrder.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Each song's place in its playlist, for the Order column of the sidebar's
//  Playlists browser (#227). The browser shows a playlist's songs in the
//  playlist's own order, the same order the playlist files written to a
//  player use (`playlist.trackIDs`), so the column numbers them 1, 2, 3…
//  in that order instead of showing their track numbers.
//
//  HOW IT FITS
//  `LibraryCategoryView` asks for a playlist's rows, gets the songs and
//  their places side by side, and hands both to `TrackTableView`. Under a
//  search the songs shown are only some of the playlist's; each keeps its
//  real place (4, 9, 12), never renumbered 1, 2, 3.
//

import Foundation

/// The songs of a group as listed, each with its place in the whole group.
struct PlacedSongs: Equatable, Sendable {
    /// The songs listed, in order.
    var tracks: [Track] = []
    /// Each song's place in the whole group, counted from 1; parallel to
    /// `tracks`. 0 for a song not found in the group (left blank).
    var places: [Int] = []
}

enum PlaylistOrder {

    /// Each shown song's place in the whole list, counted from 1.
    ///
    /// `shown` is the whole list or some of it, in the list's order (as a
    /// search leaves it). A song listed twice (a repeat) gets both of its
    /// places, in turn. A song not found after the previous one's place
    /// gets 0.
    static func places(of shown: [PersistentID], in whole: [PersistentID]) -> [Int] {
        var places: [Int] = []
        places.reserveCapacity(shown.count)
        var next = 0
        for id in shown {
            if let index = whole[next...].firstIndex(of: id) {
                places.append(index + 1)
                next = index + 1
            } else {
                places.append(0)
            }
        }
        return places
    }
}

extension LibrarySnapshot {

    /// The songs to list for `shown` (all or some of `group`'s IDs), each
    /// with its place in `group`. Songs missing from the library are left
    /// out, as `tracks(for:)` does, without moving anyone else's place.
    func placedSongs(_ shown: [PersistentID], in group: TrackGroup) -> PlacedSongs {
        let places = PlaylistOrder.places(of: shown, in: group.trackIDs)
        var result = PlacedSongs()
        result.tracks.reserveCapacity(shown.count)
        result.places.reserveCapacity(shown.count)
        for (id, place) in zip(shown, places) {
            guard let track = tracksByID[id] else { continue }
            result.tracks.append(track)
            result.places.append(place)
        }
        return result
    }
}
