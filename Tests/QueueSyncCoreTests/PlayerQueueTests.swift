//
//  PlayerQueueTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests the queue of players waiting to sync when several are plugged in
//  at once (#85).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Player queue")
struct PlayerQueueTests {

    @Test("Each setting does its own thing when another player shows")
    func arrival() {
        #expect(PlayerQueue.Arrival(mode: .automatic) == .queue)
        #expect(PlayerQueue.Arrival(mode: .ask) == .notify)
        #expect(PlayerQueue.Arrival(mode: .off) == .nothing)
    }

    @Test("Players sync in the order they were plugged in")
    func order() {
        var queue = PlayerQueue()
        queue.add(playerKey: "ipod", volumeUUID: "I", reason: .pluggedIn)
        queue.add(playerKey: "r1", volumeUUID: "R", reason: .pluggedIn)
        #expect(queue.takeNext()?.playerKey == "ipod")
        #expect(queue.takeNext()?.playerKey == "r1")
        #expect(queue.takeNext() == nil)
        #expect(queue.isEmpty)
    }

    @Test("A player's second drive doesn't queue it twice")
    func onePerPlayer() {
        var queue = PlayerQueue()
        queue.add(playerKey: "r1", volumeUUID: "R-card", reason: .pluggedIn)
        queue.add(playerKey: "ipod", volumeUUID: "I", reason: .pluggedIn)
        queue.add(playerKey: "r1", volumeUUID: "R-memory", reason: .pluggedIn)
        #expect(queue.entries.map(\.playerKey) == ["r1", "ipod"])
        #expect(queue.entries.first?.volumeUUID == "R-card")
    }

    @Test("Sync Now on a waiting player keeps its place and makes it sync")
    func syncNowKeepsPlace() {
        var queue = PlayerQueue()
        queue.add(playerKey: "ipod", volumeUUID: "I", reason: .pluggedIn)
        queue.add(playerKey: "r1", volumeUUID: "R", reason: .pluggedIn)
        queue.add(playerKey: "r1", volumeUUID: "R", reason: .syncNow)
        #expect(queue.entries.map(\.playerKey) == ["ipod", "r1"])
        #expect(queue.entries.last?.reason == .syncNow)
        // Plugged in again doesn't undo Sync Now.
        queue.add(playerKey: "r1", volumeUUID: "R", reason: .pluggedIn)
        #expect(queue.entries.last?.reason == .syncNow)
    }

    @Test("A player unplugged before its turn leaves the queue")
    func unplugged() {
        var queue = PlayerQueue()
        queue.add(playerKey: "ipod", volumeUUID: "I", reason: .pluggedIn)
        queue.add(playerKey: "r1", volumeUUID: "R", reason: .pluggedIn)
        queue.keepOnly(mounted: ["r1": ["R"]])
        #expect(queue.entries.map(\.playerKey) == ["r1"])
        #expect(queue.contains(playerKey: "r1"))
        #expect(!queue.contains(playerKey: "ipod"))
    }

    @Test("A waiting player whose drive went switches to its other drive")
    func otherDrive() {
        var queue = PlayerQueue()
        queue.add(playerKey: "r1", volumeUUID: "R-card", reason: .pluggedIn)
        queue.keepOnly(mounted: ["r1": ["R-memory"]])
        #expect(queue.entries.first?.volumeUUID == "R-memory")
        queue.add(playerKey: "x", volumeUUID: "X1", reason: .pluggedIn)
        queue.keepOnly(mounted: ["r1": ["R-memory"], "x": ["X0", "X1"]])
        #expect(queue.entries.last?.volumeUUID == "X1")
    }
}
