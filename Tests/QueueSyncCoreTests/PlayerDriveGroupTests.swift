//
//  PlayerDriveGroupTests.swift
//  QueueSyncCoreTests
//
//  A player's drives together (docs/PLAYERS.md §7.1, step 3): the saved
//  player group, settings shared by every drive, and the sidebar lines
//  under the player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A player's drives together")
struct PlayerDriveGroupTests {

    private func card(_ uuid: String, drive: DriveID? = nil, group: UUID? = nil,
                      player: PlayerID = .shanlingQ2, added: Date = .now) -> KnownDevice {
        var device = KnownDevice(volumeUUID: uuid, name: "Vol-\(uuid)", playerID: player, firmwareID: .q2Pod,
                                 bookmarkData: Data(), addedDate: added, hasCompletedFirstSync: false)
        device.driveID = drive
        device.playerGroupID = group
        return device
    }

    private func albums(_ id: String) -> SyncSelection {
        var selection = SyncSelection(isEnabled: true)
        selection.albumIDs = [id]
        return selection
    }

    // MARK: Saved data

    @Test("The player group is saved and read back, and left out when nil")
    func groupRoundTrip() throws {
        let group = UUID()
        let data = try JSONEncoder().encode(card("A", drive: "internal", group: group))
        #expect(try JSONDecoder().decode(KnownDevice.self, from: data).playerGroupID == group)

        let plain = try JSONEncoder().encode(card("B"))
        #expect(!String(decoding: plain, as: UTF8.self).contains("playerGroupID"))
        #expect(try JSONDecoder().decode(KnownDevice.self, from: plain).playerGroupID == nil)
    }

    @Test("Siblings share the group and player, mounted or not")
    func siblingsByGroup() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        let group = UUID()
        try store.upsert(card("A", drive: "internal", group: group))
        try store.upsert(card("B", drive: .card, group: group))
        try store.upsert(card("C", group: UUID()))
        try store.upsert(card("D"))
        try store.upsert(card("E", group: group, player: .hibyR1)) // Another player: never a sibling.

