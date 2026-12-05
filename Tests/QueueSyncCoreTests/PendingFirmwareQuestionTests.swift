//
//  PendingFirmwareQuestionTests.swift
//  QueueSyncCoreTests
//
//  "Did the Firmware Update Finish?" is asked once per plug-in (#101).
//

import Testing
@testable import QueueSyncCore

@Suite("Pending firmware question")
struct PendingFirmwareQuestionTests {

    /// Asks for each key in turn, collecting the answers.
    private func ask(_ question: inout PendingFirmwareQuestion, _ keys: String...) -> [Bool] {
        keys.map { question.shouldAsk($0) }
    }

    @Test("Switching back to a player still plugged in doesn't ask again")
    func oncePerPlugIn() {
        var question = PendingFirmwareQuestion()
        question.pluggedIn("q2")
        // Asked, then Not Yet, then switched away and back twice.
        #expect(ask(&question, "q2", "q2", "q2") == [true, false, false])
    }

    @Test("Unplugging and plugging in again asks again")
    func plugInAgain() {
        var question = PendingFirmwareQuestion()
        let first = ask(&question, "q2", "q2")
        question.pluggedIn("q2")
        let again = ask(&question, "q2")
        #expect(first == [true, false])
        #expect(again == [true])
    }

    @Test("Each player is asked on its own")
    func perPlayer() {
        var question = PendingFirmwareQuestion()
        let first = ask(&question, "q2", "r1")
        question.pluggedIn("r1")
        let after = ask(&question, "q2", "r1")
        #expect(first == [true, true])
        #expect(after == [false, true])
    }
}
