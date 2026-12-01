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

    @Test("A failing task's error comes back")
    func failure() async {
        let task = Task<Int, any Error> { throw Boom() }
        let result = await TimeLimit.result(of: task, within: .seconds(5))
        #expect(throws: Boom.self) { try result?.get() }
    }
}