        #expect(store.siblings(of: try #require(store.device(withUUID: "A"))).map(\.volumeUUID) == ["B"])
        #expect(store.siblings(of: try #require(store.device(withUUID: "D"))).isEmpty)
    }

    // MARK: Joining the group at setup

    @Test("A drive set up after its sibling takes the sibling's group and player settings")
    func joinsExistingGroup() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        let group = UUID()
        var first = card("A", drive: .card, group: group, added: .distantPast)
        first.firmwareID = .q2Stock
        first.autoSync = .automatic
        first.albumCovers = false
        try store.upsert(first)
        try store.upsert(card("B", drive: "internal"))

        let joined = try #require(try store.joinPlayerGroup(uuid: "B", siblingUUIDs: ["A", "X"]))
        #expect(joined.playerGroupID == group)
        #expect(joined.firmwareID == .q2Stock)
        #expect(joined.autoSync == .automatic)
        #expect(joined.albumCovers == false)
        #expect(DeviceStore(directory: folder).device(withUUID: "B")?.playerGroupID == group)
    }

    @Test("Two drives without a group get a new one, shared")
    func newGroupShared() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        try store.upsert(card("A", drive: .card, added: .distantPast))
        try store.upsert(card("B", drive: "internal"))

        try store.joinPlayerGroup(uuid: "B", siblingUUIDs: ["A"])
        let reloaded = DeviceStore(directory: folder)
        let group = try #require(reloaded.device(withUUID: "B")?.playerGroupID)
        #expect(reloaded.device(withUUID: "A")?.playerGroupID == group)
    }

    @Test("No saved sibling (or one for another player) leaves the drive alone")
    func noSiblingNoGroup() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        try store.upsert(card("A", player: .hibyR1))
        try store.upsert(card("B", drive: "internal"))

        let device = try store.joinPlayerGroup(uuid: "B", siblingUUIDs: ["A", "NEW"])
        #expect(device?.playerGroupID == nil)
        #expect(store.device(withUUID: "A")?.playerGroupID == nil)
    }

    // MARK: Player-wide settings

    @Test("Firmware, auto-sync, covers and update state go to every saved drive; the rest stays")
    func playerWideCopied() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        let group = UUID()
        var sibling = card("B", drive: .card, group: group)
        sibling.selection = albums("album:b")
        sibling.importOnlyChangedPlaylists = true
        let waiting = PendingFirmwareInstall(image: FirmwareImageInfo(playerID: .shanlingQ2, firmwareID: .q2Pod, version: "1.0", size: 1),
                                             placedAt: .distantPast)
        sibling.pendingFirmwareInstall = waiting
        try store.upsert(sibling)
        try store.upsert(card("C", group: UUID()))

        var device = card("A", drive: "internal", group: group)
        device.firmwareID = .q2Stock
        device.autoSync = .off
        device.albumCovers = false
        device.installedFirmwareVersion = "2.1"
        device.dismissedFirmwareRelease = "v2.2"
        device.selection = albums("album:a")
        try store.upsertSharingPlayerSettings(device)

        let saved = try #require(DeviceStore(directory: folder).device(withUUID: "B"))
        #expect(saved.firmwareID == .q2Stock)
        #expect(saved.autoSync == .off)
        #expect(saved.albumCovers == false)
        #expect(saved.installedFirmwareVersion == "2.1")
        #expect(saved.dismissedFirmwareRelease == "v2.2")
        // Per drive: the selection, import settings and the firmware file on it.
        #expect(saved.selection == albums("album:b"))
        #expect(saved.importOnlyChangedPlaylists == true)
        #expect(saved.pendingFirmwareInstall == waiting)
        // Not a sibling: untouched.
        #expect(store.device(withUUID: "C")?.firmwareID == .q2Pod)
        #expect(store.device(withUUID: "A")?.selection == albums("album:a"))
    }

    @Test("A card without a group shares with nobody")
    func noGroupSharesNothing() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        try store.upsert(card("B"))
        var device = card("A")
        device.autoSync = .off
        #expect(try store.upsertSharingPlayerSettings(device).isEmpty)
        #expect(store.device(withUUID: "B")?.autoSync == nil)
    }

    // MARK: Sync Complete's everyday steps (#290)

    @Test("Hidden steps are saved for every drive of the player, and only that player")
    func hiddenStepsPerPlayer() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        let group = UUID()
        var first = card("A", drive: .card, group: group, added: .distantPast)
        first.selection = albums("album:a")
        try store.upsert(first)
        try store.upsert(card("B", drive: "internal", group: group))
        try store.upsert(card("C"))
        #expect(!(try String(contentsOf: folder.appending(path: "devices.json"), encoding: .utf8)).contains("hidesSyncSteps"))

        try store.setHidesSyncSteps(true, uuid: "B")
        let saved = DeviceStore(directory: folder)
        #expect(saved.knownDevices.map(\.hidesSyncSteps) == [true, true, nil])
        #expect(saved.knownDevices.map(\.volumeUUID) == ["A", "B", "C"])
        #expect(saved.device(withUUID: "A")?.selection == albums("album:a"))

        // A drive set up later is the same player.
        try store.upsert(card("D", drive: "internal"))
        #expect(try store.joinPlayerGroup(uuid: "D", siblingUUIDs: ["A"])?.hidesSyncSteps == true)

        try store.setHidesSyncSteps(false, uuid: "A")
        #expect(DeviceStore(directory: folder).knownDevices.allSatisfy { $0.hidesSyncSteps == nil })
    }

    @Test("The steps come back for one player only, and when a player is forgotten")
    func hiddenStepsComeBack() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        try store.upsert(card("A"))
        try store.upsert(card("B", player: .hibyR1))
        try store.setHidesSyncSteps(true, uuid: "A")
        try store.setHidesSyncSteps(true, uuid: "B")
        try store.setHidesSyncSteps(false, uuid: "B")
        #expect(DeviceStore(directory: folder).knownDevices.map(\.hidesSyncSteps) == [true, nil])

        try store.forget(uuid: "A")
        try store.setHidesSyncSteps(true, uuid: "A") // Its result is still open: nothing to save.
        #expect(store.device(withUUID: "A") == nil)
        try store.upsert(card("A"))
        #expect(store.device(withUUID: "A")?.hidesSyncSteps == nil)
    }

    @Test("Saving another of the player's settings keeps the hidden steps, on every drive")
    func hiddenStepsOutliveOtherSaves() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DeviceStore(directory: folder)
        let group = UUID()
        try store.upsert(card("A", drive: .card, group: group))
        try store.upsert(card("B", drive: "internal", group: group))
        try store.setHidesSyncSteps(true, uuid: "A")

        var device = try #require(store.device(withUUID: "B"))
        device.albumCovers = false
        try store.upsertSharingPlayerSettings(device)
        #expect(DeviceStore(directory: folder).knownDevices.allSatisfy { $0.hidesSyncSteps == true && $0.albumCovers == false })
    }

    // MARK: Sidebar lines

    private let storage = DriveTests.twoDrives.storage

    @Test("A player with one drive has no lines (it looks as before)")
    func oneDriveNoLines() {
        let lines = PlayerDriveLine.lines(showing: card("A"), siblings: [], connectedUUIDs: ["A"],
                                          storage: BuiltInPlayers.shanlingQ2.storage)
        #expect(lines.isEmpty)
    }

    @Test("Lines follow the definition's order: a connected sibling, the drive showing")
    func mountedSibling() {
        let group = UUID()
        let lines = PlayerDriveLine.lines(showing: card("A", drive: .card, group: group),
                                          siblings: [card("B", drive: "internal", group: group)],
                                          connectedUUIDs: ["A", "B"], storage: storage)
        #expect(lines.map(\.id) == ["internal", .card])
        #expect(lines.map(\.state) == [.connected(volumeName: "Vol-B"), .showing])
        #expect(lines.map(\.volumeUUID) == ["B", "A"])
    }

    @Test("A saved sibling that isn't connected shows as not connected")
    func savedNotMounted() {
        let group = UUID()
        let lines = PlayerDriveLine.lines(showing: card("A", drive: "internal", group: group),
                                          siblings: [card("B", drive: .card, group: group)],
                                          connectedUUIDs: ["A"], storage: storage)
        #expect(lines.map(\.state) == [.showing, .notConnected(savedName: "Vol-B")])
        #expect(lines[1].volumeUUID == nil)
    }

    @Test("A drive never set up shows as not set up; a card without a drive is the Card")
    func notSetUp() {
        let lines = PlayerDriveLine.lines(showing: card("A"), siblings: [], connectedUUIDs: ["A"], storage: storage)
        #expect(lines.map(\.state) == [.notSetUp, .showing])
    }
}
