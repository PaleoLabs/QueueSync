//
//  LostArtwork.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Songs whose artwork is gone although Music still says they have some
//  (#353). After an album's artwork is deleted in Get Info,
//  `hasArtworkAvailable` can go on saying yes while there's no picture to
//  read, so the cover was planned as an update at every sync and never made.
//
//  THE RULE (decided 2026-12-26)
//  A song has lost its artwork only if Music gives no picture for it AND
//  its own file can be read and has none (`FileArtwork`). Anything
//  uncertain keeps the cover that's on the card. Music never puts a WAV's
//  artwork in its file, so for a WAV it's Music's answer alone that counts.
//  And with a cover on the card already it isn't asked, as deleting the
//  artwork doesn't change the file's date: that cover stays (#366).
//
//  HOW
//  `SyncPlanner` corrects those songs before covers are planned, so another
//  song's picture is used, or the cover goes (`AlbumCovers.withoutArtwork`).
//  Per album, songs are looked at in the order covers are picked, up to the
//  first that has a picture, or whose picture is already a cover on the
//  card. So normally no file is opened, and Music is asked only about a
//  song whose file has no picture.
//

import Foundation

/// What Music says when asked for a song's picture.
enum ArtworkAnswer: Sendable {
    case picture
    case none
    /// Music couldn't be asked, or doesn't know the song.
    case unknown
}

/// Finding songs that lost their artwork.
enum LostArtwork {

    /// Whether a song's own file has a picture; `nil` if that's uncertain.
    typealias FileCheck = @Sendable (Track) -> Bool?

    struct Result {
        /// All the songs, with `hasArtwork` corrected.
        var tracks: [Track]
        /// Albums whose next picture song may or may not have lost its picture.
        var uncertainAlbums: Set<String> = []
    }

    /// Corrects `hasArtwork` for songs that lost their artwork.
    ///
    /// - Parameters:
    ///   - tracks: Songs that will be on the card.
    ///   - album: The album a song's cover is planned for, or `nil` to
    ///     leave the song alone.
    ///   - coversOnCard: `AlbumCovers.sourceKey` of the pictures that are
    ///     covers on the card.
    ///   - artwork: Music. `nil` (can't be asked) corrects nothing.
    ///   - fileCheck: Usually `FileArtwork.isInFile(of:)`.
    static func correct(_ tracks: [Track], album: (Track) -> String?, coversOnCard: Set<String>,
                        artwork: (any AlbumArtworkProviding)?, fileCheck: FileCheck) -> Result {
        var result = Result(tracks: tracks)
        guard let artwork else { return result }
        var albums: [String: [Int]] = [:]
        for (index, track) in tracks.enumerated() where track.hasArtwork == true {
            if let album = album(track) { albums[album, default: []].append(index) }
        }
        for (album, songs) in albums {
            let ordered = songs.sorted { AlbumCovers.isEarlier(tracks[$0], tracks[$1]) }
            for index in ordered {
                let track = tracks[index]
                if coversOnCard.contains(AlbumCovers.sourceKey(for: track)) { break }
                let inFile = fileCheck(track)
                if inFile == true { break }
                let answer = autoreleasepool { artwork.artwork(for: track.id) }
                if answer == .picture { break }
                guard inFile == false, answer == .none else {
                    result.uncertainAlbums.insert(album)
                    break
                }
                result.tracks[index].hasArtwork = false
            }
        }
        return result
    }
}
