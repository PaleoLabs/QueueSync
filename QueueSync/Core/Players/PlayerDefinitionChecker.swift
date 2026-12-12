//
//  PlayerDefinitionChecker.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Finds mistakes in a player definition before the app uses it: missing
//  firmwares, clashing folders, extensions on a custom player, and so on.
//  Runs in tests over every built-in player, and on every custom player
//  before it's saved (CustomPlayerStore) and on the wizard's Review page.
//

import Foundation

/// One mistake in a definition.
enum PlayerDefinitionProblem: Hashable, Sendable, CustomStringConvertible {
    case newerSchema(Int)
    case badPlayerID(PlayerID)
    case emptyName(String)
    case noFirmwares
    case duplicateFirmware(FirmwareID)
    case emptyFirmwareID
    case missingMusic(FirmwareID)
    case badFolderName(String)
    case folderClash(String, FirmwareID)
    case folderReserved(String, FirmwareID)
    case extensionsOnCustomPlayer
    case noFileSystems
    /// A mount path that doesn't start with "/": the player's own (no
    /// role) or a drive's.
    case badMountPath(String, role: DriveRole? = nil)
    /// A drive-letter playlist path whose letter isn't one letter A–Z.
    case badDriveLetter(String, FirmwareID)
    case stateFolderNotHidden(String)
    case stateFolderNotOwned(FirmwareID)
    case badPlaylistLimit(FirmwareID)
    case emptySignature
    /// A player that only syncs through a card reader has a USB signature.
    case cardReaderOnlyWithSignature
    /// A USB signature names a firmware the player doesn't have.
    case signatureFirmwareUnknown(FirmwareID)
    /// An "other firmware" note (#182) without a USB signature that names a
    /// firmware, so it could never show.
    case otherFirmwareNoteWithoutFirmwareSignature
    case badNameLimit(Int)
    case caseSensitiveNames
    case badFreeSpace
    case badCoverFileName(String, FirmwareID)
    /// A feature's limit, e.g. "photos per album", is below 1.
    case badLimit(String, FirmwareID)
    /// A sample rate limit below 8 kHz, or a bit depth limit other than
    /// 16 or 24 (#165).
    case badAudioLimit(FirmwareID)
    /// A reason for a missing kind names no kind, or a kind this firmware
    /// holds, or is empty.
    case badMissingKindReason(String, FirmwareID)
    /// A "how to get" page that isn't a web page.
    case badHowToGetURL(FirmwareID)
    /// A firmware's `firmwareSource` is on a custom player, has a link
    /// that isn't https, an impossible size range, a format's fields
    /// missing, or a bad `knownFiles` entry; or a firmware with the
    /// firmware install extension has none.
    case badFirmwareSource(FirmwareID)
    /// Two firmwares of one player list the same file in `knownFiles`.
    case sharedKnownFile(FirmwareID)
    /// `firmwareUpdateBattery` isn't a percentage from 1 to 100.
    case badFirmwareUpdateBattery(FirmwareID)
    /// The music block lists no audio format the player plays.
    case noPlayableFormats(FirmwareID)
    /// A feature that's on has only a guess as its evidence (🔶 on, ❓ off).
    case guessedFeatureOn(String, FirmwareID)
    /// A drive (docs/PLAYERS.md §7.1) has no ID.
    case emptyDriveID
    /// Two drives share an ID.
    case duplicateDrive(DriveID)
    /// A drive's role isn't one this version knows.
    case unknownDriveRole(String)
    /// More than one drive has this role.
    case tooManyDrives(DriveRole)
    /// A drive with the disk role isn't the player's only drive.
    case diskWithOtherDrives
    /// A player with more than one drive writes absolute playlist paths,
    /// but this drive doesn't say where it's mounted on the player.
    case driveNeedsMountPath(DriveID)
    /// A drive holds no kinds, or a kind no firmware of the player has.
    case badDriveKinds(DriveID)
    /// A drive's size range is below zero, or upside down.
    case badDriveSize(DriveID)
    /// `minimumAppVersion` isn't a version number such as "0.6".
    case badMinimumAppVersion(String)
    /// A custom player sets `minimumAppVersion` or `retired`, which only
    /// the published catalog uses (docs/PLAYERS.md §16.2).
    case catalogFieldsOnCustomPlayer

    var description: String { message(forCustomPlayer: false) }

