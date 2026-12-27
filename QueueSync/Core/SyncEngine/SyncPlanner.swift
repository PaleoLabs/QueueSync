//
//  SyncPlanner.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Compares what SHOULD be on the card (the resolved selection) with what
//  IS on the card (manifest + actual files) and produces a `SyncPlan`: the
//  exact list of copies, renames and removals. Planning changes nothing;
//  it's pure computation, which makes it easy to test and to preview.
//
//  HOW IT FITS
//      ResolvedSelection + SyncManifest + card listing ──▶ SyncPlanner ──▶ SyncPlan
//      SyncPlan ──▶ preview sheet ──(user confirms)──▶ SyncExecutor
//
//  DECISIONS FOR EACH SELECTED, COPYABLE SONG
//  • In the manifest, at its expected path, file present with the recorded
//    size, Mac file unchanged          → unchanged (nothing to do)
//  • Same, but the Mac file changed    → update (re-copy over it)
//  • Same, but the card file is missing or a different size → update
//    (a missing one counts as an add: `CopyOperation.isAdd`, #396)
//  • In the manifest but its tags now give a different path:
//      card file intact and Mac file unchanged → move (rename, no copy)
//      otherwise                               → update at the new path
//  • Not in the manifest:
//      an identical-size unmanaged file already sits at its path → adopt
//      (just record it; no copy)
//      otherwise → add (copy)
//
//  • Its folder or file differs from Music only in capitals → renamed, by
//    `SyncPlan.respell` once every song has its path (Respelling.swift)
//
//  REMOVALS
//  Only songs QueueSync manages (in the manifest) whose track is no longer
//  selected at all. A selected song that just can't be copied right now
//  (cloud-only, missing file) is KEPT on the card. Files not in the
//  manifest are never removed here (they're "card-only" files; see CardOnlyFiles.swift).
//
//  NEVER OVERWRITE OTHERS' FILES
//  A path already used by an unmanaged file (or by another managed song)
//  is never chosen; the song gets a " (2)" name instead.
//
//  NAMES FREED BY THIS SYNC (issue #61)
//  The plan is made before the user picks what to delete, so a song whose
//  name belongs to a file this sync deletes (an Apple Lossless original
//  replaced by its AAC version, an extra copy) first gets " (2)". The
//  operation remembers its plain name (`preferred`); `reclaimedNames(freed:)`
//  hands it back once that file is gone. The executor passes only paths
//  it actually deleted and checks the card again before each copy, so a
//  file the user kept is never overwritten.
//

import Foundation

/// A copy from the Mac to the card.
struct CopyOperation: Sendable, Hashable, Identifiable {
    enum Kind: String, Sendable { case add, update }
    let kind: Kind
    let track: Track
    /// Where the song goes on the card.
    var destination: CardPath
    /// An older copy of the same song at a different path, removed after
    /// the new copy succeeds (only when the song's tags changed its path).
    let obsoletePath: CardPath?
    /// The file an update replaces, as it's spelled on the card, when that
    /// differs from `destination` in capitals.
    var nameOnCard: CardPath? = nil
    /// Why an update is needed, or a missing song is added again, for the
    /// preview and log.
    let reason: String?
    /// The plain name, when `destination` is a " (n)" stand-in because a
    /// card file held it at planning time (see `SyncPlan.reclaimedNames`).
    var preferred: CardPath? = nil
    /// What the song is converted to on the way (#14, #118); `nil` copies
    /// it as it is.
    var conversion: ConversionTarget? = nil
    /// The cover put inside the copy, or a copy left as it is because its
    /// file has artwork (#111); `nil` when no cover is in play.
    var cover: CoverDecision? = nil
    /// Size of the older copy, at `destination` or `obsoletePath`, that goes
    /// once the new one is there; 0 for none.
    var replacedSize: UInt64 = 0
    /// `true` for an update whose older copy isn't on the card: it was
    /// deleted there.
    var isMissing = false
    var id: String { track.id }

    /// `true` if it counts as Add in Ready to Sync, the log and Sync
    /// Complete: nothing of it is on the card yet (#396). `kind` says
    /// whether the record has it, which decides what's adopted.
    var isAdd: Bool { kind == .add || isMissing }

    /// Bytes this copy puts on the card: the file's size, or the estimated
    /// size of the converted file, plus an added cover's estimated size.
    var bytes: UInt64 {
        var bytes = conversion.map { ConversionEstimate.bytes(track, $0) } ?? track.fileSize
        if case .add(let cover) = cover { bytes += EmbeddedCovers.estimatedBytes(maximumPixels: cover.maximumPixels) }
        return bytes
    }
}

/// A rename on the card (song unchanged, but its tags moved it).
struct MoveOperation: Sendable, Hashable, Identifiable {
    let track: Track
    let from: CardPath
    var to: CardPath
    /// The plain name, when `to` is a " (n)" stand-in (see `CopyOperation.preferred`).
    var preferred: CardPath? = nil
    var id: String { track.id }

