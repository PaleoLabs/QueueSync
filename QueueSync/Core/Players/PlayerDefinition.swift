//
//  PlayerDefinition.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The saved description of one player and its firmwares: every fact
//  QueueSync needs about a player, as plain data (docs/PLAYERS.md §5).
//  Built-in players (BuiltInPlayers.json) and, later, custom players from
//  the wizard use this same type, the same checker and the same code paths.
//
//  HOW IT FITS
//      PlayerDefinition ──profile(firmware:drive:)──▶ DeviceProfile ──▶ the app
//  Nothing outside a definition asks "which player is this?". The app reads
//  the resolved `DeviceProfile` (principle 1: the app asks the profile,
//  never the player).
//
//  SAVED FORMAT
//  Every type here is `Codable`. Structural types (the definition, its
//  firmwares, feature blocks, storage, recognition, instructions) keep JSON
//  fields they don't know (UnknownFields.swift), so a definition saved by a
//  newer QueueSync survives an older one. Small leaf values (a USB match, a
//  fact source) are replaced whole.
//

import Foundation

// MARK: - IDs

/// A player's ID, e.g. "shanling.q2". Built-in players use "maker.model";
/// custom players will use "custom.<UUID>".
struct PlayerID: RawRepresentable, Codable, Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    init(stringLiteral value: String) { rawValue = value }
    var description: String { rawValue }
}

/// A firmware's ID within its player, e.g. "stock" or "q2pod".
struct FirmwareID: RawRepresentable, Codable, Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    init(stringLiteral value: String) { rawValue = value }
    var description: String { rawValue }
}

/// The name of a piece of code-only behaviour a built-in firmware switches
/// on (docs/PLAYERS.md §5.5). A custom player can't use any.
struct ExtensionID: RawRepresentable, Codable, Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    init(stringLiteral value: String) { rawValue = value }
    var description: String { rawValue }

    /// Puts a firmware file on the card for the player to install.
    static let firmwareInstall: ExtensionID = "firmwareInstall"
    /// Checks for newer firmware releases.
    static let firmwareUpdateCheck: ExtensionID = "firmwareUpdateCheck"
    /// Backs up and restores the firmware's own data on the card.
    static let podDataBackup: ExtensionID = "podDataBackup"
    /// Steps that refresh Cover Flow after album covers change.
    static let coverFlowRefresh: ExtensionID = "coverFlowRefresh"
}

/// How QueueSync reaches a player's storage. Only `.drive` exists today;
/// the iPod database and MTP come later (docs/PLAYERS.md §7). A struct, not
/// an enum, so a definition naming a newer kind still loads.
struct ConnectionKind: RawRepresentable, Codable, Hashable, Sendable {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }

    /// The player's storage is a mounted volume.
    static let drive = ConnectionKind(rawValue: "drive")
}

/// A file system a player can read. A struct, not an enum, so a definition
/// naming one this version doesn't know still loads (it just matches
/// nothing).
struct FileSystemKind: RawRepresentable, Codable, Hashable, Sendable {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }

    static let exFAT = FileSystemKind(rawValue: "exfat")
    /// FAT32 (and older FAT): macOS calls it "MS-DOS (FAT32)".
    static let fat = FileSystemKind(rawValue: "fat")
    static let hfsPlus = FileSystemKind(rawValue: "hfsplus")
    static let apfs = FileSystemKind(rawValue: "apfs")
    /// Windows' own format. A Mac reads it but can't write it, so no player
    /// lists it; it's only recognised, to explain why such a card can't be
    /// synced (#110).
    static let ntfs = FileSystemKind(rawValue: "ntfs")

    /// Name for sentences, e.g. "exFAT".
    var displayName: String {
        switch self {
        case .exFAT: return "exFAT"
        case .fat: return "FAT32"
        case .hfsPlus: return "Mac OS Extended"
        case .apfs: return "APFS"
        case .ntfs: return "NTFS"
        default: return rawValue
        }
    }

    /// The Format name in Disk Utility's Erase sheet, e.g. "ExFAT".
    var diskUtilityName: String {
        switch self {
        case .exFAT: return "ExFAT"
        case .fat: return "MS-DOS (FAT)"
        case .hfsPlus: return "Mac OS Extended (Journaled)"
        case .apfs: return "APFS"
        default: return rawValue
        }
    }

    /// `true` if a volume with this macOS format description (e.g.
    /// "ExFAT", "MS-DOS (FAT32)", "Mac OS Extended (Journaled)") is this
    /// file system.
    func matches(formatDescription: String?) -> Bool {
        guard let format = formatDescription?.lowercased() else { return false }
        switch self {
        case .exFAT: return format.contains("exfat")
        case .fat: return !format.contains("exfat") && (format.contains("fat") || format.contains("ms-dos"))
        case .hfsPlus: return format.contains("mac os extended") || format.contains("hfs")
        case .apfs: return format.contains("apfs")
        case .ntfs: return format.contains("ntfs") || format.contains("windows nt")
        default: return false
        }
    }
}

