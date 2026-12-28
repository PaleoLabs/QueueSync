//
//  PlayerChooserTests.swift
//  QueueSyncCoreTests
//
//  The player chooser sheet's sections and search (#151): the players the
//  connected drive matches first (Recognized Now), then your players, then makers alphabetically, custom players, and the catch-all
//  players under Other; search ignores case, spaces and punctuation.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Player chooser")
struct PlayerChooserTests {

    private let catalog = PlayerCatalog(players: BuiltInPlayers.all)

    private func titles(_ sections: [PlayerChooserSection]) -> [String] { sections.map(\.title) }
    private func names(_ sections: [PlayerChooserSection]) -> [String] {
        sections.flatMap { $0.players.map(\.identity.fullName) }
    }

    @Test("Your players first, then makers alphabetically, then Other")
    func sectionOrder() throws {
        let sections = catalog.chooserSections(setUp: [BuiltInPlayers.shanlingQ2.id])
        #expect(sections.first?.title == "Your Players")
        #expect(sections.first?.players.map(\.id) == [BuiltInPlayers.shanlingQ2.id])
        #expect(sections.last?.title == "Other")
        #expect(sections.last?.players.allSatisfy(\.recognition.isFallback) == true)

        let makers = Array(titles(sections).dropFirst().dropLast())
        #expect(makers == makers.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
        #expect(!makers.contains("Rockbox"))

        // The set-up player isn't listed again under its maker.
        let shanling = try #require(sections.first { $0.title == "Shanling" })
        #expect(!shanling.players.contains { $0.id == BuiltInPlayers.shanlingQ2.id })
    }

    @Test("Start From: your players are listed under their makers, not first")
    func wizardHasNoYourPlayers() throws {
        let q2 = BuiltInPlayers.shanlingQ2.id
        let sections = catalog.chooserSections(setUp: [q2], yoursFirst: false)
        #expect(!titles(sections).contains("Your Players"))
        let shanling = try #require(sections.first { $0.title == "Shanling" })
        #expect(shanling.players.first?.id == q2)
        let ids = sections.flatMap { $0.players.map(\.id) }
        #expect(ids.count == Set(ids).count)
    }

    @Test("Every listed player appears once")
    func noDuplicates() {
        let sections = catalog.chooserSections(setUp: [BuiltInPlayers.hibyR1.id])
        let ids = sections.flatMap { $0.players.map(\.id) }
        #expect(ids.count == Set(ids).count)
        #expect(Set(ids) == Set(catalog.players.filter { !$0.retired }.map(\.id)))
    }

    @Test("Nothing set up: no Your Players section")
    func nothingSetUp() {
        #expect(!titles(catalog.chooserSections(setUp: [])).contains("Your Players"))
    }

    @Test("Recognized Now and Your Players are parts; the catalog starts right after them (#199)")
    func catalogStartsAfterParts() {
        let q2 = BuiltInPlayers.shanlingQ2.id
        let r1 = BuiltInPlayers.hibyR1.id
        let sections = catalog.chooserSections(setUp: [q2], recognized: [r1])
        #expect(titles(sections).prefix(2) == ["Recognized Now", "Your Players"])
        let parts: [Int] = sections.indices.filter { sections[$0].isPart }
        #expect(parts == [0, 1])
        let marked: [Int] = sections.indices.filter { sections[$0].startsCatalog }
        #expect(marked == [2])
        // Recognized Now alone is a part too, so the catalog after it is marked.
        let recognizedOnly = catalog.chooserSections(setUp: [], recognized: [r1])
        #expect(recognizedOnly.first?.isPart == true)
        #expect(recognizedOnly.dropFirst().first?.startsCatalog == true)
        // Nothing set up, Start From, or a search that leaves only your
        // players: nothing to set apart.
        #expect(!catalog.chooserSections(setUp: []).contains { $0.startsCatalog || $0.isPart })
        #expect(!catalog.chooserSections(setUp: [q2], yoursFirst: false).contains { $0.startsCatalog })
        let onlyYours = catalog.chooserSections(setUp: [q2], query: "q2")
        #expect(titles(onlyYours) == ["Your Players"])
        #expect(!onlyYours.contains { $0.startsCatalog })
        // A search that leaves your players and others marks the first other.
        let r = catalog.chooserSections(setUp: [q2], query: "shanling")
        #expect(r.first?.title == "Your Players")
        #expect(r.dropFirst().first?.startsCatalog == true)
    }

    @Test("Custom players get their own section before Other")
    func customPlayers() {
        var custom = BuiltInPlayers.hibyR1
        custom.id = "custom.test"
        custom.origin = .custom
        custom.identity.fullName = "My Walkman"
        custom.identity.maker = ""
        let catalog = PlayerCatalog(players: BuiltInPlayers.all + [custom])
        let sections = catalog.chooserSections(setUp: [])
        let index = sections.firstIndex { $0.title == "Custom Players" }
        #expect(index == sections.count - 2)
        #expect(sections[index ?? 0].players.map(\.id) == ["custom.test"])
    }

