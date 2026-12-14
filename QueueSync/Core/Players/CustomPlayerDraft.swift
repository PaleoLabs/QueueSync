//
//  CustomPlayerDraft.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The custom player wizard's answers, and the `PlayerDefinition` they make
//  (docs/PLAYERS.md §9). The wizard's pages edit these fields; Review shows
//  `problems`, and Save hands `definition` to `CustomPlayerStore`.
//
//  STARTING POINTS
//  A draft starts blank, as a copy of a built-in player's firmware, as a
//  copy of another custom player, or as an existing custom player being
//  edited. Facts the wizard doesn't ask (playlist limits, cover size, name
//  rules…) come from the starting point and are carried through unchanged.
//  The setup sheet's "Other or modified firmware…" starts a copy of a
//  built-in player's first firmware, with its short name and icon
//  (`init(otherFirmwareOf:catalog:)`, docs/PLAYERS.md §8.1). Start From
//  then asks what the firmware is based on (`basedOnChoices`, #48): one of
//  the player's own firmwares, Rockbox (its rules on this player's
//  hardware), or Not sure (music only, from the player's first firmware).
//
//  SAFETY (principle 7)
//  Whatever it starts from, the definition is always a custom player with
//  no extensions and no USB signatures, which looks for card-only music
//  only inside its own folders, and no `minimumAppVersion` or `retired`
//  (catalog-only). A copy keeps its source's reserved items
//  (never fewer things left alone) and uses ".queuesync" as its state
//  folder; text that names the source player (connect steps) is dropped.
//

import Foundation

/// The custom player wizard's answers.
struct CustomPlayerDraft: Hashable, Sendable {

    /// Something a new player can start from.
    struct Start: Hashable, Sendable, Identifiable {
        /// The player copied, or `nil` for a blank player.
        var player: PlayerID?
        /// Which of its firmwares.
        var firmware: FirmwareID?
        /// For the list, e.g. "Shanling Q2 · Q2 Pod".
        var name: String
        /// The player whose hardware facts (storage, drives, screen) the
        /// copy keeps, when the firmware's rules come from another player
        /// (Rockbox on a HiBy R1); `nil` for `player`'s own.
        var hardware: PlayerID?
        /// Music only: every other feature of the firmware is left off
        /// ("Not sure").
        var musicOnly = false

        var id: String {
            guard let player else { return "blank" }
            var id = "\(player)/\(firmware?.rawValue ?? "")"
            if let hardware { id += "@\(hardware)" }
            if musicOnly { id += "/music-only" }
            return id
        }

        /// A player with nothing filled in.
        static let blank = Start(player: nil, firmware: nil, name: "A blank player")
    }

    /// The wizard's pages, in order (not all show for every player). `name`
    /// is Your Player: Start From (new players only), then name and icon
    /// (#212).
    enum Page: Hashable, Sendable {
        case name, features, formats, folders, playlists, songPaths, screen, review
    }

    /// How songs' paths are written in playlists.
    enum PathStyle: String, Hashable, Sendable, CaseIterable, Identifiable {
        /// From the playlist's folder, e.g. "../Music/…".
        case relative
        /// From the top of the card, e.g. "/Music/…" (#163).
        case cardRoot
        /// As the player sees the card, e.g. "/sdcard/Music/…".
        case absolute
        /// With a drive letter, e.g. "A:\Music\…" (#163).
        case driveLetter

        var id: String { rawValue }
    }

    /// Where playlist files go on the card (#163).
    enum PlaylistPlace: String, Hashable, Sendable, CaseIterable, Identifiable {
        /// In their own folder, e.g. "Playlists".
        case folder
        /// At the top of the card, beside the folders.
        case cardTop
        /// Directly in the music folder, with paths such as
        /// "Artist/Album/01 Song.mp3", as Sony's Android Walkmans read them
        /// (#163, #180).
        case musicFolder

        var id: String { rawValue }
    }

    /// The line ending in playlist files.
    enum LineEnding: String, Hashable, Sendable, CaseIterable, Identifiable {
        /// "\n", as Linux, Android and macOS write.
        case lf = "\n"
        /// "\r\n", as Windows writes.
        case crlf = "\r\n"

