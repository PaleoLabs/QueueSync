//
//  DeviceStore.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Remembers which cards the user set up (by volume UUID), which player
//  and firmware each belongs to, and the security-scoped bookmark that lets
//  the sandboxed app write to that card. Also remembers drives the user
//  said to ignore, so we don't keep asking.
//
//  SAVED FORMAT (devices.json, docs/PLAYERS.md §10)
//  Has a schema version (none in files from before players = 1). Older
//  files are read and moved into today's shape on load. Fields a newer
//  QueueSync wrote are kept, and a file from a newer QueueSync is never
//  written.
//
//  HOW IT FITS
//  `DeviceMonitor` loads the store at launch and saves it whenever the user
//  confirms or forgets a device. Saved as a small JSON file in the app's
//  sandbox container (Application Support), never on the card or in ~/Music.
//
//  SECURITY-SCOPED BOOKMARKS (explained)
//  A sandboxed app may only touch files the user picked in an Open panel.
//  To keep that permission after the app quits, we save a "bookmark": an
//  opaque blob of data that macOS can turn back into a URL *with* the
//  permission attached. Before using it we call
//  `startAccessingSecurityScopedResource()`, and afterwards
//  `stopAccessingSecurityScopedResource()`.
//

import Foundation
import Observation

/// How a saved card is recognised (docs/PLAYERS.md §7). Only drives exist
/// today, known by their volume UUID; an iPod database or MTP device will
/// add a case with its serial number.
enum CardID: Hashable, Sendable {
    /// A mounted volume, by its UUID.
    case volume(String)

    /// The volume UUID of a drive card.
    var volumeUUID: String {
        switch self {
        case .volume(let uuid): return uuid
        }
    }
}

extension CardID: Codable {
    private enum CodingKeys: String, CodingKey { case kind, value }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try c.decode(String.self, forKey: .kind)
        guard kind == "volume" else {
            throw DecodingError.dataCorruptedError(forKey: .kind, in: c,
                                                   debugDescription: "Unknown card kind “\(kind)”")
        }
        self = .volume(try c.decode(String.self, forKey: .value))
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .volume(let uuid):
            try c.encode("volume", forKey: .kind)
            try c.encode(uuid, forKey: .value)
        }
    }
}

/// A card the user set up: which player it belongs to, and everything
/// QueueSync remembers about it.
struct KnownDevice: Hashable, Identifiable, Sendable {

    /// How the card is recognised.
    let cardID: CardID

    /// The card's own name, as Finder shows it, kept up to date by
    /// `followVolumeName` when the card connects or is renamed. Saved as
    /// `name`. What the app shows is `name(in:)`.
    var volumeName: String

    /// The name chosen for the player in QueueSync (#409), the same on all
    /// its drives. `nil` means none: see `PlayerName.standard`.
    var customName: String?

    /// Which player the card belongs to.
    var playerID: PlayerID

    /// Which of the player's firmwares it runs. The user can change this
    /// later.
    var firmwareID: FirmwareID

    /// Which of the player's drives this is (docs/PLAYERS.md §7.1). `nil`
    /// means the player's only drive, or its Card drive.
    var driveID: DriveID?

    /// Shared by the saved drives of one player with more than one drive
    /// (docs/PLAYERS.md §7.1), so they're found together even when none is
    /// mounted. `nil` on a player with one drive.
    var playerGroupID: UUID?

    /// Security-scoped bookmark granting write access to the card root.
    var bookmarkData: Data

    /// When the user first confirmed this card.
    let addedDate: Date

    /// `false` until a sync has completed. Until then, automatic syncs
    /// stop for review instead of applying (a safety rule).
    var hasCompletedFirstSync: Bool

    /// What happens when this card connects. `nil` means the default, `.ask`.
    var autoSync: AutoSyncMode?

    /// What automatic syncs do without asking (#99). All on their defaults
    /// until set in Advanced….
    var autoSyncAnswers = AutoSyncAnswers()

