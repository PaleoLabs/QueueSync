//
//  PlayerNameTests.swift
//  QueueSyncCoreTests
//
//  What a player is called on screen (#409): the name chosen in QueueSync,
//  else its card's name or, with built-in memory and a card, its model's.
//  Also how it's saved, Your Players' state, the titles where several
//  players are listed, and the name scripts are given.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A player's name")
struct PlayerNameTests {

    private static let english = Locale(identifier: "en_US")

    private func card(_ uuid: String, name: String = "IPOD", custom: String? = nil,
                      player: PlayerID = .iPodVideo, drive: DriveID? = nil, group: UUID? = nil) -> KnownDevice {
        let firmware = PlayerCatalog.builtIn.definition(player)?.firmwares.first?.id ?? "stock"
        var device = KnownDevice(volumeUUID: uuid, name: name, playerID: player, firmwareID: firmware,
                                 bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        device.customName = custom
        device.driveID = drive
        device.playerGroupID = group
        return device
    }

    /// An Innioasis Y2's two drives.
    private func y2(_ builtIn: String, _ card: String, custom: String? = nil) -> [KnownDevice] {
        let group = UUID()
        return [self.card(builtIn, name: "BUILTIN", custom: custom, player: .innioasisY2, drive: .builtIn, group: group),
                self.card(card, name: "Y2CARD", custom: custom, player: .innioasisY2, drive: .card, group: group)]
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    // MARK: The rule

    @Test("With one drive: the chosen name, else the card's, which it follows")
    func oneDrive() {
        var device = card("A")
        #expect(device.name(in: .builtIn) == "IPOD")
        var changed = device.followVolumeName("TRAVEL")
        #expect(changed)
        #expect(device.name(in: .builtIn) == "TRAVEL")

        device.customName = "Sam's iPod"
        #expect(device.name(in: .builtIn) == "Sam's iPod")
        // The card's own name is still followed, so it's right once the
        // chosen one is cleared.
        changed = device.followVolumeName("GYM")
        #expect(changed)
        #expect(device.name(in: .builtIn) == "Sam's iPod")
        device.customName = nil
        #expect(device.name(in: .builtIn) == "GYM")
    }

    @Test("With built-in memory and a card: one name on both drives, the model's until one is chosen")
    func twoDrives() {
        #expect(y2("A", "B").map { $0.name(in: .builtIn) } == ["Y2", "Y2"])
        #expect(y2("A", "B", custom: "Kitchen").map { $0.name(in: .builtIn) } == ["Kitchen", "Kitchen"])
    }

    @Test("The name is the same from a card's profile as from the catalog")
    func fromProfile() throws {
        for device in [card("A"), card("A", custom: "Sam's iPod")] + y2("B", "C") + y2("D", "E", custom: "Kitchen") {
            let profile = try #require(device.profile(in: .builtIn))
            #expect(device.name(on: profile) == device.name(in: .builtIn))
        }
    }

    @Test("A player this version doesn't know is called by its card's name")
    func unknownPlayer() {
        #expect(card("A", name: "CARD", player: "acme.unknown").name(in: .builtIn) == "CARD")
    }

    @Test("Empty, only spaces or unchanged: nothing is saved", arguments: ["", "   ", "IPOD", " IPOD "])
    func nothingChosen(typed: String) {
        #expect(PlayerName.chosen(typed, standard: "IPOD") == nil)
    }

    @Test("Any characters can be used; only spaces around the name go")
    func anyCharacters() {
        #expect(PlayerName.chosen(" Sam's iPod / 30 GB: “müsic” 🎧 ", standard: "IPOD") == "Sam's iPod / 30 GB: “müsic” 🎧")
        #expect(PlayerName.chosen("ipod", standard: "IPOD") == "ipod")
    }

    @Test("Setup notices a name another player has, chosen or not")
    func takenName() {
        let known = [card("A"), card("B", custom: "Gym")] + y2("C", "D")
        #expect(known.hasPlayer(named: "IPOD", in: .builtIn))
        #expect(known.hasPlayer(named: "Gym", in: .builtIn))
        #expect(known.hasPlayer(named: "Y2", in: .builtIn))
        #expect(!known.hasPlayer(named: "Y2CARD", in: .builtIn))
        #expect(![card("B", custom: "Gym")].hasPlayer(named: "IPOD", in: .builtIn))
    }

    // MARK: Saving

    @Test("A devices.json without the field loads with no chosen name, and none is written")
    func withoutTheField() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let json = #"""
        {"schemaVersion":2,"ignoredVolumeUUIDs":[],"knownDevices":[{"cardID":{"kind":"volume","value":"A"},"name":"IPOD",
        "playerID":"apple.ipod-video","firmwareID":"rockbox","bookmarkData":"AQID","addedDate":0,"hasCompletedFirstSync":true}]}
        """#
        try Data(json.utf8).write(to: folder.appending(path: "devices.json"))

        let device = try #require(DeviceStore(directory: folder).device(withUUID: "A"))
        #expect(device.customName == nil)
        #expect(device.volumeName == "IPOD")
        #expect(device.unknownFields.isEmpty)
        let saved = String(decoding: try JSONEncoder().encode(device), as: UTF8.self)
        #expect(!saved.contains("customName"))
        #expect(saved.contains(#""name":"IPOD""#))
    }

    @Test("A chosen name is saved, kept by Allow Access…, cleared again, and forgotten with the player")
    func saved() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        func reloaded() -> KnownDevice? { DeviceStore(directory: folder).device(withUUID: "A") }
        let store = DeviceStore(directory: folder)
        try store.rememberAccess(uuid: "A", name: "IPOD", playerID: .iPodVideo, firmwareID: "rockbox",
                                 bookmarkData: Data([1]), customName: "Sam's iPod")
        #expect(reloaded()?.customName == "Sam's iPod")

        try store.rememberAccess(uuid: "A", name: "TRAVEL", playerID: .iPodVideo, firmwareID: "rockbox",
                                 bookmarkData: Data([2]))
        #expect(reloaded()?.customName == "Sam's iPod")
        #expect(reloaded()?.volumeName == "TRAVEL")

        try store.setCustomName(nil, uuid: "A")
        #expect(reloaded()?.name(in: .builtIn) == "TRAVEL")

        try store.setCustomName("Gym", uuid: "A")
        try store.forget(uuid: "A")
        try store.rememberAccess(uuid: "A", name: "IPOD", playerID: .iPodVideo, firmwareID: "rockbox", bookmarkData: Data([3]))
        #expect(reloaded()?.customName == nil)
    }

    @Test("Renaming one drive renames the whole player, and no other")
    func renamesEveryDrive() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        for device in y2("A", "B") + [card("C")] { try store.upsert(device) }
        try store.setCustomName("Kitchen", uuid: "B")
        #expect(store.knownDevices.map(\.customName) == ["Kitchen", "Kitchen", nil])
        #expect(store.knownDevices.map(\.volumeName) == ["BUILTIN", "Y2CARD", "IPOD"])
    }

    @Test("A drive set up later takes its player's name")
    func laterDrive() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        try store.upsert(card("A", name: "Y2CARD", custom: "Kitchen", player: .innioasisY2, drive: .card))
        try store.upsert(card("B", name: "BUILTIN", player: .innioasisY2, drive: .builtIn))
        #expect(try store.joinPlayerGroup(uuid: "B", siblingUUIDs: ["A"])?.customName == "Kitchen")
    }

    // MARK: Your Players

    @Test("Your Players: one row per player, by its name, with the name it has without one")
    func yourPlayers() {
        let rows = ([card("A"), card("B", custom: "Gym")] + y2("C", "D") + y2("E", "F", custom: "Kitchen"))
            .rememberedCards(in: .builtIn)
        #expect(rows.map(\.name) == ["IPOD", "Gym", "Y2", "Kitchen"])
        #expect(rows.map(\.standardName) == ["IPOD", "IPOD", "Y2", "Y2"])
    }

    @Test("The gray line's state: connected, last synced (with the year if it's another one), or never synced")
    func state() throws {
        let now = try day(2026, 12, 29)
        func state(_ isConnected: Bool, _ date: Date?) -> String {
            PlayerName.state(isConnected: isConnected, lastSynced: date, now: now, locale: Self.english)
        }
        #expect(state(true, try day(2026, 12, 26)) == "Connected")
        #expect(state(true, nil) == "Connected")
        #expect(state(false, try day(2026, 12, 26)) == "Last synced Dec 26")
        #expect(state(false, try day(2025, 12, 26)) == "Last synced Dec 26, 2025")
        #expect(state(false, nil) == "Never synced")
    }

    // MARK: Lists of players

    private func menu(_ devices: [KnownDevice], _ synced: [String: Date] = [:]) throws -> [String] {
        let titles = devices.comparingTitles(in: .builtIn, lastSynced: synced, now: try day(2026, 12, 29),
                                             locale: Self.english)
        return devices.map { titles[$0.volumeUUID] ?? "" }
    }

    @Test("Comparing with: the last sync only for players that share a name")
    func comparingDates() throws {
        let synced = ["A": try day(2026, 12, 26), "C": try day(2026, 12, 1)]
        #expect(try menu([card("A"), card("B"), card("C", custom: "Gym")], synced)
                == ["IPOD · Last synced Dec 26", "IPOD · Never synced", "Gym"])
        // A chosen name tells them apart, so no dates.
        #expect(try menu([card("A"), card("B", custom: "Sam's iPod")], synced) == ["IPOD", "Sam's iPod"])
    }

    @Test("Comparing with: both drives of one player are told apart by the drive, not by a date")
    func comparingDrives() throws {
        #expect(try menu(y2("A", "B")) == ["Y2 · Built-in", "Y2 · Card"])
        #expect(try menu(y2("A", "B", custom: "Kitchen")) == ["Kitchen · Built-in", "Kitchen · Card"])
        // Only one of them listed: just the name.
        #expect(try menu([y2("A", "B")[1]]) == ["Y2"])
    }

    @Test("Comparing with: two players with two drives and the same name get the drive and the date")
    func comparingDrivesShared() throws {
        let synced = ["A": try day(2026, 12, 26)]
        #expect(try menu(y2("A", "B") + [y2("C", "D")[1]], synced)
                == ["Y2 · Built-in · Last synced Dec 26", "Y2 · Card · Never synced", "Y2 · Never synced"])
    }

    @Test("The sidebar's other players: the drive after the name, never a date")
    func sidebarTitles() {
        let devices = [card("A"), card("B")] + y2("C", "D")
        #expect(devices.listTitles(in: .builtIn)
                == ["A": "IPOD", "B": "IPOD", "C": "Y2 · Built-in", "D": "Y2 · Card"])
    }

    // MARK: Scripts

    @Test("Scripts get the name shown: chosen, the card's, or the model's, whichever drives are connected")
    func scriptArgument() {
        func third(_ device: KnownDevice) -> String {
            ScriptArguments.make(timing: .before, automatic: false, playerName: device.name(in: .builtIn),
                                 locations: ["/Volumes/A"])[2]
        }
        #expect(third(card("A")) == "IPOD")
        #expect(third(card("A", custom: "Sam's iPod")) == "Sam's iPod")
        #expect(y2("A", "B").map(third) == ["Y2", "Y2"])
        #expect(y2("A", "B", custom: "Kitchen").map(third) == ["Kitchen", "Kitchen"])
    }
}
