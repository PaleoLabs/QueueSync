//
//  WelcomeWordingTests.swift
//  QueueSyncCoreTests
//
//  The welcome sheet's words (#108): the makers it names are in the player
//  list, and the page to acknowledge comes last.
//

import Foundation
import Testing
@testable import QueueSyncCore

struct WelcomeWordingTests {

    @Test("Every maker the welcome names has a player in the list")
    func makersAreInTheCatalog() {
        let names = BuiltInPlayers.all.map(\.identity.fullName)
        for maker in WelcomeWording.makers {
            #expect(names.contains { $0.contains(maker) }, "No player from \(maker)")
            #expect(WelcomeWording.pages[0].points.contains { $0.text.contains(maker) })
        }
    }

    @Test("Three pages, ending with Before You Start")
    func pageOrder() {
        #expect(WelcomeWording.pages.map(\.title) == ["Welcome to QueueSync", "How It Works", "Before You Start"])
    }

    @Test("Before You Start covers every library QueueSync reads")
    func namesEveryLibrary() throws {
        let text = try #require(WelcomeWording.pages.last?.points.first?.text)
        for app in ["Music", "Books", "Podcasts", "Photos"] {
            #expect(text.contains(app))
        }
    }
}