    /// `true` if only capitals change, in its name or its folders' (#289).
    var isRespelling: Bool { CardLayout.caseKey(from) == CardLayout.caseKey(to) }
}

/// Removal of a managed song that's no longer selected.
struct RemoveOperation: Sendable, Hashable, Identifiable {

    /// Why a song leaves the card, shown under it in Ready to Sync, as
    /// podcast episodes and photos show theirs.
    enum Reason: Sendable, Hashable {
        /// Not in what's chosen on the Music tab.
        case notChosen
        /// Unchecked in Music (#89).
        case unchecked
        /// In a format the player can't play.
        case cantPlay
        /// Music is turned off for the player.
        case musicOff
        /// Not in the current Music library: deleted from it, or it's a
        /// different one (`DifferentLibrary`, #322).
        case notInLibrary
    }

    let trackID: PersistentID
    let entry: SyncManifest.Entry
    var reason: Reason = .notChosen
    /// `true` when it's leaving because it's unchecked in Music (#89).
    var isUnchecked: Bool { reason == .unchecked }
    var id: String { trackID }
}

/// An unmanaged card file that already matches a selected song: recorded
/// in the manifest without copying.
struct AdoptOperation: Sendable, Hashable, Identifiable {
    let track: Track
    let path: CardPath
    let size: UInt64
    /// The file, not the song: one adopted under another name is also
    /// renamed, and both are in Ready to Sync's list (#343).
    var id: CardPath { path }
}

/// Everything a sync would do. Built by `SyncPlanner`, applied by `SyncExecutor`.
struct SyncPlan: Sendable {
    var copies: [CopyOperation] = []
    var moves: [MoveOperation] = []
    var removals: [RemoveOperation] = []
    var adoptions: [AdoptOperation] = []
    /// Folders to give new capitals (#289). Each has songs among `moves`,
    /// `copies` or `adoptions`, which show it in Ready to Sync.
    var folderRenames: [FolderRename] = []
    /// Unchanged songs whose path only the record spells the old way. Put
    /// right by a sync that changes songs; not work by itself.
    var recordedSpellings: [PersistentID: CardPath] = [:]
    /// Manifest entries whose card file has vanished and whose song is no
    /// longer selected: simply forgotten.
    var forgottenEntries: [PersistentID] = []
    var unchangedCount = 0
    /// Selected songs that can't be copied (cloud-only, DRM, missing, or
    /// over `fileSizeLimit`).
    var skipped: [Track] = []
    /// The biggest file the card's format can hold (#278), or `nil`.
    var fileSizeLimit: FileSizeLimit?
    /// Selected songs in a format the player can't play. Not selected for
    /// the card, so copies already there are among `removals`.
    var unplayable: [Unplayable<Track>] = []
    /// Playlist files to write and remove.
    var playlistPlan = PlaylistPlan()
    /// Library tracks by ID (selected and skipped), used when writing
    /// playlists for song lengths and names.
    var tracksByID: [PersistentID: Track] = [:]
    /// How many managed songs were on the card before this sync.
    var managedSongsOnCard = 0
    /// Card-only music (files QueueSync didn't put there), filled in by
    /// the coordinator after planning, with tags read from the files.
    var cardOnly: [CardOnlyItem] = []
    /// Album covers to write (see `AlbumCovers`).
    var coverWrites: [CoverWrite] = []
    /// QueueSync's own covers to remove, because covers were turned off or
    /// the player doesn't use cover files (`playerUsesNoCoverFiles`), or,
    /// for those in `coversWithoutArtwork`, their album has no artwork.
    var coverRemovals: [CardPath] = []
    /// The covers among `coverRemovals` whose album has no artwork in Music
    /// anymore (#340), with the album's songs: the executor asks Music about
    /// each again before it removes one.
    var coversWithoutArtwork: [CardPath: [PersistentID]] = [:]
    /// Covers are on, but the player doesn't use cover files
    /// (`AlbumCovers.playerUsesNoFiles`), filled in by the coordinator. Only
    /// for the reason in Ready to Sync.
    var playerUsesNoCoverFiles = false
    /// Covers in QueueSync's record whose file is already gone, and which it
    /// won't write again (covers are off): only the record changes (#341).
    var forgottenCovers: [CardPath] = []
    /// QueueSync's covers in folders this sync leaves empty of managed
    /// items (`EmptiedFolderCovers`), filled in by the coordinator after
    /// planning. For Ready to Sync only: the executor removes them by its
    /// own rule, so this never changes what's removed, nor `isEmpty`.
    var coversInEmptiedFolders: [CardPath] = []
    /// Why audiobooks, podcasts or photos are left out of this sync, one
    /// line per source QueueSync couldn't read (no access, or a failed
    /// read). Filled in by the coordinator; Ready to Sync and Sync
    /// Complete both show them (#259).
    var unreadSources: [String] = []
    /// The kinds among `unreadSources` that only need the user's
    /// permission: switched on for this player, but QueueSync may not read
    /// their library. Ready to Sync offers Allow Access… for each.
    var accessNeeded: [ContentKind] = []
    /// What this sync would take off because Music shows no playlists at
    /// all, which can be a failed read. Filled in by the coordinator; stops
    /// a sync nobody is reviewing, and Ready to Sync says so.
    var missingPlaylists: MissingPlaylists?
    /// Songs on the card whose file turned out to have artwork of its own
    /// (#111): recorded in the manifest so they aren't checked again.
    var coverLeftOut: [PersistentID] = []
    /// Audiobooks to copy, keep or remove (Q2 Pod only; see AudiobookSync.swift).
    var audiobooks = AudiobookPlan()
    /// Podcast episodes to copy, keep or remove (Q2 Pod only; see PodcastSync.swift).
    var podcasts = PodcastPlan()
    /// Photos to write, keep or remove (Q2 Pod only; see PhotoSync.swift).
    var photos = PhotoPlan()