        var id: String { rawValue }
    }

    /// Playlist file types the wizard offers.
    static let playlistTypes = ["m3u8", "m3u"]

    /// Icons the wizard offers (SF Symbols).
    static let symbolNames = ["music.note", "music.note.list", "music.quarternote.3", "ipod", "ipodtouch",
                              "ipodshuffle.gen4", "iphone",
                              "headphones", "hifispeaker", "radio", "waveform", "externaldrive"]

    /// A "Based on" choice on Start From for "Other or modified firmware…".
    struct BasedOnChoice: Hashable, Sendable, Identifiable {
        /// The radio button's label, e.g. "Sonix" or "Rockbox".
        var label: String
        var start: Start

        var id: String { start.id }
    }

    /// The firmware ID of every player the wizard makes: it has only one.
    static let firmwareID: FirmwareID = "standard"

    // MARK: Answers

    /// Kept when editing; new for a new player.
    private(set) var id: PlayerID
    /// `true` when editing a saved player rather than making a new one.
    let isEditing: Bool

    var fullName = ""
    var shortName = ""
    var symbolName = "music.note"

    var musicFolder = "Music"
    var playlistsOn = false
    var playlistPlace = PlaylistPlace.folder
    var playlistFolder = "Playlists"
    var albumCoversOn = false
    /// Where the player looks for covers (#111): a picture file beside the
    /// songs, inside the song files, or either.
    var coverStyle: AlbumCoverFeature.Style = .folderImage
    var audiobooksOn = false
    var audiobookFolder = "Audiobooks"
    var podcastsOn = false
    var podcastFolder = "Podcasts"
    var photosOn = false
    var photoFolder = "Photos"

    /// The audio formats the player plays: all five for a blank player, the
    /// source's for a copy, the player's own when editing. At least one.
    /// A format a newer QueueSync wrote is kept as it is.
    var playableFormats: Set<AudioFormat> = Set(AudioFormat.all)

    var playlistType = "m3u8"
    var pathStyle = PathStyle.relative
    /// Where the card is on the player itself, for absolute paths.
    var mountPath = "/sdcard"
    /// The drive letter, for drive-letter paths.
    var driveLetter = "A"
    /// Write "\" between folders instead of "/". Drive-letter paths
    /// always do.
    var usesBackslashes = false
    /// Start each playlist file with a UTF-8 byte-order mark.
    var includesByteOrderMark = false
    var lineEnding = LineEnding.lf
    var playlistLoading = PlaylistFeature.Loading.direct

    /// "Does your player also have built-in storage?" (docs/PLAYERS.md
    /// §7.1). Yes adds a Built-in drive beside the card. Default no.
    var hasBuiltInStorage = false
    /// Where the built-in storage is on the player, for absolute paths.
    var builtInMountPath = ""

    var screenWidth = 320
    var screenHeight = 240

    var libraryScan = ""
    var playlistImport = ""

    /// What the draft started from, for Review ("Copied from …").
    private(set) var startedFrom = Start.blank

    /// Everything the wizard doesn't ask, carried into the definition. Its
    /// first firmware's features are folded into `baseFeatures`.
    private var template: PlayerDefinition

    // MARK: Making a draft

    /// A blank new player.
    init() {
        id = Self.newID()
        isEditing = false
        template = Self.blankTemplate
        loadAnswers(from: template)
    }

    /// A saved custom player, to edit. Its ID stays the same.
    init(editing player: PlayerDefinition) {
        id = player.id
        isEditing = true
        template = Self.resolved(player)
        loadAnswers(from: template)
        fullName = player.identity.fullName
        shortName = player.identity.shortName
        symbolName = player.identity.symbolName
    }

    /// A new player for a built-in player running firmware QueueSync doesn't
    /// list (docs/PLAYERS.md §8.1): a copy of the player's first firmware
    /// (what it ships with), named "<player> (Other firmware)" for the user
    /// to rename, keeping the player's short name and icon.
    init(otherFirmwareOf player: PlayerDefinition, catalog: PlayerCatalog) {
        self.init()
        if let firmware = player.firmwares.first {
            start(from: Self.start(copying: player, firmware: firmware), catalog: catalog)
        }
        fullName = "\(player.identity.fullName) (Other firmware)"
        shortName = player.identity.shortName
        if Self.symbolNames.contains(player.identity.symbolName) { symbolName = player.identity.symbolName }
    }

