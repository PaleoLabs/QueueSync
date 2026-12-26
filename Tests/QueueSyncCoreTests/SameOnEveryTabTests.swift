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

    @Test("A group's icon tip: how many can't be synced (#371), and playlists on players that get none (#355)")
    func groupTips() throws {
        let y2 = try #require(BuiltInPlayers.innioasisY2.profile(firmware: .y2Stock))
        func tip(_ marks: GroupMarks, _ profile: DeviceProfile) -> String? {
            PlayerWording.groupTip(marks, player: PlayerWording.name(profile), asOf: " (record)",
                                   songsOnlyNote: PlayerWording.songsNotPlaylistNote(profile))
        }
        let note = "The Y2 gets the songs, not the playlist."
        var all = GroupMarks(total: 11, syncable: 11, onPlayer: 11)
        var partly = GroupMarks(total: 5, syncable: 5, onPlayer: 3, nextSync: 2)
        var next = GroupMarks(total: 5, syncable: 5, nextSync: 5)
        #expect(tip(all, .q2Pod) == "On your Q2 (record).")
        #expect(tip(all, y2) == "All its songs are on your Y2. \(note)")
        #expect(tip(partly, .q2Pod) == "3 of 5 on your Q2; 2 more at the next sync (record).")
        #expect(tip(partly, y2) == "3 of 5 on your Y2; 2 more at the next sync (record). \(note)")
        let chosen = "5 chosen for your Q2 but not copied yet. They go over at the next sync."
        #expect(tip(next, .q2Pod) == chosen)

        for _ in 1...2 {
            all.count(.cantSync, canSync: false)
            partly.count(.cantSync, canSync: false)
            next.count(.cantSync, canSync: false)
        }
        #expect(tip(all, .q2Pod) == "On your Q2 (record). 2 can't be synced.")
        #expect(tip(all, y2) == "11 of its 13 songs are on your Y2. 2 can't be synced. \(note)")
        #expect(tip(partly, .q2Pod) == "3 of 5 on your Q2; 2 more at the next sync (record). 2 can't be synced.")
        #expect(tip(next, .q2Pod) == chosen + " 2 can't be synced.")
        #expect(tip(GroupMarks(total: 2, syncable: 1, onPlayer: 1, cantSync: 1), y2)
                == "1 of its 2 songs is on your Y2. 1 can't be synced. \(note)")
        // No icon, no tip.
        #expect(tip(GroupMarks(total: 2, cantSync: 2), y2) == nil)
        #expect(tip(GroupMarks(total: 2, syncable: 2), y2) == nil)
    }
}
