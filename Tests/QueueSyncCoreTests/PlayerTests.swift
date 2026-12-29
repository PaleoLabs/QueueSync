//
//  PlayerTests.swift
//  QueueSyncCoreTests
//
//  Player definitions (docs/PLAYERS.md §13): the checker, saving and
//  loading every built-in player, keeping unknown fields, moving saved
//  cards and manifests from before players into today's shape, and the Q2
//  resolving to exactly the values it had before it became data.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Player definitions")
struct PlayerDefinitionTests {

    @Test("Every built-in player passes the checker", arguments: BuiltInPlayers.all)
    func builtInsPass(player: PlayerDefinition) {
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
    }

    @Test("Built-in player IDs are unique")
    func uniqueIDs() {
        let ids = BuiltInPlayers.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("Every built-in player saves and loads unchanged", arguments: BuiltInPlayers.all)
    func roundTrip(player: PlayerDefinition) throws {
        let data = try JSONEncoder().encode(player)
        let loaded = try JSONDecoder().decode(PlayerDefinition.self, from: data)
        #expect(loaded == player)
        // Saving again gives the same bytes (sorted keys).
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(loaded) == encoder.encode(player))
    }

    @Test("Fields a newer QueueSync wrote survive loading and saving")
    func unknownFieldsKept() throws {
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(BuiltInPlayers.shanlingQ2)) as? [String: Any])
        json["futureTopLevel"] = ["a": 1]
        var features = try #require(json["baseFeatures"] as? [String: Any])
        features["video"] = ["folderName": "Videos"]
        var music = try #require(features["music"] as? [String: Any])
        music["layoutTemplate"] = "{artist}/{album}/{track}"
        features["music"] = music
        json["baseFeatures"] = features
        var firmwares = try #require(json["firmwares"] as? [[String: Any]])
        firmwares[0]["futureFirmwareField"] = true
        json["firmwares"] = firmwares

        let loaded = try JSONDecoder().decode(PlayerDefinition.self,
                                              from: JSONSerialization.data(withJSONObject: json))
        #expect(loaded.unknownFields["futureTopLevel"] == .object(["a": .number(1)]))
        #expect(loaded.baseFeatures.unknownFields["video"] == .object(["folderName": .string("Videos")]))
        #expect(loaded.baseFeatures.music?.unknownFields["layoutTemplate"] == .string("{artist}/{album}/{track}"))
        #expect(loaded.firmwares[0].unknownFields["futureFirmwareField"] == .bool(true))

        let resaved = try JSONDecoder().decode(PlayerDefinition.self, from: JSONEncoder().encode(loaded))
        #expect(resaved == loaded)
        // The profile ignores what it doesn't know.
        #expect(loaded.profile(firmware: .q2Pod) == DeviceProfile.q2Pod)
    }

    /// A small valid custom player to break in the checker tests.
    private var custom: PlayerDefinition {
        PlayerDefinition(
            id: PlayerID(rawValue: "custom.\(UUID().uuidString)"),
            origin: .custom,
            identity: PlayerIdentity(fullName: "My Phone", shortName: "Phone", maker: "", symbolName: "iphone"),
            recognition: Recognition(),
            storage: StorageFacts(fileSystems: [.exFAT], mountPath: "/storage/sdcard1"),
            baseFeatures: Features(
                music: MusicFeature(folderName: "Music"),
                playlists: PlaylistFeature(
                    folderName: "Playlists",
                    format: PlaylistFormat(fileExtension: "m3u8", pathStyle: .absoluteDevicePath(mountPoint: "/storage/sdcard1"),
                                           lineEnding: "\n", includesExtendedInfo: true,
                                           includesByteOrderMark: false, isVerifiedOnDevice: false),
                    maximumCount: 1000, maximumNameBytes: 255)),
            firmwares: [FirmwareDefinition(
                id: "android", name: "Android",
                reservedItems: ReservedItemRules(reservedRootNames: ["Android", "DCIM"], reservedAnywhereNames: [],
                                                 reservedNameFragments: [], appOwnedHiddenNames: [".queuesync"]))])
    }

    @Test("A valid custom player passes")
    func customPasses() {
        #expect(PlayerDefinitionChecker.problems(in: custom).isEmpty)
        #expect(custom.profile(firmware: "android")?.appStateFolderName == ".queuesync")
    }

    @Test("The checker catches each mistake")
    func checkerCatches() {
        func check(_ expected: PlayerDefinitionProblem, _ change: (inout PlayerDefinition) -> Void) {
            var player = custom
            change(&player)
            let found = PlayerDefinitionChecker.problems(in: player)
            #expect(found.contains(expected), "Expected: \(expected)")
        }
        check(.newerSchema(99)) { $0.schemaVersion = 99 }
        check(.badPlayerID("custom.not-a-uuid")) { $0.id = "custom.not-a-uuid" }
        check(.emptyName("player's short name")) { $0.identity.shortName = " " }
        check(.noFirmwares) { $0.firmwares = [] }
        check(.duplicateFirmware("android")) { $0.firmwares.append($0.firmwares[0]) }
        check(.missingMusic("android")) { $0.baseFeatures.music = nil }
        check(.noPlayableFormats("android")) { $0.baseFeatures.music?.playableFormats = [] }
        check(.badPlaylistLimit("android")) { $0.baseFeatures.playlists?.maximumCount = 0 }
        check(.badFolderName("A/B")) { $0.baseFeatures.music?.folderName = "A/B" }
        check(.badFolderName(".hidden")) { $0.baseFeatures.music?.folderName = ".hidden" }
        // The music folder itself is allowed for playlists (#180); another kind's folder isn't.
        check(.folderClash("Books", "android")) {
            $0.baseFeatures.audiobooks = AudiobookFeature(folderName: "Books")
            $0.baseFeatures.playlists?.folderName = "Books"
        }
        check(.folderReserved("DCIM", "android")) { $0.baseFeatures.music?.folderName = "DCIM" }
        check(.extensionsOnCustomPlayer) { $0.firmwares[0].extensions = [.firmwareInstall] }
        check(.badFirmwareSource("android")) { $0.firmwares[0].firmwareSource = InstallableFirmware.q2StockFirmware.source }
        check(.noFileSystems) { $0.storage.fileSystems = [] }
        check(.badMountPath("sdcard")) { $0.storage.mountPath = "sdcard" }
        check(.stateFolderNotHidden("state")) { $0.storage.stateFolderName = "state" }
        check(.stateFolderNotOwned("android")) { $0.storage.stateFolderName = ".other" }
        check(.emptySignature) { $0.recognition.usbSignatures = [USBSignature()] }
        check(.badNameLimit(10)) { $0.storage.nameRules.maximumBytes = 10 }
        check(.caseSensitiveNames) { $0.storage.nameRules.caseSensitive = true }
        check(.badFreeSpace) { $0.storage.reservedFreeBytes = -1 }
        let covers = AlbumCoverFeature(fileName: "cover.jpg", maximumPixels: 600, folderArtworkNames: ["cover.jpg"])
        check(.badCoverFileName("covers/a.jpg", "android")) {
            $0.baseFeatures.albumCovers = covers
            $0.baseFeatures.albumCovers?.fileName = "covers/a.jpg"
        }
        check(.badCoverFileName("cover", "android")) {
            $0.baseFeatures.albumCovers = covers
            $0.baseFeatures.albumCovers?.fileName = "cover"
        }
        check(.badLimit("cover size", "android")) {
            $0.baseFeatures.albumCovers = covers
            $0.baseFeatures.albumCovers?.maximumPixels = 0
        }
        check(.badLimit("audiobook file size", "android")) {
            $0.baseFeatures.audiobooks = AudiobookFeature(folderName: "Audiobooks", maximumFileBytes: 0)
        }
        let photos = PhotoFeature(folderName: "Pictures", screenSize: PixelSize(width: 320, height: 240),
                                  outputSize: PixelSize(width: 640, height: 480))
        check(.badLimit("screen size", "android")) {
            $0.baseFeatures.photos = photos
            $0.baseFeatures.photos?.screenSize.height = 0
        }
        check(.badLimit("photos per album", "android")) {
            $0.baseFeatures.photos = photos
            $0.baseFeatures.photos?.maximumPerAlbum = 0
        }
        check(.badLimit("albums", "android")) {
            $0.baseFeatures.photos = photos
            $0.baseFeatures.photos?.maximumAlbums = -3
        }
    }

    @Test("Built-in IDs are maker.model; custom IDs are custom.<UUID>")
    func ids() {
        #expect(PlayerDefinitionChecker.isValidID("shanling.q2", origin: .builtIn))
        #expect(PlayerDefinitionChecker.isValidID("hiby.r1", origin: .builtIn))
        #expect(!PlayerDefinitionChecker.isValidID("Shanling Q2", origin: .builtIn))
        #expect(!PlayerDefinitionChecker.isValidID(PlayerID(rawValue: "custom.\(UUID().uuidString)"), origin: .builtIn))
        #expect(PlayerDefinitionChecker.isValidID(PlayerID(rawValue: "custom.\(UUID().uuidString)"), origin: .custom))
        #expect(!PlayerDefinitionChecker.isValidID("shanling.q2", origin: .custom))
    }

    @Test("A custom player never gets extensions, even if its file names some")
    func customHasNoExtensions() {
        var player = custom
        player.firmwares[0].extensions = [.firmwareInstall]
        #expect(player.profile(firmware: "android")?.extensions.isEmpty == true)
    }
}

