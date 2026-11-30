//
//  CapabilityTests.swift
//  QueueSyncCoreTests
//
//  "Features follow capabilities, not firmware checks" (#6): the device
//  page's tabs, the path guard, playlists, card-only music and the sidebar
//  follow the profile's feature blocks and extensions, never a firmware
//  ID. Run against sample custom players (music only; every feature with
//  odd folder names) and both Q2 firmwares, so "Sync tests for every
//  player" (#11) can reuse the samples.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// Sample players for capability tests.
enum SamplePlayers {

    /// Reserved items for a sample custom firmware.
    static let reserved = ReservedItemRules(reservedRootNames: ["Android", "DCIM"], reservedAnywhereNames: [],
                                            reservedNameFragments: [], appOwnedHiddenNames: [".queuesync"])

    /// A custom player that holds music and nothing else: no playlists,
    /// covers, audiobooks, podcasts or photos.
    static let musicOnly = PlayerDefinition(
        id: "custom.6F1C1E52-8A55-4A57-9C55-4C7E33D7A0B1",
        origin: .custom,
        identity: PlayerIdentity(fullName: "Plain Player", shortName: "Plain", maker: "", symbolName: "music.note"),
        recognition: Recognition(),
        storage: StorageFacts(fileSystems: [.exFAT], mountPath: "/sdcard"),
        baseFeatures: Features(music: MusicFeature(folderName: "Music")),
        firmwares: [FirmwareDefinition(id: "android", name: "Android", reservedItems: reserved)])

    /// A custom player with every feature, in folders named unlike the Q2's,
    /// whose playlists the player reads directly.
    static let full: PlayerDefinition = {
        var player = musicOnly
        player.id = "custom.0D7A4C1B-3E1F-4F0B-8E44-5C2B9D1E6A77"
        player.identity = PlayerIdentity(fullName: "Everything Player", shortName: "Everything", maker: "",
                                         symbolName: "iphone")
        // Looks for card-only music everywhere, so the content folders
        // must be left out of that look.
        player.storage.cardOnlyMusicScope = .wholeCard
        player.baseFeatures = Features(
            music: MusicFeature(folderName: "Tunes"),
            playlists: PlaylistFeature(
                folderName: "Lists",
                format: PlaylistFormat(fileExtension: "m3u8", pathStyle: .absoluteDevicePath(mountPoint: "/sdcard"),
                                       lineEnding: "\n", includesExtendedInfo: true, includesByteOrderMark: false,
                                       isVerifiedOnDevice: false),
                maximumCount: 500, maximumNameBytes: 120, loading: .direct),
            albumCovers: AlbumCoverFeature(fileName: "folder.jpg", maximumPixels: 600, folderArtworkNames: ["folder.jpg"]),
            audiobooks: AudiobookFeature(folderName: "Books Spoken"),
            podcasts: PodcastFeature(folderName: "Shows"),
            photos: PhotoFeature(folderName: "Pictures", screenSize: PixelSize(width: 320, height: 240),
                                 outputSize: PixelSize(width: 640, height: 480)))
        return player
    }()

    static let musicOnlyProfile = musicOnly.profile(firmware: "android")!
    static let fullProfile = full.profile(firmware: "android")!

    /// Every sample and built-in profile.
    static let allProfiles: [DeviceProfile] = [musicOnlyProfile, fullProfile, .stock, .q2Pod]
}

/// A temporary card guarded for any profile.
private struct ProfileCard {
    let root: URL
    let pathGuard: PathGuard

    init(_ profile: DeviceProfile) throws {
        root = try makeTempFolder()
        pathGuard = try PathGuard(cardRoot: root, expectedVolumeUUID: TestCard.uuid, profile: profile,
                                  homeMusicFolder: fakeHomeMusic,
                                  volumeInfo: { _ in makeVolume(uuid: TestCard.uuid) })
    }

    /// `true` if the guard approves `path` for `operation`.
    func allows(_ path: CardPath, _ operation: PathGuard.Operation = .write) -> Bool {
        (try? pathGuard.check(path, for: operation)) != nil
    }

    func cleanUp() { try? FileManager.default.removeItem(at: root) }
}

