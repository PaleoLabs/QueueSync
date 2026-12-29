//
//  DeviceProfile.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  The single value the app reads for the connected player: one player
//  definition plus one of its firmwares, resolved into folder names, the
//  items the app must never touch, storage limits,
//  each feature's block with its limits, and the steps shown on the player
//  (docs/PLAYERS.md §2, "Profile").
//
//  HOW IT FITS
//      PlayerDefinition ──profile(firmware:drive:)──▶ DeviceProfile ──▶ sync engine, UI
//  The sync engine and UI never hard-code player or firmware details. They
//  ask the current `DeviceProfile`. A player's facts live in its
//  definition (Core/Players), never here.
//

import Foundation

/// How song paths are written inside `.m3u` playlist files.
enum PlaylistPathStyle: Codable, Hashable, Sendable {
    /// An absolute path as the player sees it, e.g. `/mnt/mmc/Music/A/B/01 X.mp3`.
    /// The associated value is the card's mount point on the device. An
    /// empty mount point measures from the top of the card: `/Music/A/B/01 X.mp3`
    /// (#163), the same on every drive.
    case absoluteDevicePath(mountPoint: String)
    /// A Windows-style path, e.g. `A:\Music\A\B\01 X.mp3`, as iTunes exporters write.
    case windowsDrive(letter: String)
    /// A path relative to the playlist file's folder, e.g. `../Music/A/B/01 X.mp3`,
    /// for players that read playlists from the card without knowing its mount point.
    case relative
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

    /// Write `\` between folders instead of `/` (#163), e.g.
    /// `..\Music\A\B\01 X.mp3`. A drive-letter path always uses `\`.
    var usesBackslashes = false

    /// Fields a newer QueueSync wrote that this one doesn't know.
    var unknownFields: [String: JSONValue] = [:]
}

/// One player running one firmware, on one of its drives, resolved into
/// the values the app reads.
///
/// A plain value with no behaviour of its own besides small helpers, so
/// it's easy to read, compare and test. Built only from a definition
/// (`PlayerDefinition.profile(firmware:drive:)`).
struct DeviceProfile: Hashable, Sendable {

    // MARK: Which player

    /// The player this profile describes.
    let playerID: PlayerID

    /// The firmware this profile describes.
    let firmwareID: FirmwareID

    /// The player's drive this profile describes (docs/PLAYERS.md §7.1):
    /// "card" on a player with one drive.
    let driveID: DriveID

    /// The drive's name, e.g. "Built-in" or "Card".
    let driveName: String

    /// What the drive is on the player: built-in memory or a card. The
    /// app's text calls it that (`PlayerWording.drive`).
    let driveRole: DriveRole

    /// What the app's sentences call the drive, e.g. "card", "built-in
    /// memory" or "iPod" (`PlayerWording.drive`).
    let driveWord: String

    /// The same for titles, menus and buttons, e.g. "Card" or "iPod".
    let driveTitleWord: String

    /// `true` if the player has more than one drive.
    let playerHasManyDrives: Bool

    /// e.g. "Shanling Q2".
    let playerName: String

    /// Used in sentences, e.g. "Q2".
    let playerShortName: String

    /// SF Symbol for the player.
    let playerSymbolName: String

    /// The player's Help page (a file in `docs/guide/players/` without
    /// ".md"), or `nil` for the user guide's general sections.
    let helpPage: String?

    /// e.g. "Q2 Pod".
    let firmwareName: String

    /// Code-only behaviour this firmware switches on.
    let extensions: Set<ExtensionID>

    /// Code-only behaviour some firmware of this player switches on. Used
    /// for what stays visible on every firmware (a data backup, say).
    let extensionsOnAnyFirmware: Set<ExtensionID>

    /// Content kinds some firmware of this player holds: the device page's
    /// tabs. A kind only another firmware has says what's needed.
    let kindsOnAnyFirmware: Set<ContentKind>