    /// Songs whose Apple Music artwork this sync reads: folder covers' and
    /// embedded covers' picture songs, and those of albums without artwork.
    var artworkTrackIDs: Set<PersistentID> {
        var ids = Set(coverWrites.compactMap(\.trackID))
        for copy in copies { if case .add(let cover) = copy.cover { ids.insert(cover.sourceTrackID) } }
        for songs in coversWithoutArtwork.values { ids.formUnion(songs) }
        return ids
    }

    /// Bytes that will be copied.
    var bytesToCopy: UInt64 { copies.reduce(0) { $0 + $1.bytes } }

    /// `true` when some song sizes are estimates (songs to convert).
    var hasConversions: Bool { copies.contains { $0.conversion != nil } }

    /// Bytes copied for songs, audiobooks, podcasts and photos together
    /// (photos estimated: they're made as they're written).
    var allBytesToCopy: UInt64 {
        bytesToCopy + audiobooks.bytesToCopy + podcasts.bytesToCopy + photos.bytesToCopy
    }
    /// Bytes freed if removals are applied.
    var bytesFreedByRemovals: UInt64 { removals.reduce(0) { $0 + $1.entry.cardSize } }

    /// Bytes freed by replacing older copies (updates).
    var bytesFreedByUpdates: UInt64 { copies.reduce(0) { $0 + $1.replacedSize } }

    /// `true` if there's nothing at all to do.
    var isEmpty: Bool {
        copies.isEmpty && moves.isEmpty && removals.isEmpty && adoptions.isEmpty && forgottenEntries.isEmpty
            && playlistPlan.writes.isEmpty && playlistPlan.removals.isEmpty && playlistPlan.leavingImport.isEmpty
            && playlistPlan.forgotten.isEmpty
            && coverWrites.isEmpty
            && coverRemovals.isEmpty && forgottenCovers.isEmpty
            && audiobooks.isEmpty
            && podcasts.isEmpty
            && photos.isEmpty
    }
}

extension SyncPlan {

    /// Why a cover in `coverRemovals` goes, for its row in Ready to Sync.
    func reasonForRemoving(cover path: CardPath) -> String {
        if coversWithoutArtwork[path] != nil { return "The album has no artwork in Music" }
        return playerUsesNoCoverFiles ? "This player doesn't use cover files" : "Covers are turned off for this player"
    }

    /// Takes the covers whose file is already gone out of `coverRemovals`:
    /// there's nothing to remove, only a record to put right (#341).
    ///
    /// - Parameter isOnCard: Whether a cover's file is on the card, from the
    ///   listings of the music, audiobook and podcast folders.
    mutating func forgetMissingCovers(isOnCard: (CardPath) -> Bool) {
        forgottenCovers += coverRemovals.filter { !isOnCard($0) }
        coverRemovals.removeAll { !isOnCard($0) }
    }
}

/// Builds sync plans. Pure functions only.
enum SyncPlanner {

