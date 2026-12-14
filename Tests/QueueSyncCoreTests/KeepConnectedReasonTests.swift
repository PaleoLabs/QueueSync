//
//  KeepConnectedReasonTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  The "Kept connected" notification names what called off an automatic
//  sync's eject (#178).
//

import Testing
@testable import QueueSyncCore

@Suite("Keep connected reason")
struct KeepConnectedReasonTests {

    @Test func everyReasonSaysWhy() {
        for reason in KeepConnectedReason.allCases {
            #expect(reason.notificationLine.hasPrefix("Kept connected because "))
            #expect(reason.notificationLine.hasSuffix("."))
        }
    }

    @Test func linesAreDistinct() {
        let lines = Set(KeepConnectedReason.allCases.map(\.notificationLine))
        #expect(lines.count == KeepConnectedReason.allCases.count)
    }

    @Test func switchingToTheAppIsNamed() {
        #expect(KeepConnectedReason.switchedToApp.notificationLine
                == "Kept connected because you switched to QueueSync.")
    }
}