@Suite("The Q2 as data")
struct Q2DefinitionTests {

    /// The values the Q2 Pod profile had before players were data.
    @Test("Q2 Pod resolves to the values it had before")
    func q2PodUnchanged() throws {
        let p = DeviceProfile.q2Pod
        #expect(p.playerID == .shanlingQ2 && p.firmwareID == .q2Pod)
        #expect(p.playerName == "Shanling Q2" && p.playerShortName == "Q2" && p.firmwareName == "Q2 Pod")
        #expect(p.musicFolderName == "Music")
        #expect(Set(p.playableFormats) == Set(AudioFormat.known))
        #expect(p.appStateFolderName == ".queuesync")
        let playlists = try #require(p.playlists)
        #expect(playlists.folderName == "_explaylist_data")
        #expect(playlists.format.fileExtension == "m3u")
        #expect(playlists.format.pathStyle == .absoluteDevicePath(mountPoint: "/mnt/mmc"))
        #expect(playlists.format.lineEnding == "\r\n")
        #expect(playlists.format.includesExtendedInfo && !playlists.format.includesByteOrderMark)
        #expect(playlists.format.isVerifiedOnDevice)
        #expect(playlists.maximumCount == 100 && playlists.maximumNameBytes == 63)
        #expect(playlists.loading == .imported && p.importsPlaylists)
        #expect(p.libraryScanStep == "On the Q2, choose Library → Update Library → Scan music now.")
        #expect(p.playlistImportStep == "To bring in playlists, choose Library → Playlists → Import.")
        #expect(p.versionLocationHint == "On the Q2, open System settings → About and look for “CFW. Version”.")
        #expect(p.coverRefreshSteps == ["To update the covers, choose System settings → Display → Coverflow → Refresh Coverflow. Then open Cover Flow."])
        #expect(p.firmwareUpdateMenuPath == "System settings → System Update → TF card update")
        #expect(p.deviceMountPoint == "/mnt/mmc")
        #expect(p.audiobooks?.folderName == "Audiobooks")
        #expect(p.podcasts?.folderName == "Podcasts")
        #expect(p.photos?.folderName == "Photos")
        #expect(p.contentKinds == ContentKind.allCases)
        #expect(p.kindsOnAnyFirmware == Set(ContentKind.allCases))
        #expect(p.extensionsOnAnyFirmware == p.extensions)
        #expect(p.partitionTableHiddenOverUSB)
        #expect(p.extensions == [.firmwareInstall, .firmwareUpdateCheck, .podDataBackup, .coverFlowRefresh])
        #expect(p.reservedItems.isReserved(components: ["Audiobooks"]))
        #expect(p.reservedItems.isReserved(components: ["Music", "x", "database.ignore"]))
        #expect(p.reservedItems.isReserved(components: ["librespot-cache"]))
        #expect(!p.reservedItems.isReserved(components: [".queuesync", "manifest.json"]))
    }