    /// The problem in words. A custom player has one firmware, which the
    /// wizard's user never sees, so its messages say "This player" where a
    /// built-in player's messages name the firmware.
    func message(forCustomPlayer custom: Bool) -> String {
        func firmware(_ id: FirmwareID) -> String { custom ? "This player" : "Firmware “\(id)”" }
        switch self {
        case .newerSchema(let version): return "Made by a newer QueueSync (format \(version))."
        case .badPlayerID(let id): return "The player ID “\(id)” isn't “maker.model” (built-in) or “custom.<UUID>”."
        case .emptyName(let field): return "The \(field) is empty."
        case .noFirmwares: return "The player has no firmware."
        case .duplicateFirmware(let id): return "Two firmwares share the ID “\(id)”."
        case .emptyFirmwareID: return "A firmware has no ID."
        case .missingMusic(let id): return "\(firmware(id)) has no music folder."
        case .badFolderName(let name):
            return name.isEmpty ? "A folder has no name." : "“\(name)” can't be a folder name at the card root."
        case .folderClash(let name, let id): return "\(firmware(id)) uses the folder “\(name)” for two things."
        case .folderReserved(let name, let id): return "\(firmware(id)) syncs into “\(name)” but also never touches it."
        case .extensionsOnCustomPlayer: return "A custom player can't use extensions."
        case .noFileSystems: return "No file systems are listed."
        case .badDriveLetter(let letter, let id):
            return "\(firmware(id)) writes playlist paths with the drive letter “\(letter)”; use one letter, A to Z."
        case .badMountPath(let path, let role):
            guard custom else { return "The mount path “\(path)” must start with “/”." }
            let drive = role == .builtIn ? "its built-in memory" : "the card"
            let example = role == .builtIn ? "/internal" : "/sdcard"
            return path.isEmpty ? "Type where the player sees \(drive), such as \(example)."
                : "Where the player sees \(drive), “\(path)”, must start with “/”, such as \(example)."
        case .stateFolderNotHidden(let name): return "The state folder “\(name)” must start with a dot."
        case .stateFolderNotOwned(let id): return "\(firmware(id)) doesn't let QueueSync write its own state folder."
        case .badPlaylistLimit(let id): return "\(firmware(id)) has a playlist limit below 1."
        case .emptySignature: return "A USB signature matches nothing."
        case .cardReaderOnlyWithSignature: return "A player that only syncs through a card reader can't be recognized over USB."
        case .signatureFirmwareUnknown(let firmware): return "A USB signature names the firmware \(firmware), which the player doesn't have."
        case .otherFirmwareNoteWithoutFirmwareSignature: return "The note for another firmware needs a USB signature that names a firmware."
        case .badNameLimit(let bytes):
            return "Names limited to \(bytes) bytes are too short (at least \(PlayerDefinitionChecker.minimumNameBytes))."
        case .caseSensitiveNames: return "QueueSync can't sync to a player whose names are case-sensitive yet."
        case .badFreeSpace: return "The free space to keep can't be below zero."
        case .badCoverFileName(let name, let id): return "\(firmware(id)) has a cover file name “\(name)” that isn't a plain file name."
        case .badLimit(let what, let id): return "\(firmware(id)) has a limit on \(what) below 1."
        case .badAudioLimit(let id):
            return "\(firmware(id)) has a sample rate limit below 8 kHz, or a bit depth limit other than 16 or 24."
        case .badMissingKindReason(let kind, let id):
            return "\(firmware(id)) explains why it lacks “\(kind)”, which isn't a kind it lacks, or the text is empty."
        case .badHowToGetURL(let id): return "\(firmware(id)) has a “how to get” page that isn't an https address."
        case .badFirmwareSource(let id):
            return custom ? "A custom player can't have a download source."
                : "\(firmware(id)) has a firmware source that's missing, incomplete, isn't https, or can't be used on this player."
        case .sharedKnownFile(let id):
            return custom ? "A custom player can't have a download source."
                : "\(firmware(id)) lists a known file that another firmware of this player also lists."
        case .badFirmwareUpdateBattery(let id):
            return custom ? "The battery level for updates must be from 1 to 100%."
                : "\(firmware(id)) needs a battery level for firmware updates from 1 to 100%."
        case .noPlayableFormats(let id):
            return custom ? "Tick at least one audio format the player plays." : "\(firmware(id)) plays no audio format."
        case .guessedFeatureOn(let feature, let id):
            return "\(firmware(id)) has “\(feature)” on, but its only evidence is a guess. Turn it off, or record where it's documented or reported."
        case .emptyDriveID: return "A drive has no ID."
        case .duplicateDrive(let id): return "Two drives share the ID “\(id)”."
        case .unknownDriveRole(let role): return "The drive role “\(role)” isn't builtIn, card or disk."
        case .tooManyDrives(let role): return "More than one drive has the role “\(role)”."
        case .diskWithOtherDrives: return "A drive with the role “disk” must be the player's only drive."
        case .driveNeedsMountPath(let id):
            return custom ? "Give the path of the player's built-in storage." : "The drive “\(id)” needs its own mount path for playlists."
        case .badDriveKinds(let id): return "The drive “\(id)” holds nothing, or a kind the player has no folder for."
        case .badDriveSize(let id): return "The drive “\(id)” has a size range below zero or upside down."
        case .badMinimumAppVersion(let text): return "The minimum app version “\(text)” isn't a version number such as “0.6”."
        case .catalogFieldsOnCustomPlayer: return "A custom player can't have a minimum app version or be retired."
        }
    }
}

