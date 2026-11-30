//
//  PlayerDefinition+Codable.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Saving and loading player definitions as JSON. Written by hand (not
//  synthesized) so each structural type keeps fields it doesn't know
//  (UnknownFields.swift) and fills in defaults for fields an older file
//  lacks.
//

import Foundation

extension PlayerDefinition: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case schemaVersion, id, origin, identity, connection, recognition, storage,
             baseFeatures, firmwares, sources
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        id = try c.decode(PlayerID.self, forKey: .id)
        origin = try c.decode(Origin.self, forKey: .origin)
        identity = try c.decode(PlayerIdentity.self, forKey: .identity)
        connection = try c.decodeIfPresent(ConnectionKind.self, forKey: .connection) ?? .drive
        recognition = try c.decodeIfPresent(Recognition.self, forKey: .recognition) ?? Recognition()
        storage = try c.decode(StorageFacts.self, forKey: .storage)
        baseFeatures = try c.decodeIfPresent(Features.self, forKey: .baseFeatures) ?? Features()
        firmwares = try c.decode([FirmwareDefinition].self, forKey: .firmwares)
        sources = try c.decodeIfPresent([FactSource].self, forKey: .sources) ?? []
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(schemaVersion, forKey: .schemaVersion)
        try c.encode(id, forKey: .id)
        try c.encode(origin, forKey: .origin)
        try c.encode(identity, forKey: .identity)
        try c.encode(connection, forKey: .connection)
        try c.encode(recognition, forKey: .recognition)
        try c.encode(storage, forKey: .storage)
        try c.encode(baseFeatures, forKey: .baseFeatures)
        try c.encode(firmwares, forKey: .firmwares)
        try c.encode(sources, forKey: .sources)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension FirmwareDefinition: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, name, features, instructions, reservedItems, extensions
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(FirmwareID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        features = try c.decodeIfPresent(Features.self, forKey: .features) ?? Features()
        instructions = try c.decodeIfPresent(Instructions.self, forKey: .instructions) ?? Instructions()
        reservedItems = try c.decode(ReservedItemRules.self, forKey: .reservedItems)
        extensions = try c.decodeIfPresent(Set<ExtensionID>.self, forKey: .extensions) ?? []
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(features, forKey: .features)
        try c.encode(instructions, forKey: .instructions)
        try c.encode(reservedItems, forKey: .reservedItems)
        // Sorted, so saved files don't change from run to run.
        try c.encode(extensions.map(\.rawValue).sorted(), forKey: .extensions)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PlayerIdentity: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case fullName, shortName, maker, symbolName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fullName = try c.decode(String.self, forKey: .fullName)
        shortName = try c.decode(String.self, forKey: .shortName)
        maker = try c.decodeIfPresent(String.self, forKey: .maker) ?? ""
        symbolName = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? "hifispeaker"
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fullName, forKey: .fullName)
        try c.encode(shortName, forKey: .shortName)
        try c.encode(maker, forKey: .maker)
        try c.encode(symbolName, forKey: .symbolName)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension Recognition: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case usbSignatures, connectSteps, cardReaderNote, firmwareHint
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        usbSignatures = try c.decodeIfPresent([USBSignature].self, forKey: .usbSignatures) ?? []
        connectSteps = try c.decodeIfPresent([String].self, forKey: .connectSteps) ?? []
        cardReaderNote = try c.decodeIfPresent(String.self, forKey: .cardReaderNote)
        firmwareHint = try c.decodeIfPresent(String.self, forKey: .firmwareHint)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(usbSignatures, forKey: .usbSignatures)
        try c.encode(connectSteps, forKey: .connectSteps)
        try c.encodeIfPresent(cardReaderNote, forKey: .cardReaderNote)
        try c.encodeIfPresent(firmwareHint, forKey: .firmwareHint)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension StorageFacts: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case fileSystems, mountPath, stateFolderName, partitionTableHiddenOverUSB
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fileSystems = try c.decode([FileSystemKind].self, forKey: .fileSystems)
        mountPath = try c.decode(String.self, forKey: .mountPath)
        stateFolderName = try c.decodeIfPresent(String.self, forKey: .stateFolderName) ?? ".queuesync"
        partitionTableHiddenOverUSB = try c.decodeIfPresent(Bool.self, forKey: .partitionTableHiddenOverUSB) ?? false
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fileSystems, forKey: .fileSystems)
        try c.encode(mountPath, forKey: .mountPath)
        try c.encode(stateFolderName, forKey: .stateFolderName)
        try c.encode(partitionTableHiddenOverUSB, forKey: .partitionTableHiddenOverUSB)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension Instructions: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case libraryScan, playlistImport, versionLocation, coverRefresh, firmwareUpdateMenuPath
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        libraryScan = try c.decodeIfPresent(String.self, forKey: .libraryScan)
        playlistImport = try c.decodeIfPresent(String.self, forKey: .playlistImport)
        versionLocation = try c.decodeIfPresent(String.self, forKey: .versionLocation)
        coverRefresh = try c.decodeIfPresent([String].self, forKey: .coverRefresh) ?? []
        firmwareUpdateMenuPath = try c.decodeIfPresent(String.self, forKey: .firmwareUpdateMenuPath)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(libraryScan, forKey: .libraryScan)
        try c.encodeIfPresent(playlistImport, forKey: .playlistImport)
        try c.encodeIfPresent(versionLocation, forKey: .versionLocation)
        try c.encode(coverRefresh, forKey: .coverRefresh)
        try c.encodeIfPresent(firmwareUpdateMenuPath, forKey: .firmwareUpdateMenuPath)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension Features: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case music, playlists, audiobooks, podcasts, photos
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        music = try c.decodeIfPresent(MusicFeature.self, forKey: .music)
        playlists = try c.decodeIfPresent(PlaylistFeature.self, forKey: .playlists)
        audiobooks = try c.decodeIfPresent(AudiobookFeature.self, forKey: .audiobooks)
        podcasts = try c.decodeIfPresent(PodcastFeature.self, forKey: .podcasts)
        photos = try c.decodeIfPresent(PhotoFeature.self, forKey: .photos)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(music, forKey: .music)
        try c.encodeIfPresent(playlists, forKey: .playlists)
        try c.encodeIfPresent(audiobooks, forKey: .audiobooks)
        try c.encodeIfPresent(podcasts, forKey: .podcasts)
        try c.encodeIfPresent(photos, forKey: .photos)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