// MARK: - The definition

/// One player and its firmwares (docs/PLAYERS.md §5).
struct PlayerDefinition: Hashable, Sendable, Identifiable {

    /// The format version this QueueSync writes. Bumped only for changes an
    /// older QueueSync couldn't read safely; new fields don't bump it.
    static let currentSchemaVersion = 1

    /// Where a definition comes from.
    enum Origin: String, Codable, Hashable, Sendable {
        /// Part of the app (BuiltInPlayers.json).
        case builtIn
        /// Made by the user in the custom player wizard.
        case custom
    }

    var schemaVersion = PlayerDefinition.currentSchemaVersion
    var id: PlayerID
    var origin: Origin
    var identity: PlayerIdentity
    var connection: ConnectionKind = .drive
    var recognition: Recognition
    var storage: StorageFacts
    /// Features every firmware shares; each firmware's `features` patch it.
    var baseFeatures: Features
    /// At least one.
    var firmwares: [FirmwareDefinition]
    /// Where the facts came from (principle 9).
    var sources: [FactSource] = []
    /// The oldest QueueSync version that can use this entry, e.g. "0.6",
    /// for a player that needs code older versions lack. An older app
    /// ignores the entry in a downloaded catalog (docs/PLAYERS.md §16.2).
    /// Built-in players only; `nil` for most.
    var minimumAppVersion: String?
    /// Hidden from the setup lists, but cards already set up with it keep
    /// working: players are never deleted from the catalog
    /// (docs/PLAYERS.md §16.2). Built-in players only.
    var retired = false
    /// Fields a newer QueueSync wrote that this one doesn't know.
    var unknownFields: [String: JSONValue] = [:]

    /// The firmware with this ID, if the player has it.
    func firmware(_ id: FirmwareID) -> FirmwareDefinition? {
        firmwares.first { $0.id == id }
    }

    /// The single value the app reads for this player running `firmware`
    /// on one of its drives (`nil`: its Card drive), or `nil` if the player
    /// has no such firmware or a required feature is missing (the checker
    /// reports that).
    func profile(firmware id: FirmwareID, drive: DriveID? = nil) -> DeviceProfile? {
        guard let firmware = firmware(id) else { return nil }
        return DeviceProfile(player: self, firmware: firmware, drive: drive)
    }
}

/// One firmware a player can run (docs/PLAYERS.md §5).
struct FirmwareDefinition: Hashable, Sendable, Identifiable {
    var id: FirmwareID
    /// Name shown in the UI, e.g. "Shanling (stock)".
    var name: String
    /// Only what differs from the player's `baseFeatures`: a block here
    /// replaces the base's block of the same kind.
    var features = Features()
    var instructions = Instructions()
    /// Items QueueSync must never touch on this firmware's cards.
    var reservedItems: ReservedItemRules
    /// Code-only behaviour this firmware switches on. Built-in players only.
    var extensions: Set<ExtensionID> = []
    /// A page on how to get this firmware, linked where a kind of content
    /// needs it, in builds that can't install firmware. Optional.
    var howToGetURL: URL?
    /// Where this firmware comes from and how its file is recognised, for
    /// the firmware install and update-check extensions. Built-in only.
    var firmwareSource: FirmwareSource?
    /// How each feature is known on this firmware, by feature
    /// (`FeatureKey` raw value, e.g. "playlists"). Feeds the README's
    /// capability table. A key this version doesn't know is kept as read.
    /// Custom players have none.
    var featureFacts: [String: FeatureFact] = [:]
    var unknownFields: [String: JSONValue] = [:]

