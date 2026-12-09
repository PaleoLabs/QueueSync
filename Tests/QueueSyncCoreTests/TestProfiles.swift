//
//  TestProfiles.swift
//  QueueSyncCoreTests
//
//  The profiles tests run against: shortcuts for the built-in Q2
//  profiles, sample custom players, and `SyncProfiles`, the list the sync
//  engine's tests run for ("Sync tests for every player", #11). The app
//  itself has none of these: it always resolves a profile from a card's
//  player and firmware through the catalog.
//

import Foundation
import Testing
@testable import QueueSyncCore

extension DeviceProfile {
    /// Shanling Q2 running Q2 Pod.
    static let q2Pod = PlayerCatalog.builtIn.profile(player: .shanlingQ2, firmware: .q2Pod)!
    /// Shanling Q2 running Shanling's stock firmware.
    static let stock = PlayerCatalog.builtIn.profile(player: .shanlingQ2, firmware: .q2Stock)!
}

/// Names each profile in a parameterised test's results.
extension DeviceProfile: CustomTestStringConvertible {
    public var testDescription: String { "\(playerShortName) · \(firmwareName)" }
}

/// The Q2 Pod profile's limits and blocks, for tests that call a planner
/// or helper directly.
enum TestQ2 {
    /// Longest name (`NameRules.maximumBytes`).
    static let nameBytes = DeviceProfile.q2Pod.nameRules.maximumBytes
    /// The album covers block.
    static let covers = DeviceProfile.q2Pod.albumCovers!
    /// The audiobooks block.
    static let books = DeviceProfile.q2Pod.audiobooks!
    /// The photos block.
    static let photos = DeviceProfile.q2Pod.photos!
    /// The estimated size of one photo copy.
    static let copyBytes = PhotoPlanner.estimatedCopyBytes(for: photos)
    /// The box photos are fitted to.
    static let photoBox = photos.outputSize
}

/// Sample custom players: what a user could make in the custom player
/// wizard, built to differ from the Q2 wherever a definition can.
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

    /// A custom player with music and playlists that use paths relative to
    /// the playlist file, in a plain `.m3u` with no extended info.
    static let minimal: PlayerDefinition = {
        var player = musicOnly
        player.id = "custom.2B8E5F0A-7C61-4D2E-9A3B-1E6F4C8D5A90"
        player.identity = PlayerIdentity(fullName: "Minimal Player", shortName: "Minimal", maker: "",
                                         symbolName: "music.note.list")
        player.baseFeatures.playlists = PlaylistFeature(
            folderName: "Playlists",
            format: PlaylistFormat(fileExtension: "m3u", pathStyle: .relative, lineEnding: "\n",
                                   includesExtendedInfo: false, includesByteOrderMark: false,
                                   isVerifiedOnDevice: false),
            maximumCount: 1_000, maximumNameBytes: 200, loading: .direct)
        return player
    }()

    /// A custom player with every feature, in folders named unlike the Q2's,
    /// whose playlists the player reads directly. Its state folder and name
    /// limit differ from the Q2's too.
    static let full: PlayerDefinition = {
        var player = musicOnly
        player.id = "custom.0D7A4C1B-3E1F-4F0B-8E44-5C2B9D1E6A77"
        player.identity = PlayerIdentity(fullName: "Everything Player", shortName: "Everything", maker: "",
                                         symbolName: "iphone")
        player.storage.stateFolderName = ".everything"
        player.storage.nameRules.maximumBytes = 180
        // Looks for card-only music everywhere, so the content folders
        // must be left out of that look.
        player.storage.cardOnlyMusicScope = .wholeCard
        let rules = ReservedItemRules(reservedRootNames: ["Android", "DCIM"], reservedAnywhereNames: [],
                                      reservedNameFragments: [], appOwnedHiddenNames: [".everything"])
        player.firmwares = [FirmwareDefinition(id: "android", name: "Android", reservedItems: rules)]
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

    /// A custom player whose playlists sit at the top of the card (#163),
    /// with Windows-style paths from the card root (`\\Music\\…`), a BOM and
    /// CRLF line endings: the Cowon-style answers.
    static let atTop: PlayerDefinition = {
        var player = musicOnly
        player.id = "custom.9C3D2E1F-4A5B-4C6D-8E7F-0A1B2C3D4E5F"
        player.identity = PlayerIdentity(fullName: "Top Player", shortName: "Top", maker: "",
                                         symbolName: "music.note.list")
        var format = PlaylistFormat(fileExtension: "m3u", pathStyle: .absoluteDevicePath(mountPoint: ""),
                                    lineEnding: "\r\n", includesExtendedInfo: true, includesByteOrderMark: true,
                                    isVerifiedOnDevice: false)
        format.usesBackslashes = true
        player.baseFeatures.playlists = PlaylistFeature(folderName: "", format: format, maximumCount: 1_000,
                                                        maximumNameBytes: 200, loading: .direct)
        return player
    }()

    /// Every sample player.
    static let all = [musicOnly, minimal, full, atTop]

    static let musicOnlyProfile = musicOnly.profile(firmware: "android")!
    static let minimalProfile = minimal.profile(firmware: "android")!
    static let fullProfile = full.profile(firmware: "android")!

    /// Every sample and built-in profile.
    static let allProfiles: [DeviceProfile] = [musicOnlyProfile, minimalProfile, fullProfile, .stock, .q2Pod]
}

