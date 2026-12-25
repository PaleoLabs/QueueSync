//
//  SelectionResolver.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Turns a `SyncSelection` ("these artists, albums, genres, playlists")
//  into the concrete set of tracks and playlists to sync, plus the list of
//  tracks that will be skipped and why.
//
//  HOW IT FITS
//      SyncSelection + LibrarySnapshot ──resolve──▶ ResolvedSelection
//            ──▶ shown as the selection summary in the UI
//            ──▶ input to the sync planner
//
//  RULE
//  The tracks to sync are the UNION of everything ticked: a song is
//  included if its artist OR its album OR its genre OR any playlist it's
//  in is ticked. Only `available` tracks are copied; cloud-only, DRM and
//  missing files are listed as skipped and never downloaded.
//  Copyable songs in a format the player can't play are listed apart, as
//  `unplayableTracks`: unlike skipped songs, they aren't selected, so a copy
//  already on the card is removed at the next sync.
//  Songs too big for the connected card's format (#278) are among the
//  skipped ones, so a copy already there stays.
//  With Sync only checked songs (#89), songs unchecked in the Music app are
//  listed apart too, as `uncheckedTracks`: not selected either, whether or
//  not they could be copied, and left out of the playlists.
//

import Foundation

/// The concrete result of resolving a selection against a library.
struct ResolvedSelection: Sendable {

    /// Tracks that will be copied, without duplicates, in a stable order
    /// (album artist, album, disc, track).
    let tracksToSync: [Track]

    /// Selected tracks that can't be copied, with the reason in each
    /// track's `availability`; an available one is over `fileSizeLimit`.
    let skippedTracks: [Track]

    /// What the connected card's format can hold, if that's limited (#278).
    var fileSizeLimit: FileSizeLimit? = nil

    /// Selected, copyable tracks in a format the player can't play, with
    /// why. Not selected for the card: copies already there are removed.
    var unplayableTracks: [Unplayable<Track>] = []

    /// Songs otherwise selected but unchecked in the Music app (#89). Not
    /// selected for the card: copies already there are offered for removal.
    var uncheckedTracks: [Track] = []

    /// Playlists to write to the card (folders excluded), without the
    /// unchecked songs.
    let playlists: [Playlist]

    /// Ticked items that no longer exist in the library (for example an
    /// album you deleted from Music). They're ignored, never an error.
    let missingSelectionCount: Int

    /// What `tracksToSync` take on the card when some are converted (#14,
    /// #118): converted songs at their estimated size. `nil` with
    /// conversion off.
    var convertedBytes: UInt64? = nil

    /// `true` if `convertedBytes` holds an estimate: some converted songs
    /// aren't on the card yet.
    var isSizeEstimated = false

    /// Total size of `tracksToSync`, in bytes, from the library's records.
    var totalBytes: UInt64 { tracksToSync.reduce(0) { $0 + $1.fileSize } }

    /// What `tracksToSync` take on the card: `totalBytes`, or the estimate
    /// with converted songs at their converted size.
    var cardBytes: UInt64 { convertedBytes ?? totalBytes }

    /// Total playing time of `tracksToSync`, in seconds.
    var totalDurationSeconds: Double { tracksToSync.reduce(0) { $0 + $1.durationSeconds } }

    /// Skipped tracks counted by reason, for the summary line.
    var skippedCounts: [TrackAvailability: Int] {
        Dictionary(grouping: skippedTracks, by: \.availability).mapValues(\.count)
    }

    /// Skipped tracks QueueSync may not open until their drive or folder is
    /// allowed (#284).
    var tracksNeedingAccess: [Track] { skippedTracks.filter { $0.availability == .noAccess } }

    /// Every selected track that won't be copied: skipped and unplayable.
    var cantSyncCount: Int { skippedTracks.count + unplayableTracks.count }

    /// Unplayable tracks counted by reason, e.g. "Can't play on Walkman: ALAC".
    var unplayableCounts: [(reason: String, count: Int)] {
        Dictionary(grouping: unplayableTracks, by: \.why.reason).map { ($0.key, $0.value.count) }
            .sorted { $0.reason < $1.reason }
    }
}