/// Checks player definitions.
enum PlayerDefinitionChecker {

    /// The shortest name limit allowed: room for "Disc 1-01 " and a few
    /// characters of a title.
    static let minimumNameBytes = 32

    /// Every problem in `player`, or none.
    static func problems(in player: PlayerDefinition) -> [PlayerDefinitionProblem] {
        var problems: [PlayerDefinitionProblem] = []

        if player.schemaVersion > PlayerDefinition.currentSchemaVersion {
            problems.append(.newerSchema(player.schemaVersion))
        }
        if !isValidID(player.id, origin: player.origin) { problems.append(.badPlayerID(player.id)) }
        if player.identity.fullName.trimmed.isEmpty { problems.append(.emptyName("player's name")) }
        if player.identity.shortName.trimmed.isEmpty { problems.append(.emptyName("player's short name")) }
        if player.storage.fileSystems.isEmpty { problems.append(.noFileSystems) }
        if !player.storage.mountPath.hasPrefix("/") { problems.append(.badMountPath(player.storage.mountPath)) }
        let stateFolder = player.storage.stateFolderName
        if !stateFolder.hasPrefix(".") || stateFolder.count < 2 || stateFolder.contains("/") {
            problems.append(.stateFolderNotHidden(stateFolder))
        }
        if player.recognition.usbSignatures.contains(where: { $0.allOf.isEmpty && $0.anyOf.isEmpty }) {
            problems.append(.emptySignature)
        }
        if player.recognition.cardReaderOnly && !player.recognition.usbSignatures.isEmpty {
            problems.append(.cardReaderOnlyWithSignature)
        }
        for firmware in player.recognition.usbSignatures.compactMap(\.firmware) where player.firmware(firmware) == nil {
            problems.append(.signatureFirmwareUnknown(firmware))
        }
        if player.recognition.otherFirmwareNote != nil,
           !player.recognition.usbSignatures.contains(where: { $0.firmware != nil }) {
            problems.append(.otherFirmwareNoteWithoutFirmwareSignature)
        }
        if player.storage.nameRules.maximumBytes < minimumNameBytes {
            problems.append(.badNameLimit(player.storage.nameRules.maximumBytes))
        }
        if player.storage.nameRules.caseSensitive { problems.append(.caseSensitiveNames) }
        if player.storage.reservedFreeBytes < 0 { problems.append(.badFreeSpace) }
        problems += driveProblems(player: player)
        if let version = player.minimumAppVersion, !isValidAppVersion(version) {
            problems.append(.badMinimumAppVersion(version))
        }
        if player.origin == .custom && (player.minimumAppVersion != nil || player.retired) {
            problems.append(.catalogFieldsOnCustomPlayer)
        }

        if player.firmwares.isEmpty { problems.append(.noFirmwares) }
        var seen: Set<FirmwareID> = []
        for firmware in player.firmwares {
            if firmware.id.rawValue.trimmed.isEmpty { problems.append(.emptyFirmwareID) }
            if !seen.insert(firmware.id).inserted { problems.append(.duplicateFirmware(firmware.id)) }
            if firmware.name.trimmed.isEmpty { problems.append(.emptyName("name of firmware “\(firmware.id)”")) }
            if player.origin == .custom && !firmware.extensions.isEmpty {
                problems.append(.extensionsOnCustomPlayer)
            }
            problems += folderProblems(player: player, firmware: firmware)
            let features = player.baseFeatures.patched(with: firmware.features)
            problems += limitProblems(features, firmware: firmware.id)
            for (key, text) in firmware.instructions.missingKindReasons {
                let kind = ContentKind(rawValue: key)
                if kind == nil || kind?.folderName(in: features) != nil || text.trimmed.isEmpty {
                    problems.append(.badMissingKindReason(key, firmware.id))
                }
            }
            if let url = firmware.howToGetURL, url.scheme != "https" { problems.append(.badHowToGetURL(firmware.id)) }
            if !firmwareSourceIsValid(firmware, player: player) { problems.append(.badFirmwareSource(firmware.id)) }
            if let battery = firmware.instructions.firmwareUpdateBattery, !(1...100).contains(battery) {
                problems.append(.badFirmwareUpdateBattery(firmware.id))
            }
            // A feature that's on needs real evidence; a guess only
            // describes one that's off (docs/PLAYERS.md principle 9).
            for feature in FeatureKey.allCases
            where feature.isPresent(in: features) && firmware.fact(for: feature)?.kind == .guess {
                problems.append(.guessedFeatureOn(feature.rawValue, firmware.id))
            }
        }
        var knownChecksums: Set<String> = []
        for firmware in player.firmwares {
            let checksums = Set((firmware.firmwareSource?.knownFiles ?? []).map(\.sha256))
            if !knownChecksums.isDisjoint(with: checksums) { problems.append(.sharedKnownFile(firmware.id)) }
            knownChecksums.formUnion(checksums)
        }
        var reported: Set<PlayerDefinitionProblem> = []
        return problems.filter { reported.insert($0).inserted }
    }

