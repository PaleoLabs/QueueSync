//
//  PlanningStepsTests.swift
//  QueueSyncCoreTests
//
//  The sync sheet's "Step 2 of 4" (#232): only the reads that run count,
//  and the card check is always last.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Planning steps")
struct PlanningStepsTests {

    @Test("A player with only music has two steps")
    func musicOnly() {
        let steps = PlanningSteps(music: true, audiobooks: false, podcasts: false, photos: false)
        #expect(steps.kinds == [.music, .cardCheck])
        #expect(steps.step(.music)?.text == "Step 1 of 2")
        #expect(steps.step(.cardCheck)?.text == "Step 2 of 2")
        #expect(steps.step(.photos) == nil)
    }

    @Test("Every read in order, the card check last")
    func everyRead() {
        let steps = PlanningSteps(music: true, audiobooks: true, podcasts: true, photos: true)
        #expect(steps.kinds == [.music, .audiobooks, .podcasts, .photos, .cardCheck])
        #expect(steps.step(.podcasts) == PlanningStep(kind: .podcasts, number: 3, total: 5))
    }

    @Test("Music off: the reads that run are numbered from 1")
    func musicOff() {
        let steps = PlanningSteps(music: false, audiobooks: true, podcasts: false, photos: true)
        #expect(steps.step(.audiobooks)?.text == "Step 1 of 3")
        #expect(steps.step(.photos)?.text == "Step 2 of 3")
        #expect(steps.step(.cardCheck)?.text == "Step 3 of 3")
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
