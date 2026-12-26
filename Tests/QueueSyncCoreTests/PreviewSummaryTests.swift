//
//  PreviewSummaryTests.swift
//  QueueSyncCoreTests
//
//  The notes and storage line under Ready to Sync's counts table.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Ready to Sync's notes and storage line")
struct PreviewSummaryTests {

    private func copy(_ id: String, _ kind: CopyOperation.Kind, size: UInt64 = 1_000) -> CopyOperation {
        CopyOperation(kind: kind, track: makeCopyableTrack(id: id, title: id, size: size),
                      destination: "Music/\(id).mp3", obsoletePath: nil, reason: nil)
    }

    @Test("Nothing planned: no notes")
    func empty() {
        #expect(PreviewSummary.notes(for: SyncPlan()).isEmpty)
    }

    @Test("Adds, removals, can't sync and songs already on the card get no note: the table counts them")
    func tableCountsNeedNoNote() {
        var plan = SyncPlan()
        plan.copies = [copy("a", .add), copy("c", .update)]
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        plan.skipped = [makeCopyableTrack(id: "s", title: "Cloud", availability: .cloudOnly)]
        plan.adoptions = [AdoptOperation(track: makeCopyableTrack(id: "d", title: "d"), path: "Music/d.mp3", size: 1_000)]
        #expect(PreviewSummary.notes(for: plan).isEmpty)
    }

    @Test("Songs to forget are a grey note")
    func forgetNote() {
        var plan = SyncPlan()
        plan.forgottenEntries = ["a", "b"]
        let notes = PreviewSummary.notes(for: plan)
        #expect(notes.map(\.text) == ["2 songs to forget"])
        #expect(notes.map(\.role) == [.forget])
        #expect(notes.map(\.symbol) == [PreviewSummary.forgetSymbol])
    }

    @Test("Covers whose file is gone are forgotten, not removed, and count as work (#341)")
    func forgetCovers() {
        var plan = SyncPlan()
        plan.coverRemovals = ["Music/A/cover.jpg", "Music/B/cover.jpg", "Audiobooks/C/cover.jpg"]
        plan.forgetMissingCovers { $0 == "Music/B/cover.jpg" }
        #expect(plan.coverRemovals == ["Music/B/cover.jpg"])
        #expect(plan.forgottenCovers == ["Music/A/cover.jpg", "Audiobooks/C/cover.jpg"])
        plan.coverRemovals = []
        #expect(!plan.isEmpty)
        #expect(PreviewSummary.notes(for: plan).map(\.text) == ["2 covers to forget"])
        plan.forgottenEntries = ["a"]
        #expect(PreviewSummary.notes(for: plan).map(\.text) == ["1 song and 2 covers to forget"])
    }

    @Test("A song adopted under another name has a Rename row and its own row (#343)")
    func adoptedAndRenamed() {
        let track = makeCopyableTrack(id: "a", title: "A")
        let move = MoveOperation(track: track, from: "Music/By Hand/x.mp3", to: "Music/A/B/01 A.mp3")
        let adoption = AdoptOperation(track: track, path: "Music/By Hand/x.mp3", size: 1_000)
        #expect(move.id != adoption.id)
    }

    @Test("A conversion note takes the conversion arrows")
    func conversionSymbol() {
        #expect(PreviewSummary.Item(role: .convert, text: "x").symbol == ConversionTarget.symbolName)
    }

    @Test("The storage line says what's added and what's left")
    func storageFits() {
        var plan = SyncPlan()
        plan.copies = [copy("a", .add, size: 2_000_000_000)]
        let line = PreviewSummary.storageLine(for: plan, projectedFreeBytes: 12_000_000_000, on: "card")
        // Sizes have a no-break space, so a line never ends inside one (#381).
        #expect(line.text == "2\u{00A0}GB to add · about 12\u{00A0}GB free afterwards")
        #expect(!line.doesNotFit)
    }

    @Test("What's kept free isn't counted as free, as in the capacity bar")
    func storageReserved() {
        let left = PreviewSummary.storageLine(for: SyncPlan(), projectedFreeBytes: 1_200_000_000, reserved: 200_000_000, on: "card")
        #expect(left.text == "about 1\u{00A0}GB free afterwards")
        let short = PreviewSummary.storageLine(for: SyncPlan(), projectedFreeBytes: 100_000_000, reserved: 200_000_000, on: "card")
        #expect(short.text == "100\u{00A0}MB more than the card's free space")
        #expect(short.doesNotFit)
    }

    @Test("When it doesn't fit, the storage line says by how much")
    func storageDoesNotFit() {
        var plan = SyncPlan()
        plan.copies = [copy("a", .add, size: 5_000_000_000)]
        let line = PreviewSummary.storageLine(for: plan, projectedFreeBytes: -4_000_000_000, on: "iPod")
        #expect(line.text == "5\u{00A0}GB to add · 4\u{00A0}GB more than the iPod's free space")
        #expect(line.doesNotFit)
    }

    @Test("Nothing to add: only what's left")
    func storageNothingToAdd() {
        let line = PreviewSummary.storageLine(for: SyncPlan(), projectedFreeBytes: 1_000_000_000, on: "card")
        #expect(line.text == "about 1\u{00A0}GB free afterwards")
    }
}