    /// `true` for a plain version number as MARKETING_VERSION writes it:
    /// "0.6", "1.2.3".
    static func isValidAppVersion(_ text: String) -> Bool {
        text.wholeMatch(of: /\d+(\.\d+){0,2}/) != nil
    }

    /// Problems with the folders one firmware syncs into.
    private static func folderProblems(player: PlayerDefinition,
                                       firmware: FirmwareDefinition) -> [PlayerDefinitionProblem] {
        var problems: [PlayerDefinitionProblem] = []
        let features = player.baseFeatures.patched(with: firmware.features)
        if let music = features.music {
            if music.playableFormats.isEmpty { problems.append(.noPlayableFormats(firmware.id)) }
        } else {
            problems.append(.missingMusic(firmware.id))
        }
        if let playlists = features.playlists,
           playlists.maximumCount < 1 || playlists.maximumNameBytes < 1 {
            problems.append(.badPlaylistLimit(firmware.id))
        }
        if case .windowsDrive(let letter) = features.playlists?.format.pathStyle, !isValidDriveLetter(letter) {
            problems.append(.badDriveLetter(letter, firmware.id))
        }

        let rules = firmware.reservedItems
        if !rules.appOwnedHiddenNames.contains(where: { $0.caseInsensitiveCompare(player.storage.stateFolderName) == .orderedSame }) {
            problems.append(.stateFolderNotOwned(firmware.id))
        }

        // Music and playlists go in folders QueueSync owns outright, so they
        // must not be reserved. Audiobooks, podcasts and photos may be: the
        // path guard lets QueueSync into them, but only that deep.
        // An empty playlist folder name puts playlists at the top of the
        // card (#163): no folder to check.
        // Audiobooks and podcasts may share one folder: the Innioasis Y1
        // and Y2 keep your place only in `Audiobooks` (#184). The planners
        // keep book and show folders apart there.
        // Playlists may also go inside the music folder itself (#180), as
        // Sony's Android Walkmans read them: no second folder.
        let playlistsInMusic = features.playlists.map { playlists in
            features.music.map { playlists.folderName.caseInsensitiveCompare($0.folderName) == .orderedSame } ?? false
        } ?? false
        let owned = [features.music?.folderName, playlistsInMusic ? nil : features.playlists?.folderName.nilIfEmpty]
            .compactMap { $0 }
        var shared = ContentKind.allCases.filter { $0 != .music }.compactMap { $0.folderName(in: features) }
        if let books = features.audiobooks?.folderName, let shows = features.podcasts?.folderName,
           books.lowercased() == shows.lowercased(), let index = shared.lastIndex(of: shows) {
            shared.remove(at: index)
        }
        var used: Set<String> = [player.storage.stateFolderName.lowercased()]
        for name in owned + shared {
            if !isValidFolderName(name) {
                problems.append(.badFolderName(name))
                continue
            }
            if !used.insert(name.lowercased()).inserted { problems.append(.folderClash(name, firmware.id)) }
        }
        for name in owned where rules.isReserved(components: [name]) {
            problems.append(.folderReserved(name, firmware.id))
        }
        return problems
    }