    /// "Don't show these steps again" in Sync Complete (#290): its eject and library
    /// steps are left out for this player. `nil` means they show. The
    /// General tab's switch is its opposite.
    var hidesSyncSteps: Bool?

    /// Whether to put a cover file in each album folder (on a player with
    /// an `albumCovers` block). `nil` means on (the default).
    var albumCovers: Bool?

    /// Playlist settings for players whose playlists are imported by hand.
    var playlists = PlaylistCardSettings()

    /// What the user chose to sync to this device. Use `effectiveSelection`.
    var selection: SyncSelection?

    /// What the Audiobooks tab is set to. Use `effectiveAudiobooks`.
    var audiobooks: AudiobookSelection?

    /// What the Podcasts tab is set to. Use `effectivePodcasts`.
    var podcasts: PodcastSelection?

    /// What the Photos tab is set to. Use `effectivePhotos`.
    var photos: PhotoSelection?

    /// The General tab's conversion boxes (#14, #118). Use `effectiveMusicConversion`.
    var musicConversion: MusicConversion?

    /// Each extension's own state on this card (docs/PLAYERS.md §5.5).
    var extensions = CardExtensionState()

    /// Fields a newer QueueSync wrote that this one doesn't know.
    var unknownFields: [String: JSONValue] = [:]

    init(volumeUUID: String, name: String, playerID: PlayerID, firmwareID: FirmwareID,
         bookmarkData: Data, addedDate: Date, hasCompletedFirstSync: Bool) {
        cardID = .volume(volumeUUID)
        self.volumeName = name
        self.playerID = playerID
        self.firmwareID = firmwareID
        self.bookmarkData = bookmarkData
        self.addedDate = addedDate
        self.hasCompletedFirstSync = hasCompletedFirstSync
    }

    /// The card's volume UUID. This is how we recognise it.
    var volumeUUID: String { cardID.volumeUUID }

    var id: String { volumeUUID }

    /// This card's profile, or `nil` if the catalog doesn't know its player
    /// or firmware (a card set up by a newer QueueSync, say).
    func profile(in catalog: PlayerCatalog) -> DeviceProfile? {
        catalog.profile(player: playerID, firmware: firmwareID, drive: driveID)
    }

    // MARK: Settings with defaults

    /// The album-covers setting, with its default (on: most Apple Music
    /// artwork isn't inside the song files, so without covers the player
    /// shows none). Turning it on adds covers at the next sync; turning it
    /// off removes QueueSync's covers then.
    var effectiveAlbumCovers: Bool { albumCovers ?? true }

    /// Keep only new or changed playlists in the import folder, so the
    /// player's Import is quick.
    var importOnlyChangedPlaylists: Bool? {
        get { playlists.importOnlyChanged }
        set { playlists.importOnlyChanged = newValue }
    }

    /// The setting, with its default (off: every playlist stays in the
    /// import folder, so none can miss the player's Import).
    var effectiveImportOnlyChangedPlaylists: Bool { importOnlyChangedPlaylists ?? false }

    /// Put every playlist up for import at the next sync (one time).
    var reimportAllPlaylists: Bool? {
        get { playlists.reimportAll }
        set { playlists.reimportAll = newValue }
    }

    /// The auto-sync setting, with its default.
    var effectiveAutoSync: AutoSyncMode { autoSync ?? .ask }

    /// The selection, or an empty one if none was saved yet.
    var effectiveSelection: SyncSelection { selection ?? SyncSelection() }

    /// The audiobook settings, or the default (off) if none were saved.
    var effectiveAudiobooks: AudiobookSelection { audiobooks ?? AudiobookSelection() }

    /// The podcast settings, or the default (off) if none were saved.
    var effectivePodcasts: PodcastSelection { podcasts ?? PodcastSelection() }

    /// The photo settings, or the default (off) if none were saved.
    var effectivePhotos: PhotoSelection { photos ?? PhotoSelection() }

    /// The conversion settings, or the default (both off) if none were saved.
    var effectiveMusicConversion: MusicConversion { musicConversion ?? MusicConversion() }

    // MARK: Extension state

