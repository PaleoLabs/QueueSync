//
//  EmbeddedCovers.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Embedded covers (#111): for a player whose definition says
//  `albumCovers.style: embedded`, the album's cover goes inside each song's
//  copy on the card instead of a `cover.jpg` beside it (docs/PLAYERS.md
//  §5.1.1). This file decides, while planning, which songs get one.
//
//  RULES
//  • Only songs whose copy is MPEG-4 (`.m4a`, plain or converted), MP3
//    or FLAC (converted; `EmbeddedCoverWriter`); WAV and AIFF never get one.
//  • Only songs whose own file has no artwork. Artwork already in a file
//    is never shrunk or replaced.
//  • The picture is the album's artwork in Apple Music, from the same
//    song folder covers use (the album's first song with artwork), as a
//    baseline JPEG no bigger than the definition's `maximumPixels`.
//  • Library files are never changed: the picture goes into the copy.
//
//  KEEPING COPIES UP TO DATE
//  Each manifest entry records the cover added to that copy
//  (`embeddedCover`, a key naming the album's picture song, its edit date,
//  a WAV's picture and the size) or that the copy was left as it is (`coverLeftOut`: its
//  file has artwork of its own, or its layout can't take a cover). A copy
//  whose recorded cover differs from what it should have now is updated
//  ("New cover" / "Cover removed"), like a conversion change. Recorded
//  answers mean a song's file is checked only once, until it changes.
//
//  While the picture song can't be copied (its file is missing, empty, only
//  in iCloud, or too big for the card), copies keep the cover they have from
//  it (#326, #331).
//
//  A PICTURE THAT CAN'T BE READ
//  The song is copied without its cover, and the next syncs try again
//  (`recordMissing`). After `maximumPictureTries` syncs it's left out, so
//  a picture that never reads doesn't copy its songs at every sync.
//

import Foundation

/// The cover to put inside one song's copy.
struct EmbeddedCover: Sendable, Hashable {
    /// The song whose Apple Music artwork is used (the album's picture song).
    let sourceTrackID: PersistentID
    /// Recorded in the manifest, to notice changes.
    let key: String
    /// Longest side of the JPEG, from the definition.
    let maximumPixels: Int
}

/// What a copy gets, when the player takes embedded covers.
enum CoverDecision: Sendable, Hashable {
    /// Add this cover.
    case add(EmbeddedCover)
    /// Copy the song as it is: its file has artwork of its own.
    case leaveOut

    /// The cover's key, `nil` for `leaveOut`.
    var addedKey: String? {
        if case .add(let cover) = self { return cover.key }
        return nil
    }
}

/// The player's embedded-cover rules for one plan.
struct EmbeddedCoverRules: Sendable {
    /// Longest side of the JPEG.
    let maximumPixels: Int
    /// Whether a song's own file already has artwork. Reads the file's
    /// header; called only for songs with no recorded answer.
    let fileHasArtwork: @Sendable (Track) -> Bool

    /// The rules when covers are on and the player reads embedded covers
    /// only, else `nil` (no covers added, and any added before come off).
    static func make(_ covers: AlbumCoverFeature?, on: Bool,
                     fileHasArtwork: @escaping @Sendable (Track) -> Bool = EmbeddedCovers.fileHasArtwork)
        -> EmbeddedCoverRules? {
        guard on, let covers, !covers.writesFolderImage else { return nil }
        return EmbeddedCoverRules(maximumPixels: covers.maximumPixels, fileHasArtwork: fileHasArtwork)
    }
}

/// Planning embedded covers.
enum EmbeddedCovers {

    /// Update reasons for the preview.
    static let added = "New cover"
    static let removed = "Cover removed"

    /// Syncs that try a song's picture before its copy is left without one.
    static let maximumPictureTries = 3

    /// Records on `entry`, a copy just made, that its cover wasn't added.
    ///
    /// - Parameters:
    ///   - entry: The new copy's entry.
    ///   - pictureUnreadable: `true` if a cover was wanted but its picture
    ///     couldn't be read; `false` if the file has artwork of its own or
    ///     can't take a cover, which is final.
    ///   - previous: The song's entry before this copy, if any. Its tries
    ///     count only while the Mac file is the same.
    static func recordMissing(on entry: inout SyncManifest.Entry, pictureUnreadable: Bool,
                              previous: SyncManifest.Entry?) {
        guard pictureUnreadable else { entry.coverLeftOut = true; return }
        let sameFile = previous?.sourceSize == entry.sourceSize && previous?.sourceModified == entry.sourceModified
        let tries = (sameFile ? previous?.coverPictureTries ?? 0 : 0) + 1
        if tries >= maximumPictureTries { entry.coverLeftOut = true } else { entry.coverPictureTries = tries }
    }

    /// Which album a song's cover is for: albums are told apart by album
    /// artist and album, as the card's folders are.
    static func albumKey(_ track: Track) -> String {
        "\(track.effectiveAlbumArtist.lowercased())\u{1F}\(track.displayAlbum.lowercased())"
    }

