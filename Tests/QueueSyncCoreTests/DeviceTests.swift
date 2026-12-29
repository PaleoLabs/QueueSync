//
//  DeviceTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Unit tests for device profiles, the reserved-items list, volume
//  eligibility (which disks may ever be a Q2) and the device store.
//
//  SAFETY
//  Uses only in-memory values and temporary folders. No real volumes are
//  touched; `VolumeInfo` values are built by hand.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Reserved items")
struct ReservedItemTests {

    /// Every profile must protect the same core items, so test them all.
    static let profiles: [DeviceProfile] = [.q2Pod, .stock]

    @Test("Firmware and app items from the docs are reserved", arguments: profiles)
    func documentedItems(profile: DeviceProfile) {
        let rules = profile.reservedItems
        let reserved = [
            "update.tar", "update.tar.part", "Q2Pod", "Q2Pod/boot/boot-logo.jpg",
            ".rockbox", ".rockbox/config.cfg", ".sldp", ".coverflow/pl_1_abc.jpg",
            "EQ", "EQ/preset.txt", "Podcasts/Show/ep1.mp3", "Audiobooks/Book.m4b",
            "Photos", "Books/a.epub", "Videos/clip.mp4", "Radio/favourites.m3u",
            "lockscreenimage/1.jpg", ".q2/apps/x.tag", ".spotify/cache/credentials.json",
            ".tidal/1.flac", ".ratings.tsv", ".scrobbler.log", "battery-log.txt",
            "q2-librespot-1.0.zip", "Music/q2-librespot.bin",
            // macOS metadata, at any depth.
            "._Song.mp3", "Music/A/._01 Song.mp3", ".DS_Store", "Music/.DS_Store",
            ".Spotlight-V100", ".fseventsd", ".Trashes",
            // Q2 Pod folder markers, at any depth.
            "Music/Live/database.ignore", "Music/Live/.database.unignore",
            // Windows leftovers.
            "System Volume Information", "$RECYCLE.BIN/x",
        ]
        for path in reserved {
            #expect(rules.isReserved(relativePath: path), "\(path) should be reserved")
        }
    }

    @Test("Matching ignores case, as FAT/exFAT do", arguments: profiles)
    func caseInsensitive(profile: DeviceProfile) {
        let rules = profile.reservedItems
        #expect(rules.isReserved(relativePath: "PODCASTS/x.mp3"))
        #expect(rules.isReserved(relativePath: "Update.TAR"))
        #expect(rules.isReserved(relativePath: "Music/DATABASE.IGNORE"))
    }

    @Test("Ordinary music and the app's own state folder are not reserved", arguments: profiles)
    func notReserved(profile: DeviceProfile) {
        let rules = profile.reservedItems
        #expect(!rules.isReserved(relativePath: "Music/Adele/25/01 Hello.m4a"))
        #expect(!rules.isReserved(relativePath: "Old Rips/song.mp3"))
        #expect(!rules.isReserved(relativePath: ".queuesync/manifest.json"))
        #expect(!rules.isReserved(relativePath: "_explaylist_data/Road Trip.m3u"))
        #expect(!rules.isReserved(components: []))
    }

    @Test("Root-only names are only reserved at the root", arguments: profiles)
    func rootOnly(profile: DeviceProfile) {
        // An album called "Photos" by some artist is ordinary music.
        #expect(!profile.reservedItems.isReserved(relativePath: "Music/Artist/Photos/01.mp3"))
    }

    @Test("The app's state folder name is only allowed at the root", arguments: profiles)
    func ownFolderOnlyAtRoot(profile: DeviceProfile) {
        #expect(profile.reservedItems.isReserved(relativePath: "Music/.queuesync/x"))
    }

    @Test("Profiles keep firmware details", arguments: profiles)
    func profileBasics(profile: DeviceProfile) {
        #expect(profile.musicFolderName == "Music")
        #expect(profile.playlists?.folderName == "_explaylist_data")
        #expect(profile.playlists?.maximumCount == 100)
        #expect(profile.playlists?.maximumNameBytes == 63)
        #expect(!profile.libraryScanStep.isEmpty)
        #expect(!profile.playlistImportStep.isEmpty)
        #expect(PlayerCatalog.builtIn.profile(player: profile.playerID, firmware: profile.firmwareID) == profile)
    }