    /// The firmware version the user typed in (Q2 Pod shows it under About
    /// as "CFW. Version"), used for update checks. Optional.
    var installedFirmwareVersion: String? {
        get { extensions.firmwareUpdateCheck.installedVersion }
        set { extensions.firmwareUpdateCheck.installedVersion = newValue }
    }

    /// The last firmware release the user dismissed, e.g. "1.8.5".
    var dismissedFirmwareRelease: String? {
        get { extensions.firmwareUpdateCheck.dismissedRelease }
        set { extensions.firmwareUpdateCheck.dismissedRelease = newValue }
    }

    /// Firmware QueueSync put on this card that the player hasn't been
    /// confirmed to have installed yet. Next time the card connects, the
    /// app asks whether the update finished (the card can't tell us).
    var pendingFirmwareInstall: PendingFirmwareInstall? {
        get { extensions.firmwareInstall.pending }
        set { extensions.firmwareInstall.pending = newValue }
    }

    /// Whether installing Q2 Pod first asks for Shanling's firmware when no
    /// copy is saved on the Mac (the default). Player-wide, like the rest of
    /// the firmware install state.
    var asksForStockFirmware: Bool {
        get { !(extensions.firmwareInstall.stockQuestionOff ?? false) }
        set { extensions.firmwareInstall.stockQuestionOff = newValue ? nil : true }
    }

    /// The firmware this player is known to run, or `nil` while that's in
    /// doubt: another firmware is on the card and you haven't said whether
    /// the player installed it. (A waiting update of the same firmware
    /// leaves no doubt.) Builds without FIRMWARE_INSTALL never put firmware
    /// on a card, so a record left by a build with it is ignored there.
    var knownFirmware: FirmwareID? {
        #if FIRMWARE_INSTALL
        if let pending = pendingFirmwareInstall, pending.image.firmwareID != firmwareID { return nil }
        #endif
        return firmwareID
    }

    /// Takes the card's current volume name, so a card renamed in Finder
    /// is shown by its new name (unless a name was chosen in QueueSync, which
    /// stays). The card is still recognised by its UUID.
    ///
    /// - Parameter mountedName: The name of the mounted volume with this
    ///   device's UUID. A blank name is ignored.
    /// - Returns: `true` if `volumeName` changed (and so needs saving).
    mutating func followVolumeName(_ mountedName: String) -> Bool {
        guard mountedName != volumeName,
              !mountedName.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        volumeName = mountedName
        return true
    }
}

/// Playlist settings on a card, for players whose playlists are imported
/// by hand on the player.
struct PlaylistCardSettings: Codable, Hashable, Sendable {
    /// Keep only new or changed playlists in the import folder. `nil` means off.
    var importOnlyChanged: Bool?
    /// Put every playlist up for import at the next sync (one time).
    var reimportAll: Bool?
}

/// Each extension's state on one card, in its own section
/// (`extensions.<id>` in `devices.json`).
struct CardExtensionState: Hashable, Sendable {
    /// `firmwareInstall`: firmware placed on the card, waiting to install.
    var firmwareInstall = FirmwareInstallState()
    /// `firmwareUpdateCheck`: what the user told the update check.
    var firmwareUpdateCheck = FirmwareUpdateCheckState()
    /// Sections for extensions this QueueSync doesn't know, kept as read.
    var unknownFields: [String: JSONValue] = [:]
}

/// The firmware install extension's state on a card.
struct FirmwareInstallState: Codable, Hashable, Sendable {
    var pending: PendingFirmwareInstall?
    /// `true` once the user chose "Don't ask again for this Q2" in the
    /// install sheet's stock-first step; `nil` means ask.
    var stockQuestionOff: Bool?
}

/// The firmware update check's state on a card.
struct FirmwareUpdateCheckState: Codable, Hashable, Sendable {
    /// The version the user typed in.
    var installedVersion: String?
    /// The last release the user dismissed.
    var dismissedRelease: String?
}

