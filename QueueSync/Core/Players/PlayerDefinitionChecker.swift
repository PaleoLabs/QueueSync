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
    case badMountPath(String)
    case stateFolderNotHidden(String)
    case stateFolderNotOwned(FirmwareID)
    case badPlaylistLimit(FirmwareID)
    case emptySignature
    case badNameLimit(Int)
    case caseSensitiveNames
    case badFreeSpace
    case badCoverFileName(String, FirmwareID)
    /// A feature's limit, e.g. "photos per album", is below 1.
    case badLimit(String, FirmwareID)
    /// A reason for a missing kind names no kind, or a kind this firmware
    /// holds, or is empty.
    case badMissingKindReason(String, FirmwareID)
    /// A "how to get" page that isn't a web page.
    case badHowToGetURL(FirmwareID)
    /// The music block lists no audio format the player plays.
    case noPlayableFormats(FirmwareID)
    /// A feature that's on has only a guess as its evidence (🔶 on, ❓ off).
    case guessedFeatureOn(String, FirmwareID)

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
        case .badMountPath(let path):
            return custom ? "The card's path on the player “\(path)” must start with “/”."
                : "The mount path “\(path)” must start with “/”."
        case .stateFolderNotHidden(let name): return "The state folder “\(name)” must start with a dot."
        case .stateFolderNotOwned(let id): return "\(firmware(id)) doesn't let QueueSync write its own state folder."
        case .badPlaylistLimit(let id): return "\(firmware(id)) has a playlist limit below 1."
        case .emptySignature: return "A USB signature matches nothing."
        case .badNameLimit(let bytes):
            return "Names limited to \(bytes) bytes are too short (at least \(PlayerDefinitionChecker.minimumNameBytes))."
        case .caseSensitiveNames: return "QueueSync can't sync to a player whose names are case-sensitive yet."
        case .badFreeSpace: return "The free space to keep can't be below zero."
        case .badCoverFileName(let name, let id): return "\(firmware(id)) has a cover file name “\(name)” that isn't a plain file name."
        case .badLimit(let what, let id): return "\(firmware(id)) has a limit on \(what) below 1."
        case .badMissingKindReason(let kind, let id):
            return "\(firmware(id)) explains why it lacks “\(kind)”, which isn't a kind it lacks, or the text is empty."
        case .badHowToGetURL(let id): return "\(firmware(id)) has a “how to get” page that isn't an https address."
        case .noPlayableFormats(let id):
            return custom ? "Tick at least one audio format the player plays." : "\(firmware(id)) plays no audio format."
        case .guessedFeatureOn(let feature, let id):
            return "\(firmware(id)) has “\(feature)” on, but its only evidence is a guess. Turn it off, or record where it's documented or reported."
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
        if player.storage.nameRules.maximumBytes < minimumNameBytes {
            problems.append(.badNameLimit(player.storage.nameRules.maximumBytes))
        }
        if player.storage.nameRules.caseSensitive { problems.append(.caseSensitiveNames) }
        if player.storage.reservedFreeBytes < 0 { problems.append(.badFreeSpace) }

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
            // A feature that's on needs real evidence; a guess only
            // describes one that's off (docs/PLAYERS.md principle 9).
            for feature in FeatureKey.allCases
            where feature.isPresent(in: features) && firmware.fact(for: feature)?.kind == .guess {
                problems.append(.guessedFeatureOn(feature.rawValue, firmware.id))
            }
        }
        var reported: Set<PlayerDefinitionProblem> = []
        return problems.filter { reported.insert($0).inserted }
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

        let rules = firmware.reservedItems
        if !rules.appOwnedHiddenNames.contains(where: { $0.caseInsensitiveCompare(player.storage.stateFolderName) == .orderedSame }) {
            problems.append(.stateFolderNotOwned(firmware.id))
        }

        // Music and playlists go in folders QueueSync owns outright, so they
        // must not be reserved. Audiobooks, podcasts and photos may be: the
        // path guard lets QueueSync into them, but only that deep.
        let owned = [features.music?.folderName, features.playlists?.folderName].compactMap { $0 }
        let shared = ContentKind.allCases.filter { $0 != .music }.compactMap { $0.folderName(in: features) }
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

    /// Problems with the limits in one firmware's feature blocks.
    private static func limitProblems(_ features: Features, firmware id: FirmwareID) -> [PlayerDefinitionProblem] {
        var problems: [PlayerDefinitionProblem] = []
        func check(_ value: Int?, _ what: String) {
            if let value, value < 1 { problems.append(.badLimit(what, id)) }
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
    static func isValidFolderName(_ name: String) -> Bool {
        let trimmed = name.trimmed
        return !trimmed.isEmpty && trimmed == name && !name.hasPrefix(".")
            && !name.contains("/") && !name.contains("\\") && !name.contains(":")
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