    /// How `feature` is known on this firmware, if recorded.
    func fact(for feature: FeatureKey) -> FeatureFact? {
        featureFacts[feature.rawValue]
    }
}

/// Names and icon (docs/PLAYERS.md §5).
struct PlayerIdentity: Hashable, Sendable {
    /// e.g. "Shanling Q2".
    var fullName: String
    /// Used in sentences and columns, e.g. "Q2".
    var shortName: String
    /// e.g. "Shanling".
    var maker: String
    /// An SF Symbol name, e.g. "ipod".
    var symbolName: String
    /// The player's Help page: a file name in `docs/guide/players/`
    /// without ".md", e.g. "shanling-q2". `nil` (a custom player) uses the
    /// user guide's general sections.
    var helpPage: String?
    /// Other names people search for in the player chooser, e.g. "iPod
    /// Video" or "FiiO" (the maker behind Snowsky). The full name, short
    /// name and maker are always searched; spaces and punctuation are
    /// ignored, so these are only for words they don't contain.
    var aliases: [String] = []
    var unknownFields: [String: JSONValue] = [:]
}

/// How a player is recognised and connected (docs/PLAYERS.md §5.3).
struct Recognition: Hashable, Sendable {
    /// What the player reports over USB. A drive matching any of these is
    /// offered as this player. Usually none for a custom player.
    var usbSignatures: [USBSignature] = []
    /// `true` for a catch-all player (any Rockbox device, say): it's
    /// offered only when no other player's signatures match the drive, so
    /// a model's own definition always wins (`PlayerCatalog`). Built-in
    /// players only; a custom player never has signatures.
    var isFallback = false
    /// `true` if the player never shows up on a Mac as a drive (Android
    /// players), so its card only syncs in a card reader (docs/PLAYERS.md
    /// §15 item 9). Changes the wording, not how sync works. Such a player
    /// has no USB signatures.
    var cardReaderOnly = false
    /// Steps on the "Connect your player" page.
    var connectSteps: [String] = []
    /// A line about using the player's card in a card reader instead.
    var cardReaderNote: String?
    /// Helps the user tell this player's firmwares apart in the setup sheet.
    var firmwareHint: String?
    /// Says why a set-up drive can't sync while the player runs another
    /// firmware, and what to do (#182): an iPod set up on Rockbox, in
    /// Apple's disk mode or on Apple's firmware, shows the same disk but
    /// not Rockbox's USB signature. Only a player with this note holds off
    /// syncing then (`PlayerCatalog.otherFirmwareNote`); the note needs a
    /// USB signature that names a firmware.
    var otherFirmwareNote: String?
    var unknownFields: [String: JSONValue] = [:]
}

/// What a player's storage is like (docs/PLAYERS.md §5.2).
struct StorageFacts: Hashable, Sendable {
    /// File systems the player reads. A drive in another format is warned
    /// about, and never written to.
    var fileSystems: [FileSystemKind]
    /// Where the card is mounted on the player itself, e.g. "/mnt/mmc"
    /// (used in playlist paths).
    var mountPath: String
    /// The hidden folder at the card root where QueueSync keeps its state.
    /// Q2 cards keep ".q2sync"; new players default to ".queuesync".
    var stateFolderName: String = ".queuesync"
    /// `true` if, connected by USB, the player shows the Mac only its
    /// volume, so the card's partition table can't be checked.
    var partitionTableHiddenOverUSB = false
    /// The partition scheme the player needs, or `nil` if it reads any.
    /// A card on another scheme gets advice to re-format it (never a block).
    var partitionScheme: PartitionScheme?
    /// `true` once `partitionScheme` has been checked on a real player (a
    /// card on another scheme it didn't read). Until then a card on another
    /// scheme gets a grey note, not an orange warning: the scheme may be
    /// only research, and a warning could push someone to re-format a card
    /// that works (#152).
    var partitionSchemeVerifiedOnDevice = false
    /// `true` if the disk holds a partition the player starts from (an
    /// iPod's firmware partition, before its music volume). Erasing the
    /// disk would leave the player unable to start, so QueueSync never
    /// gives layout advice for it (`CardFormatAdvice`).
    var keepsFirmwarePartition = false
    /// Limits on the names of files and folders.
    var nameRules = NameRules()
    /// Space always left free on the card, in bytes: firmware caches and
    /// the player's own files need room.
    var reservedFreeBytes: Int64 = StorageFacts.defaultReservedFreeBytes
    /// Where QueueSync looks for music it didn't put on the card.
    var cardOnlyMusicScope: CardOnlyMusicScope = .musicFolder
    /// The player's drives, where it has more than one card's worth
    /// (PlayerDrives.swift). Empty means one Card drive with these facts;
    /// read them through `effectiveDrives` and `drive(_:)`.
    var drives: [DriveDefinition] = []
    var unknownFields: [String: JSONValue] = [:]

