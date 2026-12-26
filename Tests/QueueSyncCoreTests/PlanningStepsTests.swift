//
//  PlanningStepsTests.swift
//  QueueSyncCoreTests
//
//  When the sync sheet names a step before Ready to Sync (#301), and how
//  each read's count is worded (#232, #235).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Planning steps")
struct PlanningStepsTests {

    private let start = ContinuousClock.now

    private func step(_ kind: PlanningStepKind, run: Int = 1) -> PlanningStep {
        PlanningStep(kind: kind, run: run, started: start)
    }

    /// A display already naming `step` on screen, since `start`.
    private func naming(_ step: PlanningStep) -> PlanningStepDisplay {
        var display = PlanningStepDisplay()
        display.show(step, current: step, at: start)
        display.drew(step)
        return display
    }

    @Test("Nothing is named until a step has run long enough")
    func calmAtFirst() {
        let display = PlanningStepDisplay()
        #expect(display.step(during: step(.music)) == nil)
        #expect(display.step(during: nil) == nil)
        #expect(display.holdEnds(during: step(.music)) == nil)
        #expect(naming(step(.music)).step(during: step(.music)) == step(.music))
    }

    @Test("A step that ended, or a sync that was cancelled, just as the wait ends is never named")
    func endedAsTheWaitEnds() {
        var display = PlanningStepDisplay()
        display.show(step(.music), current: step(.audiobooks), at: start)
        #expect(display == PlanningStepDisplay())
        display.show(step(.music), current: nil, at: start)
        #expect(display == PlanningStepDisplay())
        // Named, but it ended before the sheet was drawn again.
        display.show(step(.music), current: step(.music), at: start)
        #expect(display.step(during: step(.audiobooks)) == nil)
    }

    @Test("A named step stays for a moment when the next one starts, then goes")
    func staysForAMoment() {
        var display = naming(step(.music))
        #expect(display.step(during: step(.audiobooks)) == step(.music))
        #expect(display.holdEnds(during: step(.music)) == nil, "It's still running")
        #expect(display.holdEnds(during: step(.audiobooks)) == start + PlanningStepDisplay.minimumShown)
        display.clear()
        #expect(display.step(during: step(.audiobooks)) == nil)
        // It's gone before the next step's own name is due.
        #expect(PlanningStepDisplay.minimumShown <= PlanningStepDisplay.delay)
    }

    @Test("A step is never named for the player's next drive, or between drives")
    func nextDrive() {
        let display = naming(step(.cardCheck))
        #expect(display.step(during: nil) == nil)
        #expect(display.step(during: step(.cardCheck, run: 2)) == nil)
        #expect(display.step(during: step(.music, run: 2)) == nil)
    }

    @Test("A read's fraction stays between 0 and 1")
    func fraction() {
        #expect(LibraryReadProgress(done: 0, total: 0).fraction == 0)
        #expect(LibraryReadProgress(done: 5, total: 10).fraction == 0.5)
        #expect(LibraryReadProgress(done: 12, total: 10).fraction == 1)
        #expect(LibraryReadProgress(done: 2_000, total: 10_711).countLine
                == "\(2_000.formatted()) of \(10_711.formatted()) songs")
    }

    @Test("Books, Podcasts and the card walk word their counts (#235)")
    func countLines() {
        #expect(AudiobookReadProgress(done: 12, total: 85).countLine == "12 of 85 audiobooks")
        #expect(PodcastReadProgress(done: 40, total: 300).countLine == "40 of 300 episodes")
        #expect(PodcastReadProgress(done: 3, total: 4).fraction == 0.75)
        #expect(CardListingProgress(files: 1).countLine == "1 file")
        #expect(CardListingProgress(files: 1_240).countLine == "\(1_240.formatted()) files")
    }

    @Test("The card walk reports its count, ending with every file found (#235)")
    func cardWalkCount() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        for name in ["A/1.mp3", "A/2.mp3", "B/3.flac"] {
            let url = card.root.appending(path: "\(card.profile.musicFolderName)/\(name)")
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 0, count: 4).write(to: url)
        }
        let log = ReportLog<Int>()
        var problems = CardReadProblems()
        let files = CardScanner.scan(folder: "", on: card.fileSystem, problems: &problems, onListed: log.add)
        #expect(log.values.last == files.count)
        #expect(files.count == 3)
        // Never goes backwards.
        #expect(log.values == log.values.sorted())
    }
}

/// Collects the counts a read reports, from any thread.
final class ReportLog<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [Value] = []

    var values: [Value] { lock.withLock { stored } }

    func add(_ value: Value) { lock.withLock { stored.append(value) } }
}