    /// Plans a sync.
    ///
    /// - Parameters:
    ///   - selection: The resolved selection (tracks to sync, skipped, playlists).
    ///   - allSelectedIDs: IDs of every selected track, including skipped
    ///     ones, so skipped songs already on the card aren't removed.
    ///     Unplayable and unchecked ones are left out, so they are removed.
    ///   - manifest: The card's manifest.
    ///   - cardFiles: Files currently in the card's Music folder, keyed by `caseKey`.
    ///   - playlistFolderFiles: Files in the playlist folder, keyed by `caseKey`.
    ///   - libraryIDs: Every track ID in the Mac library: a managed song not
    ///     in it is removed as `.notInLibrary`. `nil` (Music off) never
    ///     gives that reason.
    ///   - libraryPlaylistIDs: The same for playlists.
    ///   - layout: Card layout rules.
    ///   - albumCovers: The player's cover rules plans a cover file for
    ///     each album folder; `nil` (covers off, or a player that doesn't
    ///     read them) plans removing the covers QueueSync wrote earlier.
    ///   - embeddedCovers: The rules for covers inside the songs' copies
    ///     (#111); `nil` adds none and takes off any added before.
    ///   - musicEnabled: `false` when Music is off for the player, so
    ///     every removal says so.
    ///   - fileSizeLimit: The biggest file the card can hold. A song whose
    ///     copy would be bigger, cover included, is skipped (#278).
    ///   - coverWasReplaced: `CardFileSystem.coverWasReplaced(at:entry:)`,
    ///     asked only about covers that would be replaced or removed (#350).
    ///   - artwork: Music, asked about a song only when it's a WAV (#366),
    ///     or its own file has no picture or can't tell (#353). `nil` goes by `hasArtwork` alone.
    ///   - fileArtwork: Whether a song's own file has a picture.
    /// - Returns: The plan.
    static func plan(selection: ResolvedSelection,
                     allSelectedIDs: Set<PersistentID>,
                     manifest: SyncManifest,
                     cardFiles: [String: CardFile],
                     playlistFolderFiles: [String: CardFile] = [:],
                     libraryIDs: Set<PersistentID>? = nil,
                     libraryPlaylistIDs: Set<PersistentID>? = nil,
                     layout: CardLayout,
                     albumCovers: AlbumCoverFeature? = nil,
                     embeddedCovers: EmbeddedCoverRules? = nil,
                     musicEnabled: Bool = true,
                     fileSizeLimit: FileSizeLimit? = nil,
                     coverWasReplaced: AlbumCovers.CoverCheck = { _, _ in false },
                     artwork: (any AlbumArtworkProviding)? = nil,
                     fileArtwork: LostArtwork.FileCheck = FileArtwork.isInFile(of:)) -> SyncPlan {
        var plan = SyncPlan()
        plan.fileSizeLimit = fileSizeLimit
        plan.skipped = selection.skippedTracks
        plan.unplayable = selection.unplayableTracks
        plan.playlistPlan = PlaylistWriter.plan(playlists: selection.playlists, manifest: manifest,
                                                folderFiles: playlistFolderFiles, profile: layout.profile,
                                                libraryPlaylistIDs: libraryPlaylistIDs, musicEnabled: musicEnabled)
        for track in selection.tracksToSync + selection.skippedTracks { plan.tracksByID[track.id] = track }

        // Which manifest entries still have their file on the card?
        plan.managedSongsOnCard = manifest.entries.values.filter {
            cardFiles[CardLayout.caseKey($0.path)] != nil
        }.count

        // Paths already spoken for (case-insensitive keys). Starts with
        // EVERY file on the card, so nothing unmanaged is ever overwritten.
        // Paths owned by selected songs are released below as needed.
        var taken = Set(cardFiles.keys)
        // Manifest paths whose file is gone are also reserved for their song.
        for entry in manifest.entries.values { taken.insert(CardLayout.caseKey(entry.path)) }

        // Who owns which path, so a song may keep its own.
        var ownerOfPath: [String: PersistentID] = [:]
        for (id, entry) in manifest.entries { ownerOfPath[CardLayout.caseKey(entry.path)] = id }

        // Each song's album picture, for embedded covers.
        var coverSources: [PersistentID: Track] = [:]
        var keepingCovers = Set<PersistentID>()
        if let embeddedCovers {
            // Songs that lost their artwork (#353), in albums with a copy that can take a cover.
            let albums = Set(selection.tracksToSync.filter {
                EmbeddedCoverWriter.handles(manifest.entries[$0.id]?.path ?? layout.preferredPath(for: $0))
            }.map(EmbeddedCovers.albumKey))
            let inSongs = manifest.entries.values.filter { cardFiles[CardLayout.caseKey($0.path)] != nil }
                .compactMap(\.embeddedCover)
            let size = "@\(embeddedCovers.maximumPixels)"
            let checked = LostArtwork.correct(
                selection.tracksToSync,
                album: { let album = EmbeddedCovers.albumKey($0); return albums.contains(album) ? album : nil },
                coversOnCard: Set(inSongs.filter { $0.hasSuffix(size) }.map { String($0.dropLast(size.count)) }),
                artwork: artwork, fileCheck: fileArtwork)
            coverSources = EmbeddedCovers.albumSources(checked.tracks)
            keepingCovers = EmbeddedCovers.keepingCovers(checked.tracks, uncertainAlbums: checked.uncertainAlbums,
                                                         manifest: manifest, fileCheck: fileArtwork)
        }
        // An available song is only skipped for its size (#278).
        let notCopyable = Set(selection.skippedTracks
            .filter { [.fileMissing, .fileEmpty, .noAccess, .cloudOnly, .available].contains($0.availability) }.map(\.id))
        func coverDecision(_ track: Track, path: CardPath, entry: SyncManifest.Entry?) -> CoverDecision? {
            EmbeddedCovers.decision(track: track, path: path, entry: entry,
                                    sourceChanged: entry.map { sourceChanged(track: track, entry: $0) } ?? true,
                                    sources: coverSources, notCopyable: notCopyable, keepingCovers: keepingCovers,
                                    rules: embeddedCovers)
        }

        // PASS 1: songs that keep their current path (unchanged/update).
        var pending: [Track] = []
        var kept: [PersistentID: CardPath] = [:]
        for track in selection.tracksToSync {
            let preferred = layout.preferredPath(for: track)
            let conversion = layout.output(for: track).conversion
            guard let entry = manifest.entries[track.id],
                  let respelled = CardLayout.respelled(entry.path, as: preferred,
                                                       maximumBytes: layout.profile.nameRules.maximumBytes) else {
                pending.append(track)
                continue
            }
            kept[track.id] = respelled
            let onCard = cardFiles[CardLayout.caseKey(entry.path)]
            let cover = coverDecision(track, path: entry.path, entry: entry)
            if let reason = updateReason(track: track, entry: entry, onCard: onCard, conversion: conversion,
                                         cover: cover, profile: layout.profile) {
                let copy = CopyOperation(kind: .update, track: track, destination: respelled,
                                         obsoletePath: nil, reason: reason, conversion: conversion, cover: cover,
                                         replacedSize: onCard?.size ?? 0, isMissing: onCard == nil)
                // What's on the card stays, as for any skipped song.
                if fileSizeLimit?.refuses(copy.bytes) == true { plan.skipped.append(track); continue }
                plan.copies.append(copy)
            } else {
                plan.unchangedCount += 1
                if cover == .leaveOut, entry.coverLeftOut != true { plan.coverLeftOut.append(track.id) }
            }
        }

        // PASS 2: new songs, and songs whose path changed.
        var adoptedKeys = Set<String>() // Each unmanaged file is adopted at most once.
        for track in pending {
            let preferred = layout.preferredPath(for: track)
            let conversion = layout.output(for: track).conversion
            let existing = manifest.entries[track.id]
            let cover = coverDecision(track, path: preferred, entry: existing)

            // Adopt an identical unmanaged file at the preferred path (never
            // for a song to convert or to get a cover: its size can't match).
            let preferredKey = CardLayout.caseKey(preferred)
            if conversion == nil, cover?.addedKey == nil, existing == nil, ownerOfPath[preferredKey] == nil, !adoptedKeys.contains(preferredKey),
               let file = cardFiles[preferredKey], file.size == track.fileSize {
                plan.adoptions.append(AdoptOperation(track: track, path: file.path, size: file.size))
                adoptedKeys.insert(preferredKey)
                continue
            }

            // On the card already and only its name changes: a rename.
            let onCard = existing.flatMap { cardFiles[CardLayout.caseKey($0.path)] }
            let outputChanged = existing.map { $0.conversion != conversion } ?? false
            let coverReason = existing.flatMap { EmbeddedCovers.updateReason(entry: $0, decision: cover) }
            let isOnlyRenamed = existing.map {
                onCard?.size == $0.cardSize && !outputChanged && coverReason == nil && !sourceChanged(track: track, entry: $0)
            } ?? false
            // Any other one is copied, unless it's too big for the card. A
            // copy already there then stays where it is.
            let copy = CopyOperation(kind: existing == nil ? .add : .update, track: track, destination: preferred,
                                     obsoletePath: nil, reason: nil, conversion: conversion, cover: cover)
            if !isOnlyRenamed, fileSizeLimit?.refuses(copy.bytes) == true { plan.skipped.append(track); continue }

            let destination = firstFreePath(for: preferred, taken: taken,
                                            maximumBytes: layout.profile.nameRules.maximumBytes)
            taken.insert(CardLayout.caseKey(destination))
            // Remembered so the name can be handed back if this sync deletes its file.
            let standIn: CardPath? = destination == preferred ? nil : preferred

            if let entry = existing {
                if isOnlyRenamed {
                    plan.moves.append(MoveOperation(track: track, from: entry.path, to: destination,
                                                    preferred: standIn))
                    if cover == .leaveOut, entry.coverLeftOut != true { plan.coverLeftOut.append(track.id) }
                } else {
                    plan.copies.append(CopyOperation(kind: .update, track: track, destination: destination,
                                                     obsoletePath: onCard == nil ? nil : entry.path,
                                                     reason: onCard == nil ? Self.missing(from: layout.profile)
                                                         : outputChanged ? Self.outputChanged
                                                         : coverReason ?? "Tags changed",
                                                     preferred: standIn, conversion: conversion, cover: cover,
                                                     replacedSize: onCard?.size ?? 0, isMissing: onCard == nil))
                }
            } else {
                plan.copies.append(CopyOperation(kind: .add, track: track, destination: destination,
                                                 obsoletePath: nil, reason: nil, preferred: standIn,
                                                 conversion: conversion, cover: cover))
            }
        }

        // Folders and names whose capitals changed in Music.
        plan.respell(kept: kept, tracks: selection.tracksToSync, manifest: manifest, cardFiles: cardFiles, layout: layout)

        // REMOVALS: managed songs that are no longer selected at all.
        let uncheckedIDs = Set(selection.uncheckedTracks.map(\.id))
        let unplayableIDs = Set(selection.unplayableTracks.map(\.item.id))
        for (id, entry) in manifest.entries where !allSelectedIDs.contains(id) {
            if cardFiles[CardLayout.caseKey(entry.path)] != nil {
                let reason: RemoveOperation.Reason = !musicEnabled ? .musicOff
                    : libraryIDs?.contains(id) == false ? .notInLibrary
                    : uncheckedIDs.contains(id) ? .unchecked
                    : unplayableIDs.contains(id) ? .cantPlay
                    : .notChosen
                plan.removals.append(RemoveOperation(trackID: id, entry: entry, reason: reason))
            } else {
                plan.forgottenEntries.append(id)
            }
        }
        plan.removals.sort { SortKey.compare($0.entry.path, $1.entry.path) }

        // ALBUM COVERS, for where each selected song will be after the sync.
        if let albumCovers {
            var finalPaths: [PersistentID: CardPath] = [:]
            for track in selection.tracksToSync {
                if let path = plan.recordedSpellings[track.id] ?? manifest.entries[track.id]?.path { finalPaths[track.id] = path }
            }
            for copy in plan.copies { finalPaths[copy.track.id] = copy.destination }
            for move in plan.moves { finalPaths[move.track.id] = move.to }
            for adoption in plan.adoptions { finalPaths[adoption.track.id] = adoption.path }
            // Songs that lost their artwork count as having none (#353).
            let tracks = LostArtwork.correct(selection.tracksToSync, album: { finalPaths[$0.id].map(SyncExecutor.folderKey) },
                                             coversOnCard: AlbumCovers.sourcesOnCard(manifest, cardFiles: cardFiles),
                                             artwork: artwork, fileCheck: fileArtwork).tracks
            plan.coverWrites = AlbumCovers.plan(tracks: tracks, finalPaths: finalPaths,
                                                manifest: manifest, cardFiles: cardFiles, covers: albumCovers,
                                                coverWasReplaced: coverWasReplaced)
            plan.coversWithoutArtwork = AlbumCovers.withoutArtwork(
                tracks: tracks, skipped: plan.skipped, finalPaths: finalPaths, manifest: manifest,
                cardFiles: cardFiles, preferredPath: layout.preferredPath(for:), fileCheck: fileArtwork,
                coverWasReplaced: coverWasReplaced)
            plan.coverRemovals = plan.coversWithoutArtwork.keys.sorted { SortKey.compare($0, $1) }
        } else {
            // Turned off: take away every cover QueueSync wrote (only those
            // recorded in the manifest; your own cover files are never
            // touched, nor a picture you put in a cover's place, #350).
            plan.coverRemovals = (manifest.albumCovers ?? [:]).filter { !coverWasReplaced($0.key, $0.value) }
                .map(\.key).sorted { SortKey.compare($0, $1) }
        }
        return plan
    }

