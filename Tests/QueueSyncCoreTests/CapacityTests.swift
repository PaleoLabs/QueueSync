//
//  CapacityTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the capacity bar's numbers and the "will it fit?" verdict.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Capacity estimate")
struct CapacityEstimateTests {

    let gb: Int64 = 1_000_000_000

    /// A manifest with two songs on the card: "keep" (selected) and "old" (deselected).
    var manifest: SyncManifest {
        var manifest = SyncManifest()
        manifest.entries["keep"] = makeEntry("Music/a.mp3", size: 2_000_000_000)
        manifest.entries["old"] = makeEntry("Music/b.mp3", size: 3_000_000_000)
        return manifest
    }

    func selection(adding bytes: UInt64) -> ResolvedSelection {
        resolved([makeCopyableTrack(id: "keep", title: "Keep", size: 2_000_000_000),
                  makeCopyableTrack(id: "new", title: "New", size: bytes)])
    }

    @Test("An unreadable card shows all used space as used, with nothing to add")
    func unreadable() {
        let estimate = CapacityEstimate.compute(totalBytes: 256 * gb, freeBytes: 158 * gb,
                                                manifest: nil, selection: selection(adding: 96_000_000_000),
                                                cardReadable: false)
        #expect(!estimate.isCardReadable)
        #expect(estimate.otherBytes == 98 * gb)
        #expect(estimate.toAddBytes == 0)
        #expect(estimate.selectedMusicBytes == 0)
        #expect(estimate.fit == .fits)
        #expect(!estimate.mayIncludeOwnMusic)
    }

    @Test("While the record is read, or if it couldn't be, only used and free show: no red (#173)",
          arguments: [CapacityEstimate.Record.reading, .unreadable])
    func recordNotKnown(record: CapacityEstimate.Record) {
        // 20 GB on the card, 5.9 GB free: every selected song counted as
        // to add would say "doesn't fit".
        let estimate = CapacityEstimate.compute(totalBytes: 26 * gb, freeBytes: 5_900_000_000,
                                                manifest: nil, record: record,
                                                selection: selection(adding: 1_000_000_000))
        #expect(estimate.record == record && estimate.isCardReadable)
        #expect(estimate.otherBytes == 20_100_000_000)
        #expect(estimate.toAddBytes == 0 && estimate.selectedMusicBytes == 0)
        #expect(estimate.fit == .fits && estimate.overBytes == 0)
        #expect(!estimate.mayIncludeOwnMusic)
    }

