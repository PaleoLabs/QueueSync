//
//  TimeLimit.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  Waits for a task's result for at most a set time. Used for reading the
//  Music library: if macOS's library service (AMPLibraryAgent) stops
//  answering, `ITLibrary` never returns, and QueueSync would show "Reading
//  Music library…" forever.
//
//  WHY NOT A TASK GROUP
//  A task group waits for all its children before it returns, and a child
//  awaiting the stuck read can't be cancelled (ITLibrary ignores Swift
//  cancellation). So the wait races two plain tasks instead, and the first
//  to finish resumes the caller. The read itself keeps running; the caller
//  decides what to do with it (see `LibraryModel`).
//

import Foundation

/// Waiting with a time limit.
enum TimeLimit {

    /// The task's result, or `nil` if `limit` passed first.
    ///
    /// - Parameters:
    ///   - task: The work to wait for. It isn't cancelled on timeout.
    ///   - limit: How long to wait.
    /// - Returns: The task's result, or `nil` on timeout.
    static func result<Value: Sendable>(of task: Task<Value, any Error>,
                                        within limit: Duration) async -> Result<Value, any Error>? {
        let gate = ResumeOnce()
        return await withCheckedContinuation { continuation in
            Task {
                let result = await task.result
                if gate.claim() { continuation.resume(returning: result) }
            }
            Task {
                try? await Task.sleep(for: limit)
                if gate.claim() { continuation.resume(returning: nil) }
            }
        }
    }

    /// The task's result, or `nil` if it makes no progress for `limit`
    /// (#216): a slow read that keeps moving is waited for, however long it
    /// takes; one that stops moving is given up on.
    ///
    /// - Parameters:
    ///   - task: The work to wait for. It isn't cancelled on giving up.
    ///   - limit: How long the task may go without progress.
    ///   - watch: Where the task reports its progress.
    /// - Returns: The task's result, or `nil` if it stalled.
    static func result<Value: Sendable>(of task: Task<Value, any Error>, stallingAfter limit: Duration,
                                        watch: LibraryReadWatch) async -> Result<Value, any Error>? {
        let gate = ResumeOnce()
        let check = min(limit, .milliseconds(250))
        return await withCheckedContinuation { continuation in
            Task {
                let result = await task.result
                if gate.claim() { continuation.resume(returning: result) }
            }
            Task {
                while !gate.isClaimed {
                    try? await Task.sleep(for: check)
                    if watch.timeSinceProgress >= limit, gate.claim() {
                        continuation.resume(returning: nil)
                        return
                    }
                }
            }
        }
    }
}

/// How far a library read has got: songs done of songs listed (#216).
struct LibraryReadProgress: Equatable, Sendable, ReadCount {
    let done: Int
    let total: Int

    /// "2,000 of 10,711".
    var text: String { "\(done.formatted()) of \(total.formatted())" }

    /// "2,000 of 10,711 songs", the line under the read's title (#232).
    var countLine: String { countText("songs") }
}

/// Where a library read reports its progress, read by whoever waits for it
/// (`LibraryModel`, `TimeLimit.result(of:stallingAfter:watch:)`). Thread-safe.
final class LibraryReadWatch: @unchecked Sendable {
    private let lock = NSLock()
    private let clock = ContinuousClock()
    private var lastMove: ContinuousClock.Instant
    private var latest: LibraryReadProgress?

    init() { lastMove = clock.now }

    /// Records progress; any report counts as the read still moving.
    func report(_ progress: LibraryReadProgress?) {
        lock.withLock {
            latest = progress
            lastMove = clock.now
        }
    }

    /// Starts the stall clock again without new progress, for someone who
    /// starts waiting for a read that already ran out of time.
    func restartClock() { lock.withLock { lastMove = clock.now } }

    /// The latest progress, `nil` before the songs are listed.
    var progress: LibraryReadProgress? { lock.withLock { latest } }

    /// How long since the last report (or since the watch was made).
    var timeSinceProgress: Duration { lock.withLock { clock.now - lastMove } }
}

/// Lets exactly one of two racers resume a continuation.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var claimed = false

    /// `true` once either racer has claimed it.
    var isClaimed: Bool { lock.withLock { claimed } }

    /// `true` the first time only.
    func claim() -> Bool {
        lock.withLock {
            guard !claimed else { return false }
            claimed = true
            return true
        }
    }
}