extension CardExtensionState: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable { case firmwareInstall, firmwareUpdateCheck }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        firmwareInstall = try c.decodeIfPresent(FirmwareInstallState.self, forKey: .firmwareInstall) ?? .init()
        firmwareUpdateCheck = try c.decodeIfPresent(FirmwareUpdateCheckState.self, forKey: .firmwareUpdateCheck) ?? .init()
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        if firmwareInstall != .init() { try c.encode(firmwareInstall, forKey: .firmwareInstall) }
        if firmwareUpdateCheck != .init() { try c.encode(firmwareUpdateCheck, forKey: .firmwareUpdateCheck) }
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension KnownDevice {
    /// The player and firmware a record saved before players means by its
    /// `firmware` / `kind`: every card was then a Q2 ("q2Pod" or "stock").
    /// Used for saved cards and saved firmware images.
    static func legacyFirmware(kind: String) -> (PlayerID, FirmwareID) {
        (.shanlingQ2, kind == "q2Pod" ? .q2Pod : .q2Stock)
    }
}

extension KnownDevice: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case cardID, volumeName = "name", customName, playerID, firmwareID, driveID, playerGroupID, bookmarkData, addedDate, hasCompletedFirstSync,
             autoSync, autoSyncAnswers, hidesSyncSteps, albumCovers, playlists, selection, audiobooks, podcasts, photos, musicConversion,
             extensions
        // Read from files saved before players (schema 1), never written.
        case volumeUUID, firmware, installedFirmwareVersion, dismissedFirmwareRelease,
             pendingFirmwareInstall, importOnlyChangedPlaylists, reimportAllPlaylists
    }

    /// Reads a card, moving one saved before players into today's shape: a
    /// card without a player is a Shanling Q2 running its saved `firmware`,
    /// and loose firmware and playlist fields move into their sections.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let id = try c.decodeIfPresent(CardID.self, forKey: .cardID) {
            cardID = id
        } else {
            cardID = .volume(try c.decode(String.self, forKey: .volumeUUID))
        }
        volumeName = try c.decode(String.self, forKey: .volumeName)
        customName = try c.decodeIfPresent(String.self, forKey: .customName)
        if let player = try c.decodeIfPresent(PlayerID.self, forKey: .playerID) {
            playerID = player
            firmwareID = try c.decode(FirmwareID.self, forKey: .firmwareID)
        } else {
            (playerID, firmwareID) = KnownDevice.legacyFirmware(kind: try c.decode(String.self, forKey: .firmware))
        }
        driveID = try c.decodeIfPresent(DriveID.self, forKey: .driveID)
        playerGroupID = try c.decodeIfPresent(UUID.self, forKey: .playerGroupID)
        bookmarkData = try c.decode(Data.self, forKey: .bookmarkData)
        addedDate = try c.decode(Date.self, forKey: .addedDate)
        hasCompletedFirstSync = try c.decode(Bool.self, forKey: .hasCompletedFirstSync)
        autoSync = try c.decodeIfPresent(AutoSyncMode.self, forKey: .autoSync)
        autoSyncAnswers = (try? c.decodeIfPresent(AutoSyncAnswers.self, forKey: .autoSyncAnswers)) ?? AutoSyncAnswers()
        hidesSyncSteps = try c.decodeIfPresent(Bool.self, forKey: .hidesSyncSteps)
        albumCovers = try c.decodeIfPresent(Bool.self, forKey: .albumCovers)
        playlists = try c.decodeIfPresent(PlaylistCardSettings.self, forKey: .playlists)
            ?? PlaylistCardSettings(
                importOnlyChanged: try c.decodeIfPresent(Bool.self, forKey: .importOnlyChangedPlaylists),
                reimportAll: try c.decodeIfPresent(Bool.self, forKey: .reimportAllPlaylists))
        selection = try c.decodeIfPresent(SyncSelection.self, forKey: .selection)
        audiobooks = try c.decodeIfPresent(AudiobookSelection.self, forKey: .audiobooks)
        podcasts = try c.decodeIfPresent(PodcastSelection.self, forKey: .podcasts)
        photos = try c.decodeIfPresent(PhotoSelection.self, forKey: .photos)
        musicConversion = try c.decodeIfPresent(MusicConversion.self, forKey: .musicConversion)
        if let saved = try c.decodeIfPresent(CardExtensionState.self, forKey: .extensions) {
            extensions = saved
        } else {
            extensions = CardExtensionState(
                firmwareInstall: FirmwareInstallState(
                    pending: try c.decodeIfPresent(PendingFirmwareInstall.self, forKey: .pendingFirmwareInstall)),
                firmwareUpdateCheck: FirmwareUpdateCheckState(
                    installedVersion: try c.decodeIfPresent(String.self, forKey: .installedFirmwareVersion),
                    dismissedRelease: try c.decodeIfPresent(String.self, forKey: .dismissedFirmwareRelease)))
        }
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(cardID, forKey: .cardID)
        try c.encode(volumeName, forKey: .volumeName)
        try c.encodeIfPresent(customName, forKey: .customName)
        try c.encode(playerID, forKey: .playerID)
        try c.encode(firmwareID, forKey: .firmwareID)
        try c.encodeIfPresent(driveID, forKey: .driveID)
        try c.encodeIfPresent(playerGroupID, forKey: .playerGroupID)
        try c.encode(bookmarkData, forKey: .bookmarkData)
        try c.encode(addedDate, forKey: .addedDate)
        try c.encode(hasCompletedFirstSync, forKey: .hasCompletedFirstSync)
        try c.encodeIfPresent(autoSync, forKey: .autoSync)
        if !autoSyncAnswers.isDefault { try c.encode(autoSyncAnswers, forKey: .autoSyncAnswers) }
        try c.encodeIfPresent(hidesSyncSteps, forKey: .hidesSyncSteps)
        try c.encodeIfPresent(albumCovers, forKey: .albumCovers)
        if playlists != PlaylistCardSettings() { try c.encode(playlists, forKey: .playlists) }
        try c.encodeIfPresent(selection, forKey: .selection)
        try c.encodeIfPresent(audiobooks, forKey: .audiobooks)
        try c.encodeIfPresent(podcasts, forKey: .podcasts)
        try c.encodeIfPresent(photos, forKey: .photos)
        try c.encodeIfPresent(musicConversion, forKey: .musicConversion)
        try c.encode(extensions, forKey: .extensions)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