    /// Songs whose copies keep the cover they have, as it isn't certain that
    /// their album has no artwork anymore (#353): its next picture song may
    /// have lost its picture (`uncertainAlbums`), or no song has one, but not
    /// every song's own file is known to have none.
    ///
    /// - Parameter fileCheck: Asked only about albums with a cover to lose.
    static func keepingCovers(_ tracks: [Track], uncertainAlbums: Set<String>, manifest: SyncManifest,
                              fileCheck: LostArtwork.FileCheck) -> Set<PersistentID> {
        var kept = Set<PersistentID>()
        for (album, songs) in Dictionary(grouping: tracks, by: albumKey) {
            let covered = songs.filter { manifest.entries[$0.id]?.embeddedCover != nil }
            guard !covered.isEmpty else { continue }
            if uncertainAlbums.contains(album)
                || (!songs.contains { $0.hasArtwork == true }
                    && !songs.allSatisfy { $0.hasArtwork == false && fileCheck($0) == false }) {
                kept.formUnion(covered.map(\.id))
            }
        }
        return kept
    }

    /// Each song's album picture song: the album's first song (by disc and
    /// track) whose artwork Apple Music has.
    static func albumSources(_ tracks: [Track]) -> [PersistentID: Track] {
        var sources: [PersistentID: Track] = [:]
        for songs in Dictionary(grouping: tracks, by: albumKey).values {
            let ordered = songs.sorted(by: AlbumCovers.isEarlier)
            guard let source = ordered.first(where: { $0.hasArtwork == true }) else { continue }
            for song in songs { sources[song.id] = source }
        }
        return sources
    }

    /// What one song's copy gets, or `nil` when no cover is in play (covers
    /// off, a folder-image player, a copy that isn't MPEG-4, MP3 or FLAC, or an album
    /// without artwork).
    ///
    /// - Parameters:
    ///   - track: The song.
    ///   - path: Its copy's path on the card (the extension tells the type).
    ///   - entry: Its manifest entry, if it's on the card already.
    ///   - sourceChanged: `true` if the Mac file changed since it was
    ///     copied (recorded answers are then read again).
    ///   - sources: `albumSources(_:)`.
    ///   - notCopyable: Chosen songs still in Music that can't be copied right
    ///     now: file missing or empty, only in iCloud, or too big for the
    ///     card. A copy keeps the cover it has from one of these (#326, #331).
    ///   - keepingCovers: Songs whose copy keeps the cover it has (#353).
    ///   - rules: The player's rules, or `nil`.
    static func decision(track: Track, path: CardPath, entry: SyncManifest.Entry?, sourceChanged: Bool,
                         sources: [PersistentID: Track], notCopyable: Set<PersistentID> = [],
                         keepingCovers: Set<PersistentID> = [], rules: EmbeddedCoverRules?) -> CoverDecision? {
        guard let rules, EmbeddedCoverWriter.handles(path) else { return nil }
        let cover: EmbeddedCover
        if let key = entry?.embeddedCover, let pictureSong = pictureSongID(ofKey: key),
           notCopyable.contains(pictureSong) || keepingCovers.contains(track.id) {
            cover = EmbeddedCover(sourceTrackID: pictureSong, key: key, maximumPixels: rules.maximumPixels)
        } else if let source = sources[track.id] {
            cover = EmbeddedCover(sourceTrackID: source.id,
                                  key: AlbumCovers.sourceKey(for: source, recorded: entry?.embeddedCover)
                                      + "@\(rules.maximumPixels)",
                                  maximumPixels: rules.maximumPixels)
        } else {
            return nil
        }
        if !sourceChanged, let entry {
            if entry.coverLeftOut == true { return .leaveOut }
            if entry.embeddedCover != nil { return .add(cover) }
        }
        return rules.fileHasArtwork(track) ? .leaveOut : .add(cover)
    }

    /// The song a recorded cover's picture came from: a key starts with its
    /// ID (`AlbumCovers.sourceKey`).
    static func pictureSongID(ofKey key: String) -> PersistentID? {
        key.split(separator: "@").first.map(String.init)
    }

    /// The update reason when a copy's cover must change, or `nil`.
    static func updateReason(entry: SyncManifest.Entry, decision: CoverDecision?) -> String? {
        let wanted = decision?.addedKey
        guard entry.embeddedCover != wanted else { return nil }
        return wanted == nil ? removed : added
    }

    /// Bytes a cover adds to a copy, for the capacity bar: about 0.3 bytes
    /// a pixel (75 KB at 500 px).
    static func estimatedBytes(maximumPixels: Int) -> UInt64 {
        UInt64(Double(maximumPixels * maximumPixels) * 0.3)
    }

    /// Whether a song's file on the Mac has artwork of its own. MPEG-4
    /// files and MP3s are read with `EmbeddedCoverWriter`; others (an AIFF
    /// converted to AAC) with AudioToolbox. Cached by file and date.
    @Sendable static func fileHasArtwork(_ track: Track) -> Bool {
        guard track.mayOpenFile, let url = track.fileURL else { return false }
        return AudioFormatReader.shared.hasArtwork(url, modified: track.modifiedDate)
    }
}