    @Test("Search ignores case, spaces and punctuation")
    func searchNormalizes() {
        #expect(names(catalog.chooserSections(setUp: [], query: "r3ii")) == ["HiBy R3 II (2025)"])
        #expect(names(catalog.chooserSections(setUp: [], query: "  ECHO   mini ")) == ["Snowsky Echo Mini"])
        #expect(names(catalog.chooserSections(setUp: [], query: "f20")) == ["HiFi Walker H2 / Surfans F20"])
    }

    @Test("Search matches the maker and aliases")
    func searchMakerAndAliases() {
        // "Clip Plus" is the Clip+'s alias; the Clip Sport Plus has both words too.
        #expect(Set(names(catalog.chooserSections(setUp: [], query: "clip plus")))
                == ["SanDisk Sansa Clip+", "SanDisk Clip Sport Plus"])
        #expect(names(catalog.chooserSections(setUp: [], query: "ipod video")) == ["iPod (5th generation)"])
        #expect(names(catalog.chooserSections(setUp: [], query: "ipod 7g")) == ["iPod classic"])
        #expect(names(catalog.chooserSections(setUp: [], query: "ipod mini 2g")) == ["iPod mini"])
        #expect(Set(names(catalog.chooserSections(setUp: [], query: "fiio"))).count == 5)
        let sandisk = catalog.chooserSections(setUp: [], query: "sandisk")
        #expect(titles(sandisk) == ["SanDisk"])
    }

    @Test("Every iPod is under Apple (Rockbox), and searching Rockbox finds it (#402)")
    func iPodsSayRockbox() throws {
        let iPods = Set(BuiltInPlayers.all.map(\.id).filter { $0.rawValue.hasPrefix("apple.") })
        #expect(iPods.count == 3)
        for query in ["", "rockbox"] {
            let sections = catalog.chooserSections(setUp: [], query: query)
            let apple = try #require(sections.first { $0.title == "Apple (Rockbox)" })
            #expect(Set(apple.players.map(\.id)) == iPods)
            #expect(!titles(sections).contains("Apple"))
        }
    }

    @Test("Search narrows Your Players too, and can match nothing")
    func searchYourPlayers() {
        let sections = catalog.chooserSections(setUp: [BuiltInPlayers.shanlingQ2.id], query: "q2")
        #expect(titles(sections) == ["Your Players"])
        #expect(catalog.chooserSections(setUp: [], query: "no such player").isEmpty)
    }

    @Test("Aliases survive encoding, and are left out when empty")
    func aliasesRoundTrip() throws {
        var identity = BuiltInPlayers.hibyR1.identity
        identity.aliases = ["Alias One"]
        let decoded = try JSONDecoder().decode(PlayerIdentity.self, from: JSONEncoder().encode(identity))
        #expect(decoded.aliases == ["Alias One"])

        identity.aliases = []
        let json = try #require(String(data: JSONEncoder().encode(identity), encoding: .utf8))
        #expect(!json.contains("aliases"))
    }

    // MARK: - Recognized Now

    @Test("The drive's lookalikes come first under Recognized Now, in order, and aren't repeated")
    func recognizedFirst() {
        let q2 = BuiltInPlayers.shanlingQ2.id, r1 = BuiltInPlayers.hibyR1.id
        let sections = catalog.chooserSections(setUp: [q2], recognized: [r1, q2])
        #expect(titles(sections).first == "Recognized Now")
        #expect(sections.first?.players.map(\.id) == [r1, q2])
        // The Q2 was the only player set up, so Your Players is gone.
        #expect(!titles(sections).contains("Your Players"))
        let ids = sections.flatMap { $0.players.map(\.id) }
        #expect(ids.count == Set(ids).count)
    }

    @Test("Nothing recognized: no Recognized Now section")
    func nothingRecognized() {
        #expect(!titles(catalog.chooserSections(setUp: [])).contains("Recognized Now"))
    }

    @Test("A retired player no card uses isn't recognized; one set up is")
    func recognizedRetired() {
        var retired = BuiltInPlayers.hibyR1
        retired.retired = true
        let withRetired = PlayerCatalog(players: BuiltInPlayers.all.map { $0.id == retired.id ? retired : $0 })
        #expect(!titles(withRetired.chooserSections(setUp: [], recognized: [retired.id])).contains("Recognized Now"))
        let setUp = withRetired.chooserSections(setUp: [retired.id], recognized: [retired.id])
        #expect(setUp.first?.title == "Recognized Now")
        #expect(setUp.first?.players.map(\.id) == [retired.id])
    }

    @Test("Search narrows Recognized Now too")
    func recognizedSearch() {
        let q2 = BuiltInPlayers.shanlingQ2.id, r1 = BuiltInPlayers.hibyR1.id
        let sections = catalog.chooserSections(setUp: [], recognized: [q2, r1], query: "hiby")
        #expect(sections.first?.title == "Recognized Now")
        #expect(sections.first?.players.map(\.id) == [r1])
    }

    @Test("Start From with recognized players: still listed once")
    func recognizedStartFrom() {
        let q2 = BuiltInPlayers.shanlingQ2.id
        let sections = catalog.chooserSections(setUp: [q2], recognized: [q2], yoursFirst: false)
        let ids = sections.flatMap { $0.players.map(\.id) }
        #expect(ids.filter { $0 == q2 }.count == 1)
    }
}
