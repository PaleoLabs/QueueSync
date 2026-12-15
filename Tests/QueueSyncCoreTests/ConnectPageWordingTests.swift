//
//  ConnectPageWordingTests.swift
//  QueueSyncCoreTests
//
//  The Connect page's title, sidebar row and line under the title follow
//  the player models set up, not the "Your player:" menu (#28).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Connect page wording")
struct ConnectPageWordingTests {

    private let q2 = BuiltInPlayers.shanlingQ2
    private let r1 = BuiltInPlayers.hibyR1

    /// A copy of the R1 under another ID and short name.
    private func player(_ shortName: String) -> PlayerDefinition {
        var player = r1
        player.id = PlayerID(rawValue: "test.\(shortName)")
        player.identity.shortName = shortName
        player.identity.fullName = "Test \(shortName)"
        return player
    }

    @Test("Nothing set up: a general title, the rest named after the menu's choice")
    func nothingSetUp() {
        let none = ConnectPageWording(setUpPlayers: [], hasSetUpBefore: false, chosen: nil)
        #expect(none.title == "Connect Your Player")
        #expect(none.subtitle == "Which player do you have?")
        #expect(none.sidebarTitle == "Connect Your Player")

        let chosen = ConnectPageWording(setUpPlayers: [], hasSetUpBefore: false, chosen: q2)
        #expect(chosen.subtitle == "Let's connect your Shanling Q2.")
        #expect(chosen.sidebarTitle == "Connect Your Q2")
    }

    @Test("One player set up: named after it, whatever the menu shows")
    func onePlayer() {
        let wording = ConnectPageWording(setUpPlayers: [r1], hasSetUpBefore: true, chosen: q2)
        #expect(wording.title == "Connect Your R1")
        #expect(wording.sidebarTitle == "Connect Your R1")
        #expect(wording.subtitle == "Your R1 isn't connected right now.")
    }

    @Test("Two players set up: both named under a general title")
    func twoPlayers() {
        let wording = ConnectPageWording(setUpPlayers: [q2, r1], hasSetUpBefore: true, chosen: q2)
        #expect(wording.title == "Connect Your Player")
        #expect(wording.sidebarTitle == "Connect Your Player")
        #expect(wording.subtitle == "Your Q2 and R1 aren't connected right now.")
    }

    @Test("Three or more players set up: a count, no names")
    func manyPlayers() {
        let players = [q2, r1] + ["A", "B", "C"].map(player)
        let wording = ConnectPageWording(setUpPlayers: players, hasSetUpBefore: true, chosen: r1)
        #expect(wording.title == "Connect Your Player")
        #expect(wording.subtitle == "None of your 5 players are connected right now.")
        #expect(!wording.subtitle.contains("Q2"))
    }

    @Test("Cards only for players this version doesn't know: the general wording")
    func unknownPlayersOnly() {
        let wording = ConnectPageWording(setUpPlayers: [], hasSetUpBefore: true, chosen: q2)
        #expect(wording.title == "Connect Your Player")
        #expect(wording.subtitle == "Your player isn't connected right now.")
    }

    @Test("The menu lists your players first, then the rest, in catalog order")
    func menuSplit() {
        let catalog = PlayerCatalog(players: [q2, r1, player("A")])
        let split = catalog.splitForMenu(setUp: [r1.id, "test.A"])
        #expect(split.yours.map(\.id) == [r1.id, "test.A"])
        #expect(split.others.map(\.id) == [q2.id])

        let none = catalog.splitForMenu(setUp: [])
        #expect(none.yours.isEmpty)
        #expect(none.others.count == 3)
    }
}
