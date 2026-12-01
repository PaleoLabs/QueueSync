//
//  DriveMatcherTests.swift
//  QueueSyncCoreTests
//
//  Telling a player's drives apart (docs/PLAYERS.md §7.1, step 2a):
//  which mounted drives are siblings, which drive a volume is, and the
//  drive a saved card keeps when access is granted.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Telling a player's drives apart")
struct DriveMatcherTests {

    /// The Q2 with built-in memory (8 GB, named PLAYER) and a card.
    private let twoDrives = DriveTests.twoDrives

    /// The same player as a custom one: no USB signatures.
    private var customTwoDrives: PlayerDefinition {
        var player = DriveTests.twoDrives
        player.recognition.usbSignatures = []
        return player
    }

    private func input(_ connection: CardConnection = .player(.shanlingQ2), name: String = "NO NAME",
                       model: String? = nil, bytes: Int64? = 128_000_000_000,
                       siblings: Set<DriveID> = []) -> DriveMatcher.Input {
        DriveMatcher.Input(connection: connection, volumeName: name, diskModel: model, diskBytes: bytes,
                           siblingDrives: siblings)
    }

    // MARK: Siblings

    @Test("Drives with the same USB location ID are siblings")
    func siblingsByLocation() {
        let a = DriveIdentity(usbLocationID: 0x1410_0000)
        let b = DriveIdentity(usbLocationID: 0x1410_0000)
        let other = DriveIdentity(usbLocationID: 0x1420_0000)
        #expect(DriveSiblings.areSiblings(a, b))
        #expect(!DriveSiblings.areSiblings(a, other))
        #expect(!DriveSiblings.areSiblings(DriveIdentity(), DriveIdentity()))
    }

    @Test("Serial numbers must agree when both drives report one")
    func siblingsBySerial() {
        let a = DriveIdentity(usbLocationID: 7, usbSerialNumber: "ABC123 ")
        #expect(DriveSiblings.areSiblings(a, DriveIdentity(usbLocationID: 7, usbSerialNumber: "ABC123")))
        #expect(!DriveSiblings.areSiblings(a, DriveIdentity(usbLocationID: 7, usbSerialNumber: "XYZ")))
        #expect(DriveSiblings.areSiblings(a, DriveIdentity(usbLocationID: 7)))
        #expect(DriveSiblings.areSiblings(a, DriveIdentity(usbLocationID: 7, usbSerialNumber: "  ")))
    }

    @Test("A volume's siblings leave out itself and other devices")
    func siblingList() {
        let identities: [String: DriveIdentity] = [
            "B": DriveIdentity(usbLocationID: 1),
            "A": DriveIdentity(usbLocationID: 1),
            "C": DriveIdentity(usbLocationID: 2),
            "D": DriveIdentity(),
        ]
        #expect(DriveSiblings.siblings(of: "A", in: identities) == ["B"])
        #expect(DriveSiblings.siblings(of: "C", in: identities).isEmpty)
        #expect(DriveSiblings.siblings(of: "D", in: identities).isEmpty)
        #expect(DriveSiblings.siblings(of: "missing", in: identities).isEmpty)
    }

    // MARK: Which drive

    @Test("A player with one drive never asks", arguments: BuiltInPlayers.oneDrive)
    func oneDrive(player: PlayerDefinition) {
        for connection in [CardConnection.otherDrive, .unknown, .player(player.id)] {
            #expect(DriveMatcher.choose(for: player, input(connection)) == .sure(.card, because: .onlyDrive))
        }
    }

