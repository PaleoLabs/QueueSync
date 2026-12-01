//
//  DriveSetUpTests.swift
//  QueueSyncCoreTests
//
//  Setting up a player's drives (docs/PLAYERS.md §7.1, step 2b): which
//  new drives go in one sheet, a drive that turns up after its sibling
//  was set up, choosing two siblings' drives together, and the
//  Debug-only test player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Setting up a player's drives")
struct DriveSetUpTests {

    /// The Q2 with built-in memory (8 GB, named PLAYER) and a card.
    private let twoDrives = DriveTests.twoDrives

    private func input(_ connection: CardConnection = .player(.shanlingQ2), name: String = "NO NAME",
                       bytes: Int64? = 128_000_000_000, siblings: Set<DriveID> = []) -> DriveMatcher.Input {
        DriveMatcher.Input(connection: connection, volumeName: name, diskBytes: bytes, siblingDrives: siblings)
    }

    // MARK: Choosing together

    @Test("One sure drive settles its sibling as the other drive")
    func oneSureSettlesBoth() {
        let choices = DriveMatcher.chooseTogether(for: twoDrives, [
            input(name: "NO NAME", bytes: 128_000_000_000),
            input(name: "PLAYER", bytes: 8_000_000_000),
        ])
        #expect(choices == [.sure(.card, because: .hints), .sure("internal", because: .hints)])
    }

    @Test("A sibling the hints can't place becomes the other drive")
    func siblingOfSureDrive() {
        var player = twoDrives
        player.storage.drives[0].recognition = DriveRecognition()
        // "PLAYER" fits nothing now; the card in a card reader is sure.
        let choices = DriveMatcher.chooseTogether(for: player, [
            input(name: "UNTITLED"),
            input(.otherDrive, name: "NO NAME"),
        ])
        #expect(choices[1] == .sure(.card, because: .cardReader))
        #expect(choices[0] == .sure("internal", because: .otherDriveSetUp))
    }

    @Test("Two volumes sure of the same drive are both asked")
    func clashAsksBoth() {
        let choices = DriveMatcher.chooseTogether(for: twoDrives, [
            input(name: "PLAYER", bytes: 8_000_000_000),
            input(name: "PLAYER", bytes: 8_000_000_000),
        ])
        #expect(choices == [.ask(suggested: "internal"), .ask(suggested: "internal")])
    }

    @Test("Neither placeable: both asked, suggesting the Card")
    func neitherPlaceable() {
        var player = twoDrives
        player.storage.drives[0].recognition = DriveRecognition()
        let choices = DriveMatcher.chooseTogether(for: player, [input(name: "A"), input(name: "B")])
        #expect(choices == [.ask(suggested: .card), .ask(suggested: .card)])
    }

    @Test("A player with one drive: each volume is its only drive")
    func oneDrivePlayer() {
        let choices = DriveMatcher.chooseTogether(for: BuiltInPlayers.shanlingQ2, [input(), input()])
        #expect(choices == [.sure(.card, because: .onlyDrive), .sure(.card, because: .onlyDrive)])
    }

    @Test("One volume alone is chosen as choose(for:_:) chooses it")
    func singleMatchesChoose() {
        for one in [input(), input(name: "PLAYER", bytes: 8_000_000_000), input(.otherDrive),
                    input(siblings: ["internal"])] {
            #expect(DriveMatcher.chooseTogether(for: twoDrives, [one]) == [DriveMatcher.choose(for: twoDrives, one)])
        }
    }

    // MARK: The group

    private let usb = DriveIdentity(usbLocationID: 0x1410_0000)
    private let otherUSB = DriveIdentity(usbLocationID: 0x1420_0000)