    /// The limits that lived in the code before "Device limits in the
    /// profile" (#5), now in the Q2's definition.
    @Test("Q2 Pod's limits are the numbers the code used to hold")
    func q2PodLimitsUnchanged() {
        let p = DeviceProfile.q2Pod
        #expect(p.partitionScheme == .masterBootRecord)
        #expect(p.fileSystems == [.exFAT, .fat])
        #expect(p.nameRules.maximumBytes == 100 && !p.nameRules.caseSensitive)
        #expect(p.reservedFreeBytes == 200_000_000)
        #expect(p.cardOnlyMusicScope == .wholeCard)
        #expect(p.albumCovers?.style == .folderImage && p.albumCovers?.fileName == "cover.jpg")
        #expect(p.albumCovers?.maximumPixels == 1000)
        #expect(p.albumCovers.map { Set($0.folderArtworkNames) } == [
            "cover.jpg", "cover.jpeg", "cover.png", "cover.webp",
            "folder.jpg", "folder.jpeg", "folder.png", "folder.webp",
        ])
        #expect(p.audiobooks?.maximumFileBytes == 1 << 31)
        #expect(p.audiobooks?.longFileWarningSeconds == Double(24 * 3600))
        #expect(p.podcasts?.allowsVideo == false)
        #expect(p.photos?.screenSize == PixelSize(width: 375, height: 290))
        #expect(p.photos?.outputSize == PixelSize(width: 750, height: 580))
        #expect(p.photos?.maximumPerAlbum == 500 && p.photos?.maximumAlbums == 200)
        #expect(PhotoPlanner.estimatedCopyBytes(for: TestQ2.photos) == 120_000)
        // Windows' folders, now common to every player, are still reserved.
        #expect(p.reservedItems.isReserved(components: ["System Volume Information"]))
        #expect(p.reservedItems.isReserved(components: ["$RECYCLE.BIN", "x"]))
    }

    @Test("Stock resolves to the values it had before")
    func stockUnchanged() {
        let p = DeviceProfile.stock
        #expect(p.firmwareID == .q2Stock && p.firmwareName == "Shanling (stock)")
        #expect(p.musicFolderName == "Music" && p.appStateFolderName == ".queuesync")
        #expect(p.playableFormats == DeviceProfile.q2Pod.playableFormats)
        #expect(p.playlists?.folderName == "_explaylist_data")
        #expect(p.playlists?.format.isVerifiedOnDevice == true) // confirmed on stock 2026-12-02
        #expect(p.playlists?.format.pathStyle == DeviceProfile.q2Pod.playlists?.format.pathStyle)
        #expect(p.importsPlaylists)
        #expect(p.libraryScanStep == "On the Q2, choose Local Songs → Update Library → Scan music now.")
        #expect(p.playlistImportStep == "To bring in playlists, open Playlists and choose Import.")
        #expect(p.versionLocationHint == "On the Q2, open System Setting → About.")
        #expect(p.coverRefreshSteps.isEmpty)
        #expect(p.firmwareUpdateMenuPath == "System Setting → System Update → TF card update")
        #expect(p.audiobooks == nil && p.podcasts == nil && p.photos == nil)
        #expect(p.contentKinds == [.music])
        // Q2 Pod's kinds and extensions still count for the player.
        #expect(p.kindsOnAnyFirmware == Set(ContentKind.allCases))
        #expect(p.extensionsOnAnyFirmware == DeviceProfile.q2Pod.extensions)
        #expect(p.coversNote == "On Shanling's firmware, covers show in Now Playing and Album Wall after you update the library on the Q2.")
        #expect(p.albumCovers == DeviceProfile.q2Pod.albumCovers)
        #expect(p.nameRules == DeviceProfile.q2Pod.nameRules)
        #expect(p.reservedFreeBytes == 200_000_000 && p.cardOnlyMusicScope == .wholeCard)
        #expect(p.reservedItems == DeviceProfile.q2Pod.reservedItems)
        #expect(p.extensions == [.firmwareInstall])
    }

    @Test("Installable firmwares map to the Q2's profiles and back")
    func installableFirmwares() throws {
        #expect([InstallableFirmware].q2.map(\.id) == [.q2Stock, .q2Pod])
        for firmware in [InstallableFirmware].q2 {
            let profile = try #require(firmware.profile)
            #expect(profile.firmwareID == firmware.id)
            #expect(InstallableFirmware(profile: profile) == firmware)
        }
        // Another player's "stock" isn't the Q2's, even if it could install firmware.
        var other = BuiltInPlayers.shanlingQ2
        other.id = "test.other-player"
        #expect(other.profile(firmware: .q2Stock).flatMap(InstallableFirmware.init(profile:)) == nil)
        // Nor is a Q2 firmware without the install extension.
        var noInstall = BuiltInPlayers.shanlingQ2
        noInstall.firmwares[0].extensions = []
        #expect(InstallableFirmware(player: noInstall, firmware: noInstall.firmwares[0]) == nil)
        // Nor is a custom player's.
        var custom = BuiltInPlayers.shanlingQ2
        custom.origin = .custom
        #expect(InstallableFirmware(player: custom, firmware: custom.firmwares[1]) == nil)
    }

    @Test("A player missing its music block has no profile")
    func noMusicNoProfile() {
        var player = BuiltInPlayers.shanlingQ2
        player.baseFeatures.music = nil
        #expect(player.profile(firmware: .q2Pod) == nil)
        #expect(player.profile(firmware: "nope") == nil)
        #expect(PlayerCatalog.builtIn.profile(player: "acme.unknown", firmware: "stock") == nil)
    }

    @Test("Generic steps stand in for ones a definition leaves out")
    func fallbackSteps() {
        var player = BuiltInPlayers.shanlingQ2
        player.firmwares[0].instructions = Instructions()
        let p = player.profile(firmware: player.firmwares[0].id)
        #expect(p?.libraryScanStep == "If new music doesn't appear, update the library on your Q2.")
        #expect(p?.firmwareUpdateMenuPath == nil)
    }
}

