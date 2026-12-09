//
//  PodcastMarksTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the Episodes browser's marks (on Q2 / next sync / not chosen
//  / can't sync) and the episode IDs in the Mac-side card record they come
//  from (#70). An older record loading is in CardContentsStoreTests; when
//  the section shows, in ComparedPlayerTests.
//
//  SAFETY
//  In-memory values and temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Podcast marks")
struct PodcastMarksTests {

    func episode(_ id: String, show: String = "show-a", kind: PodcastEpisodeKind = .audio,
                 state: PodcastPlayState = .unplayed, protected: Bool = false) -> PodcastEpisode {
        PodcastEpisode(id: id, showID: show, showTitle: "Show", title: id, published: nil,
                       fileURL: URL(filePath: "/\(id).mp3"), fileSize: 10, kind: kind,
                       playState: state, isProtected: protected)
    }

    /// A card record with these episodes on it.
    func record(_ ids: [String]) -> CardContentsRecord {
        var manifest = SyncManifest()
        manifest.podcasts = Dictionary(uniqueKeysWithValues: ids.map {
            ($0, PodcastEpisodeRecord(path: "Podcasts/Show/\($0).mp3", showID: "show-a", showTitle: "Show",
                                      title: $0, sourceSize: 10, cardSize: 10, syncedAt: .now))
        })
        return CardContentsRecord(volumeUUID: "ABCD-1234", manifest: manifest)
    }

    @Test("The card record keeps the episodes' ids")
    func recordKeepsEpisodeIDs() {
        #expect(record(["a", "b"]).podcastEpisodeIDs == ["a", "b"])
        // A manifest from before podcasts: known to have none.
        #expect(CardContentsRecord(volumeUUID: "ABCD", manifest: SyncManifest()).podcastEpisodeIDs == [])
    }

    @Test("Without a Q2, only episodes that can't be copied are marked")
    func noQ2() {
        let marks = PodcastMarks(record: nil, selection: nil, shows: [])
        #expect(!marks.hasPlayer)
        #expect(marks.placement(of: episode("a")) == nil)
        #expect(marks.placement(of: episode("v", kind: .video)) == .cantSync)
        #expect(marks.placement(of: episode("p", protected: true)) == .cantSync)
    }

    @Test("On Q2, next sync and not chosen follow the record and the Q2's settings")
    func placements() {
        let selection = PodcastSelection(isEnabled: true, rule: .allUnplayed, includesAll: false, showIDs: ["show-a"])
        let all = [episode("on"), episode("next"), episode("inProgress", state: .inProgress),
                   episode("played", state: .played), episode("other", show: "show-b"),
                   episode("video", kind: .video)]
        let shows = Dictionary(grouping: all, by: \.showID).values.map {
            PodcastShow(id: $0[0].showID, title: "Show", author: nil, episodes: $0)
        }
        let marks = PodcastMarks(record: record(["on"]), selection: selection, shows: shows)
        #expect(marks.hasPlayer)
        #expect(marks.placement(of: episode("on")) == .onPlayer)
        #expect(marks.placement(of: episode("next")) == .nextSync)
        #expect(marks.placement(of: episode("inProgress", state: .inProgress)) == .nextSync)
        #expect(marks.placement(of: episode("played", state: .played)) == .notChosen)
        #expect(marks.placement(of: episode("other", show: "show-b")) == .notChosen)
        #expect(marks.placement(of: episode("video", kind: .video)) == .cantSync)
    }

    @Test("With podcasts off, nothing is copied at the next sync")
    func podcastsOff() {
        let shows = [PodcastShow(id: "show-a", title: "Show", author: nil, episodes: [episode("a")])]
        let marks = PodcastMarks(record: record([]), selection: PodcastSelection(isEnabled: false), shows: shows)
        #expect(marks.placement(of: episode("a")) == .notChosen)
    }
}