/// Resolves selections. A namespace (`enum` with no cases) for pure functions.
enum SelectionResolver {

    /// Resolves a selection against a library snapshot.
    ///
    /// - Parameters:
    ///   - selection: What the user ticked.
    ///   - snapshot: The current library.
    ///   - formats: The player's audio formats; `.everything` skips none.
    ///   - onCard: The card record's songs: a converted one already there
    ///     counts at its real size.
    /// - Returns: Tracks to sync, tracks skipped, and playlists.
    /// - Side effects: None, except that a player playing only one of AAC
    ///   and Apple Lossless has each selected MPEG-4 file's header read
    ///   once (`AudioFormatReader`).
    static func resolve(_ selection: SyncSelection, in snapshot: LibrarySnapshot,
                        formats: AudioOutputChooser = .everything,
                        onCard: [PersistentID: SyncManifest.Entry] = [:]) -> ResolvedSelection {
        // Music switched off: nothing is chosen, whatever is ticked.
        guard selection.isEnabled else {
            return ResolvedSelection(tracksToSync: [], skippedTracks: [], playlists: [], missingSelectionCount: 0)
        }
        let userPlaylists = snapshot.playlists.filter { $0.kind != .folder }

        // Step 1: work out which track IDs are selected, and which playlists.
        var selectedIDs = Set<PersistentID>()
        var playlists: [Playlist] = []
        var missing = 0

        switch selection.mode {
        case .entireLibrary:
            selectedIDs = Set(snapshot.tracks.map(\.id))
            playlists = userPlaylists

        case .selectedItems:
            // Artists, albums and genres share the same lookup approach.
            let sections: [(ids: Set<String>, prefix: String)] = [
                (selection.artistIDs, "artist"),
                (selection.albumIDs, "album"),
                (selection.genreIDs, "genre"),
            ]
            for section in sections where !section.ids.isEmpty {
                let groupsByID = snapshot.groupsByID(section.prefix) // kept by the snapshot
                for id in section.ids {
                    if let group = groupsByID[id] {
                        selectedIDs.formUnion(group.trackIDs)
                    } else {
                        missing += 1
                    }
                }
            }

            let playlistsByID = Dictionary(userPlaylists.map { ($0.id, $0) },
                                           uniquingKeysWith: { first, _ in first })
            for id in selection.playlistIDs {
                if let playlist = playlistsByID[id] {
                    playlists.append(playlist)
                    selectedIDs.formUnion(playlist.trackIDs)
                } else {
                    missing += 1
                }
            }
            playlists.sort { SortKey.compare($0.name, $1.name) }
        }
        playlists = PlaylistNaming.disambiguate(playlists, folders: snapshot.playlists.filter { $0.kind == .folder })

        // Step 2: split into copyable and skipped, in a stable order. The
        // whole library is sorted once per snapshot and kept; filtering it
        // keeps that order (`libraryOrder` is a total order), so a click
        // on the Music tab doesn't re-sort ~10,000 songs.
        var selectedTracks = tracksInLibraryOrder(snapshot).filter { selectedIDs.contains($0.id) }

        // Songs unchecked in Music come out of the songs and the playlists,
        // so a playlist never points at a song that isn't synced.
        var unchecked: [Track] = []
        if selection.onlyChecked {
            unchecked = selectedTracks.filter { $0.isUnchecked == true }
            if !unchecked.isEmpty {
                selectedTracks.removeAll { $0.isUnchecked == true }
                let uncheckedIDs = Set(unchecked.map(\.id))
                playlists = playlists.map { playlist in
                    Playlist(id: playlist.id, name: playlist.name, kind: playlist.kind, parentID: playlist.parentID,
                             trackIDs: playlist.trackIDs.filter { !uncheckedIDs.contains($0) })
                }
            }
        }

        var toSync: [Track] = []
        var tooBig = Set<PersistentID>()
        var unplayable: [Unplayable<Track>] = []
        // With conversion on, each song's output is chosen once and its
        // card size estimated from it.
        let converting = formats.conversion != nil
        var converted: UInt64 = 0
        var isEstimated = false
        for track in selectedTracks where track.isCopyable {
            if converting {
                let output = formats.choose(for: track)
                if let why = output.cantPlay {
                    unplayable.append(Unplayable(item: track, why: why))
                } else if formats.isTooBig(track, output: output) {
                    tooBig.insert(track.id)
                } else {
                    if let conversion = output.conversion {
                        if let entry = onCard[track.id], entry.conversion?.normalized == conversion.normalized {
                            converted += entry.cardSize
                        } else {
                            converted += ConversionEstimate.bytes(track, conversion)
                            isEstimated = true
                        }
                    } else {
                        converted += track.fileSize
                    }
                    toSync.append(track)
                }
            } else if let why = formats.cantPlay(track) {
                unplayable.append(Unplayable(item: track, why: why))
            } else if formats.fileSizeLimit?.refuses(track.fileSize) == true {
                tooBig.insert(track.id)
            } else {
                toSync.append(track)
            }
        }
        return ResolvedSelection(
            tracksToSync: toSync,
            skippedTracks: selectedTracks.filter { !$0.isCopyable || tooBig.contains($0.id) },
            fileSizeLimit: formats.fileSizeLimit,
            unplayableTracks: unplayable,
            uncheckedTracks: unchecked,
            playlists: playlists,
            missingSelectionCount: missing,
            convertedBytes: converting ? converted : nil,
            isSizeEstimated: isEstimated
        )
    }