    @Test("After-sync steps include only what applies", arguments: profiles)
    func postSyncSteps(profile: DeviceProfile) {
        let usb = CardConnection.player(.shanlingQ2)
        let basic = profile.postSyncSteps(connection: usb, includePlaylists: false, includeCovers: false)
        #expect(basic == [usb.ejectStep(playerName: "Q2"), profile.libraryScanStep])

        let all = profile.postSyncSteps(connection: usb, includePlaylists: true, includeCovers: true)
        #expect(all == basic + [profile.playlistImportStep] + profile.coverRefreshSteps)
    }

    @Test("\"Don't show these steps again\" hides the eject and library steps on every player, never the playlist and cover steps (#290)")
    func hidesEverydaySteps() {
        for profile in PlayerCatalog.builtIn.players.flatMap({ player in
            player.firmwares.compactMap { PlayerCatalog.builtIn.profile(player: player.id, firmware: $0.id) }
        }) {
            for songs in [true, false] {
                let basic = profile.postSyncSteps(connection: .otherDrive, includePlaylists: false, includeCovers: false,
                                                  includeSongs: songs)
                #expect(!basic.isEmpty, "The checkbox always has a step to hide")
                #expect(profile.postSyncSteps(connection: .otherDrive, includePlaylists: false, includeCovers: false,
                                              includeSongs: songs, hidesEveryday: true).isEmpty)
                let needed = (profile.importsPlaylists ? [profile.playlistImportStep] : []) + profile.coverRefreshSteps
                #expect(profile.postSyncSteps(connection: .otherDrive, includePlaylists: true, includeCovers: true,
                                              includeSongs: songs, hidesEveryday: true) == needed)
                #expect(profile.postSyncSteps(connection: .otherDrive, includePlaylists: true, includeCovers: true,
                                              includeSongs: songs) == basic + needed)
            }
        }
    }

    @Test("\"If new music doesn't appear\" shows only after songs changed; other steps always do")
    func scanStepNeedsSongs() throws {
        for profile in PlayerCatalog.builtIn.players.flatMap({ player in
            player.firmwares.compactMap { PlayerCatalog.builtIn.profile(player: player.id, firmware: $0.id) }
        }) {
            let steps = profile.postSyncSteps(connection: .otherDrive, includePlaylists: false, includeCovers: false,
                                              includeSongs: false)
            #expect(steps.contains(profile.libraryScanStep)
                    == !(profile.libraryScanStep.isEmpty || profile.libraryScanStep.hasPrefix("If new music")))
            // The first step already says to eject, unplug or put the card back.
            for repeated in ["Eject", "Unplug", "Put the card back"] {
                #expect(!profile.libraryScanStep.hasPrefix(repeated), "\(profile.playerShortName)")
            }
        }
    }

    @Test("A card in a reader goes back in the Q2")
    func ejectStep() {
        let usb = CardConnection.player(.shanlingQ2)
        #expect(CardConnection.otherDrive.ejectStep(playerName: "Q2") == "Eject the card and put it back in your Q2.")
        #expect(usb.ejectStep(playerName: "Q2") == "Eject, then unplug the Q2 from your Mac.")
        #expect(CardConnection.unknown.ejectStep(playerName: "Q2") == usb.ejectStep(playerName: "Q2"))
    }

    @Test("While syncing, a card in a reader stays in; a player stays connected")
    func syncingWarning() {
        let usb = CardConnection.player(.hibyR1)
        #expect(CardConnection.otherDrive.syncingWarning(playerName: "R1") == "Don't remove the card while syncing.")
        #expect(usb.syncingWarning(playerName: "R1") == "Don't disconnect the R1 while syncing.")
        #expect(CardConnection.unknown.syncingWarning(playerName: "R1") == usb.syncingWarning(playerName: "R1"))
    }

    @Test("After ejecting, only a card in a reader is taken out")
    func ejectedMessage() {
        let usb = CardConnection.player(.shanlingQ2)
        #expect(CardConnection.otherDrive.ejectedMessage(playerName: "Q2").contains("take the card out"))
        #expect(usb.ejectedMessage(playerName: "Q2") == "You can unplug your Q2 now.")
        #expect(CardConnection.unknown.ejectedMessage(playerName: "Q2") == usb.ejectedMessage(playerName: "Q2"))
    }
}

