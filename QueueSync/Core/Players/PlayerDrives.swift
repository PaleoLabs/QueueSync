//
//  PlayerDrives.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The drives a player has (docs/PLAYERS.md §7.1): most players have one
//  card, but some have built-in memory and a card, and each shows up on
//  the Mac as its own disk. A definition lists them in `storage.drives`;
//  each drive can give its own storage facts, and the rest come from the
//  player's. A drive with the `disk` role is a player's one disk that isn't a card
//  (an iPod's hard disk), and a drive can give the word the app's text
//  calls it ("iPod"). A definition without `drives` has one Card drive, so the Q2,
//  the R1 and every saved custom player are unchanged.
//
//  HOW IT FITS
//      StorageFacts.drives ──drive(_:)──▶ DriveDefinition
//                          ──facts(for:)──▶ StorageFacts for that drive
//  `PlayerDefinition.profile(firmware:drive:)` resolves one drive into the
//  `DeviceProfile` the app reads. Each saved card names its drive
//  (`KnownDevice.driveID`).
//

import Foundation

/// A drive's ID within its player, e.g. "internal" or "card".
struct DriveID: RawRepresentable, Codable, Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    init(stringLiteral value: String) { rawValue = value }
    var description: String { rawValue }

    /// The ID of the one drive a definition without `drives` has.
    static let card: DriveID = "card"
}

/// What a drive is on the player. A struct, not an enum, so a definition
/// naming a newer role still loads (the checker reports it).
struct DriveRole: RawRepresentable, Codable, Hashable, Sendable, CustomStringConvertible {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    var description: String { rawValue }

    /// Memory inside the player. Never in a card reader.
    static let builtIn = DriveRole(rawValue: "builtIn")
    /// A removable card (microSD).
    static let card = DriveRole(rawValue: "card")
    /// The player's one disk that isn't a card, e.g. an iPod's hard disk.
    /// Never in a card reader.
    static let disk = DriveRole(rawValue: "disk")

    /// The roles this version knows.
    static let known: [DriveRole] = [.builtIn, .card, .disk]

    /// What the app's sentences call a drive with this role, unless the
    /// drive gives its own `word` (docs/PLAYERS.md §7.1 "Wording").
    var word: String {
        switch self {
        case .builtIn: return "built-in memory"
        case .disk: return "disk"
        default: return "card"
        }
    }

    /// The same for titles, menus and buttons.
    var titleWord: String {
        switch self {
        case .builtIn: return "Built-in Memory"
        case .disk: return "Disk"
        default: return "Card"
        }
    }
}

/// One drive a player has (docs/PLAYERS.md §7.1).
struct DriveDefinition: Hashable, Sendable, Identifiable {
    var id: DriveID
    var role: DriveRole
    /// The name shown, e.g. "Built-in" or "Card".
    var name: String
    /// What the app's sentences call this drive, e.g. "iPod" ("free on the
    /// iPod"); `nil` means its role's word ("card").
    var word: String?
    /// The same for titles, menus and buttons ("Verify iPod…"); `nil`
    /// means `word` as it is (give this when it needs a capital), or its
    /// role's title word.
    var titleWord: String?

    // Storage facts where this drive differs; `nil` means the player's.

    /// Where this drive is mounted on the player (used in playlist paths).
    var mountPath: String?
    /// File systems the player reads on this drive.
    var fileSystems: [FileSystemKind]?
    /// The partition scheme the player needs on this drive.
    var partitionScheme: PartitionScheme?
    /// Space always left free on this drive, in bytes.
    var reservedFreeBytes: Int64?

    /// The content kinds this drive can hold, or `nil` for all the
    /// player's. Recorded and checked; nothing filters by it yet.
    var holds: [ContentKind]?
    /// How to tell this drive apart from the player's others.
    var recognition = DriveRecognition()
    var unknownFields: [String: JSONValue] = [:]

    /// The drive a definition without `drives` has: the card, with the
    /// player's storage facts.
    static let defaultCard = DriveDefinition(id: .card, role: .card, name: "Card")

    /// What the app's sentences call this drive: its `word`, or its role's.
    var effectiveWord: String { word ?? role.word }

    /// What titles, menus and buttons call this drive.
    var effectiveTitleWord: String { titleWord ?? word ?? role.titleWord }
}

/// Hints that tell a player's drives apart when they come through the
/// player (docs/PLAYERS.md §7.1 "Telling the drives apart"). All optional.
struct DriveRecognition: Hashable, Sendable {
    /// Volume names this drive is formatted with, e.g. "WALKMAN".
    var volumeNames: [String] = []
    /// Disk models the drive reports over USB.
    var diskModels: [String] = []
    /// The drive's size range in bytes (built-in memory has a fixed size).
    var minimumBytes: Int64?
    var maximumBytes: Int64?
    var unknownFields: [String: JSONValue] = [:]
}