    /// For each content kind, the names of the player's firmwares that
    /// hold it, in the definition's order: "Audiobook Sync Needs Q2 Pod".
    let firmwaresHoldingKind: [ContentKind: [String]]

    /// For each content kind, the player's OTHER firmwares that hold it
    /// and their folder for it, in the definition's order. Lets the device
    /// page say what another firmware left on the card (#46).
    let kindFoldersOnOtherFirmwares: [ContentKind: [FirmwareKindFolder]]

    /// Why this firmware doesn't hold a kind another firmware does, where
    /// the definition says.
    let missingKindReasons: [ContentKind: String]

    /// A sentence for a feature's tab on the player's page, where the
    /// definition gives one (`FeatureFact.appNote`), e.g. that playlists
    /// are untested on this player.
    let featureNotes: [FeatureKey: String]
    /// The notes' hover tips (`FeatureFact.appNoteDetail`).
    let featureNoteDetails: [FeatureKey: String]

    /// Pages on how to get the player's firmwares, by firmware name, where
    /// the definition gives one.
    let firmwareHowToGetURLs: [String: URL]

    /// The names of the player's firmwares QueueSync can install on it
    /// (`InstallableFirmware`), in a build that installs firmware.
    let installableFirmwareNames: Set<String>

    // MARK: Storage

    /// File systems the player reads.
    let fileSystems: [FileSystemKind]

    /// `true` if, connected by USB, the player hides the card's partition
    /// table from the Mac (one that shows up anyway: #408).
    let partitionTableHiddenOverUSB: Bool

    /// `true` if the player's card only syncs in a card reader.
    let cardReaderOnly: Bool

    /// Card path on the device itself (used for playlists and docs).
    let deviceMountPoint: String

    /// The partition scheme the player needs, or `nil` if it reads any.
    let partitionScheme: PartitionScheme?

    /// `true` once `partitionScheme` was checked on a real player: only
    /// then is a card on another scheme an orange warning (#152).
    let partitionSchemeVerifiedOnDevice: Bool

    /// `true` if the disk holds a partition the player starts from, so it
    /// must never be erased (no layout advice).
    let keepsFirmwarePartition: Bool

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

    /// The audio formats the player plays (docs/PLAYERS.md §5.1). Songs,
    /// audiobooks and episodes in other formats are skipped
    /// (`AudioOutputChooser`).
    let playableFormats: [AudioFormat]

    /// The highest sample rate and bit depth it plays (#165); `.none` for
    /// most players. Songs over them are converted or skipped
    /// (`AudioOutputChooser`).
    let audioLimits: AudioLimits

    /// Hidden folder at the card root where the app keeps its own state:
    /// the sync manifest, logs, and the optional "trash" for removed songs.
    /// It starts with a dot so the player doesn't list it.
    let appStateFolderName: String

    // MARK: Feature blocks

    /// Playlists: their folder, file format and limits, or `nil` if the
    /// player doesn't read QueueSync's playlists. The format is UNVERIFIED
    /// on a real device until `format.isVerifiedOnDevice` is `true`.
    let playlists: PlaylistFeature?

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

    /// How to import the playlists in the card's playlist folder. Shown
    /// only when the player's playlists are imported.
    let playlistImportStep: String

    /// Where the player shows QueueSync's album covers, and what makes
    /// them appear.
    let coversNote: String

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