    /// What firmware QueueSync doesn't list on `player` can be based on
    /// (docs/PLAYERS.md §8.1, #48): each of the player's own firmwares;
    /// Rockbox, its rules on this player's hardware, unless the player
    /// already lists it; and Not sure, music only from the first firmware,
    /// so a wrong guess costs a feature, never a damaged card.
    static func basedOnChoices(for player: PlayerDefinition, in catalog: PlayerCatalog) -> [BasedOnChoice] {
        guard let first = player.firmwares.first else { return [] }
        var choices = player.firmwares.map { BasedOnChoice(label: $0.name, start: start(copying: player, firmware: $0)) }
        if !player.firmwares.contains(where: { $0.id == .rockbox }),
           let rockbox = catalog.definition(.rockboxPlayer), rockbox.firmware(.rockbox) != nil {
            choices.append(BasedOnChoice(label: "Rockbox", start: Start(
                player: rockbox.id, firmware: .rockbox,
                name: "\(player.identity.fullName) · Rockbox", hardware: player.id)))
        }
        choices.append(BasedOnChoice(label: "Not sure (music only)", start: Start(
            player: player.id, firmware: first.id,
            name: "\(player.identity.fullName) · music only", musicOnly: true)))
        return choices
    }

    /// Everything a new player can start from: blank, each firmware of
    /// each built-in player (even one with a single firmware), and each
    /// custom player except `excluding`.
    static func starts(in catalog: PlayerCatalog, excluding: PlayerID? = nil) -> [Start] {
        var starts = [Start.blank]
        for player in catalog.players where player.id != excluding {
            if player.origin == .builtIn {
                starts += player.firmwares.map { start(copying: player, firmware: $0) }
            } else if let firmware = player.firmwares.first {
                starts.append(Start(player: player.id, firmware: firmware.id, name: player.identity.fullName))
            }
        }
        return starts
    }

    /// The start the wizard's Start From menus pick: `player` (`nil` for a
    /// blank player) and, for a built-in player, `firmware` (`nil` for its
    /// first). A custom player starts from its only firmware. An unknown
    /// player gives a blank start. Always one of `starts(in:)`.
    static func start(player: PlayerID?, firmware: FirmwareID?, in catalog: PlayerCatalog) -> Start {
        guard let player = player.flatMap(catalog.definition), let first = player.firmwares.first else { return .blank }
        guard player.origin == .builtIn else {
            return Start(player: player.id, firmware: first.id, name: player.identity.fullName)
        }
        return start(copying: player, firmware: firmware.flatMap(player.firmware) ?? first)
    }

    /// Starting from one firmware of a built-in player, e.g.
    /// "Shanling Q2 · Q2 Pod".
    static func start(copying player: PlayerDefinition, firmware: FirmwareDefinition) -> Start {
        Start(player: player.id, firmware: firmware.id, name: "\(player.identity.fullName) · \(firmware.name)")
    }

    /// Fills every answer after the name and icon from `start`, as a safe
    /// copy (see SAFETY above). An unknown start gives a blank player.
    mutating func start(from start: Start, catalog: PlayerCatalog) {
        if let playerID = start.player, let source = catalog.definition(playerID),
           let firmware = start.firmware.flatMap(source.firmware) ?? source.firmwares.first {
            var copy = Self.safeCopy(of: source, firmware: firmware)
            if let hardwareID = start.hardware, let hardware = catalog.definition(hardwareID) {
                copy = Self.rules(of: copy, onHardwareOf: hardware)
            }
            if start.musicOnly { copy.baseFeatures = Features(music: copy.baseFeatures.music) }
            template = copy
            startedFrom = start
        } else {
            template = Self.blankTemplate
            startedFrom = .blank
        }
        loadAnswers(from: template)
    }

    // MARK: The result

