//
//  PlaylistPlacementTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Playlist placement and path options (#163): playlists at the top of the
//  card, paths from the card root, backslashes, drive letters and the BOM,
//  in the engine, the path guard, the checker and the custom player wizard.
//  The sample player `SamplePlayers.atTop` also runs every sync test.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Playlist placement and paths (#163)")
struct PlaylistPlacementTests {

    static let atTopProfile = SamplePlayers.atTop.profile(firmware: "android")!

    // MARK: Paths

    @Test("An empty mount point measures from the top of the card")
    func cardRootPaths() {
        let song = "Music/A/01 X.mp3"
        #expect(PlaylistWriter.devicePath(for: song, style: .absoluteDevicePath(mountPoint: ""), playlistFolder: "Lists")
                == "/Music/A/01 X.mp3")
        #expect(PlaylistWriter.devicePath(for: song, style: .absoluteDevicePath(mountPoint: "/"), playlistFolder: "Lists")
                == "/Music/A/01 X.mp3", "A mount point of / doesn't double the slash")
    }

    @Test("Backslashes apply to every style; drive letters always have them")
    func backslashes() {
        let song = "Music/A/01 X.mp3"
        #expect(PlaylistWriter.devicePath(for: song, style: .relative, playlistFolder: "Lists", usesBackslashes: true)
                == #"..\Music\A\01 X.mp3"#)
        #expect(PlaylistWriter.devicePath(for: song, style: .absoluteDevicePath(mountPoint: ""), playlistFolder: "",
                                          usesBackslashes: true) == #"\Music\A\01 X.mp3"#)
        #expect(PlaylistWriter.devicePath(for: song, style: .absoluteDevicePath(mountPoint: "/sdcard"),
                                          playlistFolder: "", usesBackslashes: true) == #"\sdcard\Music\A\01 X.mp3"#)
        #expect(PlaylistWriter.devicePath(for: song, style: .windowsDrive(letter: "D"), playlistFolder: "",
                                          usesBackslashes: false) == #"D:\Music\A\01 X.mp3"#)
    }

    @Test("A relative path from the top of the card starts at the music folder")
    func relativeFromTop() {
        #expect(PlaylistWriter.devicePath(for: "Music/A/01 X.mp3", style: .relative, playlistFolder: "")
                == "Music/A/01 X.mp3")
    }

    @Test("A playlist at the top of the card: its path, BOM, CRLF and backslashes")
    func renderAtTop() {
        let profile = Self.atTopProfile
        let feature = profile.playlists!
        let playlist = makePlaylist("p", "Road Trip", ["a"])
        #expect(PlaylistWriter.preferredPath(for: playlist, feature: feature) == "Road Trip.m3u")
        #expect(PlaylistWriter.variant(of: "Road Trip.m3u", number: 2, feature: feature) == "Road Trip (2).m3u")
        let entry = SyncManifest.Entry(path: "Music/A/B/01 One.m4a", sourceSize: 1, sourceModified: nil, cardSize: 1,
                                       syncedAt: .now, title: "One", artist: "A", album: "B")
        let rendered = PlaylistWriter.render(playlist, entries: ["a": entry], tracks: [:], profile: profile)
        #expect(Array(rendered.data.prefix(3)) == [0xEF, 0xBB, 0xBF])
        let text = String(decoding: rendered.data.dropFirst(3), as: UTF8.self)
        #expect(text.hasPrefix("#EXTM3U\r\n"))
        #expect(text.contains(#"\Music\A\B\01 One.m4a"# + "\r\n"))
    }

    // MARK: Card

    @Test("Files at the top of the card come from a whole-card scan by an empty folder name")
    func scanTop() {
        let files: [String: CardFile] = [
            "mix.m3u": CardFile(path: "Mix.m3u", size: 1),
            "music/a/01.mp3": CardFile(path: "Music/A/01.mp3", size: 1),
        ]
        #expect(Array(CardScanner.files(in: "", from: files).keys) == ["mix.m3u"])
    }

    @Test("The guard lets playlist files, and nothing else, at the top of the card")
    func guardAtTop() throws {
        let card = try TestCard(profile: Self.atTopProfile); defer { card.cleanUp() }
        #expect(card.allows("Road Trip.m3u", .write))
        #expect(card.allows("Road Trip.m3u", .delete))
        #expect(!card.allows("Road Trip.m3u", .createDirectory))
        #expect(!card.allows("notes.txt", .write))
        #expect(!card.allows("song.mp3", .write))
        #expect(!card.allows(".hidden.m3u", .write))
        #expect(!card.allows("Android", .delete), "A reserved folder stays off limits")
        #expect(!card.allows("Music", .delete), "The music folder is never deleted whole")
        try FileManager.default.createDirectory(at: card.root.appending(path: "Folder.m3u"),
                                                withIntermediateDirectories: true)
        #expect(!card.allows("Folder.m3u", .delete), "A folder named like a playlist isn't one")
    }

    @Test("Players with a playlist folder still refuse playlist files at the top of the card",
          arguments: SyncProfiles.withPlaylists.filter { !$0.playlists!.folderName.isEmpty })
    func guardWithFolder(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        #expect(!card.allows(profile.playlistName("Road Trip"), .write))
    }

    @Test("The ._ sweep at the top of the card takes only playlist companions")
    func sweepAtTop() throws {
        let card = try TestCard(profile: Self.atTopProfile); defer { card.cleanUp() }
        let magic = Data(PathGuard.appleDoubleMagic + [UInt8](repeating: 0, count: 4_092))
        try magic.write(to: card.root.appending(path: "._Road Trip.m3u"))
        try magic.write(to: card.root.appending(path: "._notes.txt"))
        let sweep = card.fileSystem.removeStrayAppleDoubleFiles()
        #expect(sweep.failures.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: "._Road Trip.m3u").path))
        #expect(FileManager.default.fileExists(atPath: card.root.appending(path: "._notes.txt").path))
    }

    // MARK: Definition

    @Test("Backslashes are saved only when on, and read as off when missing")
    func coding() throws {
        var format = Self.atTopProfile.playlists!.format
        let on = try JSONEncoder().encode(format)
        #expect(String(decoding: on, as: UTF8.self).contains("usesBackslashes"))
        #expect(try JSONDecoder().decode(PlaylistFormat.self, from: on).usesBackslashes)
        format.usesBackslashes = false
        let off = try JSONEncoder().encode(format)
        #expect(!String(decoding: off, as: UTF8.self).contains("usesBackslashes"))
        #expect(try !JSONDecoder().decode(PlaylistFormat.self, from: off).usesBackslashes)
    }

    @Test("The checker accepts playlists at the top of the card")
    func checkerAcceptsTop() {
        #expect(PlayerDefinitionChecker.problems(in: SamplePlayers.atTop).isEmpty)
    }

    @Test("The checker wants one drive letter, A to Z", arguments: ["", "AB", "1", "é"])
    func checkerDriveLetter(letter: String) {
        var player = SamplePlayers.minimal
        player.baseFeatures.playlists?.format.pathStyle = .windowsDrive(letter: letter)
        #expect(PlayerDefinitionChecker.problems(in: player).contains(.badDriveLetter(letter, "android")))
    }

    @Test("Paths from the top of the card need no mount path on either drive")
    func cardRootTwoDrives() {
        var player = SamplePlayers.atTop
        player.storage.drives = [DriveDefinition(id: "internal", role: .builtIn, name: "Built-in"), .defaultCard]
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
    }

    // MARK: Wizard

    @Test("A copy keeps drive-letter paths (Shanling M1 Plus)")
    func copyKeepsDriveLetter() {
        var draft = CustomPlayerTests.named(CustomPlayerDraft())
        draft.start(from: CustomPlayerDraft.start(player: .shanlingM1Plus, firmware: .mTouchStock, in: .builtIn),
                    catalog: .builtIn)
        #expect(draft.pathStyle == .driveLetter)
        #expect(draft.definition.baseFeatures.playlists?.format.pathStyle == .windowsDrive(letter: "A"))
        #expect(draft.playlistExample.hasPrefix(#"A:\"#))
    }

    @Test("A copy keeps the BOM of every built-in player that writes one")
    func copyKeepsBOM() {
        for player in BuiltInPlayers.all {
            for firmware in player.firmwares
            where player.baseFeatures.patched(with: firmware.features).playlists?.format.includesByteOrderMark == true {
                var draft = CustomPlayerTests.named(CustomPlayerDraft())
                draft.start(from: CustomPlayerDraft.start(player: player.id, firmware: firmware.id, in: .builtIn),
                            catalog: .builtIn)
                #expect(draft.includesByteOrderMark, "\(player.id) · \(firmware.id)")
                #expect(draft.definition.baseFeatures.playlists?.format.includesByteOrderMark == true)
            }
        }
    }

    @Test("Wizard answers for playlists at the top of the card, from the card root, with backslashes")
    func wizardTop() {
        var draft = CustomPlayerTests.named(CustomPlayerDraft())
        draft.playlistsOn = true
        draft.playlistPlace = .cardTop
        draft.pathStyle = .cardRoot
        draft.usesBackslashes = true
        draft.includesByteOrderMark = true
        #expect(draft.problems.isEmpty, "\(draft.problems)")
        #expect(draft.playlistExample == #"\Music\Artist\Album\01 Song.mp3"#)
        let playlists = draft.definition.baseFeatures.playlists
        #expect(playlists?.folderName == "")
        #expect(playlists?.format.pathStyle == .absoluteDevicePath(mountPoint: ""))
        #expect(playlists?.format.usesBackslashes == true)
        #expect(playlists?.format.includesByteOrderMark == true)
        #expect(draft.definition.storage.drives.allSatisfy { $0.mountPath == nil })

        let edited = CustomPlayerDraft(editing: draft.definition)
        #expect(edited.playlistPlace == .cardTop)
        #expect(edited.playlistFolder == "Playlists", "Switching back to a folder offers the usual name")
        #expect(edited.pathStyle == .cardRoot)
        #expect(edited.usesBackslashes && edited.includesByteOrderMark)
    }

    @Test("Wizard answers for playlists in the music folder, as Sony's Android Walkmans read them")
    func wizardMusicFolder() {
        var draft = CustomPlayerTests.named(CustomPlayerDraft())
        draft.playlistsOn = true
        draft.playlistPlace = .musicFolder
        draft.playlistFolder = "Lists" // Ignored in the music folder.
        #expect(draft.problems.isEmpty, "\(draft.problems)")
        #expect(draft.playlistExample == "Artist/Album/01 Song.mp3")
        #expect(draft.definition.baseFeatures.playlists?.folderName == "Music")
        #expect(draft.definition.profile(firmware: CustomPlayerDraft.firmwareID)?.playlistsInMusicFolder == true)

        // Renaming the music folder takes the playlists with it.
        draft.musicFolder = "Songs"
        #expect(draft.definition.baseFeatures.playlists?.folderName == "Songs")

        let edited = CustomPlayerDraft(editing: draft.definition)
        #expect(edited.playlistPlace == .musicFolder)
        #expect(edited.playlistFolder == "Playlists", "Switching back to a folder offers the usual name")
    }

    @Test("A playlist folder typed with the music folder's name reopens as In the music folder")
    func wizardTypedMusicFolder() {
        var draft = CustomPlayerTests.named(CustomPlayerDraft())
        draft.playlistsOn = true
        draft.playlistFolder = "music"
        #expect(CustomPlayerDraft(editing: draft.definition).playlistPlace == .musicFolder)
    }

    @Test("Wizard drive letters: typed lower case, saved upper case; backslashes implied")
    func wizardDriveLetter() {
        var draft = CustomPlayerTests.named(CustomPlayerDraft())
        draft.playlistsOn = true
        draft.pathStyle = .driveLetter
        draft.driveLetter = "d"
        #expect(draft.problems.isEmpty, "\(draft.problems)")
        #expect(draft.playlistExample == #"D:\Music\Artist\Album\01 Song.mp3"#)
        #expect(draft.definition.baseFeatures.playlists?.format.usesBackslashes == false)
        draft.driveLetter = "DD"
        #expect(!draft.problems.isEmpty)
    }

    @Test("Moving playlists to the top of the card is refused while a card uses the player")
    func placeLockedWhileInUse() {
        let old = SamplePlayers.minimal
        var draft = CustomPlayerDraft(editing: old)
        draft.playlistPlace = .cardTop
        let changes = CustomPlayerChanges(old: old, new: draft.definition)
        #expect(changes.refusals.contains { $0.hasPrefix("Where playlists go can't change") })
    }
}