/// A firmware file QueueSync placed on the card as `update.tar`.
struct PendingFirmwareInstall: Codable, Hashable, Sendable {
    /// What the file is.
    let image: FirmwareImageInfo
    /// When it was put on the card.
    let placedAt: Date
}

/// Persistent list of known and ignored devices.
///
/// A `class` (not a `struct`) because the app shares one instance. It's
/// only used from the main thread via `DeviceMonitor`, so it doesn't need
/// to be `Sendable`. Observable so views reading the known devices through
/// `DeviceMonitor` (the sidebar's sections, say) update when one is saved.
@Observable
final class DeviceStore {

    /// The format version this QueueSync writes. 1: before players (no
    /// version in the file); 2: cards name their player and firmware.
    static let currentSchemaVersion = 2

    /// The saved file's structure.
    private struct FileFormat: Codable {
        var schemaVersion = DeviceStore.currentSchemaVersion
        var knownDevices: [KnownDevice] = []
        var ignoredVolumeUUIDs: Set<String> = []
        var unknownFields: [String: JSONValue] = [:]

        init() {}

        enum CodingKeys: String, CodingKey, CaseIterable {
            case schemaVersion, knownDevices, ignoredVolumeUUIDs
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
            knownDevices = try c.decodeIfPresent([KnownDevice].self, forKey: .knownDevices) ?? []
            ignoredVolumeUUIDs = try c.decodeIfPresent(Set<String>.self, forKey: .ignoredVolumeUUIDs) ?? []
            unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(DeviceStore.currentSchemaVersion, forKey: .schemaVersion)
            try c.encode(knownDevices, forKey: .knownDevices)
            try c.encode(ignoredVolumeUUIDs.sorted(), forKey: .ignoredVolumeUUIDs)
            try encoder.encodeUnknownFields(unknownFields)
        }
    }