    /// The player these answers describe.
    var definition: PlayerDefinition {
        var player = template
        player.id = id
        player.origin = .custom
        player.identity.fullName = fullName.trimmed
        player.identity.shortName = shortName.trimmed
        player.identity.symbolName = symbolName
        player.recognition.usbSignatures = []
        player.recognition.isFallback = false
        player.storage.cardOnlyMusicScope = .musicFolder
        let absolute = playlistsOn && pathStyle == .absolute
        if absolute { player.storage.mountPath = normalizedMountPath }
        player.storage.drives = drives(absolute: absolute)

        var features = template.baseFeatures
        features.music = MusicFeature(folderName: musicFolder.trimmed, playableFormats: playableFormats.sorted(),
                                      limits: features.music?.limits ?? .none,
                                      unknownFields: features.music?.unknownFields ?? [:])
        features.playlists = playlistsOn ? playlistFeature(from: features.playlists) : nil
        if albumCoversOn {
            var covers = features.albumCovers ?? Self.defaultAlbumCovers
            covers.style = coverStyle
            features.albumCovers = covers
        } else {
            features.albumCovers = nil
        }
        if audiobooksOn {
            var books = features.audiobooks ?? AudiobookFeature(folderName: "")
            books.folderName = audiobookFolder.trimmed
            features.audiobooks = books
        } else {
            features.audiobooks = nil
        }
        if podcastsOn {
            var shows = features.podcasts ?? PodcastFeature(folderName: "")
            shows.folderName = podcastFolder.trimmed
            features.podcasts = shows
        } else {
            features.podcasts = nil
        }
        if photosOn {
            let screen = PixelSize(width: screenWidth, height: screenHeight)
            var photos = features.photos ?? PhotoFeature(folderName: "", screenSize: screen, outputSize: screen)
            photos.folderName = photoFolder.trimmed
            photos.screenSize = screen
            photos.outputSize = PixelSize(width: screenWidth * 2, height: screenHeight * 2)
            features.photos = photos
        } else {
            features.photos = nil
        }
        player.baseFeatures = features

        if var firmware = player.firmwares.first {
            firmware.features = Features()
            firmware.extensions = []
            firmware.featureFacts = [:]
            firmware.instructions.libraryScan = libraryScan.trimmed.nilIfEmpty
            firmware.instructions.playlistImport = playlistsOn && playlistLoading == .imported
                ? playlistImport.trimmed.nilIfEmpty : nil
            firmware.instructions.missingKindReasons = [:]
            player.firmwares[0] = firmware
        }
        return player
    }

    /// Mistakes in the answers, in the words the wizard shows: all of
    /// them, for Review's Before Saving.
    var problems: [String] {
        answerProblems.map(\.message)
            + PlayerDefinitionChecker.problems(in: definition).map { $0.message(forCustomPlayer: true) }
    }

    /// Mistakes the checker can't see because the saved player hides them:
    /// an empty playlist folder name saves as "at the top of the card",
    /// which is valid, so In their own folder with no name is caught here.
    private var answerProblems: [(page: Page, message: String)] {
        guard playlistsOn, playlistPlace == .folder, playlistFolder.trimmed.isEmpty else { return [] }
        return [(.folders, "Type a name for the playlists folder, or put playlists at the top of the card.")]
    }

    /// The mistakes a page's answers cause, shown on that page; Continue
    /// waits until there are none (#195). Review gets only what no page
    /// asks; its Before Saving box still lists everything.
    func problems(on page: Page) -> [String] {
        answerProblems.filter { $0.page == page }.map(\.message)
            + PlayerDefinitionChecker.problems(in: definition)
            .filter { Self.page(for: $0) == page }
            .map { $0.message(forCustomPlayer: true) }
    }

    /// The page whose answers cause `problem`; `.review` for anything the
    /// pages don't ask (carried over from a copied player).
    static func page(for problem: PlayerDefinitionProblem) -> Page {
        switch problem {
        case .emptyName("player's name"), .emptyName("player's short name"): return .name
        case .noPlayableFormats: return .formats
        case .missingMusic, .badFolderName, .folderClash, .folderReserved: return .folders
        case .badMountPath, .driveNeedsMountPath, .badDriveLetter: return .songPaths
        case .badLimit("screen size", _), .badLimit("photo size", _): return .screen
        default: return .review
        }
    }