    @Test("In a card reader, a player QueueSync recognises over USB means Card")
    func cardReader() {
        #expect(DriveMatcher.choose(for: twoDrives, input(.otherDrive, name: "PLAYER", bytes: 8_000_000_000))
                == .sure(.card, because: .cardReader))
    }

    @Test("A card reader on a custom player (no USB signatures) doesn't count as Card")
    func cardReaderOnCustomPlayer() {
        // Plugged in by cable, it looks the same as a card reader, so the
        // hints decide: this is the built-in memory.
        #expect(DriveMatcher.choose(for: customTwoDrives, input(.otherDrive, name: "PLAYER", bytes: 8_000_000_000))
                == .sure("internal", because: .hints))
        #expect(DriveMatcher.choose(for: customTwoDrives, input(.otherDrive, name: "NO NAME", bytes: nil))
                == .sure(.card, because: .hints))
    }

    @Test("A card reader with the Card already set up asks, suggesting the Card")
    func cardReaderCardTaken() {
        #expect(DriveMatcher.choose(for: twoDrives, input(.otherDrive, siblings: [.card])) == .ask(suggested: .card))
    }

    @Test("A sibling set up as one drive makes this the other drive")
    func siblingDecides() {
        #expect(DriveMatcher.choose(for: twoDrives, input(siblings: ["internal"]))
                == .sure(.card, because: .otherDriveSetUp))
        #expect(DriveMatcher.choose(for: twoDrives, input(name: "NO NAME", siblings: [.card]))
                == .sure("internal", because: .otherDriveSetUp))
    }

    @Test("Through the player, hints that fit one drive decide")
    func hintsFit() {
        #expect(DriveMatcher.choose(for: twoDrives, input(name: " player ", bytes: 8_000_000_000))
                == .sure("internal", because: .hints))
    }

    @Test("Hints that rule out the only drive with hints leave the other")
    func hintsRuleOut() {
        // Not named PLAYER: not the built-in memory, so the card.
        #expect(DriveMatcher.choose(for: twoDrives, input(name: "NO NAME")) == .sure(.card, because: .hints))
        // Named PLAYER but 128 GB: still not the built-in memory.
        #expect(DriveMatcher.choose(for: twoDrives, input(name: "PLAYER", bytes: 128_000_000_000))
                == .sure(.card, because: .hints))
    }

    @Test("Without hints it asks, suggesting the Card")
    func noHintsAsks() {
        var player = twoDrives
        player.storage.drives[0].recognition = DriveRecognition()
        #expect(DriveMatcher.choose(for: player, input()) == .ask(suggested: .card))
        #expect(DriveMatcher.choose(for: player, input(.unknown)).asks)
    }

    @Test("Hints that fit both drives ask, suggesting among them")
    func hintsFitBoth() {
        var player = twoDrives
        player.storage.drives[0].recognition = DriveRecognition(diskModels: ["Gadget"])
        player.storage.drives[1].recognition = DriveRecognition(diskModels: ["gadget "])
        #expect(DriveMatcher.choose(for: player, input(model: "Gadget")) == .ask(suggested: .card))
        // A model the drives don't list rules both out: ask among all.
        #expect(DriveMatcher.choose(for: player, input(model: "Other")) == .ask(suggested: .card))
    }

    @Test("A hint that can't be checked (no model, no size) neither fits nor rules out")
    func uncheckableHints() {
        let hints = DriveRecognition(diskModels: ["Gadget"], minimumBytes: 1)
        #expect(DriveMatcher.hintsFit(hints, input(model: nil, bytes: nil)) == nil)
        #expect(DriveMatcher.hintsFit(hints, input(model: "gadget", bytes: nil)) == true)
        #expect(DriveMatcher.hintsFit(DriveRecognition(), input()) == nil)
    }

    @Test("With every drive already set up (a stale record), it decides among them all")
    func everyDriveTaken() {
        #expect(DriveMatcher.choose(for: twoDrives, input(name: "NO NAME", siblings: ["internal", .card]))
                == .sure(.card, because: .hints))
    }

    // MARK: Saving the drive

    @Test("A new card saves its drive; a known card keeps it unless one is given")
    func rememberAccessDrive() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)

        try store.rememberAccess(uuid: "UUID-1", name: "PLAYER", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 driveID: "internal", bookmarkData: Data([1]))
        #expect(DeviceStore(directory: folder).device(withUUID: "UUID-1")?.driveID == "internal")

        try store.rememberAccess(uuid: "UUID-1", name: "PLAYER", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data([2]))
        #expect(DeviceStore(directory: folder).device(withUUID: "UUID-1")?.driveID == "internal")

        try store.rememberAccess(uuid: "UUID-1", name: "PLAYER", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 driveID: .card, bookmarkData: Data([3]))
        #expect(DeviceStore(directory: folder).device(withUUID: "UUID-1")?.driveID == .card)

        try store.rememberAccess(uuid: "UUID-2", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data([4]))
        #expect(DeviceStore(directory: folder).device(withUUID: "UUID-2")?.driveID == nil)
    }
}