/// A fake card in a file system `profile`'s player reads: exFAT, or FAT32
/// for a player that only reads FAT.
func makeVolume(uuid: String, readableBy profile: DeviceProfile) -> VolumeInfo {
    makeVolume(uuid: uuid, format: profile.fileSystems.contains(.exFAT) ? "ExFAT" : "MS-DOS (FAT32)")
}

/// Builds a fake volume description with safe defaults (a removable exFAT card).
func makeVolume(
    removable: Bool = true, ejectable: Bool = true, internalDisk: Bool = false,
    root: Bool = false, uuid: String? = "1234-ABCD", format: String? = "ExFAT",
    readOnly: Bool = false
) -> VolumeInfo {
    VolumeInfo(url: URL(filePath: "/Volumes/TEST"), uuid: uuid, name: "TEST",
               isRemovable: removable, isEjectable: ejectable, isInternal: internalDisk,
               isRootFileSystem: root, formatDescription: format,
               totalCapacity: 256_000_000_000, availableCapacity: 255_000_000_000,
               isReadOnly: readOnly)
}

@Suite("Volume eligibility")
struct VolumeEligibilityTests {

    @Test("An external exFAT card is eligible")
    func externalCard() {
        #expect(VolumeEligibility.isEligible(makeVolume()))
        #expect(VolumeEligibility.isEligible(makeVolume(format: "MS-DOS (FAT32)")))
    }

    @Test("A card in the Mac's built-in SD slot is eligible")
    func builtInSlot() {
        #expect(VolumeEligibility.isEligible(makeVolume(internalDisk: true)))
    }

    @Test("The startup disk is never eligible")
    func startupDisk() {
        #expect(VolumeEligibility.problem(with: makeVolume(root: true)) == .startupDisk)
    }

    @Test("Internal fixed disks are refused")
    func internalFixed() {
        let volume = makeVolume(removable: false, ejectable: false, internalDisk: true, format: "APFS")
        #expect(VolumeEligibility.problem(with: volume) == .internalFixedDisk)
    }

    @Test("Non-removable external disks are refused")
    func notRemovable() {
        #expect(VolumeEligibility.problem(with: makeVolume(removable: false, ejectable: false)) == .notRemovable)
    }

    @Test("Volumes without a UUID are refused")
    func noUUID() {
        #expect(VolumeEligibility.problem(with: makeVolume(uuid: nil)) == .noUUID)
    }

    @Test("Free space uses the larger known figure (exFAT reports 0 for 'important usage')")
    func freeSpace() {
        #expect(VolumeInfo.bestAvailableCapacity(importantUsage: 0, plain: 255_000_000_000) == 255_000_000_000)
        #expect(VolumeInfo.bestAvailableCapacity(importantUsage: 9_000, plain: 5_000) == 9_000)
        #expect(VolumeInfo.bestAvailableCapacity(importantUsage: nil, plain: 42) == 42)
        #expect(VolumeInfo.bestAvailableCapacity(importantUsage: nil, plain: nil) == nil)
    }

