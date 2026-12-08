//
//  CustomPlayerTests.swift
//  QueueSyncCoreTests
//
//  The custom player wizard's core ("Custom player wizard", #12): drafts
//  from every starting point, safe copies, `players.json`, the change
//  list and locks, the merged catalog, and the words a wizard user sees.
//

import Foundation
import Testing
@testable import QueueSyncCore

struct CustomPlayerTests {

    /// The built-in players plus the sample custom ones.
    static let catalog = PlayerCatalog.withCustom(SamplePlayers.all)

    static func named(_ draft: CustomPlayerDraft) -> CustomPlayerDraft {
        var draft = draft
        draft.fullName = "My Walkman"
        draft.shortName = "Walkman"
        return draft
    }

    static func card(_ name: String, player: PlayerID) -> KnownDevice {
        KnownDevice(volumeUUID: UUID().uuidString, name: name, playerID: player, firmwareID: CustomPlayerDraft.firmwareID,
                    bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
    }

    static func temporaryFolder() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "CustomPlayerTests-\(UUID().uuidString)",
                                                         directoryHint: .isDirectory)
    }

    // MARK: Drafts

    @Test("Every starting point gives a player the checker accepts",
          arguments: CustomPlayerDraft.starts(in: catalog))
    func everyStartPasses(start: CustomPlayerDraft.Start) {
        var draft = Self.named(CustomPlayerDraft())
        draft.start(from: start, catalog: Self.catalog)
        #expect(draft.problems.isEmpty, "\(start.name): \(draft.problems)")
        #expect(draft.definition.profile(firmware: CustomPlayerDraft.firmwareID) != nil)
        #expect(draft.fullName == "My Walkman", "Starting from a player keeps the name typed")
    }

    @Test("Starting points: blank, each built-in firmware, each custom player but the one edited")
    func startingPoints() {
        let starts = CustomPlayerDraft.starts(in: Self.catalog, excluding: SamplePlayers.minimal.id)
        #expect(starts.first == .blank)
        #expect(starts.contains { $0.player == .shanlingQ2 && $0.firmware == .q2Stock })
        #expect(starts.contains { $0.player == .shanlingQ2 && $0.firmware == .q2Pod })
        #expect(starts.contains { $0.player == SamplePlayers.full.id })
        #expect(!starts.contains { $0.player == SamplePlayers.minimal.id })
    }

    @Test("Start From menus: no player is blank, a built-in player defaults to its first firmware")
    func startFromMenus() {
        let catalog = Self.catalog
        #expect(CustomPlayerDraft.start(player: nil, firmware: nil, in: catalog) == .blank)
        #expect(CustomPlayerDraft.start(player: PlayerID(rawValue: "no.such.player"), firmware: nil, in: catalog) == .blank)
        let q2 = catalog.definition(.shanlingQ2)!
        #expect(CustomPlayerDraft.start(player: .shanlingQ2, firmware: nil, in: catalog)
                == CustomPlayerDraft.start(copying: q2, firmware: q2.firmwares[0]))
        #expect(CustomPlayerDraft.start(player: .shanlingQ2, firmware: .q2Pod, in: catalog).firmware == .q2Pod)
        let custom = CustomPlayerDraft.start(player: SamplePlayers.full.id, firmware: nil, in: catalog)
        #expect(custom.name == SamplePlayers.full.identity.fullName)
    }

    @Test("Every player and firmware the Start From menus offer is a listed starting point")
    func startFromMenusMatchList() {
        let starts = CustomPlayerDraft.starts(in: Self.catalog)
        for player in Self.catalog.players {
            let firmwares: [FirmwareID?] = player.origin == .builtIn ? player.firmwares.map(\.id) : [nil]
            for firmware in firmwares {
                let start = CustomPlayerDraft.start(player: player.id, firmware: firmware, in: Self.catalog)
                #expect(starts.contains(start), "\(start.name)")
            }
        }
    }

    @Test("A built-in player with a single firmware is listed by firmware too",
          arguments: BuiltInPlayers.all)
    func singleFirmwareStart(player: PlayerDefinition) {
        var single = player
        single.firmwares = [player.firmwares[0]]
        let starts = CustomPlayerDraft.starts(in: PlayerCatalog(players: [single]))
        #expect(starts == [.blank, CustomPlayerDraft.start(copying: single, firmware: single.firmwares[0])])
        #expect(starts[1].name == "\(player.identity.fullName) · \(player.firmwares[0].name)")
    }

    @Test("Other or modified firmware: a safe copy of the first firmware, keeping the short name and icon",
          arguments: BuiltInPlayers.all)
    func otherFirmware(player: PlayerDefinition) {
        let draft = CustomPlayerDraft(otherFirmwareOf: player, catalog: .builtIn)
        #expect(!draft.isEditing)
        #expect(draft.id != player.id)
        #expect(draft.fullName == "\(player.identity.fullName) (Other firmware)")
        #expect(draft.shortName == player.identity.shortName)
        #expect(draft.symbolName == player.identity.symbolName)
        #expect(draft.startedFrom == CustomPlayerDraft.start(copying: player, firmware: player.firmwares[0]))
        #expect(draft.problems.isEmpty, "\(draft.problems)")
        let copy = draft.definition
        #expect(copy.origin == .custom)
        #expect(copy.recognition.usbSignatures.isEmpty)
        #expect(copy.firmwares.allSatisfy { $0.extensions.isEmpty })
        #expect(copy.storage.cardOnlyMusicScope == .musicFolder)
    }

    @Test("Based on: the player's own firmwares, then Rockbox, then Not sure", arguments: BuiltInPlayers.all)
    func basedOnChoices(player: PlayerDefinition) {
        let choices = CustomPlayerDraft.basedOnChoices(for: player, in: .builtIn)
        #expect(choices.map(\.label).prefix(player.firmwares.count) == ArraySlice(player.firmwares.map(\.name)))
        #expect(choices.first?.start == CustomPlayerDraft.start(copying: player, firmware: player.firmwares[0]))
        let listsRockbox = player.firmwares.contains { $0.id == .rockbox }
        #expect(choices.contains { $0.start.hardware == player.id } == !listsRockbox)
        #expect(choices.last?.start.musicOnly == true)
        #expect(Set(choices.map(\.id)).count == choices.count)
        for choice in choices {
            var draft = CustomPlayerDraft(otherFirmwareOf: player, catalog: .builtIn)
            draft.start(from: choice.start, catalog: .builtIn)
            #expect(draft.startedFrom == choice.start)
            #expect(draft.problems.isEmpty, "\(choice.label): \(draft.problems)")
            let copy = draft.definition
            #expect(copy.origin == .custom)
            #expect(copy.recognition.usbSignatures.isEmpty)
            #expect(copy.firmwares.allSatisfy { $0.extensions.isEmpty })
            #expect(copy.storage.cardOnlyMusicScope == .musicFolder)
        }
    }

    @Test("Based on Rockbox: Rockbox's rules on this player's storage, leaving alone what stock leaves alone")
    func basedOnRockbox() throws {
        let r1 = BuiltInPlayers.hibyR1
        let choice = try #require(CustomPlayerDraft.basedOnChoices(for: r1, in: .builtIn).first { $0.label == "Rockbox" })
        #expect(choice.start.hardware == r1.id)
        var draft = CustomPlayerDraft(otherFirmwareOf: r1, catalog: .builtIn)
        draft.start(from: choice.start, catalog: .builtIn)
        let copy = draft.definition

        var rockbox = CustomPlayerDraft(otherFirmwareOf: BuiltInPlayers.rockboxPlayer, catalog: .builtIn)
        rockbox.fullName = draft.fullName
        rockbox.shortName = draft.shortName
        let rules = rockbox.definition
        #expect(copy.baseFeatures.music == rules.baseFeatures.music)
        #expect(copy.baseFeatures.playlists == rules.baseFeatures.playlists)
        #expect(copy.firmwares[0].instructions == rules.firmwares[0].instructions)

        #expect(copy.storage.fileSystems == r1.storage.fileSystems)
        #expect(copy.storage.nameRules == r1.storage.nameRules)
        #expect(copy.identity.maker == r1.identity.maker)
        let stock = r1.firmwares[0].reservedItems
        let reserved = copy.firmwares[0].reservedItems
        let folders = Set([copy.baseFeatures.music?.folderName, copy.baseFeatures.playlists?.folderName,
                           copy.baseFeatures.audiobooks?.folderName, copy.baseFeatures.podcasts?.folderName]
            .compactMap { $0?.lowercased() })
        #expect(stock.reservedRootNames.filter { !folders.contains($0.lowercased()) }
            .isSubset(of: reserved.reservedRootNames))
        #expect(stock.reservedAnywhereNames.filter { !folders.contains($0.lowercased()) }
            .isSubset(of: reserved.reservedAnywhereNames))
        #expect(rules.firmwares[0].reservedItems.reservedRootNames.isSubset(of: reserved.reservedRootNames))
    }

    @Test("Based on Rockbox: the chosen firmware's folders win over names stock reserves")
    func basedOnRockboxFolderWins() throws {
        let y1 = BuiltInPlayers.innioasisY1
        let choice = try #require(CustomPlayerDraft.basedOnChoices(for: y1, in: .builtIn)
            .first { $0.start.hardware == y1.id })
        var draft = CustomPlayerDraft(otherFirmwareOf: y1, catalog: .builtIn)
        draft.start(from: choice.start, catalog: .builtIn)
        let copy = draft.definition
        let playlists = try #require(copy.baseFeatures.playlists?.folderName)
        #expect(!copy.firmwares[0].reservedItems.reservedRootNames.contains(playlists))
        #expect(draft.problems.isEmpty, "\(draft.problems)")
    }

    @Test("Not sure: music only, from the player's first firmware", arguments: BuiltInPlayers.all)
    func basedOnNotSure(player: PlayerDefinition) throws {
        let choice = try #require(CustomPlayerDraft.basedOnChoices(for: player, in: .builtIn).last)
        var draft = CustomPlayerDraft(otherFirmwareOf: player, catalog: .builtIn)
        draft.start(from: choice.start, catalog: .builtIn)
        let features = draft.definition.baseFeatures
        let stock = player.baseFeatures.patched(with: player.firmwares[0].features)
        #expect(features.music?.folderName == stock.music?.folderName)
        #expect(Set(features.music?.playableFormats ?? []) == Set(stock.music?.playableFormats ?? AudioFormat.all))
        #expect(features.playlists == nil)
        #expect(features.albumCovers == nil)
        #expect(features.audiobooks == nil)
        #expect(features.podcasts == nil)
        #expect(features.photos == nil)
        #expect(draft.definition.profile(firmware: CustomPlayerDraft.firmwareID)?.contentKinds == [.music])
    }

    @Test("A blank player: music only, exFAT and FAT32, 255-byte names, the standard free space")
    func blankDefaults() {
        let player = Self.named(CustomPlayerDraft()).definition
        #expect(player.origin == .custom)
        #expect(PlayerDefinitionChecker.isValidID(player.id, origin: .custom))
        #expect(player.storage.fileSystems == [.exFAT, .fat])
        #expect(player.storage.nameRules.maximumBytes == 255)
        #expect(player.storage.reservedFreeBytes == StorageFacts.defaultReservedFreeBytes)
        #expect(player.storage.stateFolderName == ".queuesync")
        let profile = player.profile(firmware: CustomPlayerDraft.firmwareID)!
        #expect(profile.contentKinds == [.music])
        #expect(profile.playlists == nil && profile.albumCovers == nil)
    }

    @Test("Every feature ticked on a blank player passes, with photos at twice the screen")
    func everyFeature() {
        var draft = Self.named(CustomPlayerDraft())
        draft.playlistsOn = true
        draft.albumCoversOn = true
        draft.audiobooksOn = true
        draft.podcastsOn = true
        draft.photosOn = true
        draft.screenWidth = 480
        draft.screenHeight = 360
        #expect(draft.problems.isEmpty, "\(draft.problems)")
        let profile = draft.definition.profile(firmware: CustomPlayerDraft.firmwareID)!
        #expect(Set(profile.contentKinds) == Set(ContentKind.allCases))
        #expect(profile.photos?.screenSize == PixelSize(width: 480, height: 360))
        #expect(profile.photos?.outputSize == PixelSize(width: 960, height: 720))
        #expect(profile.playlists?.format.fileExtension == "m3u8")
        #expect(profile.playlists?.loading == .direct)
    }

    @Test("Where the player looks for covers is saved, and read back when editing")
    func coverStyle() throws {
        var draft = Self.named(CustomPlayerDraft())
        draft.albumCoversOn = true
        #expect(draft.definition.baseFeatures.albumCovers?.style == .folderImage)
        draft.coverStyle = .embedded
        let player = draft.definition
        #expect(player.baseFeatures.albumCovers?.style == .embedded)
        #expect(player.profile(firmware: CustomPlayerDraft.firmwareID)?.albumCovers?.writesFolderImage == false)
        let editing = CustomPlayerDraft(editing: player)
        #expect(editing.coverStyle == .embedded)
    }

    @Test("Folder names are trimmed; a clash or an empty name is a problem in the wizard's words")
    func folderProblems() {
        var draft = Self.named(CustomPlayerDraft())
        draft.musicFolder = "  Songs "
        #expect(draft.definition.baseFeatures.music?.folderName == "Songs")
        draft.audiobooksOn = true
        draft.audiobookFolder = "songs"
        #expect(draft.problems == ["This player uses the folder “songs” for two things."])
        draft.audiobookFolder = ""
        #expect(draft.problems == ["A folder has no name."])
    }

    @Test("The playlist example line follows the path style and mount path")
    func playlistExample() {
        var draft = Self.named(CustomPlayerDraft())
        draft.playlistsOn = true
        #expect(draft.playlistExample == "../Music/Artist/Album/01 Song.mp3")
        draft.pathStyle = .absolute
        draft.mountPath = " /storage/sdcard1/ "
        #expect(draft.playlistExample == "/storage/sdcard1/Music/Artist/Album/01 Song.mp3")
        #expect(draft.definition.storage.mountPath == "/storage/sdcard1")
    }

    @Test("Built-in storage: no by default; yes adds a Built-in drive, each drive with its mount path")
    func builtInStorage() throws {
        var draft = Self.named(CustomPlayerDraft())
        #expect(!draft.hasBuiltInStorage)
        #expect(draft.definition.storage.drives.isEmpty)

        draft.hasBuiltInStorage = true
        var drives = draft.definition.storage.drives
        #expect(drives.map(\.role) == [.builtIn, .card])
        #expect(drives.allSatisfy { $0.mountPath == nil })
        #expect(draft.problems.isEmpty)

        draft.playlistsOn = true
        draft.pathStyle = .absolute
        draft.mountPath = "/storage/sdcard1/"
        #expect(!draft.problems.isEmpty, "Absolute paths need the built-in storage's mount path")
        draft.builtInMountPath = " /storage/internal "
        drives = draft.definition.storage.drives
        #expect(drives.map(\.mountPath) == ["/storage/internal", "/storage/sdcard1"])
        #expect(draft.problems.isEmpty)

        // Editing reads the answers back.
        let edited = CustomPlayerDraft(editing: draft.definition)
        #expect(edited.hasBuiltInStorage)
        #expect(edited.builtInMountPath == "/storage/internal")
        #expect(edited.mountPath == "/storage/sdcard1")

        // Turning it off goes back to one card.
        draft.hasBuiltInStorage = false
        #expect(draft.definition.storage.drives.isEmpty)
    }

    @Test("Built-in storage can be turned on, but not off, while a card uses the player")
    func builtInStorageLock() {
        var draft = CustomPlayerDraft(editing: SamplePlayers.minimal)
        let old = draft.definition
        draft.hasBuiltInStorage = true
        let on = CustomPlayerChanges(old: old, new: draft.definition)
        #expect(!on.isBuiltInStorageLocked)
        #expect(on.refusals.isEmpty)
        #expect(on.list.contains { $0.hasPrefix("Built-in storage turns on") })

        let withBuiltIn = draft.definition
        draft.hasBuiltInStorage = false
        let off = CustomPlayerChanges(old: withBuiltIn, new: draft.definition)
        #expect(off.isBuiltInStorageLocked)
        #expect(off.refusals.contains { $0.hasPrefix("Built-in storage can't be turned off") })
    }

    @Test("Instructions: the import step is kept only for imported playlists")
    func instructions() {
        var draft = Self.named(CustomPlayerDraft())
        draft.libraryScan = " Settings → Rescan "
        draft.playlistImport = "Playlists → Import"
        draft.playlistsOn = true
        #expect(draft.definition.firmwares[0].instructions.libraryScan == "Settings → Rescan")
        #expect(draft.definition.firmwares[0].instructions.playlistImport == nil)
        draft.playlistLoading = .imported
        #expect(draft.definition.firmwares[0].instructions.playlistImport == "Playlists → Import")
    }

    @Test("Editing keeps the player's ID, names and answers")
    func editing() {
        let draft = CustomPlayerDraft(editing: SamplePlayers.full)
        #expect(draft.isEditing)
        #expect(draft.definition == SamplePlayers.full.withWizardScope)
        #expect(draft.fullName == "Everything Player")
        #expect(draft.musicFolder == "Tunes")
        #expect(draft.pathStyle == .absolute && draft.mountPath == "/sdcard")
        #expect(draft.screenWidth == 320)
    }

    // MARK: Safe copies

    @Test("A copy of a built-in firmware is made safe",
          arguments: PlayerCatalog.builtIn.players.flatMap { player in player.firmwares.map { (player, $0) } })
    func safeCopy(source: PlayerDefinition, firmware: FirmwareDefinition) {
        var draft = Self.named(CustomPlayerDraft())
        draft.start(from: .init(player: source.id, firmware: firmware.id, name: ""), catalog: .builtIn)
        let copy = draft.definition
        #expect(copy.origin == .custom)
        #expect(copy.id != source.id)
        #expect(copy.recognition.usbSignatures.isEmpty)
        #expect(copy.recognition.connectSteps.isEmpty)
        #expect(copy.firmwares.count == 1)
        #expect(copy.firmwares[0].extensions.isEmpty)
        #expect(copy.firmwares[0].howToGetURL == nil)
        #expect(copy.storage.cardOnlyMusicScope == .musicFolder)
        #expect(copy.storage.stateFolderName == ".queuesync")
        #expect(copy.firmwares[0].reservedItems.appOwnedHiddenNames == [".queuesync"])
        // Never fewer things left alone than the source.
        #expect(firmware.reservedItems.reservedRootNames.isSubset(of: copy.firmwares[0].reservedItems.reservedRootNames))
        let features = source.baseFeatures.patched(with: firmware.features)
        let profile = copy.profile(firmware: CustomPlayerDraft.firmwareID)!
        #expect(profile.contentKinds == source.profile(firmware: firmware.id)!.contentKinds)
        #expect(profile.playlists?.folderName == features.playlists?.folderName)
        #expect(profile.extensions.isEmpty)
    }

    @Test("A copy of a custom player gets its own ID and looks for card-only music only in its folders")
    func customCopy() {
        var draft = Self.named(CustomPlayerDraft())
        draft.start(from: .init(player: SamplePlayers.full.id, firmware: "android", name: ""), catalog: Self.catalog)
        let copy = draft.definition
        #expect(copy.id != SamplePlayers.full.id)
        #expect(copy.storage.cardOnlyMusicScope == .musicFolder)
        #expect(copy.storage.stateFolderName == ".queuesync")
        #expect(copy.baseFeatures.music?.folderName == "Tunes")
    }

    // MARK: Store

    @Test("The store round-trips players, keeping fields a newer QueueSync wrote")
    func storeRoundTrip() throws {
        let folder = Self.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = CustomPlayerStore(directory: folder)
        try store.save(SamplePlayers.minimal)

        // A newer QueueSync adds fields to the file and to the player.
        var json = try JSONSerialization.jsonObject(with: Data(contentsOf: store.fileURL)) as! [String: Any]
        json["futureList"] = ["a"]
        var players = json["players"] as! [[String: Any]]
        players[0]["futureFact"] = 7
        json["players"] = players
        try JSONSerialization.data(withJSONObject: json).write(to: store.fileURL)

        let reloaded = CustomPlayerStore(directory: folder)
        #expect(reloaded.players.map(\.id) == [SamplePlayers.minimal.id])
        try reloaded.save(SamplePlayers.musicOnly)
        let text = try String(contentsOf: store.fileURL, encoding: .utf8)
        #expect(text.contains("futureList") && text.contains("futureFact"))
        let again = CustomPlayerStore(directory: folder)
        #expect(again.players.map(\.id) == [SamplePlayers.minimal.id, SamplePlayers.musicOnly.id])
        #expect(again.player(SamplePlayers.musicOnly.id) == SamplePlayers.musicOnly)
    }

    @Test("The store refuses a player with problems, or a built-in one")
    func storeRefusesBadPlayers() throws {
        let folder = Self.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = CustomPlayerStore(directory: folder)
        var bad = SamplePlayers.musicOnly
        bad.identity.fullName = " "
        #expect(throws: CustomPlayerStoreError.problems([.emptyName("player's name")])) { try store.save(bad) }
        #expect(throws: CustomPlayerStoreError.notCustom) { try store.save(BuiltInPlayers.shanlingQ2) }
        #expect(store.players.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.fileURL.path))
    }

    @Test("The store refuses to delete a player a saved card uses")
    func storeRefusesDeletingUsedPlayer() throws {
        let folder = Self.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = CustomPlayerStore(directory: folder)
        try store.save(SamplePlayers.minimal)
        let cards = [Self.card("WALKMAN", player: SamplePlayers.minimal.id), Self.card("Q2", player: .shanlingQ2)]
        #expect(throws: CustomPlayerStoreError.inUse(["WALKMAN"])) {
            try store.delete(SamplePlayers.minimal.id, cards: cards)
        }
        #expect(store.players.count == 1)
        try store.delete(SamplePlayers.minimal.id, cards: Array(cards.dropFirst()))
        #expect(CustomPlayerStore(directory: folder).players.isEmpty)
    }

    @Test("A file from a newer QueueSync is read but never written")
    func storeNewerFile() throws {
        let folder = Self.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"{"schemaVersion": 99, "players": []}"#.utf8).write(to: folder.appending(path: "players.json"))
        let store = CustomPlayerStore(directory: folder)
        #expect(store.isReadOnly)
        #expect(throws: CustomPlayerStoreError.newerVersion) { try store.save(SamplePlayers.minimal) }
    }

    // MARK: Catalog

    @Test("The catalog lists built-in players, then custom ones, leaving out unsafe or clashing ones")
    func catalogMerge() {
        var bad = SamplePlayers.musicOnly
        bad.id = "custom.11111111-2222-3333-4444-555555555555"
        bad.firmwares[0].extensions = [.firmwareInstall]
        var pretender = BuiltInPlayers.shanlingQ2
        pretender.origin = .custom
        var builtInOrigin = SamplePlayers.minimal
        builtInOrigin.origin = .builtIn
        let catalog = PlayerCatalog.withCustom(SamplePlayers.all + [bad, pretender, builtInOrigin, SamplePlayers.minimal])
        #expect(catalog.players.map(\.id) == BuiltInPlayers.all.map(\.id) + SamplePlayers.all.map(\.id))
        #expect(catalog.customPlayers.map(\.id) == SamplePlayers.all.map(\.id))
        #expect(catalog.definition(.shanlingQ2)?.origin == .builtIn)
        #expect(catalog.profile(player: SamplePlayers.full.id, firmware: "android") == SamplePlayers.fullProfile)
    }

    // MARK: Changes and locks

    @Test("The change list says what turns on and off, and how playlists change")
    func changeList() {
        var draft = CustomPlayerDraft(editing: SamplePlayers.minimal)
        let old = draft.definition
        #expect(CustomPlayerChanges(old: old, new: draft.definition).list.isEmpty)

        draft.audiobooksOn = true
        draft.albumCoversOn = true
        draft.pathStyle = .absolute
        draft.lineEnding = .crlf
        draft.playlistLoading = .imported
        let lines = CustomPlayerChanges(old: old, new: draft.definition).list
        #expect(lines == [
            "Audiobooks turn on: they sync to the “Audiobooks” folder.",
            "Every playlist is written again, with new song paths and with new line endings.",
            "You import playlists on the player after a sync that changes them.",
            "Album covers turn on: QueueSync writes a cover in each album folder.",
        ])

        let off = CustomPlayerChanges(old: SamplePlayers.full, new: SamplePlayers.musicOnly).list
        #expect(off.contains("Photos turn off: QueueSync stops syncing them, and those already on the card stay there."))
        #expect(off.contains("Playlists turn off: QueueSync stops writing them, and those already on the card stay there."))
        #expect(off.contains("Music moves from the “Tunes” folder to “Music”."))
    }

    @Test("A new screen size changes the size of photos synced from now on")
    func photoSizeChange() {
        var draft = CustomPlayerDraft(editing: SamplePlayers.full)
        let old = draft.definition
        draft.screenWidth = 400
        #expect(CustomPlayerChanges(old: old, new: draft.definition).list
                == ["Photos synced from now on fit 800 × 480 pixels; photos already on the card stay as they are."])
    }

    @Test("While a card uses the player, folders and the playlist file type are locked")
    func locks() {
        var draft = CustomPlayerDraft(editing: SamplePlayers.full)
        let old = draft.definition
        let changes = CustomPlayerChanges(old: old, new: old)
        #expect(ContentKind.allCases.allSatisfy(changes.isFolderLocked))
        #expect(changes.isPlaylistFolderLocked && changes.isPlaylistTypeLocked)
        #expect(changes.refusals.isEmpty)
        #expect(!CustomPlayerChanges(old: SamplePlayers.musicOnly, new: old).isFolderLocked(.photos))

        draft.musicFolder = "Songs"
        draft.playlistFolder = "Lists2"
        draft.playlistType = "m3u"
        draft.photosOn = false
        let refusals = CustomPlayerChanges(old: old, new: draft.definition).refusals
        #expect(refusals.count == 3)
        #expect(refusals[0].hasPrefix("The music folder can't be renamed from “Tunes”"))
        #expect(refusals.contains { $0.hasPrefix("The playlist file type can't change from .m3u8") })
    }

    // MARK: Wording

    @Test("A wizard user never sees “firmware” or another player's name")
    func wording() {
        let problems: [PlayerDefinitionProblem] = [
            .missingMusic("standard"), .folderClash("A", "standard"), .folderReserved("A", "standard"),
            .stateFolderNotOwned("standard"), .badPlaylistLimit("standard"), .badCoverFileName("x", "standard"),
            .badLimit("albums", "standard"), .badMissingKindReason("photos", "standard"), .badHowToGetURL("standard"),
            .badFirmwareSource("standard"), .badMountPath("x"), .badFolderName(""), .noPlayableFormats("standard"),
            .sharedKnownFile("standard"), .badFirmwareUpdateBattery("standard"),
        ]
        for problem in problems {
            let text = problem.message(forCustomPlayer: true)
            #expect(!text.localizedCaseInsensitiveContains("firmware"), "\(text)")
            #expect(problem.message(forCustomPlayer: false) == problem.description)
        }
        var draft = Self.named(CustomPlayerDraft())
        draft.start(from: .init(player: .shanlingQ2, firmware: .q2Pod, name: ""), catalog: .builtIn)
        let words = CustomPlayerChanges(old: SamplePlayers.full, new: draft.definition)
        for line in words.list + words.refusals {
            #expect(!line.contains("Q2") && !line.contains("Shanling"), "\(line)")
        }
    }
}

private extension PlayerDefinition {
    /// The player as the wizard saves it: card-only music only in its folders.
    var withWizardScope: PlayerDefinition {
        var player = self
        player.storage.cardOnlyMusicScope = .musicFolder
        return player
    }
}