    /// The update reason when the conversion boxes changed how a song is
    /// made: converted now and not before, the other way, or to another
    /// format or bit rate.
    static let outputChanged = "Conversion settings changed"

    /// The reason for a song QueueSync copied whose file isn't there anymore.
    private static func missing(from profile: DeviceProfile) -> String {
        "Missing from the \(PlayerWording.drive(profile))"
    }

    /// Why an existing managed song needs re-copying, or `nil` if it doesn't.
    private static func updateReason(track: Track, entry: SyncManifest.Entry, onCard: CardFile?,
                                     conversion: ConversionTarget?, cover: CoverDecision?,
                                     profile: DeviceProfile) -> String? {
        guard let onCard else { return missing(from: profile) }
        if onCard.size != entry.cardSize { return "Changed on the \(PlayerWording.drive(profile))" }
        if sourceChanged(track: track, entry: entry) { return "Changed in your library" }
        if entry.conversion != conversion { return outputChanged }
        return EmbeddedCovers.updateReason(entry: entry, decision: cover)
    }

    /// `true` if the Mac file differs from when it was copied.
    private static func sourceChanged(track: Track, entry: SyncManifest.Entry) -> Bool {
        if track.fileSize != entry.sourceSize { return true }
        guard let now = track.modifiedDate, let then = entry.sourceModified else { return false }
        // Dates go through JSON, so allow sub-second rounding.
        return abs(now.timeIntervalSince(then)) > 1
    }