    /// The free space kept when a definition doesn't say: 200 MB.
    static let defaultReservedFreeBytes: Int64 = 200 * 1_000_000
}

/// Limits on file and folder names on a player's storage
/// (docs/PLAYERS.md §5.2).
struct NameRules: Hashable, Sendable {
    /// Longest name, in UTF-8 bytes, the player handles. Names are cut to
    /// fit, at a character boundary.
    var maximumBytes = NameRules.defaultMaximumBytes
    /// `true` if "Song.mp3" and "song.mp3" are different files. QueueSync
    /// compares card paths ignoring case, as FAT and exFAT do; the checker
    /// refuses `true` until a player needs it.
    var caseSensitive = false
    var unknownFields: [String: JSONValue] = [:]

    /// The limit used when a definition doesn't say: short enough for
    /// every FAT and Linux-based player seen so far.
    static let defaultMaximumBytes = 100
}

/// Where QueueSync looks for music it didn't put on the card ("card-only"
/// music, offered to move to the Mac or delete). The safe default is only
/// the music folder: a phone's card is full of ringtones and recordings
/// that QueueSync must not offer to delete (principle 7).
enum CardOnlyMusicScope: String, Hashable, Sendable {
    /// Only inside the music folder.
    case musicFolder
    /// The whole card, except reserved and hidden items.
    case wholeCard
}

/// A width and height in pixels.
struct PixelSize: Codable, Hashable, Sendable {
    var width: Int
    var height: Int
}

/// Steps on the player itself (docs/PLAYERS.md §5.4). Each is optional;
/// `DeviceProfile` supplies a general line where one is missing.
struct Instructions: Hashable, Sendable {
    /// How to make the player pick up new music.
    var libraryScan: String?
    /// How to import the playlists QueueSync wrote.
    var playlistImport: String?
    /// Where to find the installed firmware version.
    var versionLocation: String?
    /// Steps that make the player show album covers that changed.
    var coverRefresh: [String] = []
    /// The menu that installs a firmware file from the card.
    var firmwareUpdateMenuPath: String?
    /// The battery level, in percent, the player needs before it installs
    /// a firmware file ("Charge the R1 to at least 30%."). `nil`: "well
    /// charged".
    var firmwareUpdateBattery: Int?
    /// A sentence on starting the update by hand when the player won't
    /// start after an install.
    var firmwareRecovery: String?
    /// Where the player shows QueueSync's album covers, and what makes
    /// them appear (the General tab's Covers section).
    var coversNote: String?
    /// Why this firmware doesn't hold a kind of content another of the
    /// player's firmwares holds, by kind (`ContentKind` raw value, e.g.
    /// "audiobooks"). Shown on that kind's tab; a general sentence
    /// stands in for a kind with none.
    var missingKindReasons: [String: String] = [:]
    var unknownFields: [String: JSONValue] = [:]
}

/// Where a definition's facts came from (principle 9).
struct FactSource: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Hashable, Sendable {
        /// Seen on a real player.
        case checkedOnDevice
        /// The maker's (or firmware author's) documentation.
        case documented
        /// What users report.
        case userReports
        /// Not confirmed.
        case guess
    }
    var kind: Kind
    /// What was checked or read, e.g. "Q2 on stock V1.36: USB identity".
    var summary: String
    /// When, as "YYYY-MM-DD".
    var checked: String?
}

/// How one feature is known on one firmware (principle 9). A feature that's
/// on needs real evidence: the checker refuses `.guess` for it, so a guess
/// can only describe a feature that's off ("might work, not tried").
struct FeatureFact: Codable, Hashable, Sendable {
    var kind: FactSource.Kind
    /// A few words for the capability table, e.g. "confirmed on Q2 Pod 1.8.9".
    var note: String?
    /// A sentence shown in the app on the feature's tab of the player's
    /// page, e.g. that playlists are untested on this player. Optional;
    /// nothing shows without one.
    var appNote: String?
    /// When, as "YYYY-MM-DD".
    var checked: String?
}