    @Test("Once the record is read, its state no longer matters (#173)")
    func recordKnown() {
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 90 * gb,
                                                manifest: manifest, record: .reading,
                                                selection: selection(adding: 1_000_000_000))
        #expect(estimate.record == .known)
        #expect(estimate.selectedMusicBytes == 2 * gb && estimate.toAddBytes == 1 * gb)
    }

    @Test("A lot not from QueueSync, while adding songs, flags possible hand-copied music")
    func ownMusicHint() {
        let lots = CapacityEstimate.compute(totalBytes: 256 * gb, freeBytes: 150 * gb,
                                            manifest: nil, selection: selection(adding: 96_000_000_000))
        #expect(lots.mayIncludeOwnMusic)
        let little = CapacityEstimate.compute(totalBytes: 256 * gb, freeBytes: 255_800_000_000,
                                              manifest: nil, selection: selection(adding: 96_000_000_000))
        #expect(!little.mayIncludeOwnMusic)
        let nothingToAdd = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 90 * gb,
                                                    manifest: manifest, selection: resolved([]))
        #expect(!nothingToAdd.mayIncludeOwnMusic)
    }

    @Test("Splits used space into selected music, deselected music and other files")
    func breakdown() {
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 90 * gb,
                                                manifest: manifest, selection: selection(adding: 1_000_000_000))
        #expect(estimate.selectedMusicBytes == 2 * gb)
        #expect(estimate.deselectedMusicBytes == 3 * gb)
        #expect(estimate.otherBytes == 5 * gb)
        #expect(estimate.toAddBytes == 1 * gb)
        #expect(estimate.freeAfterBytes == 89 * gb)
        #expect(estimate.fit == .fits)
        // Nothing over: all of To add is green.
        #expect(estimate.overBytes == 0)
        #expect(estimate.toAddFittingBytes == 1 * gb)
    }

    @Test("Fits using the space of deselected songs, removed before copying")
    func fitsUsingDeselectedSpace() {
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 2 * gb, manifest: manifest,
                                                selection: selection(adding: 4_000_000_000), reserve: 0)
        // 4 GB to add, 2 GB free, 3 GB deselected: a sync removes them
        // first (#244), so it fits, with nothing over.
        #expect(estimate.fit == .fits)
        #expect(estimate.overBytes == 0)
        #expect(estimate.toAddFittingBytes == 4 * gb)
        // The bar's Not selected gives up the 2 GB the new songs take.
        #expect(estimate.deselectedShownBytes == 1 * gb)
        #expect(estimate.toFreeShownBytes == 0)
    }

    @Test("When it fits in today's free space, Not selected shows in full")
    func deselectedInFull() {
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 90 * gb, manifest: manifest,
                                                selection: selection(adding: 1_000_000_000), reserve: 0)
        #expect(estimate.deselectedShownBytes == estimate.deselectedMusicBytes)
    }

    @Test("Doesn't fit at all: reports by how much")
    func doesNotFit() {
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 2 * gb, manifest: manifest,
                                                selection: selection(adding: 10_000_000_000), reserve: 0)
        #expect(estimate.fit == .doesNotFit(shortBy: 5 * gb))
        // The Over part matches the warning's "Deselect about 5 GB" (#142).
        #expect(estimate.overBytes == 5 * gb)
        #expect(estimate.toAddFittingBytes == 5 * gb)
        // What fits uses all of the deselected songs' space, so Not
        // selected is gone from the bar and it ends at the card's end.
        #expect(estimate.deselectedShownBytes == 0)
    }

    @Test("Over never makes To add negative, and counts the reserve (#142)")
    func overBeyondToAdd() {
        // The card is already fuller than the reserve allows: more is over
        // than the sync adds, so To add has nothing green left.
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 1 * gb, manifest: manifest,
                                                selection: selection(adding: 1_000_000_000), reserve: 5 * gb)
        #expect(estimate.fit == .doesNotFit(shortBy: 2 * gb))
        #expect(estimate.overBytes == 2 * gb)
        #expect(estimate.toAddFittingBytes == 0)
    }

    @Test("An unreadable card shows nothing over (#142)")
    func unreadableNothingOver() {
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 1 * gb, manifest: manifest,
                                                selection: selection(adding: 10_000_000_000), cardReadable: false)
        #expect(estimate.overBytes == 0)
    }

    @Test("Without a library read yet, everything on the card counts as selected and nothing is added")
    func noSelection() {
        let estimate = CapacityEstimate.compute(totalBytes: 100 * gb, freeBytes: 90 * gb,
                                                manifest: manifest, selection: nil)
        #expect(estimate.selectedMusicBytes == 5 * gb)
        #expect(estimate.deselectedMusicBytes == 0)
        #expect(estimate.toAddBytes == 0)
    }

    @Test("A changed song only counts its growth")
    func changedSong() {
        var manifest = SyncManifest()
        manifest.entries["s"] = makeEntry("Music/s.mp3", size: 1_000)
        let grown = resolved([makeCopyableTrack(id: "s", title: "S", size: 1_500)])
        let shrunk = resolved([makeCopyableTrack(id: "s", title: "S", size: 500)])
        #expect(CapacityEstimate.compute(totalBytes: gb, freeBytes: gb, manifest: manifest, selection: grown).toAddBytes == 500)
        #expect(CapacityEstimate.compute(totalBytes: gb, freeBytes: gb, manifest: manifest, selection: shrunk).toAddBytes == 0)
    }
}

@Suite("Capacity bar layout")
struct CapacityBarLayoutTests {

    @Test("Parts and gaps fill the bar exactly, even with tiny parts")
    func fillsExactly() {
        // A big free part, plus tiny ones that each get a 2-point sliver.
        let bytes: [Int64] = [1, 1, 1, 1_000, 230_000_000_000]
        let widths = CapacityBarLayout.widths(of: bytes, in: 400, spacing: 1)
        #expect(widths.count == bytes.count)
        #expect(abs(widths.reduce(0, +) + 4 - 400) < 0.001)
        #expect(widths.dropLast().allSatisfy { $0 == 2 })
    }

    @Test("Sizes are in proportion when nothing is tiny")
    func proportional() {
        let widths = CapacityBarLayout.widths(of: [100, 300], in: 401, spacing: 1)
        #expect(widths == [100, 300])
    }

    @Test("No parts, no widths")
    func empty() {
        #expect(CapacityBarLayout.widths(of: [], in: 400, spacing: 1).isEmpty)
    }
}
