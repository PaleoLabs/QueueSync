//
//  AudiobookMarksTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the Books browser's marks (on Q2 / next sync / not chosen /
//  can't sync) and the book IDs in the Mac-side card record they come
//  from (#70). An older record loading is in CardContentsStoreTests; when
//  the section shows, in ComparedPlayerTests.
//
//  SAFETY
//  In-memory values and temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Audiobook marks")
struct AudiobookMarksTests {

    func book(_ id: String, _ availability: TrackAvailability = .available) -> Audiobook {
        Audiobook(id: id, title: id, author: nil, durationSeconds: 60,
                  parts: [AudiobookPart(fileURL: URL(filePath: "/\(id).m4b"), trackNumber: 0, discNumber: 0,
                                        durationSeconds: 60, fileSize: 10)],
                  availability: availability)
    }

    /// A card record with these books on it.
    func record(_ ids: [String]) -> CardContentsRecord {
        var manifest = SyncManifest()
        manifest.audiobooks = Dictionary(uniqueKeysWithValues: ids.map {
            ($0, AudiobookRecord(folder: "Audiobooks/\($0)", title: $0, files: []))
        })
        return CardContentsRecord(volumeUUID: "ABCD-1234", manifest: manifest)
    }

    @Test("The card record keeps the books' ids")
    func recordKeepsBookIDs() {
        #expect(record(["a", "b"]).audiobookIDs == ["a", "b"])
        // A manifest from before audiobooks: known to have none.
        #expect(CardContentsRecord(volumeUUID: "ABCD", manifest: SyncManifest()).audiobookIDs == [])
    }

    @Test("Without a Q2, only books that can't be copied are marked")
    func noQ2() {
        let marks = AudiobookMarks(record: nil, selection: nil)
        #expect(!marks.hasPlayer)
        #expect(marks.placement(of: book("a")) == nil)
        #expect(marks.placement(of: book("p", .drmProtected)) == .cantSync)
    }

    @Test("On Q2, next sync and not chosen follow the record and the Q2's settings")
    func placements() {
        let selection = AudiobookSelection(isEnabled: true, includesAll: false, bookIDs: ["on", "next"])
        let marks = AudiobookMarks(record: record(["on", "old"]), selection: selection)
        #expect(marks.hasPlayer)
        #expect(marks.placement(of: book("on")) == .onPlayer)
        #expect(marks.placement(of: book("next")) == .nextSync)
        #expect(marks.placement(of: book("other")) == .notChosen)
        // On the card but no longer downloaded: the card still has it.
        #expect(marks.placement(of: book("old", .cloudOnly)) == .onPlayer)
        #expect(marks.placement(of: book("cloud", .cloudOnly)) == .cantSync)
    }

    @Test("With audiobooks off, nothing is copied at the next sync")
    func audiobooksOff() {
        let marks = AudiobookMarks(record: record([]), selection: AudiobookSelection(isEnabled: false))
        #expect(marks.placement(of: book("a")) == .notChosen)
    }
}