    /// Where the JSON is saved.
    let fileURL: URL

    /// In-memory contents.
    private var contents = FileFormat()

    /// `true` if the file was saved by a newer QueueSync. It's read, but
    /// never written, so nothing this version can't read is lost.
    let isReadOnly: Bool

    /// All confirmed devices.
    var knownDevices: [KnownDevice] { contents.knownDevices }

    /// Creates a store, loading any existing file. A file saved before
    /// players load as Q2 cards (`KnownDevice.init(from:)`) and is saved
    /// in today's format the next time anything changes.
    ///
    /// - Parameter directory: Folder to save in. Defaults to the app's
    ///   Application Support folder (inside the sandbox container). Tests
    ///   pass a temp folder.
    init(directory: URL = DeviceStore.defaultDirectory) {
        self.fileURL = directory.appending(path: "devices.json")
        var loaded = FileFormat()
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(FileFormat.self, from: data) {
            loaded = decoded
        }
        // A missing or unreadable file just means "no devices yet".
        isReadOnly = loaded.schemaVersion > Self.currentSchemaVersion
        contents = loaded
    }

    /// `~/Library/Containers/<app>/Data/Library/Application Support/QueueSync`
    /// when sandboxed.
    static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "QueueSync", directoryHint: .isDirectory)
    }

    /// Finds a confirmed device by volume UUID.
    func device(withUUID uuid: String) -> KnownDevice? {
        contents.knownDevices.first { $0.volumeUUID == uuid }
    }

    /// `true` if the user said to ignore this volume.
    func isIgnored(uuid: String) -> Bool {
        contents.ignoredVolumeUUIDs.contains(uuid)
    }

    /// Adds or replaces a confirmed device and saves.
    ///
    /// - Throws: File-system errors from saving.
    func upsert(_ device: KnownDevice) throws {
        contents.knownDevices.removeAll { $0.volumeUUID == device.volumeUUID }
        contents.knownDevices.append(device)
        contents.ignoredVolumeUUIDs.remove(device.volumeUUID)
        try save()
    }

    /// Saves access the user just granted to a card, and saves.
    ///
    /// A card set up for the first time gets a new record. A card that's
    /// already known for the same player (**Allow Access…** on its page)
    /// keeps its record: only the bookmark, name and firmware change, so
    /// its selections, settings, extension state, added date and
    /// first-sync state stay. A known card set up for a different player
    /// starts over with a new record, since its settings were that
    /// player's.
    ///
    /// - Parameters:
    ///   - uuid: The card's volume UUID.
    ///   - name: The card's volume name.
    ///   - playerID: The player the user said (or kept) for it.
    ///   - firmwareID: The firmware the user said (or kept) for it.
    ///   - driveID: Which of the player's drives it is (docs/PLAYERS.md
    ///     §7.1), or `nil` to keep a known card's drive (a new card then
    ///     has none: the player's only drive, or its Card drive).
    ///   - bookmarkData: The new security-scoped bookmark.
    ///   - customName: The name chosen for a new record's player, if any. A
    ///     kept record keeps its own.
    ///   - choices: What a new record is set to sync (its choices from Q2
    ///     Sync), or `nil` for nothing chosen yet. A kept record keeps its own.
    /// - Returns: The saved record.
    /// - Throws: File-system errors from saving.
    @discardableResult
    func rememberAccess(uuid: String, name: String, playerID: PlayerID, firmwareID: FirmwareID,
                        driveID: DriveID? = nil, bookmarkData: Data, customName: String? = nil,
                        startingWith choices: DeviceSyncSettings? = nil) throws -> KnownDevice {
        var record: KnownDevice
        if let existing = device(withUUID: uuid), existing.playerID == playerID {
            record = existing
            record.bookmarkData = bookmarkData
            record.firmwareID = firmwareID
            if let driveID { record.driveID = driveID }
            _ = record.followVolumeName(name)
        } else {
            record = KnownDevice(volumeUUID: uuid, name: name, playerID: playerID, firmwareID: firmwareID,
                                 bookmarkData: bookmarkData, addedDate: .now,
                                 hasCompletedFirstSync: false)
            record.driveID = driveID
            record.customName = customName
            if let choices {
                record.selection = choices.music
                record.audiobooks = choices.audiobooks
                record.podcasts = choices.podcasts
                record.photos = choices.photos
            }
        }
        try upsert(record)
        return record
    }

    /// The other saved drives of `device`'s player (docs/PLAYERS.md §7.1):
    /// the cards with its player group, mounted or not.
    func siblings(of device: KnownDevice) -> [KnownDevice] {
        contents.knownDevices.filter { device.isSiblingDrive(of: $0) }
    }

    /// Saves a card and copies its player-wide settings (firmware, auto-sync,
    /// album covers, firmware update state) to its sibling drives, in one
    /// save.
    ///
    /// - Returns: The siblings as saved.
    /// - Throws: File-system errors from saving.
    @discardableResult
    func upsertSharingPlayerSettings(_ device: KnownDevice) throws -> [KnownDevice] {
        let siblings = siblings(of: device).map { sibling in
            var copy = sibling
            copy.takePlayerSettings(from: device)
            return copy
        }
        let changed = Set(([device] + siblings).map(\.volumeUUID))
        contents.knownDevices.removeAll { changed.contains($0.volumeUUID) }
        contents.knownDevices.append(device)
        contents.knownDevices.append(contentsOf: siblings)
        contents.ignoredVolumeUUIDs.remove(device.volumeUUID)
        try save()
        return siblings
    }

    /// Puts a newly set-up card in one player group with its saved sibling
    /// drives (docs/PLAYERS.md §7.1), and saves.
    ///
    /// The card takes the group of a sibling that has one, or a new group
    /// shared with all of them. It takes the player-wide settings of the
    /// sibling set up first, since the player is already set up that way.
    /// Siblings saved for another player are left alone.
    ///
    /// - Parameters:
    ///   - uuid: The card just set up.
    ///   - siblingUUIDs: The volumes on the same USB device, saved or not.
    /// - Returns: The card as saved, or `nil` if it isn't saved.
    /// - Throws: File-system errors from saving.
    @discardableResult
    func joinPlayerGroup(uuid: String, siblingUUIDs: [String]) throws -> KnownDevice? {
        guard var device = device(withUUID: uuid) else { return nil }
        let siblings = siblingUUIDs.compactMap { self.device(withUUID: $0) }
            .filter { $0.playerID == device.playerID && $0.volumeUUID != uuid }
            .sorted { $0.addedDate < $1.addedDate }
        guard !siblings.isEmpty else { return device }
        let group = siblings.lazy.compactMap(\.playerGroupID).first ?? device.playerGroupID ?? UUID()
        device.playerGroupID = group
        device.takePlayerSettings(from: siblings[0])
        for var sibling in siblings where sibling.playerGroupID != group {
            sibling.playerGroupID = group
            contents.knownDevices.removeAll { $0.volumeUUID == sibling.volumeUUID }
            contents.knownDevices.append(sibling)
        }
        try upsert(device)
        return device
    }

    /// Forgets a device (its bookmark and settings) and saves.
    /// Nothing on the card is touched.
    func forget(uuid: String) throws {
        contents.knownDevices.removeAll { $0.volumeUUID == uuid }
        try save()
    }

    /// Forgets several devices at once (a player's drives), and saves once.
    /// Nothing on the cards is touched.
    func forget(uuids: Set<String>) throws {
        contents.knownDevices.removeAll { uuids.contains($0.volumeUUID) }
        try save()
    }

    /// Hides or shows Sync Complete's everyday steps for a player (#290),
    /// on every saved drive of it, and saves. Does nothing for a card that
    /// isn't saved (forgotten while its result is open).
    func setHidesSyncSteps(_ hides: Bool, uuid: String) throws {
        guard let device = device(withUUID: uuid) else { return }
        let uuids = Set([uuid] + siblings(of: device).map(\.volumeUUID))
        for index in contents.knownDevices.indices where uuids.contains(contents.knownDevices[index].volumeUUID) {
            contents.knownDevices[index].hidesSyncSteps = hides ? true : nil
        }
        try save()
    }

    /// Saves the name chosen for a player (`nil` for none), on every saved
    /// drive of it (#409). Does nothing for a card that isn't saved.
    func setCustomName(_ name: String?, uuid: String) throws {
        guard let device = device(withUUID: uuid) else { return }
        let uuids = Set([uuid] + siblings(of: device).map(\.volumeUUID))
        for index in contents.knownDevices.indices where uuids.contains(contents.knownDevices[index].volumeUUID) {
            contents.knownDevices[index].customName = name
        }
        try save()
    }

    /// Remembers to ignore a volume, and saves.
    func ignore(uuid: String) throws {
        contents.ignoredVolumeUUIDs.insert(uuid)
        try save()
    }

    /// Clears the ignored list so those drives are offered again.
    func clearIgnored() throws {
        contents.ignoredVolumeUUIDs.removeAll()
        try save()
    }

    /// Writes the JSON file atomically (temp file + rename).
    ///
    /// - Side effects: Creates the directory if needed; writes one file in
    ///   the app's own container.
    private func save() throws {
        if isReadOnly { throw DeviceStoreError.newerVersion }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(contents).write(to: fileURL, options: .atomic)
    }
}