/// A feature a firmware can hold, as the capability table lists them, in
/// table order.
enum FeatureKey: String, CaseIterable, Hashable, Sendable {
    case music, playlists, albumCovers, audiobooks, podcasts, photos

    /// `true` if `features` has this feature's block.
    func isPresent(in features: Features) -> Bool {
        switch self {
        case .music: return features.music != nil
        case .playlists: return features.playlists != nil
        case .albumCovers: return features.albumCovers != nil
        case .audiobooks: return features.audiobooks != nil
        case .podcasts: return features.podcasts != nil
        case .photos: return features.photos != nil
        }
    }

    /// The row's name in the capability table.
    var title: String {
        switch self {
        case .music: return "Music"
        case .playlists: return "Playlists"
        case .albumCovers: return "Album covers"
        case .audiobooks: return "Audiobooks"
        case .podcasts: return "Podcasts"
        case .photos: return "Photos"
        }
    }
}

// MARK: - Features

/// What a firmware can hold (docs/PLAYERS.md §5.1). Every block is
/// optional: a missing block means the feature isn't supported. Each block
/// carries its own limits.
struct Features: Hashable, Sendable {
    var music: MusicFeature?
    var playlists: PlaylistFeature?
    var albumCovers: AlbumCoverFeature?
    var audiobooks: AudiobookFeature?
    var podcasts: PodcastFeature?
    var photos: PhotoFeature?
    /// Blocks a newer QueueSync knows (video, say), kept as read.
    var unknownFields: [String: JSONValue] = [:]

    /// These features with `patch`'s blocks taking the place of the same
    /// kind here.
    func patched(with patch: Features) -> Features {
        var result = self
        if let music = patch.music { result.music = music }
        if let playlists = patch.playlists { result.playlists = playlists }
        if let albumCovers = patch.albumCovers { result.albumCovers = albumCovers }
        if let audiobooks = patch.audiobooks { result.audiobooks = audiobooks }
        if let podcasts = patch.podcasts { result.podcasts = podcasts }
        if let photos = patch.photos { result.photos = photos }
        result.unknownFields.merge(patch.unknownFields) { _, new in new }
        return result
    }
}

/// Music: required for every player.
struct MusicFeature: Hashable, Sendable {
    /// The folder at the card root that holds synced music, laid out as
    /// `Artist/Album/Track`.
    var folderName: String
    /// The audio formats the player plays, by format, not extension
    /// (`.m4a` holds AAC or Apple Lossless). At least one. A definition
    /// that doesn't say plays all five.
    var playableFormats: [AudioFormat] = AudioFormat.all
    /// The most detailed audio it plays (#165); none by default.
    var limits = AudioLimits.none
    var unknownFields: [String: JSONValue] = [:]
}

/// The highest sample rate and bit depth a player plays (#165). Player
/// facts from the maker's manual, never user options; a limit no source
/// states is left out. A song over a limit counts as one the player can't
/// play, and a conversion is brought down to fit (`AudioOutputChooser`,
/// `AudioConverter`). Songs only: books and episodes aren't checked.
struct AudioLimits: Codable, Hashable, Sendable {
    /// Highest sample rate in Hz, e.g. 48000.
    var maximumSampleRate: Int?
    /// Highest bit depth of lossless audio: 16 or 24.
    var maximumBitDepth: Int?

    static let none = AudioLimits()

    /// `true` if neither limit is set.
    var isNone: Bool { maximumSampleRate == nil && maximumBitDepth == nil }

    /// The bit depths a limit may be: what QueueSync writes.
    static let bitDepths = [16, 24]

    /// Sample rates in use, low to high. The 44.1 kHz family is the
    /// multiples of 11,025 Hz; the others are the 48 kHz family.
    static let standardSampleRates = [8_000, 11_025, 12_000, 16_000, 22_050, 24_000, 32_000, 44_100, 48_000,
                                      88_200, 96_000, 176_400, 192_000, 352_800, 384_000]