    /// How one song's line in a playlist will look, e.g.
    /// "../Music/Artist/Album/01 Song.mp3".
    var playlistExample: String {
        let song = "\(musicFolder.trimmed)/Artist/Album/01 Song.mp3"
        return PlaylistWriter.devicePath(for: song, style: playlistPathStyle, playlistFolder: playlistFolderName,
                                         usesBackslashes: usesBackslashes)
    }

    /// The same song's line when it's in built-in memory, or `nil` when
    /// that line is no different: only paths from "the player's name for the card"
    /// name the drive, and only a player with built-in storage has a
    /// second one.
    var playlistBuiltInExample: String? {
        guard hasBuiltInStorage, pathStyle == .absolute else { return nil }
        let song = "\(musicFolder.trimmed)/Artist/Album/01 Song.mp3"
        return PlaylistWriter.devicePath(for: song, style: .absoluteDevicePath(mountPoint: Self.normalized(builtInMountPath)),
                                         playlistFolder: playlistFolderName, usesBackslashes: usesBackslashes)
    }

    /// The playlist folder as saved: empty at the top of the card, the
    /// music folder's name in the music folder.
    private var playlistFolderName: String {
        switch playlistPlace {
        case .folder: return playlistFolder.trimmed
        case .cardTop: return ""
        case .musicFolder: return musicFolder.trimmed
        }
    }

    /// The engine's path style for the answers.
    private var playlistPathStyle: PlaylistPathStyle {
        switch pathStyle {
        case .relative: return .relative
        case .cardRoot: return .absoluteDevicePath(mountPoint: "")
        case .absolute: return .absoluteDevicePath(mountPoint: normalizedMountPath)
        case .driveLetter: return .windowsDrive(letter: driveLetter.trimmed.uppercased())
        }
    }

    // MARK: Private

    /// The mount path without spaces around it or a "/" at the end.
    private var normalizedMountPath: String { Self.normalized(mountPath) }

    private static func normalized(_ mountPath: String) -> String {
        var path = mountPath.trimmed
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        return path
    }

    /// The player's drives from the answers: none listed (one card) without
    /// built-in storage; otherwise the template's drives (a copied player
    /// keeps its drives' hints), with a Built-in drive and a Card drive
    /// added where missing. With absolute playlist paths each drive says
    /// where it's mounted.
    private func drives(absolute: Bool) -> [DriveDefinition] {
        guard hasBuiltInStorage else { return [] }
        // A copied player's disk (an iPod's) isn't kept: built-in storage
        // means a Built-in drive and a Card drive.
        var drives = template.storage.drives.filter { $0.role == .builtIn || $0.role == .card }
        if !drives.contains(where: { $0.role == .builtIn }) {
            drives.insert(DriveDefinition(id: "internal", role: .builtIn, name: "Built-in"), at: 0)
        }
        if !drives.contains(where: { $0.role == .card }) { drives.append(.defaultCard) }
        for index in drives.indices {
            drives[index].mountPath = !absolute ? nil
                : drives[index].role == .builtIn ? Self.normalized(builtInMountPath) : normalizedMountPath
        }
        return drives
    }

    /// The playlists block from the answers, keeping `existing`'s limits.
    private func playlistFeature(from existing: PlaylistFeature?) -> PlaylistFeature {
        var feature = existing ?? Self.defaultPlaylists
        feature.folderName = playlistFolderName
        feature.format.fileExtension = playlistType
        feature.format.pathStyle = playlistPathStyle
        feature.format.usesBackslashes = usesBackslashes && pathStyle != .driveLetter
        feature.format.includesByteOrderMark = includesByteOrderMark
        feature.format.lineEnding = lineEnding.rawValue
        feature.loading = playlistLoading
        return feature
    }