    @Test("The format is the player's question, not a safety rule")
    func wrongFormat() {
        // Safe to use (removable, has a UUID), whatever its format…
        #expect(VolumeEligibility.isEligible(makeVolume(format: "APFS")))
        // …but the Q2 reads only exFAT and FAT, so it's not offered for it.
        let q2 = DeviceProfile.q2Pod
        #expect(q2.formatProblem(with: makeVolume(format: "APFS"))
                == "This disk is formatted as APFS. The Q2 needs exFAT or FAT32.")
        #expect(q2.formatProblem(with: makeVolume(format: nil)) != nil)
        #expect(q2.reads(makeVolume(format: "ExFAT")))
        #expect(q2.reads(makeVolume(format: "MS-DOS (FAT32)")))
        // No known player reads APFS yet, so the drive isn't listed at all.
        #expect(!PlayerCatalog.builtIn.anyPlayerReads(makeVolume(format: "APFS")))
        #expect(PlayerCatalog.builtIn.anyPlayerReads(makeVolume(format: "ExFAT")))
    }

    @Test("An NTFS card is offered only to say a Mac can't write it (#110)")
    func ntfsCard() {
        let ntfs = "Windows NT File System (NTFS)"
        #expect(makeVolume(format: ntfs).isNTFS)
        #expect(!makeVolume(format: "ExFAT").isNTFS)
        #expect(!makeVolume(format: "MS-DOS (FAT32)").isNTFS)
        #expect(!FileSystemKind.fat.matches(formatDescription: ntfs))
        #expect(!FileSystemKind.exFAT.matches(formatDescription: ntfs))

        // No player reads it, but a removable NTFS card is still offered…
        let catalog = PlayerCatalog.builtIn
        #expect(!catalog.anyPlayerReads(makeVolume(format: ntfs, readOnly: true)))
        #expect(catalog.isWorthOffering(makeVolume(format: ntfs, readOnly: true)))
        // …an NTFS external disk (ejectable, not removable media) isn't,
        // and neither is another format no player reads.
        #expect(!catalog.isWorthOffering(makeVolume(removable: false, format: ntfs, readOnly: true)))
        #expect(!catalog.isWorthOffering(makeVolume(format: "APFS")))
        #expect(catalog.isWorthOffering(makeVolume(format: "ExFAT")))

        // The setup sheet says why, and blocks it.
        #expect(DeviceProfile.q2Pod.formatProblem(with: makeVolume(format: ntfs, readOnly: true))
                == "This disk is formatted as NTFS, a Windows format. A Mac can read NTFS but can't write to it, so QueueSync can't sync to it. The Q2 needs exFAT or FAT32.")
        // The format is the problem, not "read-only".
        #expect(DeviceProfile.q2Pod.writeProblem(with: makeVolume(format: ntfs, readOnly: true)) == nil)
    }

    @Test("A read-only card in the right format can't be synced (#110)")
    func readOnlyCard() {
        let q2 = DeviceProfile.q2Pod
        let locked = makeVolume(readOnly: true)
        #expect(q2.formatProblem(with: locked) == nil)
        #expect(q2.writeProblem(with: locked) == DeviceProfile.readOnlyProblem)
        #expect(DeviceProfile.readOnlyProblem.contains("lock switch"))
        #expect(!DeviceProfile.readOnlyProblem.lowercased().contains("erase"))
        #expect(q2.writeProblem(with: makeVolume()) == nil)
        // Still safe to use: read-only isn't a safety rule.
        #expect(VolumeEligibility.isEligible(locked))
    }
}

@Suite("Device store")
struct DeviceStoreTests {

    @Test("Forgetting the last card of the chosen player clears the Connect page's choice; anything else keeps it")
    func chosenPlayerAfterForgetting() {
        let q2 = KnownDevice(volumeUUID: "A", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                             bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: true)
        let none: [KnownDevice] = []
        // The chosen player's last card is gone.
        #expect(none.chosenPlayer(.shanlingQ2, afterForgetting: [.shanlingQ2]) == nil)
        // Another of its cards is still saved.
        #expect([q2].chosenPlayer(.shanlingQ2, afterForgetting: [.shanlingQ2]) == .shanlingQ2)
        // Another player was forgotten.
        #expect(none.chosenPlayer(.shanlingQ2, afterForgetting: [.hibyR1]) == .shanlingQ2)
        // Nothing was chosen.
        #expect(none.chosenPlayer(nil, afterForgetting: [.shanlingQ2]) == nil)
    }