    /// `rate`, or the highest standard rate under the limit: from the same
    /// family when that's nearly as high (96 → 48 kHz, 88.2 → 44.1 kHz on
    /// a 48 kHz player), else from either (48 → 44.1 kHz on a 44.1 kHz
    /// player, not 32 kHz).
    func sampleRate(fitting rate: Double) -> Double {
        guard let maximum = maximumSampleRate, rate > Double(maximum) else { return rate }
        let under = Self.standardSampleRates.filter { $0 <= maximum }
        let best = under.last ?? maximum
        let isCDFamily = Int(rate) % 11_025 == 0
        if let same = under.last(where: { ($0 % 11_025 == 0) == isCDFamily }), Double(same) >= 0.9 * Double(best) {
            return Double(same)
        }
        return Double(best)
    }

    /// `bits`, or the limit if that's lower.
    func bitDepth(fitting bits: Int) -> Int {
        maximumBitDepth.map { min($0, bits) } ?? bits
    }

    /// What's over the limits in a song of this rate and depth, e.g.
    /// "24-bit, 96 kHz" or "96 kHz"; `nil` if it fits. An unknown value
    /// counts as fitting.
    func excess(sampleRate: Double?, bitDepth: Int?) -> String? {
        var parts: [String] = []
        if let bits = bitDepth, let maximum = maximumBitDepth, bits > maximum { parts.append("\(bits)-bit") }
        if let rate = sampleRate, let maximum = maximumSampleRate, rate > Double(maximum) {
            parts.append(Self.kHz(rate))
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// e.g. "96 kHz", "44.1 kHz".
    static func kHz(_ rate: Double) -> String {
        let kilo = rate / 1000
        return kilo == kilo.rounded() ? "\(Int(kilo)) kHz" : "\(String(format: "%g", kilo)) kHz"
    }
}

/// Playlists.
struct PlaylistFeature: Hashable, Sendable {
    /// Where playlist files go (at the card root).
    var folderName: String
    var format: PlaylistFormat
    /// The player keeps at most this many playlists.
    var maximumCount: Int
    /// Longest playlist name, in UTF-8 bytes, the player stores correctly.
    var maximumNameBytes: Int
    /// How the player picks up the playlist files.
    var loading: Loading = .direct
    var unknownFields: [String: JSONValue] = [:]

    /// How a player picks up the playlist files QueueSync writes
    /// (docs/PLAYERS.md §12 row 10).
    enum Loading: String, Hashable, Sendable {
        /// The user imports them on the player, so QueueSync can leave
        /// unchanged files alone and offer to re-import them all.
        case imported
        /// The player reads the folder itself.
        case direct
    }
}

/// Album covers: a picture file QueueSync puts in each album folder (and
/// each book and show folder), made from the songs' artwork. Always written
/// as a baseline RGB JPEG, which every player seen so far decodes cheaply.
struct AlbumCoverFeature: Hashable, Sendable {
    /// The file QueueSync writes, e.g. "cover.jpg".
    var fileName: String
    /// Longest side of the picture, in pixels. Big pictures can run a
    /// small player out of memory.
    var maximumPixels: Int
    /// Names the player reads as a folder's picture. A folder holding one
    /// of these that QueueSync didn't write is left alone.
    var folderArtworkNames: [String]
    /// Where the player looks for covers (docs/PLAYERS.md §5.1.1). The
    /// user only turns covers on or off; this decides how they get there.
    var style: Style = .folderImage
    var unknownFields: [String: JSONValue] = [:]

    /// Where a player looks for a song's cover.
    enum Style: String, Hashable, Sendable, CaseIterable {
        /// A picture file in the album folder (`fileName`).
        case folderImage
        /// Only artwork inside the song file: a picture file does nothing.
        case embedded
        /// Either. QueueSync writes the folder image: one small file per
        /// album instead of a change to every song.
        case both
    }

    /// `true` if QueueSync writes `fileName` in album, book and show
    /// folders; `false` for a player that reads embedded artwork only.
    var writesFolderImage: Bool { style != .embedded }
}

/// Audiobooks, one folder per book.
struct AudiobookFeature: Hashable, Sendable {
    var folderName: String
    /// A book file this big or bigger won't play, in bytes; `nil` if no
    /// limit is known. The book still syncs; it's only flagged.
    var maximumFileBytes: UInt64?
    /// A book file longer than this may not play, in seconds; `nil` if no
    /// limit is known. Only a warning: it depends on the file.
    var longFileWarningSeconds: Double?
    var unknownFields: [String: JSONValue] = [:]

    /// `true` if a part is too big for the player to play at all.
    func isTooBig(_ part: AudiobookPart) -> Bool {
        maximumFileBytes.map { part.fileSize >= $0 } ?? false
    }

    /// `true` if a part is long enough that the player may refuse it.
    func isLong(_ part: AudiobookPart) -> Bool {
        longFileWarningSeconds.map { part.durationSeconds > $0 } ?? false
    }

    /// The size limit for sentences, e.g. "2 GB".
    var maximumFileSizeText: String {
        Int64(clamping: maximumFileBytes ?? 0).formatted(ByteCountFormatStyle(style: .memory))
    }

    /// The length limit for sentences, e.g. "24 hours".
    var longFileText: String {
        let hours = Int(((longFileWarningSeconds ?? 0) / 3600).rounded())
        return hours == 1 ? "1 hour" : "\(hours) hours"
    }
}

/// Podcasts, one folder per show.
struct PodcastFeature: Hashable, Sendable {
    var folderName: String
    /// `true` if the player plays video episodes. Recorded for when
    /// QueueSync syncs video; until then video episodes are always skipped.
    var allowsVideo = false
    var unknownFields: [String: JSONValue] = [:]
}

/// Photos: albums as folders, loose photos allowed.
struct PhotoFeature: Hashable, Sendable {
    var folderName: String
    /// The player's photo viewer, in pixels.
    var screenSize: PixelSize
    /// The box each photo is scaled down to fit, in pixels. Usually twice
    /// the screen, so photos stay sharp when zoomed and still open quickly.
    var outputSize: PixelSize
    /// The player shows at most this many photos in one grid (an album, or
    /// All Photos); `nil` if no limit is known. All are still copied.
    var maximumPerAlbum: Int?
    /// The player lists at most this many album folders; `nil` if no limit
    /// is known.
    var maximumAlbums: Int?
    var unknownFields: [String: JSONValue] = [:]
}

// MARK: - Recognising a drive

/// What a player reports about itself over USB. It matches a drive when
/// every `allOf` match holds and, if `anyOf` isn't empty, at least one of
/// those does.
struct USBSignature: Codable, Hashable, Sendable {
    var allOf: [DriveMatch] = []
    var anyOf: [DriveMatch] = []
    /// The firmware a drive matching this signature must be running, when
    /// what it reports proves it: Rockbox names itself "Rockbox.org", which
    /// no maker's firmware does (#181). The setup sheet then starts on that
    /// firmware instead of asking. `nil` (most signatures, the HiBy R1's:
    /// the same IDs on HiBy's firmware and Sonix) when it could be any.
    /// Written only when set.
    var firmware: FirmwareID?

    /// `true` if `identity` fits this signature.
    func matches(_ identity: DriveIdentity) -> Bool {
        guard !allOf.isEmpty || !anyOf.isEmpty else { return false }
        return allOf.allSatisfy { $0.matches(identity) }
            && (anyOf.isEmpty || anyOf.contains { $0.matches(identity) })
    }
}

/// One fact a drive may report. Text compares ignoring case and spaces
/// at either end.
enum DriveMatch: Codable, Hashable, Sendable {
    /// USB manufacturer string, e.g. "ingenic".
    case usbManufacturer(String)
    /// USB product string, e.g. "composite-storage".
    case usbProduct(String)
    /// USB vendor and product IDs together.
    case usbIDs(vendor: Int, product: Int)
    /// The disk's vendor and model together, e.g. "Linux", "File-Stor Gadget".
    case disk(vendor: String, model: String)

    func matches(_ identity: DriveIdentity) -> Bool {
        switch self {
        case .usbManufacturer(let name): return Self.same(identity.usbManufacturer, name)
        case .usbProduct(let name): return Self.same(identity.usbProduct, name)
        case .usbIDs(let vendor, let product):
            return identity.usbVendorID == vendor && identity.usbProductID == product
        case .disk(let vendor, let model):
            return Self.same(identity.diskVendor, vendor) && Self.same(identity.diskModel, model)
        }
    }

    private static func same(_ reported: String?, _ expected: String) -> Bool {
        guard let reported else { return false }
        return reported.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(expected.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
    }
}
