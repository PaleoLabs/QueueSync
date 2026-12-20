//
//  PreviewSummaryTests.swift
//  QueueSyncCoreTests
//
//  The counts strip and storage line at the top of Ready to Sync.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Ready to Sync's counts strip and storage line")
struct PreviewSummaryTests {

    private func copy(_ id: String, _ kind: CopyOperation.Kind, size: UInt64 = 1_000) -> CopyOperation {
        CopyOperation(kind: kind, track: makeCopyableTrack(id: id, title: id, size: size),
                      destination: "Music/\(id).mp3", obsoletePath: nil, reason: nil)
    }

    @Test("Nothing planned: no items")
    func empty() {
        #expect(PreviewSummary.items(for: SyncPlan(), on: "card").isEmpty)
    }

    @Test("Adds and updates apart, removed playlists, and one orange item for what can't sync")
    func items() {
        var plan = SyncPlan()
        plan.copies = [copy("a", .add), copy("b", .add), copy("c", .update)]
        plan.skipped = [makeCopyableTrack(id: "s", title: "Cloud", availability: .cloudOnly)]
        plan.playlistPlan.removals = [PlaylistRemoval(playlistID: "p", path: "Playlists/Old.m3u")]
        let items = PreviewSummary.items(for: plan, on: "card")
        #expect(items.map(\.text) == ["2 songs", "1 song", "1 playlist", "1 can't sync"])
        #expect(items.map(\.symbol) == [PreviewSummary.addSymbol, PreviewSummary.updateSymbol,
                                        PreviewSummary.removeSymbol, PreviewSummary.cantSyncSymbol])
        #expect(items.map(\.role) == [.add, .update, .remove, .cantSync])
    }

    @Test("What you no longer sync is counted in red, each kind after its adds and updates (#244)")
    func removalsCounted() {
        var plan = SyncPlan()
        plan.copies = [copy("a", .add)]
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3")),
                         RemoveOperation(trackID: "y", entry: makeEntry("Music/y.mp3"))]
        let items = PreviewSummary.items(for: plan, on: "card")
        #expect(items.map(\.text) == ["1 song", "2 songs"])
        #expect(items.map(\.role) == [.add, .remove])
    }

    @Test("Conversions take the update arrows; housekeeping is a grey record item (#238)")
    func conversionAndRecordRoles() {
        let convert = PreviewSummary.Item(role: .convert, text: "x")
        #expect(convert.symbol == PreviewSummary.updateSymbol)
        var plan = SyncPlan()
        plan.adoptions = [AdoptOperation(track: makeCopyableTrack(id: "a", title: "a"), path: "Music/a.mp3", size: 1_000)]
        let items = PreviewSummary.items(for: plan, on: "card")
        #expect(items.map(\.role) == [.record])
        #expect(items.map(\.symbol) == [PreviewSummary.recordSymbol])
    }

    @Test("The storage line says what's added and what's left")
    func storageFits() {
        var plan = SyncPlan()
        plan.copies = [copy("a", .add, size: 2_000_000_000)]
        let line = PreviewSummary.storageLine(for: plan, projectedFreeBytes: 12_000_000_000, on: "card")
        #expect(line.text == "2 GB to add · about 12 GB free afterwards")
        #expect(!line.doesNotFit)
    }

    @Test("When it doesn't fit, the storage line says by how much")
    func storageDoesNotFit() {
        var plan = SyncPlan()
        plan.copies = [copy("a", .add, size: 5_000_000_000)]
        let line = PreviewSummary.storageLine(for: plan, projectedFreeBytes: -4_000_000_000, on: "iPod")
        #expect(line.text == "5 GB to add · 4 GB more than the iPod's free space")
        #expect(line.doesNotFit)
    }

    @Test("Nothing to add: only what's left")
    func storageNothingToAdd() {
        let line = PreviewSummary.storageLine(for: SyncPlan(), projectedFreeBytes: 1_000_000_000, on: "card")
        #expect(line.text == "about 1 GB free afterwards")
    }
}