    @Test("Remembered cards: one row per card, a player's drives together; forgetting them all at once")
    func rememberedCards() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let group = UUID()
        func card(_ uuid: String, _ name: String, group: UUID? = nil) -> KnownDevice {
            var device = KnownDevice(volumeUUID: uuid, name: name, playerID: .shanlingQ2, firmwareID: .q2Pod,
                                     bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: true)
            device.playerGroupID = group
            return device
        }
        let store = DeviceStore(directory: folder)
        try store.upsert(card("A", "Q2"))
        try store.upsert(card("B", "INTERNAL", group: group))
        try store.upsert(card("C", "CARD", group: group))

        let rows = store.knownDevices.rememberedCards(in: .builtIn)
        #expect(rows.map(\.name) == ["Q2", "INTERNAL"])
        #expect(rows[1].volumeUUIDs == ["B", "C"])

        try store.forget(uuids: rows[1].volumeUUIDs)
        #expect(DeviceStore(directory: folder).knownDevices.map(\.volumeUUID) == ["A"])
    }

    @Test("Devices persist across store instances, and forgetting works")
    func persistence() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let device = KnownDevice(volumeUUID: "UUID-1", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data([1, 2, 3]), addedDate: .now,
                                 hasCompletedFirstSync: false)
        try DeviceStore(directory: folder).upsert(device)

        let reloaded = DeviceStore(directory: folder)
        #expect(reloaded.device(withUUID: "UUID-1")?.playerID == .shanlingQ2)
        #expect(reloaded.device(withUUID: "UUID-1")?.firmwareID == .q2Pod)
        #expect(reloaded.device(withUUID: "OTHER") == nil, "A different drive must never match")

        try reloaded.forget(uuid: "UUID-1")
        #expect(DeviceStore(directory: folder).knownDevices.isEmpty)
    }

    @Test("A renamed card's new name is saved, keeping its identity and settings")
    func renamedCard() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        var device = KnownDevice(volumeUUID: "UUID-1", name: "NO NAME", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data([1, 2, 3]), addedDate: .now,
                                 hasCompletedFirstSync: true)
        let changed = device.followVolumeName("MY Q2")
        #expect(changed)
        try DeviceStore(directory: folder).upsert(device)

        let reloaded = DeviceStore(directory: folder).device(withUUID: "UUID-1")
        #expect(reloaded?.volumeName == "MY Q2")
        #expect(reloaded?.hasCompletedFirstSync == true)
        #expect(reloaded?.bookmarkData == Data([1, 2, 3]))
    }

    @Test("Allow Access… on a known card replaces only its access, keeping its settings (#20)")
    func regrantKeepsSettings() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let added = Date(timeIntervalSince1970: 1_700_000_000)
        var device = KnownDevice(volumeUUID: "UUID-1", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data([1, 2, 3]), addedDate: added,
                                 hasCompletedFirstSync: true)
        var selection = SyncSelection(isEnabled: true)
        selection.albumIDs = ["ALBUM-1"]
        device.selection = selection
        device.audiobooks = AudiobookSelection(isEnabled: true, includesAll: true)
        device.autoSync = .off
        device.albumCovers = false
        device.importOnlyChangedPlaylists = true
        device.extensions.firmwareUpdateCheck.installedVersion = "1.9.5"
        try DeviceStore(directory: folder).upsert(device)

        let store = DeviceStore(directory: folder)
        let saved = try store.rememberAccess(uuid: "UUID-1", name: "MY Q2", playerID: .shanlingQ2,
                                             firmwareID: .q2Pod, bookmarkData: Data([9, 9]))
        #expect(saved.bookmarkData == Data([9, 9]))

        let reloaded = try #require(DeviceStore(directory: folder).device(withUUID: "UUID-1"))
        #expect(reloaded.bookmarkData == Data([9, 9]))
        #expect(reloaded.volumeName == "MY Q2")
        #expect(reloaded.addedDate == added)
        #expect(reloaded.hasCompletedFirstSync)
        #expect(reloaded.selection?.albumIDs == ["ALBUM-1"])
        #expect(reloaded.audiobooks?.isEnabled == true)
        #expect(reloaded.autoSync == .off)
        #expect(reloaded.albumCovers == false)
        #expect(reloaded.importOnlyChangedPlaylists == true)
        #expect(reloaded.extensions.firmwareUpdateCheck.installedVersion == "1.9.5")
    }

    @Test("The stock-firmware question is on by default, and turning it off is saved (#44)")
    func stockFirmwareQuestion() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        var device = KnownDevice(volumeUUID: "UUID-1", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        #expect(device.asksForStockFirmware)
        try DeviceStore(directory: folder).upsert(device)
        #expect(try #require(DeviceStore(directory: folder).device(withUUID: "UUID-1")).asksForStockFirmware)

        device.asksForStockFirmware = false
        try DeviceStore(directory: folder).upsert(device)
        #expect(try #require(DeviceStore(directory: folder).device(withUUID: "UUID-1")).asksForStockFirmware == false)
    }

    @Test("A device saved before the stock-firmware question existed still loads, asking (#44)")
    func olderDeviceAsksForStockFirmware() throws {
        let old = #"{"volumeUUID":"UUID-1","name":"Q2","firmware":"q2Pod","bookmarkData":"AQID","addedDate":0,"hasCompletedFirstSync":true}"#
        let device = try JSONDecoder().decode(KnownDevice.self, from: Data(old.utf8))
        #expect(device.extensions.firmwareInstall.stockQuestionOff == nil)
        #expect(device.asksForStockFirmware)
    }

    @Test("Granting access to a new card creates a fresh record")
    func firstGrantCreatesRecord() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let store = DeviceStore(directory: folder)
        try store.rememberAccess(uuid: "UUID-2", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Stock,
                                 bookmarkData: Data([4]))

        let reloaded = try #require(DeviceStore(directory: folder).device(withUUID: "UUID-2"))
        #expect(reloaded.playerID == .shanlingQ2)
        #expect(reloaded.firmwareID == .q2Stock)
        #expect(reloaded.bookmarkData == Data([4]))
        #expect(!reloaded.hasCompletedFirstSync)
        #expect(reloaded.selection == nil)
    }

    @Test("A known card set up for another player starts over")
    func grantForAnotherPlayerStartsOver() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        var device = KnownDevice(volumeUUID: "UUID-3", name: "CARD", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data([1]), addedDate: .now, hasCompletedFirstSync: true)
        device.autoSync = .off
        try DeviceStore(directory: folder).upsert(device)

        let store = DeviceStore(directory: folder)
        try store.rememberAccess(uuid: "UUID-3", name: "CARD", playerID: .hibyR1, firmwareID: .r1Stock,
                                 bookmarkData: Data([2]))

        let reloaded = try #require(DeviceStore(directory: folder).device(withUUID: "UUID-3"))
        #expect(reloaded.playerID == .hibyR1)
        #expect(!reloaded.hasCompletedFirstSync)
        #expect(reloaded.autoSync == nil)
    }

    @Test("An unchanged or blank volume name leaves the saved name alone",
          arguments: ["Q2", "", "   "])
    func nameNotFollowed(volumeName: String) {
        var device = KnownDevice(volumeUUID: "UUID-1", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                 bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        let changed = device.followVolumeName(volumeName)
        #expect(!changed)
        #expect(device.volumeName == "Q2")
    }

    @Test("Ignored drives are remembered; confirming one un-ignores it")
    func ignoring() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let store = DeviceStore(directory: folder)
        try store.ignore(uuid: "BACKUP-DRIVE")
        #expect(DeviceStore(directory: folder).isIgnored(uuid: "BACKUP-DRIVE"))

        try store.upsert(KnownDevice(volumeUUID: "BACKUP-DRIVE", name: "X", playerID: .shanlingQ2, firmwareID: .q2Stock,
                                     bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false))
        #expect(!store.isIgnored(uuid: "BACKUP-DRIVE"))
    }

    @Test("A corrupt file is treated as empty, not a crash")
    func corruptFile() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("{oops".utf8).write(to: folder.appending(path: "devices.json"))
        #expect(DeviceStore(directory: folder).knownDevices.isEmpty)
    }
}
