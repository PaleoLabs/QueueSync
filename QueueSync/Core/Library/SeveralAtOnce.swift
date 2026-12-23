//
//  SeveralAtOnce.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  Does the same small piece of work for many items, a few at a time, and
//  returns the results in order. Used to ask macOS's Music library service
//  about several songs at once (#216; the reason is in
//  `ITunesLibrarySource.askMusic`).
//
//  WHY THREADS, NOT A TASK GROUP
//  Each question blocks its thread until the service answers. Swift's own
//  threads are few and shared by the whole app, so blocking several of them
//  could hold up everything else. These threads exist only for the work.
//

import Foundation

/// Runs blocking work for many items, a few at a time.
enum SeveralAtOnce {

    /// Calls `work` once for each index below `count`, and returns the
    /// results in index order. Blocks the caller until all are done.
    ///
    /// - Parameters:
    ///   - count: How many items there are.
    ///   - limit: The most to work on at the same time.
    ///   - work: The work for one index. Called from several threads, but
    ///     only once for each index.
    ///   - finished: Told how many are done after each one, counting up by
    ///     one. Never called twice at the same time, so keep it short.
    /// - Returns: One result for each index.
    static func results<Value: Sendable>(count: Int, limit: Int,
                                         work: @escaping @Sendable (Int) -> Value,
                                         finished: @escaping @Sendable (Int) -> Void = { _ in }) -> [Value] {
        guard count > 0 else { return [] }
        let board = Board<Value>(count: count, finished: finished)
        let group = DispatchGroup()
        for _ in 0..<min(max(limit, 1), count) {
            group.enter()
            let thread = Thread {
                while let index = board.takeNext() {
                    // Apple's objects made along the way are freed after each
                    // item, not when the thread ends.
                    autoreleasepool { board.finish(index, with: work(index)) }
                }
                group.leave()
            }
            thread.qualityOfService = .userInitiated
            thread.start()
        }
        group.wait()
        return board.allResults
    }

    /// Hands out the indexes and collects the results. Marked
    /// `@unchecked Sendable` because its state is guarded by `lock`.
    private final class Board<Value: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var next = 0
        private var done = 0
        private var results: [Value?]
        private let finished: @Sendable (Int) -> Void

        init(count: Int, finished: @escaping @Sendable (Int) -> Void) {
            results = Array(repeating: nil, count: count)
            self.finished = finished
        }

        /// The next index nobody has taken, or `nil` when none are left.
        func takeNext() -> Int? {
            lock.withLock {
                guard next < results.count else { return nil }
                defer { next += 1 }
                return next
            }
        }

        func finish(_ index: Int, with result: Value) {
            lock.withLock {
                results[index] = result
                done += 1
                finished(done)
            }
        }

        /// Every result, in order. Only complete once the threads are done.
        var allResults: [Value] { lock.withLock { results.compactMap { $0 } } }
    }
}