    private func card(_ uuid: String, player: PlayerID, drive: DriveID? = nil) -> KnownDevice {
        var device = KnownDevice(volumeUUID: uuid, name: uuid, playerID: player, firmwareID: .q2Pod,
                                 bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        device.driveID = drive
        return device
    }

    private var catalog: PlayerCatalog {
        var player = twoDrives
        player.id = "test.two"
        return PlayerCatalog(players: BuiltInPlayers.all + [player])
    }

    @Test("Two new drives on one USB device are set up together")
    func newSiblingsTogether() {
        let identities = ["A": usb, "B": usb, "C": otherUSB]
        let group = DriveSetUpGroup.make(for: "A", identities: identities, notSetUp: ["A", "B", "C"],
                                         known: [], catalog: catalog)
        #expect(group == DriveSetUpGroup(newSiblings: ["B"], setUpSibling: nil))
    }

    @Test("A sibling left out (postponed) or ignored isn't in the group")
    func leftOutSibling() {
        let group = DriveSetUpGroup.make(for: "A", identities: ["A": usb, "B": usb], notSetUp: ["A"],
                                         known: [], catalog: catalog)
        #expect(group.newSiblings.isEmpty)
    }

    @Test("A drive whose sibling is set up for a two-drive player is that player's other drive")
    func laterDrive() {
        let setUp = card("B", player: "test.two", drive: .card)
        let group = DriveSetUpGroup.make(for: "A", identities: ["A": usb, "B": usb], notSetUp: ["A"],
                                         known: [setUp], catalog: catalog)
        #expect(group.setUpSibling == setUp)
        #expect(group.newSiblings.isEmpty)
    }

    @Test("A sibling set up for a player with one drive doesn't make a later drive")
    func siblingOfOneDrivePlayer() {
        let group = DriveSetUpGroup.make(for: "A", identities: ["A": usb, "B": usb], notSetUp: ["A"],
                                         known: [card("B", player: .shanlingQ2)], catalog: catalog)
        #expect(group.setUpSibling == nil)
    }

    @Test("A drive without a USB location has no group")
    func noLocation() {
        let group = DriveSetUpGroup.make(for: "A", identities: ["A": DriveIdentity(), "B": DriveIdentity()],
                                         notSetUp: ["A", "B"], known: [], catalog: catalog)
        #expect(group == DriveSetUpGroup())
    }

    // MARK: The Debug-only test player

    #if DEBUG
    @Test("The test player is valid, has two drives, and isn't a built-in player")
    func testPlayer() {
        let player = DebugPlayers.twoDrives
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
        #expect(player.storage.effectiveDrives.map(\.role) == [.builtIn, .card])
        #expect(!BuiltInPlayers.all.contains { $0.id == player.id })
        #expect(PlayerCatalog.builtIn.definition(player.id) == nil)
        #expect(player.storage.stateFolderName != BuiltInPlayers.shanlingQ2.storage.stateFolderName)
    }

    @Test("Plugging in a Q2 offers the Q2 or the test player")
    func testPlayerLooksLikeQ2() {
        let q2 = DriveIdentity(usbVendorID: 0x0525, usbProductID: 0xa4a5, usbManufacturer: "ingenic",
                               usbProduct: "composite-storage", diskVendor: "Linux", diskModel: "File-Stor Gadget",
                               busProtocol: "USB")
        let catalog = PlayerCatalog.withCustom([], extra: DebugPlayers.all)
        #expect(CardConnection.classify(q2, catalog: catalog) == .lookalikePlayers([.shanlingQ2, .debugTwoDrives]))
    }

    @Test("Renaming the card picks the test player's drive")
    func testPlayerHints() {
        let player = DebugPlayers.twoDrives
        let through = CardConnection.lookalikePlayers([.shanlingQ2, .debugTwoDrives])
        #expect(DriveMatcher.choose(for: player, input(through, name: "BUILTIN")) == .sure(.debugBuiltIn, because: .hints))
        #expect(DriveMatcher.choose(for: player, input(through, name: "TESTCARD")) == .sure(.card, because: .hints))
        #expect(DriveMatcher.choose(for: player, input(through, name: "Q2")) == .ask(suggested: .card))
        #expect(DriveMatcher.choose(for: player, input(.otherDrive, name: "Q2")) == .sure(.card, because: .cardReader))
    }
    #endif
}
