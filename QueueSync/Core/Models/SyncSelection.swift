//
//  SyncSelection.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  What the user ticked for a device: either "entire library", or a set of
//  artists, albums, genres and playlists, like Finder's iPod sync.
//
//  HOW IT FITS
//  Saved per device (inside `KnownDevice`). `SelectionResolver` turns it
//  into the exact list of tracks to sync from a `LibrarySnapshot`.
//
//  WHY KEYS INSTEAD OF TRACK IDS
//  We store what the user *meant* ("all of Radiohead"), not a frozen track
//  list. So when you add a new Radiohead album to Music, the next sync
//  picks it up automatically, just like Finder did for iPods.
//

import Foundation

/// The user's choice of what to sync to one device.
struct SyncSelection: Codable, Hashable, Sendable {

    /// "Sync music onto [Q2]". Off for a new Q2, like the other kinds
    /// (#274). Off means no music on the card: the next sync removes the
    /// songs and playlists QueueSync put there, without reading the Music
    /// library.
    var isEnabled = false

    /// The two modes offered in the UI.
    enum Mode: String, Codable, Sendable {
        /// Every song in the library (and every playlist).
        case entireLibrary
        /// Only the ticked artists, albums, genres and playlists.
        case selectedItems
    }

    /// Which mode is active.
    var mode: Mode = .selectedItems

    /// Ticked artists, as `TrackGroup.id` values (e.g. `"artist:adele"`).
    var artistIDs: Set<String> = []

    /// Ticked albums, as `TrackGroup.id` values (e.g. `"album:adele|25"`).
    var albumIDs: Set<String> = []

    /// Ticked genres, as `TrackGroup.id` values (e.g. `"genre:rock"`).
    var genreIDs: Set<String> = []

    /// Ticked playlists, by playlist persistent ID.
    var playlistIDs: Set<PersistentID> = []

    /// "Sync only checked songs", as in Finder's iPod sync (#89): songs
    /// whose checkbox is cleared in the Music app stay off the player,
    /// whatever is ticked. On by default. Hidden and without effect for now:
    /// Apple's library framework doesn't report the checkboxes (#217).
    var onlyChecked = true

    /// `true` if nothing at all is ticked (and not entire-library mode).
    /// Says nothing about `isEnabled`; see `choosesNothing`.
    var isEmpty: Bool {
        mode == .selectedItems && artistIDs.isEmpty && albumIDs.isEmpty
            && genreIDs.isEmpty && playlistIDs.isEmpty
    }

    /// Total number of ticked items across all sections, including ticks
    /// for items no longer in the library (see `ticksInLibrary`).
    var tickedItemCount: Int {
        artistIDs.count + albumIDs.count + genreIDs.count + playlistIDs.count
    }

    /// Ticks per section, counting only items in the library.
    struct TickCounts: Equatable, Sendable {
        var artists = 0, albums = 0, genres = 0, playlists = 0
        var total: Int { artists + albums + genres + playlists }
    }

    /// The ticks for items in `snapshot`, per section (#175). A tick for an
    /// item that was renamed, deleted or is in another library has no row
    /// to untick, so it isn't counted. The ticks themselves stay saved,
    /// and count again if the item comes back.
    func ticksInLibrary(_ snapshot: LibrarySnapshot) -> TickCounts {
        let playlists: Set<PersistentID> = Set(snapshot.playlists.filter { $0.kind != .folder }.map(\.id))
        return TickCounts(artists: Self.countPresent(artistIDs, in: snapshot.groupsByID("artist")),
                          albums: Self.countPresent(albumIDs, in: snapshot.groupsByID("album")),
                          genres: Self.countPresent(genreIDs, in: snapshot.groupsByID("genre")),
                          playlists: playlistIDs.intersection(playlists).count)
    }

    /// The albums a ticked artist brings whole: every song on them is by a
    /// ticked artist. Shown with a gray tick in the Albums list, like a ticked
    /// author's books (#317). An album with songs by other artists too isn't
    /// among them, as only part of it goes.
    func albumsByArtist(in snapshot: LibrarySnapshot) -> Set<String> {
        guard mode == .selectedItems, !artistIDs.isEmpty else { return [] }
        let artists = snapshot.groupsByID("artist")
        let songs = Set(artistIDs.flatMap { artists[$0]?.trackIDs ?? [] })
        guard !songs.isEmpty else { return [] }
        return Set(snapshot.albumGroups.lazy.filter { $0.trackIDs.allSatisfy(songs.contains) }.map(\.id))
    }

    /// `true` if music is on and nothing in `snapshot` is chosen, so the
    /// next sync removes the songs QueueSync put on the card (#311). Ticks
    /// only for items no longer in the library choose nothing (#175).
    func choosesNothing(in snapshot: LibrarySnapshot) -> Bool {
        isEnabled && mode == .selectedItems && ticksInLibrary(snapshot).total == 0
    }

    private static func countPresent(_ ids: Set<String>, in groups: [String: TrackGroup]) -> Int {
        ids.reduce(0) { groups[$1] == nil ? $0 : $0 + 1 }
    }
}

// MARK: - Loading saved selections

extension SyncSelection {

    private enum CodingKeys: String, CodingKey {
        case isEnabled, mode, artistIDs, albumIDs, genreIDs, playlistIDs, onlyChecked
    }

    /// Missing keys decode to their defaults, so selections saved before
    /// a property existed (such as `isEnabled`) load with their ticks
    /// intact instead of failing. A selection saved without `isEnabled`
    /// is from when music always synced, so it loads as on.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? .selectedItems
        artistIDs = try c.decodeIfPresent(Set<String>.self, forKey: .artistIDs) ?? []
        albumIDs = try c.decodeIfPresent(Set<String>.self, forKey: .albumIDs) ?? []
        genreIDs = try c.decodeIfPresent(Set<String>.self, forKey: .genreIDs) ?? []
        playlistIDs = try c.decodeIfPresent(Set<PersistentID>.self, forKey: .playlistIDs) ?? []
        onlyChecked = try c.decodeIfPresent(Bool.self, forKey: .onlyChecked) ?? true
    }
}

extension SyncSelection: ContentSyncChoice {

    /// `true` under "Selected…" with music on.
    var canChooseItems: Bool { isEnabled && mode == .selectedItems }

    /// `true` if music is off, or on with nothing ticked.
    var choosesNothing: Bool { !isEnabled || isEmpty }
}
