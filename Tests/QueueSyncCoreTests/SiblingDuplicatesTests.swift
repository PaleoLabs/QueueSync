//
//  SiblingDuplicatesTests.swift
//  QueueSyncCoreTests
//
//  The duplicate warning for a player's drives (docs/PLAYERS.md §7.1):
//  what both drives choose, compared by resolved songs and by what each
//  selection chooses, and the warning's words.
//

import Foundation
import Testing
@testable import QueueSyncCore

struct SiblingDuplicatesTests {

    /// Adele's "25" (a1, a2), Band's "Live" (b1), a playlist "Mix" (a1).
    let snapshot = LibrarySnapshot(tracks: [
        makeTrack(id: "a1", artist: "Adele", albumArtist: "Adele", album: "25", genre: "Pop", track: 1),
        makeTrack(id: "a2", artist: "Adele", albumArtist: "Adele", album: "25", genre: "Pop", track: 2),
        makeTrack(id: "b1", artist: "Band", albumArtist: "Band", album: "Live", genre: "Rock"),
    ], playlists: [
        Playlist(id: "P1", name: "Mix", kind: .regular, parentID: nil, trackIDs: ["a1"]),
    ], mediaFolderURL: nil)

    func settings(_ edit: (inout SyncSelection) -> Void) -> DeviceSyncSettings {
        var music = SyncSelection(isEnabled: true)
        edit(&music)
        return DeviceSyncSettings(music: music)
    }

    func choices(_ settings: DeviceSyncSettings, books: [Audiobook]? = nil,
                 shows: [PodcastShow]? = nil) -> DriveChoices {
        DriveChoices.make(settings: settings, snapshot: snapshot, books: books, shows: shows)
    }

    func book(_ id: String) -> Audiobook {
        Audiobook(id: id, title: "Book \(id)", author: nil, durationSeconds: 60,
                  parts: [AudiobookPart(fileURL: URL(filePath: "/\(id).m4b"), trackNumber: 0, discNumber: 0,
                                        durationSeconds: 60, fileSize: 10)],
                  availability: .available)
    }

    func episode(_ id: String) -> PodcastEpisode {
        PodcastEpisode(id: id, showID: "s", showTitle: "Show", title: id, published: nil,
                       fileURL: URL(filePath: "/tmp/\(id).mp3"), fileSize: 10, kind: .audio,
                       playState: .unplayed, isProtected: false)
    }

    func find(_ mine: DriveChoices, _ theirs: DriveChoices) -> SiblingDuplicates {
        SiblingDuplicates.find(mine: mine, theirs: theirs, driveName: "Built-in",
                               albumGroups: snapshot.albumGroups)
    }

    @Test("An artist on one drive and its album on the other overlap")
    func artistAndAlbum() {
        let mine = choices(settings { $0.artistIDs = ["artist:adele"] })
        let theirs = choices(settings { $0.albumIDs = ["album:adele|25"] })
        let result = find(mine, theirs)
        #expect(result.songCount == 2)
        #expect(result.albums == ["25"])
        #expect(result.text(player: "Y2") == "Also on Built-in: 1 album (2 songs). The Y2 will list them twice.")
    }

    @Test("Different choices don't overlap")
    func noOverlap() {
        let mine = choices(settings { $0.artistIDs = ["artist:adele"] })
        let theirs = choices(settings { $0.artistIDs = ["artist:band"] })
        #expect(find(mine, theirs).isEmpty)
    }

    @Test("Music off on the sibling chooses nothing")
    func musicOff() {
        let mine = choices(settings { $0.mode = .entireLibrary })
        let theirs = choices(settings { $0.mode = .entireLibrary; $0.isEnabled = false })
        #expect(find(mine, theirs).isEmpty)
    }

    @Test("A playlist chosen for both drives counts, with its songs")
    func playlists() {
        let mine = choices(settings { $0.playlistIDs = ["P1"] })
        let theirs = choices(settings { $0.mode = .entireLibrary })
        let result = find(mine, theirs)
        #expect(result.playlists == ["Mix"])
        #expect(result.songCount == 1)
        #expect(result.text(player: "Y2")
                == "Also on Built-in: 1 album (1 song), 1 playlist. The Y2 will list them twice.")
    }

    @Test("Audiobooks and podcast episodes count by what each drive chooses")
    func booksAndEpisodes() {
        let books = [book("1"), book("2")]
        let shows = [PodcastShow(id: "s", title: "Show", author: nil, episodes: [episode("e1"), episode("e2")])]
        var mineSettings = settings { $0.isEnabled = false }
        mineSettings.audiobooks.isEnabled = true
        mineSettings.podcasts.isEnabled = true
        var theirSettings = mineSettings
        theirSettings.audiobooks.includesAll = false
        theirSettings.audiobooks.bookIDs = ["2"]
        let result = find(choices(mineSettings, books: books, shows: shows),
                          choices(theirSettings, books: books, shows: shows))
        #expect(result.audiobooks == ["Book 2"])
        #expect(result.episodeCount == 2)
        #expect(result.text(player: "Clip+")
                == "Also on Built-in: 1 audiobook, 2 podcast episodes. The Clip+ will list them twice.")
    }

    @Test("Books and podcasts not read count as nothing chosen")
    func notRead() {
        var both = settings { $0.isEnabled = false }
        both.audiobooks.isEnabled = true
        #expect(find(choices(both), choices(both)).isEmpty)
    }
}
