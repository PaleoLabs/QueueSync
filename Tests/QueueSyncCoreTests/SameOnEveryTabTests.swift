//
//  SameOnEveryTabTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for what a player's Music, Audiobooks, Podcasts and Photos tabs do
//  alike: when a list is dimmed (#319), what a failed refresh leaves (#317),
//  a checked artist's albums (#317), and the line for players that get no
//  playlists (#306).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("The same on every tab")
struct SameOnEveryTabTests {

    @Test("A list can only be changed with its type on, and where its choices matter (#319)")
    func canChooseItems() {
        #expect(SyncSelection(isEnabled: true, mode: .selectedItems).canChooseItems)
        #expect(!SyncSelection(isEnabled: false, mode: .selectedItems).canChooseItems)
        #expect(!SyncSelection(isEnabled: true, mode: .entireLibrary).canChooseItems)

        #expect(AudiobookSelection(isEnabled: true, includesAll: false).canChooseItems)
        #expect(!AudiobookSelection(isEnabled: false, includesAll: false).canChooseItems)
        #expect(!AudiobookSelection(isEnabled: true, includesAll: true).canChooseItems)

        #expect(PhotoSelection(isEnabled: true, includesAll: false).canChooseItems)
        #expect(!PhotoSelection(isEnabled: false, includesAll: false).canChooseItems)
        #expect(!PhotoSelection(isEnabled: true, includesAll: true).canChooseItems)

        // Episodes can be checked by hand under "all podcasts", too.
        #expect(PodcastSelection(isEnabled: true, includesAll: false).canChooseItems)
        #expect(PodcastSelection(isEnabled: true, includesAll: true).canChooseItems)
        #expect(!PodcastSelection(isEnabled: false, includesAll: false).canChooseItems)
    }

    @Test("A refresh that fails keeps the old list; a first read that fails has none to keep (#317)")
    func failedRefresh() {
        typealias State = LibraryListState<[String]>
        let list = State.loaded(["a"])
        #expect(list.whileReading == list)
        #expect(list.whileReading.afterFailure("No") == list)
        // An empty list is a list, too.
        #expect(State.loaded([]).whileReading.afterFailure("No") == .loaded([]))

        #expect(State.idle.whileReading == .loading)
        #expect(State.idle.whileReading.afterFailure("No") == .failed("No"))
        // Trying again after that starts over.
        #expect(State.failed("No").whileReading == .loading)
    }

    @Test("A checked artist's albums are covered, unless other artists are on them too (#317)")
    func albumsByArtist() {
        let snapshot = LibrarySnapshot(tracks: [
            makeTrack(id: "1", artist: "Ann", album: "One"),
            makeTrack(id: "2", artist: "Ann", album: "One"),
            makeTrack(id: "3", artist: "Ann", albumArtist: "Various", album: "Mix"),
            makeTrack(id: "4", artist: "Bob", albumArtist: "Various", album: "Mix"),
            makeTrack(id: "5", artist: "Bob", album: "Two"),
        ], playlists: [], mediaFolderURL: nil)
        func covered(_ artists: Set<String>, mode: SyncSelection.Mode = .selectedItems) -> Set<String> {
            SyncSelection(isEnabled: true, mode: mode, artistIDs: artists).albumsByArtist(in: snapshot)
        }
        #expect(covered(["artist:ann"]) == ["album:ann|one"])
        #expect(covered(["artist:ann", "artist:bob"]) == ["album:ann|one", "album:bob|two", "album:various|mix"])
        #expect(covered([]).isEmpty)
        #expect(covered(["artist:gone"]).isEmpty)
        // Under "All music" the saved ticks aren't used.
        #expect(covered(["artist:ann"], mode: .entireLibrary).isEmpty)
    }

    @Test("The footer's size has the same hover tip for every type (#317)")
    func sizeTip() {
        for items in ["songs", "audiobooks", "podcast episodes", "photos"] {
            #expect(PlayerWording.sizeOnCardTip(items) == "What these \(items) take on the card.")
        }
    }

    @Test("Players that get no playlists say so on the Playlists list, with their own name (#306)")
    func songsNotPlaylists() throws {
        let y2 = try #require(BuiltInPlayers.innioasisY2.profile(firmware: .y2Stock))
        #expect(PlayerWording.songsNotPlaylistNote(y2) == "The Y2 gets the songs, not the playlist.")
        #expect(PlayerWording.songsNotPlaylistNote(.q2Pod) == nil)
        #expect(PlayerWording.songsNotPlaylistNote(.stock) == nil)
    }

    @Test("A playlist's icon tip says so too, only on those players (#355)")
    func playlistTips() throws {
        let y2 = try #require(BuiltInPlayers.innioasisY2.profile(firmware: .y2Stock))
        func tip(_ text: String, _ isAll: Bool, _ profile: DeviceProfile) -> String {
            PlayerWording.playlistTip(text, isAllOnPlayer: isAll, player: PlayerWording.name(profile),
                                      songsOnlyNote: PlayerWording.songsNotPlaylistNote(profile))
        }
        #expect(tip("On your Y2.", true, y2) == "All its songs are on your Y2. The Y2 gets the songs, not the playlist.")
        #expect(tip("3 of 5 on your Y2.", false, y2) == "3 of 5 on your Y2. The Y2 gets the songs, not the playlist.")
        #expect(tip("On your Q2.", true, .q2Pod) == "On your Q2.")
        #expect(tip("3 of 5 on your Q2.", false, .q2Pod) == "3 of 5 on your Q2.")
    }
}