/// Why the card list couldn't be saved.
enum DeviceStoreError: LocalizedError, Equatable {
    /// `devices.json` was saved by a newer QueueSync.
    case newerVersion

    var errorDescription: String? {
        switch self {
        case .newerVersion:
            return "Your cards were saved by a newer version of QueueSync, so this version won't change them. Update QueueSync to make changes."
        }
    }
}

// MARK: - Remembered cards (Settings › Your Players)

/// One row of Settings › Your Players: a remembered card, or all the drives of a
/// player with several drives (they share a `playerGroupID`), so forgetting
/// it forgets the whole player.
struct RememberedCard: Identifiable, Hashable, Sendable {
    /// The first drive's volume UUID.
    let id: String
    /// The player the card belongs to.
    let playerID: PlayerID
    /// What the player is called (`KnownDevice.name(in:)`).
    let name: String
    /// What it's called while no name is chosen for it.
    let standardName: String
    /// Every drive's volume UUID.
    let volumeUUIDs: Set<String>
}

extension Array where Element == KnownDevice {
    /// The Connect page's chosen player once `forgotten` cards' players were
    /// forgotten, with `self` the cards still saved: `nil` if the chosen
    /// player was one of them and no saved card uses it now, so the setup
    /// window no longer suggests a player that's gone; otherwise unchanged.
    /// A player chosen before any card was set up stays chosen.
    func chosenPlayer(_ chosen: PlayerID?, afterForgetting forgotten: Set<PlayerID>) -> PlayerID? {
        guard let chosen, forgotten.contains(chosen), !contains(where: { $0.playerID == chosen }) else { return chosen }
        return nil
    }

    /// The saved cards as Settings › Your Players rows, in saved order, a player's
    /// drives together in one row.
    func rememberedCards(in catalog: PlayerCatalog) -> [RememberedCard] {
        var rows: [RememberedCard] = []
        var rowForGroup: [UUID: Int] = [:]
        for device in self {
            if let group = device.playerGroupID, let index = rowForGroup[group] {
                let row = rows[index]
                rows[index] = RememberedCard(id: row.id, playerID: row.playerID,
                                             name: row.name, standardName: row.standardName,
                                             volumeUUIDs: row.volumeUUIDs.union([device.volumeUUID]))
                continue
            }
            if let group = device.playerGroupID { rowForGroup[group] = rows.count }
            rows.append(RememberedCard(id: device.volumeUUID, playerID: device.playerID,
                                       name: device.name(in: catalog), standardName: device.standardName(in: catalog),
                                       volumeUUIDs: [device.volumeUUID]))
        }
        return rows
    }
}