    /// Resolves a player running one of its firmwares, on one of its
    /// drives.
    ///
    /// - Parameter drive: The drive; `nil` (or one the player doesn't
    ///   have) means its Card drive. The drive's own storage facts replace
    ///   the player's, and its mount path goes into absolute playlist paths.
    /// - Returns: `nil` if the music block is missing (the checker
    ///   reports that).
    init?(player: PlayerDefinition, firmware: FirmwareDefinition, drive driveID: DriveID? = nil) {
        let features = player.baseFeatures.patched(with: firmware.features)
        guard let music = features.music else { return nil }
        let isBuiltIn = player.origin == .builtIn
        let drive = player.storage.drive(driveID)
        let storage = player.storage.facts(for: drive)
        playerID = player.id
        firmwareID = firmware.id
        self.driveID = drive.id
        driveName = drive.name
        driveRole = drive.role
        driveWord = drive.effectiveWord
        driveTitleWord = drive.effectiveTitleWord
        playerHasManyDrives = player.storage.hasManyDrives
        playerName = player.identity.fullName
        playerShortName = player.identity.shortName
        playerSymbolName = player.identity.symbolName
        firmwareName = firmware.name
        extensions = isBuiltIn ? firmware.extensions : []
        extensionsOnAnyFirmware = isBuiltIn ? player.firmwares.reduce(into: []) { $0.formUnion($1.extensions) } : []
        let everyFirmware = player.firmwares.map { player.baseFeatures.patched(with: $0.features) }
        kindsOnAnyFirmware = Set(ContentKind.allCases.filter { kind in
            everyFirmware.contains { kind.folderName(in: $0) != nil }
        })
        firmwaresHoldingKind = Dictionary(uniqueKeysWithValues: ContentKind.allCases.map { kind in
            (kind, zip(player.firmwares, everyFirmware).filter { kind.folderName(in: $1) != nil }.map(\.0.name))
        })
        kindFoldersOnOtherFirmwares = Dictionary(uniqueKeysWithValues: ContentKind.allCases.map { kind in
            (kind, zip(player.firmwares, everyFirmware).compactMap { other, features in
                guard other.id != firmware.id, let folder = kind.folderName(in: features) else { return nil }
                return FirmwareKindFolder(firmwareName: other.name, folder: folder)
            })
        })
        missingKindReasons = Dictionary(uniqueKeysWithValues: firmware.instructions.missingKindReasons.compactMap { key, text in
            ContentKind(rawValue: key).map { ($0, text) }
        })
        featureNotes = Dictionary(uniqueKeysWithValues: FeatureKey.allCases.compactMap { key in
            firmware.fact(for: key)?.appNote.map { (key, $0) }
        })
        featureNoteDetails = Dictionary(uniqueKeysWithValues: FeatureKey.allCases.compactMap { key in
            firmware.fact(for: key)?.appNoteDetail.map { (key, $0) }
        })
        firmwareHowToGetURLs = player.firmwares.reduce(into: [:]) { urls, firmware in
            if let url = firmware.howToGetURL { urls[firmware.name] = url }
        }
        installableFirmwareNames = Set(player.firmwares.compactMap { InstallableFirmware(player: player, firmware: $0)?.name })
        fileSystems = storage.fileSystems
        partitionTableHiddenOverUSB = storage.partitionTableHiddenOverUSB
        cardReaderOnly = player.recognition.cardReaderOnly
        deviceMountPoint = storage.mountPath
        partitionScheme = storage.partitionScheme
        partitionSchemeVerifiedOnDevice = storage.partitionSchemeVerifiedOnDevice
        helpPage = player.identity.helpPage
        keepsFirmwarePartition = storage.keepsFirmwarePartition
        nameRules = storage.nameRules
        reservedFreeBytes = storage.reservedFreeBytes
        cardOnlyMusicScope = storage.cardOnlyMusicScope
        musicFolderName = music.folderName
        playableFormats = music.playableFormats
        audioLimits = music.limits
        appStateFolderName = storage.stateFolderName
        var playlists = features.playlists
        // A drive mounted elsewhere on the player gets its own path in
        // absolute playlist paths; the player's path is right only for
        // the drive that doesn't give one. Paths from the top of the card
        // (an empty mount point) are right on every drive.
        if let path = drive.mountPath, case .absoluteDevicePath(let mountPoint) = playlists?.format.pathStyle,
           !mountPoint.isEmpty {
            playlists?.format.pathStyle = .absoluteDevicePath(mountPoint: path)
        }
        self.playlists = playlists
        reservedItems = firmware.reservedItems.merged(with: .common)
        let steps = firmware.instructions
        libraryScanStep = steps.libraryScan
            ?? "If new music doesn't appear, update the library on your \(player.identity.shortName)."
        playlistImportStep = steps.playlistImport
            ?? "If your playlists don't appear, import them on your \(player.identity.shortName)."
        versionLocationHint = steps.versionLocation
            ?? "Look in your \(player.identity.shortName)'s settings, under About."
        coversNote = steps.coversNote
            ?? "Covers show on your \(player.identity.shortName) after you update its library."
        coverRefreshSteps = steps.coverRefresh
        firmwareUpdateMenuPath = steps.firmwareUpdateMenuPath
        albumCovers = features.albumCovers
        audiobooks = features.audiobooks
        podcasts = features.podcasts
        photos = features.photos
    }

