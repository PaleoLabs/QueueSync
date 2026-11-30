//
//  DeviceProfile.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  The single value the app reads for the connected player: one player
//  definition plus one of its firmwares, resolved into folder names, the
//  items the app must never touch, the playlist format, storage limits,
//  each feature's block with its limits, and the steps shown on the player
//  (docs/PLAYERS.md §2, "Profile").
//
//  HOW IT FITS
//      PlayerDefinition ──profile(firmware:)──▶ DeviceProfile ──▶ sync engine, UI
//  The sync engine and UI never hard-code player or firmware details. They
//  ask the current `DeviceProfile`. A player's facts live in its
//  definition (Core/Players), never here.
//

import Foundation

/// How song paths are written inside `.m3u` playlist files.
enum PlaylistPathStyle: Codable, Hashable, Sendable {
    /// An absolute path as the player sees it, e.g. `/mnt/mmc/Music/A/B/01 X.mp3`.
    /// The associated value is the card's mount point on the device.
    case absoluteDevicePath(mountPoint: String)
    /// A Windows-style path, e.g. `A:\Music\A\B\01 X.mp3`, as iTunes exporters write.
    case windowsDrive(letter: String)
}

/// How playlist files are written for a firmware.
///
/// A built-in player's format stays a guess until checked on a real
/// device (see docs/DEVICE_CHECKS.md); then `isVerifiedOnDevice` is `true`.
struct PlaylistFormat: Hashable, Sendable {

    /// File extension without the dot, e.g. "m3u".
    var fileExtension: String

    /// How each song's path is written.
    var pathStyle: PlaylistPathStyle

    /// Line ending, e.g. "\r\n" (as iTunes exporters write).
    var lineEnding: String

    /// Write the `#EXTM3U` header and an `#EXTINF` line per song.
    var includesExtendedInfo: Bool

    /// Start the file with a UTF-8 byte-order mark.
    var includesByteOrderMark: Bool

    /// `true` once this format has been confirmed on a real device.
    var isVerifiedOnDevice: Bool

    /// Fields a newer QueueSync wrote that this one doesn't know.
    var unknownFields: [String: JSONValue] = [:]
}

/// One player running one firmware, resolved into the values the app reads.
///
/// A plain value with no behaviour of its own besides small helpers, so
/// it's easy to read, compare and test. Built only from a definition
/// (`PlayerDefinition.profile(firmware:)`).
struct DeviceProfile: Hashable, Sendable {

    // MARK: Which player

    /// The player this profile describes.
    let playerID: PlayerID

    /// The firmware this profile describes.
    let firmwareID: FirmwareID

    /// e.g. "Shanling Q2".
    let playerName: String

    /// Used in sentences, e.g. "Q2".
    let playerShortName: String

    /// SF Symbol for the player.
    let playerSymbolName: String

    /// e.g. "Q2 Pod".
    let firmwareName: String

    /// Code-only behaviour this firmware switches on.
    let extensions: Set<ExtensionID>

    // MARK: Storage

    /// File systems the player reads.
    let fileSystems: [FileSystemKind]

    /// `true` if, connected by USB, the player hides the card's partition
    /// table from the Mac.
    let partitionTableHiddenOverUSB: Bool

    /// Card path on the device itself (used for playlists and docs).
    let deviceMountPoint: String

    /// The partition scheme the player needs, or `nil` if it reads any.
    let partitionScheme: PartitionScheme?

    /// Limits on file and folder names.
    let nameRules: NameRules

    /// Space always left free on the card, in bytes.
    let reservedFreeBytes: Int64

    /// Where QueueSync looks for music it didn't put on the card.
    let cardOnlyMusicScope: CardOnlyMusicScope

    // MARK: Card layout

    /// The single app-managed folder at the card root that holds all synced
    /// music, laid out as `Music/Artist/Album/Track`.
    let musicFolderName: String

