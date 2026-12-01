//
//  LibraryMarks.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Works out the marks the library browser shows: for each song, whether
//  it can be copied and where it stands on a player (on it, coming at the next
//  sync, or not chosen); for each artist, album, genre or playlist, the
//  counts behind lines like "12 of 14 can sync" or "8 of 12 on the player".
//
//  HOW IT FITS
//  Built once per library read / card record / selection (it resolves the
//  selection, which walks the whole library), then asked about many rows.
//  The player part comes from `CardContentsRecord`, the Mac-side note of the
//  card, so it's "as of" that record's date. Pure computation.
//

import Foundation

/// Where a song stands relative to a player.
enum TrackPlacement: Sendable, Equatable {
    /// QueueSync put it on the card (as of the record).
    case onPlayer
    /// Chosen for this player and copyable, but not on the card yet.
    case nextSync
    /// Copyable, but not chosen for this player.
    case notChosen
    /// Can't be copied at all (see the track's availability).
    case cantSync
}

extension TrackPlacement {

    /// The browsers' "On …" column order: on the player, then coming at the
    /// next sync, not chosen, and can't be synced.
    private var sortRank: Int {
        switch self {
        case .onPlayer: 0
        case .nextSync: 1
        case .notChosen: 2
        case .cantSync: 3
        }
    }

    /// Compares two places for sorting by the "On …" column; no place (no
    /// card record yet) sorts last.
    static func order(_ a: TrackPlacement?, _ b: TrackPlacement?) -> ComparisonResult {
        let x = a?.sortRank ?? 4, y = b?.sortRank ?? 4
        return x < y ? .orderedAscending : x > y ? .orderedDescending : .orderedSame
    }
}

/// Counts for one group (artist, album, genre, playlist).
struct GroupMarks: Sendable, Equatable {
    /// Songs in the group.
    var total = 0
    /// Songs that can be copied.
    var syncable = 0
    /// Songs on the player (as of the record).
    var onPlayer = 0
    /// Chosen, copyable songs not on the player yet.
    var nextSync = 0
}

/// Song and group marks for the library browser.
struct LibraryMarks: Sendable {

    /// Songs that can be copied.
    private let syncableIDs: Set<PersistentID>

    /// Songs on the player, or `nil` when there's no player record.
    private let onPlayerIDs: Set<PersistentID>?

    /// Copyable songs the player's selection includes, or `nil` without a player.
    private let chosenIDs: Set<PersistentID>?

    /// Chosen, copyable songs in a format the player can't play, with why.
    private let cantPlayByID: [PersistentID: CantPlay]

    /// `true` when there's a player record to compare with.
    var hasPlayer: Bool { onPlayerIDs != nil }

    /// Builds the marks.
    ///
    /// - Parameters:
    ///   - snapshot: The library.
    ///   - record: The player's last known contents, if any.
    ///   - selection: What's chosen for that player, if any.
    ///   - formats: That player's audio formats.
    init(snapshot: LibrarySnapshot, record: CardContentsRecord?, selection: SyncSelection?,
         formats: AudioOutputChooser = .everything) {
        onPlayerIDs = record?.trackIDs
        if record != nil, let selection {
            let resolved = SelectionResolver.resolve(selection, in: snapshot, formats: formats)
            chosenIDs = Set(resolved.tracksToSync.map(\.id))
            cantPlayByID = Dictionary(resolved.unplayableTracks.map { ($0.item.id, $0.why) },
                                      uniquingKeysWith: { first, _ in first })
        } else {
            chosenIDs = nil
            cantPlayByID = [:]
        }
        let cantPlay = cantPlayByID
        syncableIDs = Set(snapshot.tracks.lazy.filter { $0.isCopyable && cantPlay[$0.id] == nil }.map(\.id))
    }

    /// Why the player can't play a chosen song, or `nil`.
    func cantPlay(_ id: PersistentID) -> CantPlay? { cantPlayByID[id] }

    /// Where one song stands, or `nil` when there's no player to compare with
    /// and the song can be copied.
    func placement(of id: PersistentID) -> TrackPlacement? {
        guard syncableIDs.contains(id) else {
            // A song can be on the card yet no longer copyable (its file
            // went missing after the sync, say); the card still has it.
            return onPlayerIDs?.contains(id) == true ? .onPlayer : .cantSync
        }
        guard let onPlayerIDs else { return nil }
        if onPlayerIDs.contains(id) { return .onPlayer }
        return chosenIDs?.contains(id) == true ? .nextSync : .notChosen
    }

    /// Counts for a group's songs.
    func marks(for trackIDs: [PersistentID]) -> GroupMarks {
        var marks = GroupMarks()
        // A playlist can list the same song twice; count each song once.
        for id in Set(trackIDs) {
            marks.total += 1
            let syncable = syncableIDs.contains(id)
            if syncable { marks.syncable += 1 }
            if onPlayerIDs?.contains(id) == true {
                marks.onPlayer += 1
            } else if syncable, chosenIDs?.contains(id) == true {
                marks.nextSync += 1
            }
        }
        return marks
    }
}