    /// "Shanling Q2 · Q2 Pod", or just the player's name when it has only
    /// one firmware.
    func displayName(firmwareCount: Int) -> String {
        firmwareCount > 1 ? "\(playerName) · \(firmwareName)" : playerName
    }

    /// `true` if the user imports playlists on the player, so the import
    /// settings and steps apply.
    var importsPlaylists: Bool { playlists?.loading == .imported }

    /// `true` if playlists go directly inside the music folder (#180), as
    /// Sony's Android Walkmans read them: the playlist folder name is the
    /// music folder's.
    var playlistsInMusicFolder: Bool {
        guard let folder = playlists?.folderName, !folder.isEmpty else { return false }
        return folder.caseInsensitiveCompare(musicFolderName) == .orderedSame
    }

    /// `true` if the player reads a volume in this format.
    func reads(_ volume: VolumeInfo) -> Bool {
        fileSystems.contains { $0.matches(formatDescription: volume.formatDescription) }
    }

    /// Why the player can't use this volume's format, or `nil` if it can.
    /// An NTFS card says it's a Windows format a Mac can't write (#110).
    func formatProblem(with volume: VolumeInfo) -> String? {
        guard !reads(volume) else { return nil }
        let names = fileSystems.map(\.displayName)
        let accepted = names.count <= 2 ? names.joined(separator: " or ")
            : names.dropLast().joined(separator: ", ") + " or " + (names.last ?? "")
        if volume.isNTFS {
            return "This disk is formatted as NTFS, a Windows format. A Mac can read NTFS but can't write to it, so QueueSync can't sync to it. The \(playerShortName) needs \(accepted)."
        }
        let format = volume.formatDescription ?? "an unknown format"
        return "This disk is formatted as \(format). The \(playerShortName) needs \(accepted)."
    }

    /// Why QueueSync can't write to this volume although its format is
    /// right, or `nil` if it can: macOS mounted it read-only (#110). An
    /// NTFS card gets `formatProblem(with:)` instead.
    func writeProblem(with volume: VolumeInfo) -> String? {
        guard volume.isReadOnly, reads(volume) else { return nil }
        return Self.readOnlyProblem
    }

    /// What a read-only card means, and the usual cause.
    static let readOnlyProblem = "This disk is read-only, so QueueSync can't sync to it. If it's an SD card, or a microSD card in an SD adapter, check the small lock switch on its side: slide it up, away from the contacts, then insert the card again. If it isn't locked, macOS may have found a problem with the card: check it with First Aid in Disk Utility."