extension StorageFacts {

    /// The player's drives: those the definition lists, or one Card drive.
    var effectiveDrives: [DriveDefinition] {
        drives.isEmpty ? [.defaultCard] : drives
    }

    /// `true` if the player has more than one drive.
    var hasManyDrives: Bool { drives.count > 1 }

    /// The drive with this ID. A card saved without one, or with an ID the
    /// definition doesn't have, is on the Card drive (or the first drive),
    /// so a card is never lost over its drive.
    func drive(_ id: DriveID?) -> DriveDefinition {
        let all = effectiveDrives
        if let id, let match = all.first(where: { $0.id == id }) { return match }
        return all.first { $0.role == .card } ?? all[0]
    }

    /// The storage facts for one drive: its own where it gives them, the
    /// player's otherwise.
    func facts(for drive: DriveDefinition) -> StorageFacts {
        var facts = self
        if let path = drive.mountPath { facts.mountPath = path }
        if let systems = drive.fileSystems { facts.fileSystems = systems }
        if let scheme = drive.partitionScheme {
            // The player's check doesn't cover a drive with its own scheme.
            facts.partitionScheme = scheme
            facts.partitionSchemeVerifiedOnDevice = false
        }
        if let bytes = drive.reservedFreeBytes { facts.reservedFreeBytes = bytes }
        return facts
    }

    /// Every file system the player reads on any of its drives.
    var fileSystemsOnAnyDrive: [FileSystemKind] {
        effectiveDrives.reduce(into: [FileSystemKind]()) { all, drive in
            for system in facts(for: drive).fileSystems where !all.contains(system) { all.append(system) }
        }
    }
}

// MARK: - Saving and loading

extension DriveDefinition: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, role, name, word, titleWord, mountPath, fileSystems, partitionScheme, reservedFreeBytes, holds, recognition
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(DriveID.self, forKey: .id)
        role = try c.decode(DriveRole.self, forKey: .role)
        name = try c.decode(String.self, forKey: .name)
        word = try c.decodeIfPresent(String.self, forKey: .word)
        titleWord = try c.decodeIfPresent(String.self, forKey: .titleWord)
        mountPath = try c.decodeIfPresent(String.self, forKey: .mountPath)
        fileSystems = try c.decodeIfPresent([FileSystemKind].self, forKey: .fileSystems)
        partitionScheme = try c.decodeIfPresent(PartitionScheme.self, forKey: .partitionScheme)
        reservedFreeBytes = try c.decodeIfPresent(Int64.self, forKey: .reservedFreeBytes)
        // A kind this version doesn't know is left out: the drive then
        // holds less, the cautious way (principle 7).
        holds = try c.decodeIfPresent([String].self, forKey: .holds)?.compactMap(ContentKind.init(rawValue:))
        recognition = try c.decodeIfPresent(DriveRecognition.self, forKey: .recognition) ?? DriveRecognition()
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(role, forKey: .role)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(word, forKey: .word)
        try c.encodeIfPresent(titleWord, forKey: .titleWord)
        try c.encodeIfPresent(mountPath, forKey: .mountPath)
        try c.encodeIfPresent(fileSystems, forKey: .fileSystems)
        try c.encodeIfPresent(partitionScheme, forKey: .partitionScheme)
        try c.encodeIfPresent(reservedFreeBytes, forKey: .reservedFreeBytes)
        try c.encodeIfPresent(holds?.map(\.rawValue), forKey: .holds)
        if recognition != DriveRecognition() { try c.encode(recognition, forKey: .recognition) }
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension DriveRecognition: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case volumeNames, diskModels, minimumBytes, maximumBytes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        volumeNames = try c.decodeIfPresent([String].self, forKey: .volumeNames) ?? []
        diskModels = try c.decodeIfPresent([String].self, forKey: .diskModels) ?? []
        minimumBytes = try c.decodeIfPresent(Int64.self, forKey: .minimumBytes)
        maximumBytes = try c.decodeIfPresent(Int64.self, forKey: .maximumBytes)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        if !volumeNames.isEmpty { try c.encode(volumeNames, forKey: .volumeNames) }
        if !diskModels.isEmpty { try c.encode(diskModels, forKey: .diskModels) }
        try c.encodeIfPresent(minimumBytes, forKey: .minimumBytes)
        try c.encodeIfPresent(maximumBytes, forKey: .maximumBytes)
        try encoder.encodeUnknownFields(unknownFields)
    }
}
