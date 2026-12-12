//
//  DriveTests.swift
//  QueueSyncCoreTests
//
//  Players with more than one drive (docs/PLAYERS.md §7.1, step 1): the
//  `drives` list in a definition and its JSON, the checker's drive rules,
//  each drive's storage facts and playlist paths in its profile, and the
//  `driveID` a saved card keeps.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Players with more than one drive")
struct DriveTests {

    /// The Q2 with built-in memory added, mounted elsewhere on the player.
    static var twoDrives: PlayerDefinition {
        var player = BuiltInPlayers.shanlingQ2
        player.storage.drives = [
            DriveDefinition(id: "internal", role: .builtIn, name: "Built-in", mountPath: "/mnt/internal",
                            fileSystems: [.fat], reservedFreeBytes: 500_000_000, holds: [.music],
                            recognition: DriveRecognition(volumeNames: ["PLAYER"], minimumBytes: 7_000_000_000,
                                                          maximumBytes: 9_000_000_000)),
            DriveDefinition(id: "card", role: .card, name: "Card", mountPath: "/mnt/mmc"),
        ]
        return player
    }

    // MARK: A player with one drive

    @Test("A player without drives has one Card drive, and its JSON has no drives", arguments: BuiltInPlayers.oneDrive)
    func oneDrive(player: PlayerDefinition) throws {
        #expect(player.storage.effectiveDrives == [.defaultCard])
        #expect(!player.storage.hasManyDrives)
        #expect(player.storage.facts(for: player.storage.drive(nil)) == player.storage)
        let storage = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(player.storage)) as? [String: Any])
        #expect(storage["drives"] == nil)
    }

    @Test("The Q2's profile names its Card drive; any drive ID resolves to it")
    func q2Profile() {
        #expect(DeviceProfile.q2Pod.driveID == .card)
        #expect(DeviceProfile.q2Pod.driveName == "Card")
        #expect(BuiltInPlayers.shanlingQ2.profile(firmware: .q2Pod, drive: "internal") == .q2Pod)
        #expect(BuiltInPlayers.shanlingQ2.profile(firmware: .q2Pod, drive: .card) == .q2Pod)
    }

    // MARK: The definition

    @Test("A player with two drives passes the checker and saves and loads unchanged")
    func roundTrip() throws {
        let player = Self.twoDrives
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
        #expect(player.storage.hasManyDrives)
        let data = try JSONEncoder().encode(player)
        let loaded = try JSONDecoder().decode(PlayerDefinition.self, from: data)
        #expect(loaded == player)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(loaded) == encoder.encode(player))
    }

    @Test("A drive keeps fields it doesn't know, and drops kinds it doesn't know")
    func unknownDriveFields() throws {
        let json = #"""
        {"id":"internal","role":"builtIn","name":"Built-in","holds":["music","videos"],"futureField":1,
         "recognition":{"volumeNames":["WALKMAN"],"serialPrefix":"X"}}
        """#
        let drive = try JSONDecoder().decode(DriveDefinition.self, from: Data(json.utf8))
        #expect(drive.holds == [.music])
        #expect(drive.unknownFields["futureField"] == .number(1))
        #expect(drive.recognition.volumeNames == ["WALKMAN"])
        #expect(drive.recognition.unknownFields["serialPrefix"] == .string("X"))
        #expect(drive.mountPath == nil && drive.fileSystems == nil && drive.reservedFreeBytes == nil)
        let again = try JSONDecoder().decode(DriveDefinition.self, from: JSONEncoder().encode(drive))
        #expect(again == drive)
    }

    @Test("A drive ID the player doesn't have, or none, means its Card drive")
    func driveLookup() {
        var storage = Self.twoDrives.storage
        #expect(storage.drive("internal").role == .builtIn)
        #expect(storage.drive(nil).id == "card")
        #expect(storage.drive("gone").id == "card")
        // Without a Card drive, the first one.
        storage.drives.removeLast()
        #expect(storage.drive(nil).id == "internal")
    }

    @Test("A drive's own storage facts win; the rest are the player's")
    func driveFacts() {
        let storage = Self.twoDrives.storage
        let builtIn = storage.facts(for: storage.drive("internal"))
        #expect(builtIn.mountPath == "/mnt/internal")
        #expect(builtIn.fileSystems == [.fat])
        #expect(builtIn.reservedFreeBytes == 500_000_000)
        #expect(builtIn.partitionScheme == storage.partitionScheme)
        #expect(builtIn.nameRules == storage.nameRules)
        #expect(builtIn.stateFolderName == storage.stateFolderName)
        let card = storage.facts(for: storage.drive("card"))
        #expect(card.fileSystems == storage.fileSystems)
        #expect(card.reservedFreeBytes == storage.reservedFreeBytes)
        // A volume in either drive's format is worth offering.
        #expect(Set(storage.fileSystemsOnAnyDrive) == Set(storage.fileSystems + [.fat]))
    }

    // MARK: The checker

    @Test("The checker catches each drive mistake")
    func checkerCatches() {
        func check(_ expected: PlayerDefinitionProblem, from player: PlayerDefinition = DriveTests.twoDrives,
                   _ change: (inout [DriveDefinition]) -> Void) {
            var player = player
            change(&player.storage.drives)
            #expect(PlayerDefinitionChecker.problems(in: player).contains(expected), "Expected: \(expected)")
        }
        check(.emptyDriveID) { $0[0].id = " " }
        check(.duplicateDrive("card")) { $0[0].id = "card" }
        check(.emptyName("name of drive “card”")) { $0[1].name = "" }
        check(.unknownDriveRole("cloud")) { $0[0].role = DriveRole(rawValue: "cloud") }
        check(.tooManyDrives(.card)) { $0[0].role = .card }
        check(.diskWithOtherDrives) { $0[0].role = .disk }
        check(.emptyName("word of drive “card”")) { $0[1].word = " " }
        check(.emptyName("title word of drive “card”")) { $0[1].titleWord = "" }
        check(.badMountPath("mnt/internal", role: .builtIn)) { $0[0].mountPath = "mnt/internal" }
        check(.driveNeedsMountPath("internal")) { $0[0].mountPath = nil }
        check(.noFileSystems) { $0[0].fileSystems = [] }
        check(.badFreeSpace) { $0[0].reservedFreeBytes = -1 }
        check(.badDriveKinds("internal")) { $0[0].holds = [] }
        check(.badDriveSize("internal")) { $0[0].recognition.minimumBytes = 10_000_000_000 }
        check(.badDriveSize("internal")) { $0[0].recognition.maximumBytes = -1 }
        check(.badDriveKinds("card"), from: SamplePlayers.musicOnly) {
            $0 = [DriveDefinition(id: "card", role: .card, name: "Card", holds: [.photos])]
        }
    }

    @Test("Relative playlist paths need no mount path on each drive")
    func relativeNeedsNoMountPath() {
        var player = SamplePlayers.minimal
        player.storage.drives = [DriveDefinition(id: "internal", role: .builtIn, name: "Built-in"),
                                 DriveDefinition(id: "card", role: .card, name: "Card")]
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
    }

    // MARK: The profile

    @Test("Each drive's profile has its own storage facts and playlist mount path")
    func driveProfiles() throws {
        let player = Self.twoDrives
        let builtIn = try #require(player.profile(firmware: .q2Pod, drive: "internal"))
        #expect(builtIn.driveID == "internal" && builtIn.driveName == "Built-in")
        #expect(builtIn.deviceMountPoint == "/mnt/internal")
        #expect(builtIn.fileSystems == [.fat])
        #expect(builtIn.reservedFreeBytes == 500_000_000)
        #expect(builtIn.playlists?.format.pathStyle == .absoluteDevicePath(mountPoint: "/mnt/internal"))

        let card = try #require(player.profile(firmware: .q2Pod, drive: "card"))
        #expect(card.driveID == "card" && card.driveName == "Card")
        #expect(card.deviceMountPoint == "/mnt/mmc")
        #expect(card.playlists?.format.pathStyle == .absoluteDevicePath(mountPoint: "/mnt/mmc"))
        // Everything but the drive matches the Q2 with one drive.
        #expect(card.fileSystems == DeviceProfile.q2Pod.fileSystems)
        #expect(card.playlists == DeviceProfile.q2Pod.playlists)
    }

    @Test("A playlist on the built-in drive uses its mount path")
    func playlistPaths() throws {
        let profile = try #require(Self.twoDrives.profile(firmware: .q2Pod, drive: "internal"))
        let entry = SyncManifest.Entry(path: "Music/A/B/01 One.m4a", sourceSize: 1, sourceModified: nil, cardSize: 1,
                                       syncedAt: .now, title: "One", artist: "A", album: nil)
        let rendered = PlaylistWriter.render(makePlaylist("p", "Mix", ["a"]), entries: ["a": entry], tracks: [:],
                                             profile: profile)
        let text = String(decoding: rendered.data, as: UTF8.self)
        #expect(text.contains("/mnt/internal/Music/A/B/01 One.m4a"))
        #expect(!text.contains("/mnt/mmc"))
        #expect(CardLayout(profile: profile).devicePath(for: "Music/x.mp3") == "/mnt/internal/Music/x.mp3")
    }

    // MARK: Saved cards

    @Test("A card saves its drive only when it has one, and its profile is that drive's")
    func cardDrive() throws {
        var card = KnownDevice(volumeUUID: "U", name: "PLAYER", playerID: .shanlingQ2, firmwareID: .q2Pod,
                               bookmarkData: Data(), addedDate: Date(timeIntervalSince1970: 0),
                               hasCompletedFirstSync: false)
        let without = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(card)) as? [String: Any])
        #expect(without["driveID"] == nil)

        card.driveID = "internal"
        let data = try JSONEncoder().encode(card)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["driveID"] as? String == "internal")
        #expect(try JSONDecoder().decode(KnownDevice.self, from: data) == card)

        let catalog = PlayerCatalog(players: [Self.twoDrives])
        #expect(card.profile(in: catalog)?.deviceMountPoint == "/mnt/internal")
        card.driveID = nil
        #expect(card.profile(in: catalog)?.driveID == "card")
        // On a player with one drive, a drive ID changes nothing.
        card.driveID = "internal"
        #expect(card.profile(in: .builtIn) == .q2Pod)
    }
}