    /// What to do after a sync, in order: eject, update the player's
    /// library, then whatever else applies.
    ///
    /// - Parameters:
    ///   - connection: How the card is connected (words the eject step).
    ///   - includePlaylists: `true` if there are playlists to import (only
    ///     counts when the player's playlists are imported).
    ///   - includeCovers: `true` if album covers changed on the card.
    ///   - includeSongs: `true` if songs were added, updated or renamed: a
    ///     step that starts "If new music doesn't appear" says nothing after
    ///     a sync of only photos, or one that only removed songs.
    ///   - hidesEveryday: `true` after "Don't show these steps again" (#290): leaves out
    ///     the eject and library steps, however the library step is worded.
    ///     Playlist and cover steps show only when needed, so they stay.
    /// - Returns: The steps, ready to number. Empty if none are left.
    func postSyncSteps(connection: CardConnection, includePlaylists: Bool, includeCovers: Bool,
                       includeSongs: Bool = true, hidesEveryday: Bool = false) -> [String] {
        var steps: [String] = []
        if !hidesEveryday {
            steps.append(connection.worded(for: self).ejectStep(playerName: playerShortName))
            // Empty when the maker says nothing about finding new songs.
            if !libraryScanStep.isEmpty, includeSongs || !libraryScanStep.hasPrefix("If new music") {
                steps.append(libraryScanStep)
            }
        }
        if includePlaylists && importsPlaylists { steps.append(playlistImportStep) }
        if includeCovers { steps += coverRefreshSteps }
        return steps
    }
}

// MARK: - A kind only another firmware holds

/// Another firmware's card folder for a kind, e.g. Sonix's `Podcast`.
struct FirmwareKindFolder: Hashable, Sendable {
    /// e.g. "Sonix".
    let firmwareName: String
    /// e.g. "Podcast".
    let folder: String
}

/// A firmware the user installs themselves: the page that says how, and
/// what to do in QueueSync afterwards (#394).
struct FirmwareToGet: Hashable, Sendable, Identifiable {
    /// e.g. "Sonix".
    let name: String
    /// Its page (`FirmwareDefinition.howToGetURL`).
    let url: URL

    var id: String { name }
    /// The link's title.
    var linkTitle: String { "How to Get \(name)" }
    /// The line under the link: QueueSync doesn't switch a saved card's
    /// firmware by itself, so the user chooses it.
    var nextStep: String { "After you install it, choose \(name) under Firmware on the General tab." }
}

extension DeviceProfile {

    /// The firmwares a kind's tab links to when this one doesn't hold it:
    /// those that hold it, have a page, and that QueueSync can't install on
    /// this player. A build that can't install firmware links all with a page.
    func firmwaresToGet(for kind: ContentKind,
                        appInstallsFirmware: Bool = BuildFeatures.installsFirmware) -> [FirmwareToGet] {
        (firmwaresHoldingKind[kind] ?? []).compactMap { name in
            guard let url = firmwareHowToGetURLs[name],
                  !(appInstallsFirmware && installableFirmwareNames.contains(name)) else { return nil }
            return FirmwareToGet(name: name, url: url)
        }
    }

    /// The title on a kind's tab when this firmware doesn't hold it, e.g.
    /// "Audiobook Sync Needs Q2 Pod".
    func needsFirmwareTitle(for kind: ContentKind) -> String {
        let names = firmwaresHoldingKind[kind] ?? []
        guard !names.isEmpty else { return "\(kind.singularTitle) Sync Isn't Available" }
        return "\(kind.singularTitle) Sync Needs " + names.joined(separator: " or ")
    }

    /// Why this firmware doesn't sync a kind: the definition's reason, or
    /// a general sentence naming the firmwares that do.
    func needsFirmwareExplanation(for kind: ContentKind) -> String {
        if let reason = missingKindReasons[kind] { return reason }
        let names = firmwaresHoldingKind[kind] ?? []
        let what = kind.title.lowercased()
        guard !names.isEmpty else { return "QueueSync can't sync \(what) to this \(playerShortName)." }
        return "\(firmwareName) doesn't hold \(what), so QueueSync only syncs \(what) to a \(playerShortName) running "
            + names.joined(separator: " or ") + "."
    }
}
