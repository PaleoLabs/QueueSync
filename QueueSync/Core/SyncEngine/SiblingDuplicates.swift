//
//  SiblingDuplicates.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The duplicate warning for players with more than one drive
//  (docs/PLAYERS.md §7.1 "Playlists, duplicates, card-only music"). The
//  player scans every drive and lists them in one library, so anything
//  chosen for two drives shows twice. The sync preview warns ("Also on
//  Built-in: 3 albums (34 songs). The player will list them twice."); it
//  never blocks a sync.
//
//  HOW IT FITS
//      DeviceSyncSettings (this drive) ──DriveChoices.make──┐
//      DeviceSyncSettings (a sibling's saved) ──────────────┴─▶ SiblingDuplicates.find
//            ──▶ SyncPreview.duplicates ──▶ the preview's warning
//  The sibling's saved settings are used, so a drive that isn't mounted
//  still counts. Music is compared by resolved songs (an artist ticked on
//  one drive and one of its albums on the other overlap), playlists,
//  audiobooks and podcast episodes by what each selection chooses from
//  the same library read. Photos aren't compared: players show them in a
//  gallery, not in the music library.
//

import Foundation

/// What one drive's settings choose, resolved against the libraries read
/// for this sync.
struct DriveChoices: Sendable {
    var trackIDs: Set<PersistentID> = []
    var playlists: [Playlist] = []
    var books: [Audiobook] = []
    var episodes: [PodcastEpisode] = []

    /// Resolves a drive's settings.
    ///
    /// - Parameters:
    ///   - settings: The drive's sync settings.
    ///   - snapshot: The Music library read for this sync.
    ///   - formats: The player's audio formats (songs it can't play aren't copied).
    ///   - books: Apple Books as read, or `nil` if not read.
    ///   - shows: The Podcasts app's shows as read, or `nil` if not read.
    /// - Side effects: None beyond `SelectionResolver.resolve`'s.
    static func make(settings: DeviceSyncSettings, snapshot: LibrarySnapshot,
                     formats: AudioOutputChooser = .everything,
                     books: [Audiobook]?, shows: [PodcastShow]?) -> DriveChoices {
        let music = SelectionResolver.resolve(settings.music, in: snapshot, formats: formats)
        return DriveChoices(music: music,
                            books: books.map(settings.audiobooks.books(from:)) ?? [],
                            episodes: shows.map(settings.podcasts.episodes(from:)) ?? [])
    }

    /// From an already resolved music selection (this drive's, resolved
    /// for the plan) and the chosen books and episodes.
    init(music: ResolvedSelection, books: [Audiobook], episodes: [PodcastEpisode]) {
        trackIDs = Set(music.tracksToSync.map(\.id))
        playlists = music.playlists
        self.books = books
        self.episodes = episodes
    }

    init() {}
}

/// What is chosen both for this drive and for one sibling drive.
struct SiblingDuplicates: Equatable, Sendable {

    /// The sibling's name, e.g. "Built-in".
    let driveName: String
    /// Albums with songs on both drives, by title.
    var albums: [String] = []
    /// Songs on both drives.
    var songCount = 0
    /// Playlists written to both drives, by name.
    var playlists: [String] = []
    /// Audiobooks on both drives, by title.
    var audiobooks: [String] = []
    /// Podcast episodes on both drives.
    var episodeCount = 0

    /// `true` if nothing is on both drives.
    var isEmpty: Bool { songCount == 0 && playlists.isEmpty && audiobooks.isEmpty && episodeCount == 0 }

    /// The warning, e.g. "Also on Built-in: 3 albums (34 songs), 1
    /// playlist. The player will list them twice."
    func text(player: String) -> String {
        var parts: [String] = []
        if songCount > 0 {
            let songs = Self.count(songCount, "song")
            parts.append(albums.isEmpty ? songs : "\(Self.count(albums.count, "album")) (\(songs))")
        }
        if !playlists.isEmpty { parts.append(Self.count(playlists.count, "playlist")) }
        if !audiobooks.isEmpty { parts.append(Self.count(audiobooks.count, "audiobook")) }
        if episodeCount > 0 { parts.append(Self.count(episodeCount, "podcast episode")) }
        return "Also on \(driveName): \(parts.joined(separator: ", ")). The \(player) will list them twice."
    }

    private static func count(_ n: Int, _ noun: String) -> String {
        "\(n) \(noun)\(n == 1 ? "" : "s")"
    }

    /// What `mine` and `theirs` both choose.
    ///
    /// - Parameters:
    ///   - mine: This drive's choices.
    ///   - theirs: The sibling drive's choices.
    ///   - driveName: The sibling's name.
    ///   - albumGroups: The library's albums, to name the songs' albums.
    /// - Returns: The overlap; `isEmpty` when there's none.
    static func find(mine: DriveChoices, theirs: DriveChoices, driveName: String,
                     albumGroups: [TrackGroup]) -> SiblingDuplicates {
        var result = SiblingDuplicates(driveName: driveName)
        let shared = mine.trackIDs.intersection(theirs.trackIDs)
        result.songCount = shared.count
        if !shared.isEmpty {
            result.albums = albumGroups.filter { $0.trackIDs.contains(where: shared.contains) }.map(\.title)
        }
        let theirPlaylists = Set(theirs.playlists.map(\.id))
        result.playlists = mine.playlists.filter { theirPlaylists.contains($0.id) }.map(\.name)
        let theirBooks = Set(theirs.books.map(\.id))
        result.audiobooks = mine.books.filter { theirBooks.contains($0.id) }.map(\.title)
        let theirEpisodes = Set(theirs.episodes.map(\.id))
        result.episodeCount = mine.episodes.filter { theirEpisodes.contains($0.id) }.count
        return result
    }
}
