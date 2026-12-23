//
//  SeveralAtOnceTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Checks that work done several at a time (#216) is done once for each
//  item, comes back in order, really overlaps, and never exceeds its limit.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Several at once")
struct SeveralAtOnceTests {

    /// Counts calls, from any thread.
    private final class Tally: @unchecked Sendable {
        private let lock = NSLock()
        private var calls: [Int: Int] = [:]
        private var running = 0
        private var mostRunning = 0
        private var counts: [Int] = []

        func start(_ index: Int) {
            lock.withLock {
                calls[index, default: 0] += 1
                running += 1
                mostRunning = max(mostRunning, running)
            }
        }
        func end() { lock.withLock { running -= 1 } }
        func note(_ done: Int) { lock.withLock { counts.append(done) } }

        var callsByIndex: [Int: Int] { lock.withLock { calls } }
        var most: Int { lock.withLock { mostRunning } }
        var progress: [Int] { lock.withLock { counts } }
    }

    @Test("Every item is done once, and the results are in order")
    func inOrder() {
        let tally = Tally()
        let results = SeveralAtOnce.results(count: 5_000, limit: 8, work: { index in
            tally.start(index)
            defer { tally.end() }
            return index * 2
        }, finished: tally.note)
        #expect(results == (0..<5_000).map { $0 * 2 })
        #expect(tally.callsByIndex.count == 5_000)
        #expect(tally.callsByIndex.values.allSatisfy { $0 == 1 })
        #expect(tally.most <= 8)
        #expect(tally.progress == Array(1...5_000))
    }

    /// Each piece waits until all four are running, so one at a time would
    /// never finish.
    @Test("The work overlaps", .timeLimit(.minutes(1)))
    func overlaps() {
        let arrived = DispatchSemaphore(value: 0)
        let go = DispatchSemaphore(value: 0)
        Thread {
            for _ in 0..<4 { arrived.wait() }
            for _ in 0..<4 { go.signal() }
        }.start()
        let results = SeveralAtOnce.results(count: 4, limit: 4, work: { index in
            arrived.signal()
            go.wait()
            return index
        })
        #expect(results == [0, 1, 2, 3])
    }

    @Test("Results that are nil keep their place")
    func nilResults() {
        let results = SeveralAtOnce.results(count: 6, limit: 3, work: { $0.isMultiple(of: 2) ? $0 : nil })
        #expect(results == [0, nil, 2, nil, 4, nil])
    }

    @Test("No items, fewer items than the limit, and a limit of zero")
    func edges() {
        #expect(SeveralAtOnce.results(count: 0, limit: 8, work: { $0 }) == [])
        #expect(SeveralAtOnce.results(count: 2, limit: 8, work: { $0 }) == [0, 1])
        #expect(SeveralAtOnce.results(count: 3, limit: 0, work: { $0 }) == [0, 1, 2])
    }
}