    /// Sets every answer but the name and icon from `player`.
    private mutating func loadAnswers(from player: PlayerDefinition) {
        let features = player.baseFeatures
        musicFolder = features.music?.folderName ?? "Music"
        playableFormats = Set(features.music?.playableFormats ?? AudioFormat.all)
        playlistsOn = features.playlists != nil
        let savedFolder = features.playlists?.folderName ?? "Playlists"
        let inMusic = savedFolder.caseInsensitiveCompare(musicFolder) == .orderedSame
        playlistPlace = savedFolder.isEmpty ? .cardTop : inMusic ? .musicFolder : .folder
        playlistFolder = savedFolder.isEmpty || inMusic ? "Playlists" : savedFolder
        albumCoversOn = features.albumCovers != nil
        coverStyle = features.albumCovers?.style ?? .folderImage
        audiobooksOn = features.audiobooks != nil
        audiobookFolder = features.audiobooks?.folderName ?? "Audiobooks"
        podcastsOn = features.podcasts != nil
        podcastFolder = features.podcasts?.folderName ?? "Podcasts"
        photosOn = features.photos != nil
        photoFolder = features.photos?.folderName ?? "Photos"

        mountPath = player.storage.mountPath
        if let playlists = features.playlists {
            playlistType = playlists.format.fileExtension
            // Every style is kept, so a copy writes what its source writes.
            switch playlists.format.pathStyle {
            case .absoluteDevicePath(let mountPoint) where mountPoint.isEmpty:
                pathStyle = .cardRoot
            case .absoluteDevicePath(let mountPoint):
                pathStyle = .absolute
                mountPath = mountPoint
            case .windowsDrive(let letter):
                pathStyle = .driveLetter
                driveLetter = letter
            case .relative:
                pathStyle = .relative
            }
            usesBackslashes = playlists.format.usesBackslashes
            includesByteOrderMark = playlists.format.includesByteOrderMark
            lineEnding = playlists.format.lineEnding == "\r\n" ? .crlf : .lf
            playlistLoading = playlists.loading
        } else {
            playlistType = "m3u8"
            pathStyle = .relative
            usesBackslashes = false
            includesByteOrderMark = false
            lineEnding = .lf
            playlistLoading = .direct
        }
        let builtIn = player.storage.drives.first { $0.role == .builtIn }
        hasBuiltInStorage = builtIn != nil
        builtInMountPath = builtIn?.mountPath ?? ""
        if let cardPath = player.storage.drives.first(where: { $0.role == .card })?.mountPath { mountPath = cardPath }
        let screen = features.photos?.screenSize ?? PixelSize(width: 320, height: 240)
        screenWidth = screen.width
        screenHeight = screen.height

        let instructions = player.firmwares.first?.instructions ?? Instructions()
        libraryScan = instructions.libraryScan ?? ""
        playlistImport = instructions.playlistImport ?? ""
    }

    private static func newID() -> PlayerID {
        PlayerID(rawValue: "custom.\(UUID().uuidString)")
    }

    /// The reserved items of a player the wizard makes from nothing: none
    /// but its own state folder (`ReservedItemRules.common` is added for
    /// every player).
    private static func ownStateFolderRules(_ base: ReservedItemRules? = nil) -> ReservedItemRules {
        ReservedItemRules(reservedRootNames: base?.reservedRootNames ?? [],
                          reservedAnywhereNames: base?.reservedAnywhereNames ?? [],
                          reservedNameFragments: base?.reservedNameFragments ?? [],
                          appOwnedHiddenNames: [".queuesync"])
    }

    /// Playlists for a player that didn't have them: `.m3u8` UTF-8 with
    /// relative paths, which most players accept.
    private static let defaultPlaylists = PlaylistFeature(
        folderName: "Playlists",
        format: PlaylistFormat(fileExtension: "m3u8", pathStyle: .relative, lineEnding: "\n",
                               includesExtendedInfo: true, includesByteOrderMark: false,
                               isVerifiedOnDevice: false),
        maximumCount: 1_000, maximumNameBytes: 200, loading: .direct)

    /// Covers for a player that didn't have them: `cover.jpg` up to
    /// 1000 px, and the names players commonly read as folder art.
    private static let defaultAlbumCovers = AlbumCoverFeature(
        fileName: "cover.jpg", maximumPixels: 1000,
        folderArtworkNames: ["cover.jpg", "cover.jpeg", "cover.png", "folder.jpg", "folder.jpeg", "folder.png"])

