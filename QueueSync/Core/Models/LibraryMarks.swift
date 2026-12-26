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
    /// Songs on the player (as of the record), also ones that can't be
    /// copied anymore.
    var onPlayer = 0
    /// The songs of `onPlayer` that aren't in `syncable`: the file went
    /// missing after it was copied, say (#376).
    var onPlayerOnly = 0
    /// Chosen, copyable songs not on the player yet.
    var nextSync = 0
    /// Songs that can't be copied and aren't on the player: the hover tip says
    /// how many (#371). Not ones left out because they're unchecked in Music.
    var cantSync = 0
}

extension GroupMarks {

    /// Counts one more song, book or episode.
    ///
    /// - Parameters:
    ///   - placement: Where it stands, or `nil` without a player.
    ///   - canSync: Whether it can be copied.
    ///   - isUnchecked: Left out only because it's unchecked in Music (#89).
    mutating func count(_ placement: TrackPlacement?, canSync: Bool, isUnchecked: Bool = false) {
        total += 1
        if canSync { syncable += 1 }
        switch placement {
        case .onPlayer:
            onPlayer += 1
            if !canSync { onPlayerOnly += 1 }
        case .nextSync: nextSync += 1
        case .cantSync: if !isUnchecked { cantSync += 1 }
        case .notChosen, nil: break
        }
    }

    /// How many the player can have: those that can be copied, and those it
    /// has though they can't be anymore. All are on it when `onPlayer` is this.
    var possible: Int { syncable + onPlayerOnly }

    /// What a group's icon says, in the "On …" column's sort order.
    enum Standing: Int {
        case allOnPlayer, partlyOnPlayer, nextSync, notChosen, cantSync
    }

    var standing: Standing {
        if possible == 0 { return .cantSync }
        if onPlayer >= possible { return .allOnPlayer }
        if onPlayer > 0 { return .partlyOnPlayer }
        return nextSync > 0 ? .nextSync : .notChosen
    }

    /// The left-hand lists' "On …" column order, following the mark each
    /// row shows: all on the player, partly on it, coming at the next sync,
    /// not chosen (a dash), then nothing that can be copied.
    var sortRank: Int { standing.rawValue }

    /// Compares two groups for sorting by the "On …" column, in the same
    /// order as `TrackPlacement.order`; no marks (no card record yet) sorts
    /// last.
    static func order(_ a: GroupMarks?, _ b: GroupMarks?) -> ComparisonResult {
        let x = a?.sortRank ?? 5, y = b?.sortRank ?? 5
        return x < y ? .orderedAscending : x > y ? .orderedDescending : .orderedSame
    }
}

/// Sorts a browser's left-hand list by a column header.
enum GroupListSort {

    /// Sorts one section of a list (the Photos album list sorts its
    /// "Media Types" and "My Albums" sections each on its own).
    ///
    /// - Parameters:
    ///   - items: The section in name order, as the browser builds it.
    ///   - ascending: The header's sort direction.
    ///   - compare: The column's order, or `nil` for the name column,
    ///     which keeps the list's own name order (reversed descending).
    /// - Returns: The sorted section. Ties keep name order either way.
    static func sorted<Item>(_ items: [Item], ascending: Bool,
                             by compare: ((Item, Item) -> ComparisonResult)?) -> [Item] {
        guard let compare else { return ascending ? items : items.reversed() }
        return items.enumerated().sorted { a, b in
            let result = compare(a.element, b.element)
            if result == .orderedSame { return a.offset < b.offset }
            return (result == .orderedAscending) == ascending
        }.map(\.element)
    }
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

    /// Songs too big for the connected card's format (#278).
    private let tooBigIDs: Set<PersistentID>
    private let fileSizeLimit: FileSizeLimit?

    /// Chosen songs converted on the way to the player (#14, #118), with what to.
    private let conversionByID: [PersistentID: ConversionTarget]

    /// Songs left off the player only because they're unchecked in Music (#89).
    private let uncheckedIDs: Set<PersistentID>

    /// `true` when there's a player record to compare with.
    var hasPlayer: Bool { onPlayerIDs != nil }

    /// Builds the marks.
    ///
    /// - Parameters:
    ///   - snapshot: The library.
    ///   - record: The player's last known contents, if any.
    ///   - selection: What's chosen for that player, if any.
    ///   - formats: That player's audio formats, and what its card's format
    ///     can hold while it's connected.
    init(snapshot: LibrarySnapshot, record: CardContentsRecord?, selection: SyncSelection?,
         formats: AudioOutputChooser = .everything) {
        onPlayerIDs = record?.trackIDs
        fileSizeLimit = formats.fileSizeLimit
        // Chosen or not, like a song that's only in iCloud.
        tooBigIDs = Set(snapshot.tracks.lazy.filter {
            $0.isCopyable && formats.fileSizeLimit?.refuses($0.fileSize) == true
                && formats.isTooBig($0, output: formats.choose(for: $0))
        }.map(\.id))
        if record != nil, let selection {
            let resolved = SelectionResolver.resolve(selection, in: snapshot, formats: formats)
            chosenIDs = Set(resolved.tracksToSync.map(\.id))
            uncheckedIDs = Set(resolved.uncheckedTracks.map(\.id))
            cantPlayByID = Dictionary(resolved.unplayableTracks.map { ($0.item.id, $0.why) },
                                      uniquingKeysWith: { first, _ in first })
            var converted: [PersistentID: ConversionTarget] = [:]
            if formats.conversion != nil {
                for track in resolved.tracksToSync {
                    if let target = formats.choose(for: track).conversion { converted[track.id] = target }
                }
            }
            conversionByID = converted
        } else {
            chosenIDs = nil
            uncheckedIDs = []
            cantPlayByID = [:]
            conversionByID = [:]
        }
        let cantPlay = cantPlayByID
        let unchecked = uncheckedIDs
        let tooBig = tooBigIDs
        syncableIDs = Set(snapshot.tracks.lazy.filter {
            $0.isCopyable && cantPlay[$0.id] == nil && !tooBig.contains($0.id) && !unchecked.contains($0.id)
        }.map(\.id))
    }

    /// Why the player can't play a chosen song, or `nil`.
    func cantPlay(_ id: PersistentID) -> CantPlay? { cantPlayByID[id] }

    /// The card's limit if the song is too big for it, or `nil`.
    func tooBig(_ id: PersistentID) -> FileSizeLimit? { tooBigIDs.contains(id) ? fileSizeLimit : nil }

    /// `true` if a song is left out only because it's unchecked in Music (#89).
    func isUnchecked(_ id: PersistentID) -> Bool { uncheckedIDs.contains(id) }

    /// What a chosen song is converted to on the player, or `nil`.
    func conversion(_ id: PersistentID) -> ConversionTarget? { conversionByID[id] }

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
            marks.count(placement(of: id), canSync: syncableIDs.contains(id), isUnchecked: isUnchecked(id))
        }
        return marks
    }
}