    /// Problems with the player's drives (docs/PLAYERS.md §7.1). A player
    /// without `drives` has one Card drive with its storage facts, already
    /// checked above.
    private static func driveProblems(player: PlayerDefinition) -> [PlayerDefinitionProblem] {
        let drives = player.storage.drives
        guard !drives.isEmpty else { return [] }
        var problems: [PlayerDefinitionProblem] = []
        var ids: Set<DriveID> = []
        var roles: Set<DriveRole> = []
        let kinds = Set(player.firmwares.flatMap { firmware in
            ContentKind.allCases.filter { $0.folderName(in: player.baseFeatures.patched(with: firmware.features)) != nil }
        })
        // With two drives, an absolute playlist path is right on only one
        // of them unless each says where it's mounted.
        let absolutePlaylists = drives.count > 1 && player.firmwares.contains { firmware in
            // Paths from the top of the card (an empty mount point) are
            // right on every drive.
            if case .absoluteDevicePath(let mountPoint) = player.baseFeatures.patched(with: firmware.features)
                .playlists?.format.pathStyle {
                return !mountPoint.isEmpty
            }
            return false
        }
        for drive in drives {
            if drive.id.rawValue.trimmed.isEmpty { problems.append(.emptyDriveID) }
            if !ids.insert(drive.id).inserted { problems.append(.duplicateDrive(drive.id)) }
            if drive.name.trimmed.isEmpty { problems.append(.emptyName("name of drive “\(drive.id)”")) }
            if drive.word?.trimmed.isEmpty == true { problems.append(.emptyName("word of drive “\(drive.id)”")) }
            if drive.titleWord?.trimmed.isEmpty == true { problems.append(.emptyName("title word of drive “\(drive.id)”")) }
            if !DriveRole.known.contains(drive.role) {
                problems.append(.unknownDriveRole(drive.role.rawValue))
            } else if !roles.insert(drive.role).inserted {
                problems.append(.tooManyDrives(drive.role))
            }
            if let path = drive.mountPath {
                if !path.hasPrefix("/") { problems.append(.badMountPath(path, role: drive.role)) }
            } else if absolutePlaylists {
                problems.append(.driveNeedsMountPath(drive.id))
            }
            if drive.fileSystems?.isEmpty == true { problems.append(.noFileSystems) }
            if let bytes = drive.reservedFreeBytes, bytes < 0 { problems.append(.badFreeSpace) }
            if let holds = drive.holds, holds.isEmpty || !Set(holds).isSubset(of: kinds) {
                problems.append(.badDriveKinds(drive.id))
            }
            let size = drive.recognition
            if (size.minimumBytes ?? 0) < 0 || (size.maximumBytes ?? 0) < 0
                || (size.minimumBytes ?? 0) > (size.maximumBytes ?? .max) {
                problems.append(.badDriveSize(drive.id))
            }
        }
        if drives.count > 1, drives.contains(where: { $0.role == .disk }) { problems.append(.diskWithOtherDrives) }
        return problems
    }