/// The profiles the sync engine's tests run for: every firmware of every
/// built-in player, plus the sample custom players. A player added to
/// `BuiltInPlayers.all` joins every sync test without a test change.
enum SyncProfiles {

    /// Every built-in profile, on each of the player's drives.
    static let builtIn: [DeviceProfile] = BuiltInPlayers.all.flatMap { player in
        player.storage.effectiveDrives.flatMap { drive in
            player.firmwares.compactMap { player.profile(firmware: $0.id, drive: drive.id) }
        }
    }

    /// Every built-in and sample profile.
    static let all: [DeviceProfile] = builtIn + SamplePlayers.all.flatMap { player in
        player.firmwares.compactMap { player.profile(firmware: $0.id) }
    }

    /// The profiles that hold `kind`.
    static func holding(_ kind: ContentKind) -> [DeviceProfile] {
        all.filter { $0.contentKinds.contains(kind) }
    }

    /// The profiles with playlists.
    static let withPlaylists = all.filter { $0.playlists != nil }

    /// The profiles whose playlists are imported by hand on the player.
    static let importingPlaylists = withPlaylists.filter { $0.importsPlaylists }

    /// The profiles with album covers written as a picture file (not the
    /// embedded-only players, #111).
    static let withAlbumCovers = all.filter { $0.albumCovers?.writesFolderImage == true }

    /// The profiles with covers for book and show folders: covers,
    /// audiobooks and podcasts.
    static let withFolderCovers = withAlbumCovers.filter { $0.audiobooks != nil && $0.podcasts != nil }
}

extension DeviceProfile {
    /// The card path of `rest` inside this profile's folder for `kind`,
    /// e.g. `music("A/B/01 X.mp3")` is "Tunes/A/B/01 X.mp3" on a player
    /// whose music folder is "Tunes".
    func path(_ kind: ContentKind, _ rest: String) -> CardPath {
        "\(kind.folderName(in: self)!)/\(rest)"
    }

    /// The card path of `rest` inside this profile's music folder.
    func music(_ rest: String) -> CardPath { path(.music, rest) }

    /// The card path of `rest` inside this profile's playlist folder.
    func playlist(_ rest: String) -> CardPath {
        playlists!.folderName.isEmpty ? rest : "\(playlists!.folderName)/\(rest)"
    }

    /// A playlist's file name with this profile's extension, e.g. "Mix.m3u".
    func playlistName(_ name: String) -> String { "\(name).\(playlists!.format.fileExtension)" }

    /// A playlist's card path, e.g. "_explaylist_data/Mix.m3u".
    func playlistFile(_ name: String) -> CardPath { playlist(playlistName(name)) }
}

extension BuiltInPlayers {
    /// The built-in players with one drive (no `drives` in their storage).
    static var oneDrive: [PlayerDefinition] { all.filter { $0.storage.drives.isEmpty } }
}