    /// Hidden folder at the card root where the app keeps its own state:
    /// the sync manifest, logs, and the optional "trash" for removed songs.
    /// It starts with a dot so the player doesn't list it.
    let appStateFolderName: String

    /// Where playlist files go (card root).
    let playlistFolderName: String

    // MARK: Playlists

    /// How playlist files are written. UNVERIFIED on a real device until
    /// `playlistFormat.isVerifiedOnDevice` is `true`.
    let playlistFormat: PlaylistFormat

    /// The player keeps at most this many playlists.
    let maximumPlaylists: Int

    /// Longest playlist name, in UTF-8 bytes, the player stores correctly.
    let maximumPlaylistNameBytes: Int

    // MARK: Feature blocks

    /// Album covers, or `nil` if the player doesn't read QueueSync's
    /// folder pictures.
    let albumCovers: AlbumCoverFeature?

    /// Audiobooks and their limits, or `nil` if not supported.
    let audiobooks: AudiobookFeature?

    /// Podcasts, or `nil` if not supported.
    let podcasts: PodcastFeature?

    /// Photos and their limits, or `nil` if not supported.
    let photos: PhotoFeature?

    // MARK: Reserved items

    /// Rules for items on the card the app must never modify, delete, or
    /// count as "card-only music": the firmware's own plus
    /// `ReservedItemRules.common`.
    let reservedItems: ReservedItemRules

    // MARK: User-facing text

    /// How to make the player pick up the new music, needed after every sync.
    let libraryScanStep: String

    /// How to import the playlists in the card's playlist folder.
    let playlistImportStep: String

    /// Where the user finds the installed firmware version on the player.
    let versionLocationHint: String

    /// Steps that make the player show album covers that changed on the
    /// card (QueueSync's cover files added or removed). Shown after
    /// the library steps, as a cover refresh doesn't rescan the music.
    /// Empty when the firmware needs nothing extra.
    let coverRefreshSteps: [String]

    /// The menu that installs a firmware file from the card, on THIS
    /// firmware (the one running now, before the update), if known.
    let firmwareUpdateMenuPath: String?

    // MARK: Other content

    /// The card folder audiobooks go in, or `nil` if this firmware doesn't
    /// support syncing them.
    let audiobooksFolderName: String?

    /// The card folder podcast episodes go in, or `nil` if this firmware
    /// doesn't support syncing them.
    let podcastsFolderName: String?

    /// The card folder photos go in, or `nil` if this firmware doesn't
    /// show them.
    let photosFolderName: String?

    /// Resolves a player running one of its firmwares.
    ///
    /// - Returns: `nil` if the music or playlists block is missing (the
    ///   checker reports that; playlists become optional with "Features
    ///   follow capabilities, not firmware checks", #6).
    init?(player: PlayerDefinition, firmware: FirmwareDefinition) {
        let features = player.baseFeatures.patched(with: firmware.features)
        guard let music = features.music, let playlists = features.playlists else { return nil }
        playerID = player.id
        firmwareID = firmware.id
        playerName = player.identity.fullName
        playerShortName = player.identity.shortName
        playerSymbolName = player.identity.symbolName
        firmwareName = firmware.name
        extensions = player.origin == .builtIn ? firmware.extensions : []
        fileSystems = player.storage.fileSystems
        partitionTableHiddenOverUSB = player.storage.partitionTableHiddenOverUSB
        deviceMountPoint = player.storage.mountPath
        partitionScheme = player.storage.partitionScheme
        nameRules = player.storage.nameRules
        reservedFreeBytes = player.storage.reservedFreeBytes
        cardOnlyMusicScope = player.storage.cardOnlyMusicScope
        musicFolderName = music.folderName
        appStateFolderName = player.storage.stateFolderName
        playlistFolderName = playlists.folderName
        playlistFormat = playlists.format
        maximumPlaylists = playlists.maximumCount
        maximumPlaylistNameBytes = playlists.maximumNameBytes
        reservedItems = firmware.reservedItems.merged(with: .common)
        let steps = firmware.instructions
        libraryScanStep = steps.libraryScan
            ?? "If new music doesn't appear, update the library on your \(player.identity.shortName)."
        playlistImportStep = steps.playlistImport
            ?? "If your playlists don't appear, import them on your \(player.identity.shortName)."
        versionLocationHint = steps.versionLocation
            ?? "Look in your \(player.identity.shortName)'s settings, under About."
        coverRefreshSteps = steps.coverRefresh
        firmwareUpdateMenuPath = steps.firmwareUpdateMenuPath
        albumCovers = features.albumCovers
        audiobooks = features.audiobooks
        podcasts = features.podcasts
        photos = features.photos
        audiobooksFolderName = features.audiobooks?.folderName
        podcastsFolderName = features.podcasts?.folderName
        photosFolderName = features.photos?.folderName
    }