    /// A blank player: music only, exFAT and FAT32, 255-byte names, the
    /// standard free space.
    private static var blankTemplate: PlayerDefinition {
        PlayerDefinition(
            id: newID(), origin: .custom,
            identity: PlayerIdentity(fullName: "", shortName: "", maker: "", symbolName: "music.note"),
            recognition: Recognition(),
            storage: StorageFacts(fileSystems: [.exFAT, .fat], mountPath: "/sdcard",
                                  nameRules: NameRules(maximumBytes: 255)),
            baseFeatures: Features(music: MusicFeature(folderName: "Music")),
            firmwares: [FirmwareDefinition(id: firmwareID, name: "Standard", reservedItems: ownStateFolderRules())])
    }

    /// `player` with its first firmware's features folded into the base.
    private static func resolved(_ player: PlayerDefinition) -> PlayerDefinition {
        var result = player
        guard var firmware = player.firmwares.first else { return result }
        result.baseFeatures = player.baseFeatures.patched(with: firmware.features)
        firmware.features = Features()
        result.firmwares[0] = firmware
        return result
    }

    /// `copy`'s firmware rules (features, instructions) on `hardware`'s
    /// storage, drives and screen. Items either firmware leaves alone stay
    /// left alone (the card may still hold the stock firmware's files),
    /// except the chosen firmware's own folders: stock may reserve a
    /// `Playlists` folder that Rockbox syncs into. Drive mount paths are
    /// dropped: they belong to the other firmware.
    private static func rules(of copy: PlayerDefinition, onHardwareOf hardware: PlayerDefinition) -> PlayerDefinition {
        guard let stock = hardware.firmwares.first, !copy.firmwares.isEmpty else { return copy }
        let own = safeCopy(of: hardware, firmware: stock)
        var result = copy
        result.identity = own.identity
        result.storage = own.storage
        for index in result.storage.drives.indices { result.storage.drives[index].mountPath = nil }
        if var photos = result.baseFeatures.photos, let ownPhotos = own.baseFeatures.photos {
            photos.screenSize = ownPhotos.screenSize
            photos.outputSize = ownPhotos.outputSize
            result.baseFeatures.photos = photos
        }
        let features = result.baseFeatures
        let folders = Set([features.music?.folderName, features.playlists?.folderName,
                           features.audiobooks?.folderName, features.podcasts?.folderName,
                           features.photos?.folderName].compactMap { $0?.lowercased() })
        func keepingFolders(_ names: Set<String>) -> Set<String> {
            names.filter { !folders.contains($0.lowercased()) }
        }
        let a = result.firmwares[0].reservedItems, b = own.firmwares[0].reservedItems
        result.firmwares[0].reservedItems = ReservedItemRules(
            reservedRootNames: a.reservedRootNames.union(keepingFolders(b.reservedRootNames)),
            reservedAnywhereNames: a.reservedAnywhereNames.union(keepingFolders(b.reservedAnywhereNames)),
            reservedNameFragments: a.reservedNameFragments.union(b.reservedNameFragments),
            appOwnedHiddenNames: a.appOwnedHiddenNames.union(b.appOwnedHiddenNames))
        return result
    }

    /// A safe copy of one firmware of `source` (see SAFETY above).
    private static func safeCopy(of source: PlayerDefinition, firmware: FirmwareDefinition) -> PlayerDefinition {
        var copy = source
        copy.origin = .custom
        copy.recognition = Recognition()
        copy.storage.stateFolderName = ".queuesync"
        copy.storage.cardOnlyMusicScope = .musicFolder
        copy.baseFeatures = source.baseFeatures.patched(with: firmware.features)
        copy.sources = []
        copy.unknownFields = [:]
        // Catalog-only fields a custom player can't have.
        copy.minimumAppVersion = nil
        copy.retired = false
        var instructions = Instructions()
        if source.origin == .custom {
            instructions = firmware.instructions
            instructions.missingKindReasons = [:]
        } else {
            instructions.libraryScan = firmware.instructions.libraryScan
            instructions.playlistImport = firmware.instructions.playlistImport
        }
        copy.firmwares = [FirmwareDefinition(id: firmwareID, name: "Standard", instructions: instructions,
                                             reservedItems: ownStateFolderRules(firmware.reservedItems))]
        return copy
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