@Suite("Capabilities")
struct CapabilityTests {

    @Test("The sample players pass the checker", arguments: [SamplePlayers.musicOnly, SamplePlayers.full])
    func samplesPass(player: PlayerDefinition) {
        #expect(PlayerDefinitionChecker.problems(in: player).isEmpty)
    }

    @Test("A player needs no playlists block")
    func playlistsOptional() {
        let profile = SamplePlayers.musicOnlyProfile
        #expect(profile.playlists == nil && !profile.importsPlaylists)
        #expect(profile.albumCovers == nil)
        #expect(profile.contentKinds == [.music])
        #expect(profile.extensions.isEmpty && profile.extensionsOnAnyFirmware.isEmpty)
    }

    // MARK: Tabs

    @Test("Tabs follow the player's kinds on any firmware")
    func tabs() {
        let every: [DeviceTab] = [.general, .content(.music), .content(.audiobooks), .content(.podcasts), .content(.photos)]
        #expect(DeviceTab.tabs(for: SamplePlayers.musicOnlyProfile) == [.general, .content(.music)])
        #expect(DeviceTab.tabs(for: SamplePlayers.fullProfile) == every)
        #expect(DeviceTab.tabs(for: .q2Pod) == every)
        // Stock holds only music, but Q2 Pod (same player) has the rest:
        // those tabs stay and say what's needed.
        #expect(DeviceTab.tabs(for: .stock) == every)
        #expect(DeviceTab.all == every)
    }

    @Test("A kind syncs only where it's on and the player holds it")
    func kindSyncs() {
        var settings = DeviceSyncSettings(music: SyncSelection())
        settings.music.isEnabled = false
        settings.audiobooks.isEnabled = true
        #expect(ContentKind.audiobooks.syncs(settings, on: .q2Pod))
        #expect(!ContentKind.audiobooks.syncs(settings, on: .stock))
        #expect(!ContentKind.audiobooks.syncs(settings, on: SamplePlayers.musicOnlyProfile))
        #expect(ContentKind.audiobooks.syncs(settings, on: SamplePlayers.fullProfile))
        // Audiobooks left on from Q2 Pod choose nothing on stock.
        #expect(!settings.choosesNothing(on: .q2Pod))
        #expect(settings.choosesNothing(on: .stock))
        #expect(!settings.choosesNothing)
    }

    @Test("Folders come from the feature blocks")
    func folders() {
        let full = SamplePlayers.fullProfile
        #expect(ContentKind.allCases.map { $0.folderName(in: full) } == ["Tunes", "Books Spoken", "Shows", "Pictures"])
        #expect(full.contentFolderRules.map(\.folderName) == ["Books Spoken", "Shows", "Pictures"])
        #expect(full.contentFolderRule(for: ["books spoken", "A Book", "01.m4b"])?.kind == .audiobooks)
        #expect(full.contentFolderRule(for: ["Books Spoken", "A", "B", "c.mp3"]) == nil) // too deep
        #expect(full.contentFolderRule(for: ["Audiobooks", "A Book", "01.m4b"]) == nil)
        #expect(SamplePlayers.musicOnlyProfile.contentFolderRules.isEmpty)
    }

    // MARK: Path guard

    @Test("A music-only player's card allows only music and QueueSync's state")
    func musicOnlyPathGuard() throws {
        let card = try ProfileCard(SamplePlayers.musicOnlyProfile); defer { card.cleanUp() }
        #expect(card.allows("Music/A/B/01 X.mp3"))
        #expect(card.allows(".queuesync/manifest.json"))
        #expect(!card.allows("Playlists/Mix.m3u8"))
        #expect(!card.allows("_explaylist_data/Mix.m3u"))
        #expect(!card.allows("Audiobooks/Book/01.m4b"))
        #expect(!card.allows("Photos/a.jpg"))
    }

