//
//  TimeLimitTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Checks that waiting with a time limit returns the result in time, gives
//  up on work that runs too long, and passes errors through.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Time limit")
struct TimeLimitTests {

    struct Boom: Error {}

    @Test("A quick task's value comes back")
    func quick() async throws {
        let task = Task<Int, any Error> { 42 }
        let result = await TimeLimit.result(of: task, within: .seconds(5))
        #expect(try result?.get() == 42)
    }

    /// No wall-clock check: the tests all share one small thread pool, so how
    /// soon the 100 ms timer runs depends on the rest of the suite (#21).
    /// Instead the stuck work can't finish until after `TimeLimit` returns,
    /// so if `TimeLimit` waited for it, this test would hang and fail at its
    /// time limit.
    @Test("A task that runs too long gives nil, without waiting for it",
          .timeLimit(.minutes(1)))
    func tooLong() async throws {
        // Like a stuck ITLibrary read: blocks a thread (its own, not one of
        // the shared pool's) and ignores cancellation, until released.
        let release = DispatchSemaphore(value: 0)
        let task = Task<Int, any Error> {
            await withCheckedContinuation { continuation in
                Thread {
                    release.wait()
                    continuation.resume(returning: 1)
                }.start()
            }
        }
        let result = await TimeLimit.result(of: task, within: .milliseconds(100))
        #expect(result == nil)
        // It isn't cancelled: once unstuck, it still finishes.
        release.signal()
        #expect(try await task.value == 1)
    }

    @Test("A task that stops reporting progress gives nil, without waiting for it (#216)",
          .timeLimit(.minutes(1)))
    func stalled() async throws {
        let release = DispatchSemaphore(value: 0)
        let watch = LibraryReadWatch()
        let task = Task<Int, any Error> {
            await withCheckedContinuation { continuation in
                Thread {
                    watch.report(LibraryReadProgress(done: 0, total: 10))
                    release.wait() // Then no more progress, like a stuck look-up.
                    continuation.resume(returning: 1)
                }.start()
            }
        }
        let result = await TimeLimit.result(of: task, stallingAfter: .milliseconds(100), watch: watch)
        #expect(result == nil)
        release.signal()
        #expect(try await task.value == 1)
    }

    /// The reporting runs on a thread of its own, so it keeps time even when
    /// the shared pool is busy; a late check by the waiter only waits longer.
    @Test("A task that keeps reporting progress is waited for past the limit (#216)",
          .timeLimit(.minutes(1)))
    func slowButMoving() async throws {
        let watch = LibraryReadWatch()
        let task = Task<Int, any Error> {
            await withCheckedContinuation { continuation in
                Thread {
                    for done in 1...30 { // About 1.5 s in all, three times the limit.
                        Thread.sleep(forTimeInterval: 0.05)
                        watch.report(LibraryReadProgress(done: done, total: 30))
                    }
                    continuation.resume(returning: 7)
                }.start()
            }
        }
        let result = await TimeLimit.result(of: task, stallingAfter: .milliseconds(500), watch: watch)
        #expect(try result?.get() == 7)
        #expect(watch.progress == LibraryReadProgress(done: 30, total: 30))
        #expect(LibraryReadProgress(done: 2_000, total: 10_711).text == "2,000 of 10,711")
    }

    @Test("A failing task's error comes back")
    func failure() async {
        let task = Task<Int, any Error> { throw Boom() }
        let result = await TimeLimit.result(of: task, within: .seconds(5))
        #expect(throws: Boom.self) { try result?.get() }
    }
}
