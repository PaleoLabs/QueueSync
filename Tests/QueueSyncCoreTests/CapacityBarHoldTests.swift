//
//  CapacityBarHoldTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  The capacity bar keeps its numbers from before a sync until the sync has
//  ended and the card's record has been read again (#398).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("The capacity bar during a sync (#398)")
struct CapacityBarHoldTests {

    /// 100 bytes of card, one song of 10 on it.
    private var before: CapacityBarCard {
        CapacityBarCard(totalBytes: 100, freeBytes: 90, manifest: manifest(["1"]))
    }

    /// Song 2 (20 bytes) copied, the record not read again.
    private var during: CapacityBarCard {
        CapacityBarCard(totalBytes: 100, freeBytes: 70, manifest: manifest(["1"]))
    }

    /// The same with the record read again.
    private var after: CapacityBarCard {
        CapacityBarCard(totalBytes: 100, freeBytes: 70, manifest: manifest(["1", "2"]))
    }

    private func manifest(_ ids: [String]) -> SyncManifest {
        var manifest = SyncManifest()
        for id in ids {
            manifest.entries[id] = makeEntry("Music/\(id).mp3", size: id == "1" ? 10 : 20)
            // Fixed, so the same card made twice is equal.
            manifest.entries[id]?.syncedAt = Date(timeIntervalSince1970: 1_700_000_000)
        }
        return manifest
    }

    private func bar(_ card: CapacityBarCard, choosing ids: [String] = ["1", "2"]) -> CapacityEstimate {
        CapacityEstimate.compute(
            totalBytes: card.totalBytes, freeBytes: card.freeBytes, manifest: card.manifest, missing: card.missing,
            record: card.record,
            selection: resolved(ids.map { makeCopyableTrack(id: $0, title: $0, size: $0 == "1" ? 10 : 20) }), reserve: 0)
    }

    /// Held on card A since read 5.
    private var holding: CapacityBarHold {
        var hold = CapacityBarHold()
        hold.syncStarted(on: "A", card: before, read: 5)
        return hold
    }

    @Test("While copying, the bar keeps the numbers from before; without the hold, copied files count twice")
    func holds() {
        let wrong = bar(during)
        #expect(wrong.otherBytes == 20 && wrong.toAddBytes == 20)
        #expect(bar(holding.card(for: "A", live: during)) == bar(before))
        // No sync: always live.
        #expect(CapacityBarHold().card(for: "A", live: during) == during)
    }

    @Test("To add still follows choices changed during the sync")
    func choices() {
        let shown = holding.card(for: "A", live: during)
        #expect(bar(shown, choosing: ["1", "2"]).toAddBytes == 20)
        #expect(bar(shown, choosing: ["1", "2", "3"]).toAddBytes == 40)
        #expect(bar(shown, choosing: ["1"]).toAddBytes == 0)
    }

    @Test("It lets go when the sync has ended and the record was read again, not before")
    func letsGo() {
        var hold = holding
        hold.syncEnded(on: "A", nextRead: 6)
        // The free space is known first: no wrong numbers in between.
        #expect(hold.card(for: "A", live: during) == before)
        hold.recordWasRead(on: "A", read: 6, manifest: after.manifest, record: .known)
        #expect(hold.card(for: "A", live: after) == after)
    }

    @Test("A read that can't read the record lets go, too")
    func unreadable() {
        var hold = holding
        hold.syncEnded(on: "A", nextRead: 6)
        hold.recordWasRead(on: "A", read: 6, manifest: nil, record: .unreadable)
        let live = CapacityBarCard(totalBytes: 100, freeBytes: 70, manifest: nil, record: .unreadable)
        #expect(hold.card(for: "A", live: live) == live)
    }

    @Test("A read replaced by a later one: the later one lets go")
    func laterRead() {
        var hold = holding
        hold.syncEnded(on: "A", nextRead: 6)
        hold.recordWasRead(on: "A", read: 8, manifest: after.manifest, record: .known)
        #expect(hold.card(for: "A", live: after) == after)
    }

    @Test("Without another read, the end of the sync lets go; an unplugged card at once")
    func noRead() {
        var ended = holding
        ended.syncEnded(on: "A", nextRead: nil)
        #expect(ended.card(for: "A", live: during) == during)

        var gone = holding
        gone.cardIsGone("A")
        #expect(gone.card(for: "A", live: during) == during)
        // The end of the sync after that changes nothing.
        gone.syncEnded(on: "A", nextRead: 7)
        #expect(gone.card(for: "A", live: during) == during)

        // Gone while the record is being read at the end.
        var ending = holding
        ending.syncEnded(on: "A", nextRead: 6)
        ending.cardIsGone("A")
        #expect(ending.card(for: "A", live: during) == during)
    }

    @Test("Another card or drive always shows its own numbers, and can't let go of this one")
    func otherCard() {
        var hold = holding
        let other = CapacityBarCard(totalBytes: 50, freeBytes: 40, manifest: SyncManifest())
        #expect(hold.card(for: "B", live: other) == other)
        hold.recordWasRead(on: "B", read: 6, manifest: SyncManifest(), record: .known)
        hold.cardIsGone("B")
        hold.syncEnded(on: "B", nextRead: nil)
        #expect(hold.card(for: "A", live: during) == before)
    }

    @Test("The record read during the sync, half updated, isn't used: showing another drive and back")
    func readDuringSync() {
        var hold = holding
        hold.recordWasRead(on: "A", read: 6, manifest: after.manifest, record: .known)
        #expect(hold.card(for: "A", live: after) == before)
    }

    @Test("A read begun before the sync still fills in the record")
    func readFromBefore() {
        var hold = CapacityBarHold()
        let calculating = CapacityBarCard(totalBytes: 100, freeBytes: 90, manifest: nil, record: .reading)
        hold.syncStarted(on: "A", card: calculating, read: 5)
        #expect(hold.card(for: "A", live: during) == calculating)
        hold.recordWasRead(on: "A", read: 5, manifest: before.manifest, record: .known)
        #expect(hold.card(for: "A", live: during) == before)
    }

    @Test("The next drive's sync holds its own numbers")
    func nextDrive() {
        var hold = holding
        hold.syncEnded(on: "A", nextRead: 6)
        let other = CapacityBarCard(totalBytes: 50, freeBytes: 40, manifest: SyncManifest())
        hold.syncStarted(on: "B", card: other, read: 7)
        #expect(hold.card(for: "A", live: after) == after)
        var copying = other
        copying.freeBytes = 10
        #expect(hold.card(for: "B", live: copying) == other)
    }
}