@Suite("USB signatures")
struct USBSignatureTests {

    @Test("All-of and any-of groups")
    func groups() {
        let signature = USBSignature(allOf: [.usbManufacturer("Acme")],
                                     anyOf: [.usbProduct("Player"), .usbIDs(vendor: 1, product: 2)])
        #expect(signature.matches(DriveIdentity(usbManufacturer: " acme ", usbProduct: "PLAYER")))
        #expect(signature.matches(DriveIdentity(usbVendorID: 1, usbProductID: 2, usbManufacturer: "Acme")))
        #expect(!signature.matches(DriveIdentity(usbManufacturer: "Acme")))
        #expect(!signature.matches(DriveIdentity(usbProduct: "Player")))
        #expect(!USBSignature().matches(DriveIdentity(usbManufacturer: "Acme")))
        #expect(USBSignature(allOf: [.disk(vendor: "Linux", model: "File-Stor Gadget")])
            .matches(DriveIdentity(diskVendor: "Linux ", diskModel: "File-Stor Gadget")))
    }
}

@Suite("Saved files from before players")
struct MigrationTests {

    private func tempFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "PlayerTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// A card as saved before players: every field, including a firmware
    /// file waiting to install.
    private let fullOldCard = #"""
    {"addedDate":785000000,"albumCovers":false,"autoSync":"automatic","bookmarkData":"AQID",
     "dismissedFirmwareRelease":"1.8.5","firmware":"q2Pod","hasCompletedFirstSync":true,
     "importOnlyChangedPlaylists":true,"installedFirmwareVersion":"1.8.9","name":"MY Q2",
     "pendingFirmwareInstall":{"image":{"kind":"stock","size":123,"version":"1.36"},"placedAt":785000100},
     "reimportAllPlaylists":true,"volumeUUID":"UUID-OLD"}
    """#

    @Test("A devices.json from before players loads as Q2 cards")
    func oldDevicesFile() throws {
        let folder = try tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let old = #"""
        {"ignoredVolumeUUIDs":["IGNORED"],"knownDevices":[
          \#(fullOldCard),
          {"addedDate":785000000,"bookmarkData":"","firmware":"stock","hasCompletedFirstSync":false,
           "name":"SPARE","volumeUUID":"UUID-SPARE"}]}
        """#
        try Data(old.utf8).write(to: folder.appending(path: "devices.json"))

        let store = DeviceStore(directory: folder)
        #expect(!store.isReadOnly)
        #expect(store.isIgnored(uuid: "IGNORED"))
        let card = try #require(store.device(withUUID: "UUID-OLD"))
        #expect(card.cardID == .volume("UUID-OLD"))
        #expect(card.playerID == .shanlingQ2 && card.firmwareID == .q2Pod)
        #expect(card.volumeName == "MY Q2" && card.hasCompletedFirstSync && card.albumCovers == false)
        #expect(card.autoSync == .automatic)
        #expect(card.bookmarkData == Data([1, 2, 3]))
        #expect(card.installedFirmwareVersion == "1.8.9")
        #expect(card.dismissedFirmwareRelease == "1.8.5")
        #expect(card.pendingFirmwareInstall?.image.firmwareID == .q2Stock)
        #expect(card.importOnlyChangedPlaylists == true && card.reimportAllPlaylists == true)
        #expect(card.profile(in: .builtIn) == DeviceProfile.q2Pod)
        #expect(card.unknownFields.isEmpty, "Old field names are read, not kept as unknown")

        let spare = try #require(store.device(withUUID: "UUID-SPARE"))
        #expect(spare.firmwareID == .q2Stock)
        #expect(spare.installedFirmwareVersion == nil && spare.pendingFirmwareInstall == nil)

        // Saving writes today's shape, which loads the same.
        try store.ignore(uuid: "ANOTHER")
        let saved = try String(contentsOf: folder.appending(path: "devices.json"), encoding: .utf8)
        #expect(saved.contains("\"schemaVersion\" : 2"))
        #expect(saved.contains("\"playerID\" : \"shanling.q2\""))
        #expect(!saved.contains("\"volumeUUID\""))
        #expect(!saved.contains("installedFirmwareVersion"))
        let reloaded = DeviceStore(directory: folder)
        #expect(reloaded.device(withUUID: "UUID-OLD") == card)
        #expect(reloaded.device(withUUID: "UUID-SPARE") == spare)
    }

    @Test("A card saves and loads unchanged, with its extension sections")
    func cardRoundTrip() throws {
        var card = KnownDevice(volumeUUID: "U", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                               bookmarkData: Data([9]), addedDate: Date(timeIntervalSince1970: 1_000),
                               hasCompletedFirstSync: true)
        card.installedFirmwareVersion = "1.8.9"
        card.importOnlyChangedPlaylists = true
        card.pendingFirmwareInstall = PendingFirmwareInstall(
            image: FirmwareImageInfo(playerID: .shanlingQ2, firmwareID: .q2Pod, version: "1.9", size: 5), placedAt: Date(timeIntervalSince1970: 2_000))
        let data = try JSONEncoder().encode(card)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let extensions = try #require(json["extensions"] as? [String: Any])
        #expect(extensions["firmwareInstall"] != nil && extensions["firmwareUpdateCheck"] != nil)
        #expect(json["installedFirmwareVersion"] == nil)
        #expect(try JSONDecoder().decode(KnownDevice.self, from: data) == card)
    }

    @Test("Fields and extension sections a newer QueueSync wrote are kept")
    func newerCardFieldsKept() throws {
        let json = #"""
        {"addedDate":0,"bookmarkData":"","cardID":{"kind":"volume","value":"U"},"firmwareID":"q2pod",
         "hasCompletedFirstSync":true,"name":"Q2","playerID":"shanling.q2","futureSetting":7,
         "extensions":{"futureExtension":{"x":true}}}
        """#
        let card = try JSONDecoder().decode(KnownDevice.self, from: Data(json.utf8))
        #expect(card.unknownFields["futureSetting"] == .number(7))
        #expect(card.extensions.unknownFields["futureExtension"] == .object(["x": .bool(true)]))
        let again = try JSONDecoder().decode(KnownDevice.self, from: JSONEncoder().encode(card))
        #expect(again == card)
    }

    @Test("A devices.json from a newer QueueSync is read but never written")
    func newerDevicesFile() throws {
        let folder = try tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "devices.json")
        let newer = #"{"schemaVersion":3,"knownDevices":[],"ignoredVolumeUUIDs":[]}"#
        try Data(newer.utf8).write(to: url)
        let store = DeviceStore(directory: folder)
        #expect(store.isReadOnly)
        #expect(throws: DeviceStoreError.newerVersion) { try store.ignore(uuid: "X") }
        #expect(try String(contentsOf: url, encoding: .utf8) == newer)
    }

    @Test("A card set up for a player this version doesn't know has no profile")
    func unknownPlayer() {
        let card = KnownDevice(volumeUUID: "U", name: "Unknown", playerID: "acme.unknown", firmwareID: "stock",
                               bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        #expect(card.profile(in: .builtIn) == nil)
    }

    @Test("The oldest manifest and song entry load, with nothing newer recorded")
    func oldestManifestLoads() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let manifest = try decoder.decode(SyncManifest.self,
                                          from: Data(#"{"formatVersion":1,"entries":{},"playlistFiles":{}}"#.utf8))
        #expect(manifest.playlistDigests == nil && manifest.albumCovers == nil)
        #expect(manifest.audiobooks == nil && manifest.podcasts == nil && manifest.photos == nil)
        let entryJSON = #"{"path":"Music/a.m4a","sourceSize":1,"cardSize":1,"syncedAt":0,"title":"A"}"#
        let entry = try JSONDecoder().decode(SyncManifest.Entry.self, from: Data(entryJSON.utf8))
        #expect(entry.conversion == nil)
        #expect(entry.embeddedCover == nil && entry.coverLeftOut == nil)
    }

    @Test("A manifest keeps sections it doesn't know, and refuses a newer format")
    func manifestVersions() throws {
        let folder = try tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let profile = DeviceProfile.q2Pod
        let url = folder.appending(path: SyncManifest.path(for: profile))
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)

        try Data(#"{"formatVersion":1,"entries":{},"playlistFiles":{},"videos":{"v1":{"path":"Videos/a.mp4"}}}"#.utf8)
            .write(to: url)
        let manifest = try SyncManifest.load(cardRoot: folder, profile: profile)
        #expect(manifest.unknownFields["videos"] != nil)
        let reencoded = try JSONDecoder().decode(SyncManifest.self, from: JSONEncoder().encode(manifest))
        #expect(reencoded.unknownFields == manifest.unknownFields)

        try Data(#"{"formatVersion":2,"entries":{},"playlistFiles":{}}"#.utf8).write(to: url)
        #expect(throws: ManifestError.newerVersion(".queuesync/manifest.json", drive: "card")) {
            try SyncManifest.load(cardRoot: folder, profile: profile)
        }
    }
}