    @Test("A full player's odd folder names are its managed folders")
    func fullPathGuard() throws {
        let card = try ProfileCard(SamplePlayers.fullProfile); defer { card.cleanUp() }
        #expect(card.allows("Tunes/A/B/01 X.mp3"))
        #expect(card.allows("Lists/Mix.m3u8"))
        #expect(!card.allows("Lists/Mix.m3u"))           // not this player's playlist type
        #expect(!card.allows("Lists/Cover.jpg"))
        #expect(card.allows("Books Spoken/A Book/01.m4b"))
        #expect(card.allows("Books Spoken/A Book/folder.jpg"))   // the player's cover name
        #expect(!card.allows("Books Spoken/A Book/cover.jpg"))
        #expect(!card.allows("Books Spoken/loose.m4b"))
        #expect(card.allows("Shows/A Show/Episode.mp3"))
        #expect(card.allows("Pictures/loose.jpg"))
        #expect(card.allows("Pictures/Album/a.jpg"))
        #expect(!card.allows("Pictures/Album/a.mp3"))
        // The Q2's folder names mean nothing here.
        #expect(!card.allows("Music/A/B/01 X.mp3"))
        #expect(!card.allows("Audiobooks/A Book/01.m4b"))
        #expect(!card.allows("_explaylist_data/Mix.m3u"))
    }

    @Test("The firmware file is only for a firmware with the install extension")
    func firmwareFileNeedsExtension() throws {
        for profile in SamplePlayers.allProfiles {
            let card = try ProfileCard(profile); defer { card.cleanUp() }
            let allowed = (try? card.pathGuard.checkFirmwareUpdateFile(for: .write)) != nil
            #expect(allowed == profile.extensions.contains(.firmwareInstall), "\(profile.playerName) · \(profile.firmwareName)")
        }
    }

    @Test("Restoring firmware data needs the backup on some firmware of the player")
    func podDataNeedsExtension() throws {
        let item = try #require(PodDataBackup.items.first { !$0.isFolder })
        for profile in SamplePlayers.allProfiles {
            let card = try ProfileCard(profile); defer { card.cleanUp() }
            let allowed = (try? card.pathGuard.checkPodDataPath(item.path, for: .write)) != nil
            // Stock too: a backup made on Q2 Pod can go back before switching.
            #expect(allowed == (profile.playerID == .shanlingQ2), "\(profile.playerName) · \(profile.firmwareName)")
        }
    }

    // MARK: Playlists