    /// Every track in `libraryOrder`, sorted once per snapshot.
    static func tracksInLibraryOrder(_ snapshot: LibrarySnapshot) -> [Track] {
        snapshot.memoized("tracksInLibraryOrder") { snapshot.tracks.sorted(by: libraryOrder) }
    }

    /// Works out the groupings and orderings the Music tab and the
    /// resolver use, so the first click doesn't. Call off the main thread
    /// right after reading the library.
    static func prepare(_ snapshot: LibrarySnapshot) {
        for prefix in ["artist", "album", "genre"] { _ = snapshot.groupsByID(prefix) }
        _ = tracksInLibraryOrder(snapshot)
    }

    /// Orders tracks by album artist, album, disc, track, then title, so the
    /// copy runs album by album (nicer progress, and partial syncs leave
    /// whole albums on the card).
    private static func libraryOrder(_ a: Track, _ b: Track) -> Bool {
        if a.effectiveAlbumArtist != b.effectiveAlbumArtist {
            return SortKey.compare(a.effectiveAlbumArtist, b.effectiveAlbumArtist)
        }
        if a.displayAlbum != b.displayAlbum { return SortKey.compare(a.displayAlbum, b.displayAlbum) }
        if a.discNumber != b.discNumber { return a.discNumber < b.discNumber }
        if a.trackNumber != b.trackNumber { return a.trackNumber < b.trackNumber }
        if a.title != b.title { return a.title.localizedStandardCompare(b.title) == .orderedAscending }
        return a.id < b.id
    }
}

/// Gives playlists that share a name a clearer name for the card.
///
/// Music allows several playlists with the same name (say "1980's Music" in
/// a "Decades" folder and another at the top level). On the Q2 the name is
/// all you see, and the card would get "1980's Music (2)". Instead, each
/// same-named playlist inside a folder is named after it:
/// "Decades - 1980's Music". Playlists still sharing a name after that
/// (both at the top level) keep it, and `PlaylistWriter` numbers them.
enum PlaylistNaming {

    /// - Parameters:
    ///   - playlists: The selected playlists (no folders).
    ///   - folders: The library's playlist folders, for their names.
    /// - Returns: The playlists, with clashing names in folders prefixed.
    static func disambiguate(_ playlists: [Playlist], folders: [Playlist]) -> [Playlist] {
        let folderNames = Dictionary(folders.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        var counts: [String: Int] = [:]
        for playlist in playlists { counts[playlist.name.lowercased(), default: 0] += 1 }
        return playlists.map { playlist in
            guard counts[playlist.name.lowercased(), default: 0] > 1,
                  let parent = playlist.parentID, let folder = folderNames[parent], !folder.isEmpty else {
                return playlist
            }
            return Playlist(id: playlist.id, name: "\(folder) - \(playlist.name)", kind: playlist.kind,
                            parentID: playlist.parentID, trackIDs: playlist.trackIDs)
        }
    }
}