    /// "Shanling Q2 · Q2 Pod", or just the player's name when it has only
    /// one firmware.
    func displayName(firmwareCount: Int) -> String {
        firmwareCount > 1 ? "\(playerName) · \(firmwareName)" : playerName
    }

    /// `true` if `components` (a card path split at "/") is inside the
    /// audiobooks folder and no deeper than `Audiobooks/<book>/<file>`:
    /// the only part of a reserved folder QueueSync may change. See
    /// `PathGuard.check(url:for:)` for what's allowed there.
    func isAudiobookItem(_ components: [String]) -> Bool {
        guard let name = audiobooksFolderName, let first = components.first,
              first.lowercased() == name.lowercased() else { return false }
        return components.count <= 3
    }

    /// `true` if `components` is inside the podcasts folder and no deeper
    /// than `Podcasts/<show>/<episode file>`. Like `isAudiobookItem`, the
    /// only other part of a reserved folder QueueSync may change.
    func isPodcastItem(_ components: [String]) -> Bool {
        guard let name = podcastsFolderName, let first = components.first,
              first.lowercased() == name.lowercased() else { return false }
        return components.count <= 3
    }

    /// `true` if `components` is inside the photos folder and no deeper
    /// than `Photos/<album>/<photo>`. Unlike books and shows, photos may
    /// also sit loose in the folder itself (`Photos/<photo>`). See
    /// `PathGuard.check(url:for:)` for what's allowed there.
    func isPhotoItem(_ components: [String]) -> Bool {
        guard let name = photosFolderName, let first = components.first,
              first.lowercased() == name.lowercased() else { return false }
        return components.count <= 3
    }

    /// `true` if the player reads a volume in this format.
    func reads(_ volume: VolumeInfo) -> Bool {
        fileSystems.contains { $0.matches(formatDescription: volume.formatDescription) }
    }

    /// Why the player can't use this volume's format, or `nil` if it can.
    func formatProblem(with volume: VolumeInfo) -> String? {
        guard !reads(volume) else { return nil }
        let format = volume.formatDescription ?? "an unknown format"
        let names = fileSystems.map(\.displayName)
        let accepted = names.count <= 2 ? names.joined(separator: " or ")
            : names.dropLast().joined(separator: ", ") + " or " + (names.last ?? "")
        return "This disk is formatted as \(format). The \(playerShortName) needs \(accepted)."
    }

    /// What to do after a sync, in order: eject, update the player's
    /// library, then whatever else applies.
    ///
    /// - Parameters:
    ///   - connection: How the card is connected (words the eject step).
    ///   - includePlaylists: `true` if there are playlists to import.
    ///   - includeCovers: `true` if album covers changed on the card.
    /// - Returns: The steps, ready to number.
    func postSyncSteps(connection: CardConnection, includePlaylists: Bool, includeCovers: Bool) -> [String] {
        var steps = [connection.ejectStep(playerName: playerShortName), libraryScanStep]
        if includePlaylists { steps.append(playlistImportStep) }
        if includeCovers { steps += coverRefreshSteps }
        return steps
    }
}