    @Test("Without playlists nothing is planned, and old playlist files stay")
    func noPlaylistsPlan() {
        var manifest = SyncManifest()
        manifest.playlistFiles["1"] = "Playlists/Old.m3u8"
        let files = [CardLayout.caseKey("Playlists/Old.m3u8"): CardFile(path: "Playlists/Old.m3u8", size: 10)]
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "Road Trip")], manifest: manifest,
                                       folderFiles: files, profile: SamplePlayers.musicOnlyProfile)
        #expect(plan.writes.isEmpty && plan.removals.isEmpty && plan.overLimit.isEmpty)
        #expect(plan.otherPlaylistFiles == 0 && plan.waitingForImport == 0)
        let rendered = PlaylistWriter.render(makePlaylist("1", "Road Trip", ["a"]), entries: [:], tracks: [:],
                                             profile: SamplePlayers.musicOnlyProfile)
        #expect(rendered.data.isEmpty)
    }

    @Test("A player's own playlist folder, type and limits are used")
    func fullPlaylistsPlan() {
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "Road Trip")], manifest: SyncManifest(),
                                       folderFiles: [:], profile: SamplePlayers.fullProfile)
        #expect(plan.writes.map(\.path) == ["Lists/Road Trip.m3u8"])
    }

    @Test("Import settings apply only where playlists are imported", arguments: SamplePlayers.allProfiles)
    func importSettings(profile: DeviceProfile) {
        var plan = PlaylistPlan()
        plan.applyImportSettings(onlyChanged: true, reimportAll: true, profile: profile)
        #expect(plan.onlyChangedForImport == profile.importsPlaylists)
        #expect(plan.reimportAll == profile.importsPlaylists)
        #expect(profile.importsPlaylists == (profile.playerID == .shanlingQ2))
    }

    @Test("The import step shows only where playlists are imported", arguments: SamplePlayers.allProfiles)
    func importStep(profile: DeviceProfile) {
        let steps = profile.postSyncSteps(connection: .otherDrive, includePlaylists: true, includeCovers: false)
        #expect(steps.contains(profile.playlistImportStep) == profile.importsPlaylists)
    }

    @Test("A playlist loading this version doesn't know reads as direct")
    func unknownLoading() throws {
        var json = try #require(try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(SamplePlayers.full.baseFeatures.playlists)) as? [String: Any])
        json["loading"] = "beamed"
        var loaded = try JSONDecoder().decode(PlaylistFeature.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(loaded.loading == .direct)
        json["loading"] = nil
        loaded = try JSONDecoder().decode(PlaylistFeature.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(loaded.loading == .direct)
    }

    // MARK: Card-only music and covers

    @Test("Books, shows and photos aren't card-only music, wherever their folders are")
    func cardOnlySkipsContentFolders() {
        let paths = ["Books Spoken/A Book/01.mp3", "Shows/A Show/Ep.mp3", "Lists/x.mp3", "Loose/song.mp3"]
        let files = Dictionary(uniqueKeysWithValues: paths.map { (CardLayout.caseKey($0), CardFile(path: $0, size: 1)) })
        let found = CardOnlyFinder.find(allCardFiles: files, manifest: SyncManifest(), orphanedEntries: [],
                                        profile: SamplePlayers.fullProfile)
        #expect(found.map(\.path) == ["Loose/song.mp3"])
    }

    @Test("Without a covers note, a general line names the player")
    func coversNoteFallback() {
        #expect(SamplePlayers.fullProfile.coversNote == "Covers show on your Everything after you update its library.")
        #expect(DeviceProfile.q2Pod.extensions.contains(.coverFlowRefresh))
        #expect(!DeviceProfile.stock.extensions.contains(.coverFlowRefresh))
    }

    // MARK: Sidebar

    @Test("The sidebar shows a kind only for a card whose player holds it")
    func sidebarNeedsSupport() {
        var device = KnownDevice(volumeUUID: "A", name: "Card", playerID: SamplePlayers.musicOnly.id, firmwareID: "android",
                                 bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        device.audiobooks = AudiobookSelection(isEnabled: true)
        let catalog = PlayerCatalog(players: BuiltInPlayers.all + [SamplePlayers.musicOnly, SamplePlayers.full])
        #expect(![device].anySyncs(.audiobooks, catalog: catalog))
        #expect([device].anySyncs(.music, catalog: catalog))
        device.playerID = SamplePlayers.full.id
        #expect([device].anySyncs(.audiobooks, catalog: catalog))
        // A player the catalog doesn't know counts for nothing.
        #expect(![device].anySyncs(.audiobooks))
    }
}

/// Firmware checks stay in player definitions and extension code
/// (docs/PLAYERS.md principle 1): everywhere else asks the profile.
@Suite("No firmware checks")
struct NoFirmwareChecksTests {

    /// The app's source folder.
    static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "QueueSync")

    /// `true` for files allowed to name the Q2's IDs: player definitions,
    /// firmware (install and update) code, and the saved-card migration.
    static func isExempt(_ url: URL) -> Bool {
        url.path.contains("/Core/Players/") || url.lastPathComponent.hasPrefix("Firmware")
            || url.lastPathComponent == "DeviceStore.swift"
    }

    @Test("No firmware or player IDs outside definitions and extensions")
    func noFirmwareChecks() throws {
        let pattern = try Regex(#"\.q2Pod\b|\.q2Stock\b|\.shanlingQ2\b|FirmwareKind\.|firmwareID =="#)
        let files = try #require(FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" && !Self.isExempt($0) }
        #expect(files.count > 50, "Didn't find the app's sources at \(Self.sources.path)")
        var found: [String] = []
        for file in files {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
            for (number, line) in lines.enumerated() {
                // Comments may mention them.
                let code = line.components(separatedBy: "//").first ?? ""
                if code.contains(pattern) { found.append("\(file.lastPathComponent):\(number + 1): \(line.trimmingCharacters(in: .whitespaces))") }
            }
        }
        #expect(found.isEmpty, "Ask the profile instead:\n\(found.joined(separator: "\n"))")
    }
}