/// The blocks that hold only a folder name (for now) share one coding.
private enum FolderBlockKeys: String, CodingKey, CaseIterable { case folderName }

extension MusicFeature: Codable {
    init(from decoder: Decoder) throws {
        folderName = try decoder.container(keyedBy: FolderBlockKeys.self).decode(String.self, forKey: .folderName)
        unknownFields = try decoder.unknownFields(besides: FolderBlockKeys.self)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: FolderBlockKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension AudiobookFeature: Codable {
    init(from decoder: Decoder) throws {
        folderName = try decoder.container(keyedBy: FolderBlockKeys.self).decode(String.self, forKey: .folderName)
        unknownFields = try decoder.unknownFields(besides: FolderBlockKeys.self)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: FolderBlockKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PodcastFeature: Codable {
    init(from decoder: Decoder) throws {
        folderName = try decoder.container(keyedBy: FolderBlockKeys.self).decode(String.self, forKey: .folderName)
        unknownFields = try decoder.unknownFields(besides: FolderBlockKeys.self)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: FolderBlockKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PhotoFeature: Codable {
    init(from decoder: Decoder) throws {
        folderName = try decoder.container(keyedBy: FolderBlockKeys.self).decode(String.self, forKey: .folderName)
        unknownFields = try decoder.unknownFields(besides: FolderBlockKeys.self)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: FolderBlockKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PlaylistFeature: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case folderName, format, maximumCount, maximumNameBytes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folderName = try c.decode(String.self, forKey: .folderName)
        format = try c.decode(PlaylistFormat.self, forKey: .format)
        maximumCount = try c.decode(Int.self, forKey: .maximumCount)
        maximumNameBytes = try c.decode(Int.self, forKey: .maximumNameBytes)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try c.encode(format, forKey: .format)
        try c.encode(maximumCount, forKey: .maximumCount)
        try c.encode(maximumNameBytes, forKey: .maximumNameBytes)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PlaylistFormat: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case fileExtension, pathStyle, lineEnding, includesExtendedInfo, includesByteOrderMark, isVerifiedOnDevice
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fileExtension = try c.decode(String.self, forKey: .fileExtension)
        pathStyle = try c.decode(PlaylistPathStyle.self, forKey: .pathStyle)
        lineEnding = try c.decode(String.self, forKey: .lineEnding)
        includesExtendedInfo = try c.decode(Bool.self, forKey: .includesExtendedInfo)
        includesByteOrderMark = try c.decode(Bool.self, forKey: .includesByteOrderMark)
        isVerifiedOnDevice = try c.decodeIfPresent(Bool.self, forKey: .isVerifiedOnDevice) ?? false
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fileExtension, forKey: .fileExtension)
        try c.encode(pathStyle, forKey: .pathStyle)
        try c.encode(lineEnding, forKey: .lineEnding)
        try c.encode(includesExtendedInfo, forKey: .includesExtendedInfo)
        try c.encode(includesByteOrderMark, forKey: .includesByteOrderMark)
        try c.encode(isVerifiedOnDevice, forKey: .isVerifiedOnDevice)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension ReservedItemRules: Codable {
    enum CodingKeys: String, CodingKey {
        case reservedRootNames, reservedAnywhereNames, reservedNameFragments, appOwnedHiddenNames
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            reservedRootNames: try c.decodeIfPresent(Set<String>.self, forKey: .reservedRootNames) ?? [],
            reservedAnywhereNames: try c.decodeIfPresent(Set<String>.self, forKey: .reservedAnywhereNames) ?? [],
            reservedNameFragments: try c.decodeIfPresent(Set<String>.self, forKey: .reservedNameFragments) ?? [],
            appOwnedHiddenNames: try c.decodeIfPresent(Set<String>.self, forKey: .appOwnedHiddenNames) ?? [])
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        // Sorted, so saved files don't change from run to run.
        try c.encode(reservedRootNames.sorted(), forKey: .reservedRootNames)
        try c.encode(reservedAnywhereNames.sorted(), forKey: .reservedAnywhereNames)
        try c.encode(reservedNameFragments.sorted(), forKey: .reservedNameFragments)
        try c.encode(appOwnedHiddenNames.sorted(), forKey: .appOwnedHiddenNames)
    }
}