    /// Problems with the limits in one firmware's feature blocks.
    private static func limitProblems(_ features: Features, firmware id: FirmwareID) -> [PlayerDefinitionProblem] {
        var problems: [PlayerDefinitionProblem] = []
        func check(_ value: Int?, _ what: String) {
            if let value, value < 1 { problems.append(.badLimit(what, id)) }
        }
        if let limits = features.music?.limits,
           (limits.maximumSampleRate.map { $0 < 8_000 } ?? false)
            || (limits.maximumBitDepth.map { !AudioLimits.bitDepths.contains($0) } ?? false) {
            problems.append(.badAudioLimit(id))
        }
        if let covers = features.albumCovers {
            let name = covers.fileName
            if !isValidFolderName(name) || (name as NSString).pathExtension.isEmpty {
                problems.append(.badCoverFileName(name, id))
            }
            check(covers.maximumPixels, "cover size")
        }
        if let books = features.audiobooks {
            if let bytes = books.maximumFileBytes, bytes < 1 { problems.append(.badLimit("audiobook file size", id)) }
            if let seconds = books.longFileWarningSeconds, seconds < 1 { problems.append(.badLimit("audiobook length", id)) }
        }
        if let photos = features.photos {
            check(min(photos.screenSize.width, photos.screenSize.height), "screen size")
            check(min(photos.outputSize.width, photos.outputSize.height), "photo size")
            check(photos.maximumPerAlbum, "photos per album")
            check(photos.maximumAlbums, "albums")
        }
        return problems
    }

    /// `true` for "maker.model" on a built-in player and "custom.<UUID>"
    /// on a custom one.
    static func isValidID(_ id: PlayerID, origin: PlayerDefinition.Origin) -> Bool {
        let parts = id.rawValue.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ !$0.isEmpty }) else { return false }
        switch origin {
        case .custom:
            return parts[0] == "custom" && UUID(uuidString: String(parts[1])) != nil
        case .builtIn:
            let allowed = CharacterSet.lowercaseLetters.union(.decimalDigits).union(CharacterSet(charactersIn: "-"))
            return parts[0] != "custom"
                && parts.allSatisfy { $0.unicodeScalars.allSatisfy { allowed.contains($0) } }
        }
    }

    /// `true` if `name` can be a single folder at the card root.
    /// One letter, A to Z, either case.
    static func isValidDriveLetter(_ letter: String) -> Bool {
        letter.count == 1 && letter.unicodeScalars.allSatisfy { ("A"..."Z").contains($0) || ("a"..."z").contains($0) }
    }

    static func isValidFolderName(_ name: String) -> Bool {
        let trimmed = name.trimmed
        return !trimmed.isEmpty && trimmed == name && !name.hasPrefix(".")
            && !name.contains("/") && !name.contains("\\") && !name.contains(":")
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension PlayerDefinitionChecker {
    /// Whether a firmware's `firmwareSource` is usable: built-in players
    /// only, https links, a sensible size range, its format's fields
    /// filled in, `knownFiles` with real SHA-256s, https download links
    /// and no repeats, and
    /// present whenever the firmware installs firmware files.
    static func firmwareSourceIsValid(_ firmware: FirmwareDefinition, player: PlayerDefinition) -> Bool {
        guard let source = firmware.firmwareSource else { return !firmware.extensions.contains(.firmwareInstall) }
        guard player.origin != .custom else { return false }
        let links = [source.downloadPage] + [source.recoveryHelp].compactMap { $0 }
        guard links.allSatisfy({ $0.scheme == "https" }) else { return false }
        let image = source.image
        guard image.minSize > 0, image.minSize <= image.maxSize, !image.fileName.isEmpty else { return false }
        switch image {
        case .shanlingTar(let tar):
            guard !tar.infoEntry.isEmpty, !tar.model.isEmpty else { return false }
        case .hibyOTA(let ota):
            guard ota.partitions.kernel > 0, ota.partitions.rootfs > 0, !ota.compatibility.trimmed.isEmpty else { return false }
            // A stock file carries no version, so without known files it
            // could never be confirmed.
            if source.isStock && source.knownFiles.isEmpty { return false }
        }
        guard source.knownFiles.allSatisfy({ $0.sha256.wholeMatch(of: /[0-9a-f]{64}/) != nil && $0.size > 0
                                              && !$0.version.trimmed.isEmpty && ($0.url.map { $0.scheme == "https" } ?? true) }),
              Set(source.knownFiles.map(\.sha256)).count == source.knownFiles.count,
              Set(source.knownFiles.map(\.version)).count == source.knownFiles.count else { return false }
        if let name = source.downloadPageName, name.trimmed.isEmpty { return false }
        if let check = source.updateCheck {
            guard check.repo.wholeMatch(of: /[A-Za-z0-9._-]+\/[A-Za-z0-9._-]+/) != nil, !check.asset.isEmpty else { return false }
        }
        return true
    }
}