    /// The preferred path if free, otherwise its first free " (n)" variant.
    private static func firstFreePath(for preferred: CardPath, taken: Set<String>, maximumBytes: Int) -> CardPath {
        if !taken.contains(CardLayout.caseKey(preferred)) { return preferred }
        var number = 2
        while true {
            let candidate = CardLayout.variant(of: preferred, number: number, maximumBytes: maximumBytes)
            if !taken.contains(CardLayout.caseKey(candidate)) { return candidate }
            number += 1
        }
    }
}

// MARK: - Names freed by this sync

extension SyncPlan {

    /// The card paths (`caseKey`) the user's choices would delete: removals
    /// of songs no longer synced, and card-only files set to delete. For the
    /// preview; the executor passes what it actually deleted.
    func pathsFreed(by options: SyncOptions) -> Set<String> {
        var keys = Set<String>()
        if options.applyRemovals {
            for removal in removals { keys.insert(CardLayout.caseKey(removal.entry.path)) }
        }
        for item in cardOnly where options.cardOnlyActions[item.path] == .delete {
            keys.insert(CardLayout.caseKey(item.path))
        }
        return keys
    }

    /// Songs that got a " (n)" name only because a file this sync deletes
    /// held their plain name: their plain name, by track ID. When two songs
    /// want the same name, the first (renames, then copies) gets it.
    ///
    /// - Parameter freed: `caseKey`s of the paths deleted (or to be deleted).
    func reclaimedNames(freed: Set<String>) -> [PersistentID: CardPath] {
        guard !freed.isEmpty else { return [:] }
        var names: [PersistentID: CardPath] = [:]
        var claimed = Set<String>()
        let wanted = moves.map { ($0.track.id, $0.preferred) } + copies.map { ($0.track.id, $0.preferred) }
        for case let (id, preferred?) in wanted {
            let key = CardLayout.caseKey(preferred)
            guard freed.contains(key), claimed.insert(key).inserted else { continue }
            names[id] = preferred
        }
        return names
    }

