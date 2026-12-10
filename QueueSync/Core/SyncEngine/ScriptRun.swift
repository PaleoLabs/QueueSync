//
//  ScriptRun.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Runs one of the user's scripts (#174) and waits for it, or stops
//  waiting (Skip, or an automatic sync's time limit).
//
//  SAFETY
//  macOS runs the script outside QueueSync's sandbox (`NSUserScriptTask`),
//  and only from the app's own scripts folder, which QueueSync can't write
//  to: only the user can put a script there.
//
//  WHY A SCRIPT ISN'T STOPPED
//  `NSUserScriptTask` has no cancel, and the sandbox doesn't let QueueSync
//  end it. So a script QueueSync stops waiting for carries on, with its
//  output still read so that it isn't cut off part-way.
//

import Foundation

/// One run of one script. `@unchecked Sendable`: its state is guarded by
/// `lock`.
final class ScriptRun: @unchecked Sendable {

    private let script: SyncScript
    private let arguments: [String]

    private let lock = NSLock()
    private var outcome: ScriptOutcome?
    private var waiter: CheckedContinuation<ScriptOutcome, Never>?
    private var isRunning = false
    private var errorOutput = Data()

    /// Kept while the script runs.
    private var task: NSUserScriptTask?

    /// How much of the end of a script's standard error is kept.
    private static let keptOutput = 4096

    init(script: SyncScript, arguments: [String]) {
        self.script = script
        self.arguments = arguments
    }

    /// `true` until the script itself ends, even once no longer waited for.
    var isStillRunning: Bool { lock.withLock { isRunning } }

    /// Runs the script and waits for it. Call once.
    ///
    /// - Parameter timeLimit: How long to wait, or `nil` for as long as it takes.
    func run(timeLimit: Duration?) async -> ScriptOutcome {
        guard script.canRun else { return .failed(SyncScript.notExecutableHelp) }
        do {
            try start()
        } catch {
            return .failed(ScriptErrorText.message(for: error))
        }
        let timer = timeLimit.map { limit in
            Task {
                try await Task.sleep(for: limit)
                stopWaiting(.timedOut)
            }
        }
        defer { timer?.cancel() }
        return await withCheckedContinuation { continuation in
            let done: ScriptOutcome? = lock.withLock {
                if outcome == nil { waiter = continuation }
                return outcome
            }
            if let done { continuation.resume(returning: done) }
        }
    }

    /// Stops waiting; the script carries on. Nothing happens if it has
    /// already ended.
    func stopWaiting(_ outcome: ScriptOutcome = .skipped) {
        let waiter: CheckedContinuation<ScriptOutcome, Never>? = lock.withLock {
            guard self.outcome == nil else { return nil }
            self.outcome = outcome
            defer { self.waiter = nil }
            return self.waiter
        }
        waiter?.resume(returning: outcome)
    }

    // MARK: - Running

    private func start() throws {
        if script.isAppleScript {
            let task = try NSUserAppleScriptTask(url: script.url)
            begin(task)
            task.execute(withAppleEvent: runEvent()) { _, error in
                self.ended(error, output: "")
            }
        } else {
            let task = try NSUserUnixTask(url: script.url)
            let pipe = Pipe()
            task.standardError = pipe.fileHandleForWriting
            pipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty { handle.readabilityHandler = nil } else { self.keep(data) }
            }
            begin(task)
            task.execute(withArguments: arguments) { error in
                // A moment for the last of its output to arrive.
                DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) {
                    try? pipe.fileHandleForWriting.close()
                    pipe.fileHandleForReading.readabilityHandler = nil
                    self.ended(error, output: self.lock.withLock { String(decoding: self.errorOutput, as: UTF8.self) })
                }
            }
        }
    }

    /// The event that runs an AppleScript's `on run argv`: "open
    /// application", with the arguments as a list.
    private func runEvent() -> NSAppleEventDescriptor {
        let list = NSAppleEventDescriptor.list()
        for (index, argument) in arguments.enumerated() {
            list.insert(NSAppleEventDescriptor(string: argument), at: index + 1) // Counted from 1.
        }
        let event = NSAppleEventDescriptor(eventClass: 0x6165_7674, // "aevt"
                                           eventID: 0x6F61_7070,    // "oapp"
                                           targetDescriptor: nil, returnID: -1, transactionID: 0)
        event.setParam(list, forKeyword: 0x2D2D_2D2D)               // "----"
        return event
    }

    private func begin(_ task: NSUserScriptTask) {
        lock.withLock {
            self.task = task
            isRunning = true
        }
    }

    private func keep(_ data: Data) {
        lock.withLock { errorOutput = Data((errorOutput + data).suffix(Self.keptOutput)) }
    }

    private func ended(_ error: (any Error)?, output: String) {
        lock.withLock {
            isRunning = false
            task = nil
        }
        stopWaiting(error.map { .failed(ScriptErrorText.message(for: $0, standardError: output)) } ?? .finished)
    }
}