    /// The record's songs as this sync will leave them if nothing goes
    /// wrong: what Ready to Sync needs to tell which playlists change. The
    /// steps are the executor's, in its order.
    func entriesAfterSync(manifest: SyncManifest, options: SyncOptions) -> [PersistentID: SyncManifest.Entry] {
        var respelled = manifest
        for rename in folderRenames { respelled.apply(rename) }
        var entries = respelled.entries
        if changesSongs { for (id, path) in recordedSpellings { entries[id]?.path = path } }
        if options.applyRemovals { for removal in removals { entries[removal.trackID] = nil } }
        for id in forgottenEntries { entries[id] = nil }
        let reclaimed = reclaimedNames(freed: pathsFreed(by: options))
        for adoption in adoptions {
            entries[adoption.track.id] = SyncExecutor.entry(for: adoption.track, path: adoption.path, cardSize: adoption.size)
        }
        for move in moves { entries[move.track.id]?.path = reclaimed[move.track.id] ?? move.to }
        for copy in copies {
            entries[copy.track.id] = SyncExecutor.entry(for: copy.track, path: reclaimed[copy.track.id] ?? copy.destination,
                                                        cardSize: copy.bytes)
        }
        return entries
    }
}

// MARK: - Summary

extension SyncPlan {

    /// The title when there's nothing to sync. Only "Already Up to Date" if
    /// every library could be read: otherwise QueueSync can't know (#267).
    ///
    /// - Parameter unreadSources: The plan's, or every drive's together.
    static func nothingToSyncTitle(unreadSources: [String]) -> String {
        unreadSources.isEmpty ? "Already Up to Date" : "Can't Check Everything"
    }

    /// One or two plain sentences for the top of the preview, e.g. "This
    /// sync will add 12 songs (1.2 GB) and update 3 playlists. Everything
    /// else you chose is already on the card."
    ///
    /// - Parameter applyRemovals: Whether the user chose to remove songs
    ///   they no longer sync (they're only mentioned then).
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    func summary(applyRemovals: Bool, on drive: String) -> String {
        let adds = copies.lazy.filter(\.isAdd).count
        let updates = copies.count - adds
        var changes: [String] = []
        if adds > 0 { changes.append("add \(Self.count(adds, "song"))") }
        if updates > 0 { changes.append("update \(Self.count(updates, "song"))") }
        if !changes.isEmpty, bytesToCopy > 0 {
            let about = hasConversions ? "about " : ""
            changes[changes.count - 1] += " (\(about)\(fileSizeText(Int64(bytesToCopy))))"
        }
        if !moves.isEmpty { changes.append("rename \(Self.count(moves.count, "song"))") }
        if applyRemovals && !removals.isEmpty { changes.append("remove \(Self.count(removals.count, "song"))") }
        // New and updated apart, as in the Details counts (#219).
        let newPlaylists = playlistPlan.writes.lazy.filter(\.isNew).count
        let updatedPlaylists = playlistPlan.writes.count - newPlaylists
        if newPlaylists > 0 { changes.append("add \(Self.count(newPlaylists, "playlist"))") }
        if updatedPlaylists > 0 { changes.append("update \(Self.count(updatedPlaylists, "playlist"))") }
        if !playlistPlan.removals.isEmpty { changes.append("remove \(Self.count(playlistPlan.removals.count, "playlist"))") }
        let updatedCovers = coverWrites.lazy.filter(\.isUpdate).count
        let newCovers = coverWrites.count - updatedCovers
        if newCovers > 0 { changes.append("add \(Self.count(newCovers, "cover"))") }
        if updatedCovers > 0 { changes.append("update \(Self.count(updatedCovers, "cover"))") }
        if !coverRemovals.isEmpty { changes.append("remove \(Self.count(coverRemovals.count, "cover"))") }
        if audiobooks.booksToCopy > 0 {
            changes.append("copy \(Self.count(audiobooks.booksToCopy, "audiobook")) (\(fileSizeText(Int64(audiobooks.bytesToCopy))))")
        }
        if applyRemovals && audiobooks.booksToRemove > 0 {
            changes.append("remove \(Self.count(audiobooks.booksToRemove, "audiobook"))")
        }
        if !audiobooks.adoptions.isEmpty {
            changes.append("record \(Self.count(audiobooks.adoptions.count, "audiobook")) already on the \(drive)")
        }
        if !podcasts.copies.isEmpty {
            changes.append("copy \(Self.count(podcasts.copies.count, "podcast episode")) (\(fileSizeText(Int64(podcasts.bytesToCopy))))")
        }
        if applyRemovals && !podcasts.removals.isEmpty {
            changes.append("remove \(Self.count(podcasts.removals.count, "podcast episode"))")
        }
        if !photos.copies.isEmpty {
            changes.append("copy \(Self.count(photos.copies.count, "photo")) (about \(fileSizeText(Int64(photos.bytesToCopy))))")
        }
        if !photos.folderRenames.isEmpty { changes.append("rename \(Self.count(photos.folderRenames.count, "photo album"))") }
        if applyRemovals && !photos.removals.isEmpty {
            changes.append("remove \(Self.count(photos.removals.count, "photo"))")
        }
        // Housekeeping that copies nothing, named so the sentence never
        // says "nothing to do" while Sync has work.
        if !adoptions.isEmpty {
            changes.append("record \(Self.count(adoptions.count, "song")) already on the \(drive)")
        }
        if !forgottenEntries.isEmpty {
            changes.append("forget \(Self.count(forgottenEntries.count, "song")) no longer on the \(drive)")
        }
        if !playlistPlan.forgotten.isEmpty {
            changes.append("forget \(Self.count(playlistPlan.forgotten.count, "playlist")) no longer on the \(drive)")
        }
        if !forgottenCovers.isEmpty {
            changes.append("forget \(Self.count(forgottenCovers.count, "cover")) no longer on the \(drive)")
        }
        // Playlists waiting in the import folder aren't mentioned: the
        // choices box asks about them, and changing this sentence when the
        // box is ticked would move the box under the pointer.

        guard !changes.isEmpty else {
            // Not "everything" when a library couldn't be read (#267).
            let everything = unreadSources.isEmpty ? "Everything" : "Everything else"
            guard let exception = cantSyncWording else { return "\(everything) you chose is already on the \(drive)." }
            return "\(everything) you chose is already on the \(drive), except \(exception) that can't sync."
        }
        let list = changes.count == 1 ? changes[0]
            : changes.dropLast().joined(separator: ", ") + " and " + changes[changes.count - 1]
        var text = "This sync will \(list)."
        if let converting = conversionSentence { text += " " + converting }
        if unchangedCount + adoptions.count + audiobooks.unchangedBooks
            + podcasts.unchangedEpisodes + podcasts.alreadyOnCard + photos.unchangedPhotos > 0 {
            text += " Everything else you chose is already on the \(drive)."
        }
        return text
    }

    /// "It converts 540 songs to AAC 192 kbps (about 20 minutes)." (#144),
    /// its own sentence so the count (adds and updates together) isn't read
    /// as part of either. The target is named when every converted song
    /// shares one, else just "It converts 540 songs."; the time only when
    /// it's a minute or more. Each song is still converted once, from the
    /// Mac's file.
    var conversionSentence: String? {
        let converted = copies.compactMap(\.conversion)
        guard !converted.isEmpty else { return nil }
        var text = "It converts \(Self.count(converted.count, "song"))"
        if Set(converted.map(\.normalized)).count == 1 { text += " to \(converted[0].displayName)" }
        let seconds = ConversionEstimate.seconds(copies)
        if seconds >= ConversionEstimate.mentionLimit { text += " (\(ConversionEstimate.wording(seconds: seconds)))" }
        return text + "."
    }

    /// What was chosen but can't go on the drive, by kind, for the
    /// up-to-date sentence: e.g. "3 audiobooks", "2 songs and 1 playlist".
    /// `nil` when everything chosen can sync, so "Already Up to Date" never
    /// hides books or songs that aren't there.
    private var cantSyncWording: String? {
        var parts: [String] = []
        func add(_ n: Int, _ noun: String) { if n > 0 { parts.append(Self.count(n, noun)) } }
        add(skipped.count + unplayable.count, "song")
        add(audiobooks.skipped.count + audiobooks.unplayable.count, "audiobook")
        add(podcasts.skipped.count + podcasts.unplayable.count, "podcast episode")
        add(playlistPlan.overLimit.count, "playlist")
        guard !parts.isEmpty else { return nil }
        return parts.count == 1 ? parts[0]
            : parts.dropLast().joined(separator: ", ") + " and " + parts[parts.count - 1]
    }

    /// e.g. "1 song", "12 songs".
    private static func count(_ n: Int, _ noun: String) -> String {
        pluralized(n, noun)
    }
}
