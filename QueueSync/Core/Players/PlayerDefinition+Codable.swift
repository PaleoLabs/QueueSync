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
             baseFeatures, firmwares, sources, minimumAppVersion, retired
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
        minimumAppVersion = try c.decodeIfPresent(String.self, forKey: .minimumAppVersion)
        retired = try c.decodeIfPresent(Bool.self, forKey: .retired) ?? false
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
        // Written only when set, so most entries stay as they are.
        try c.encodeIfPresent(minimumAppVersion, forKey: .minimumAppVersion)
        if retired { try c.encode(retired, forKey: .retired) }
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension FirmwareDefinition: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, name, features, instructions, reservedItems, extensions, howToGetURL, firmwareSource, featureFacts
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(FirmwareID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        features = try c.decodeIfPresent(Features.self, forKey: .features) ?? Features()
        instructions = try c.decodeIfPresent(Instructions.self, forKey: .instructions) ?? Instructions()
        reservedItems = try c.decode(ReservedItemRules.self, forKey: .reservedItems)
        extensions = try c.decodeIfPresent(Set<ExtensionID>.self, forKey: .extensions) ?? []
        howToGetURL = try c.decodeIfPresent(URL.self, forKey: .howToGetURL)
        firmwareSource = try c.decodeIfPresent(FirmwareSource.self, forKey: .firmwareSource)
        featureFacts = try c.decodeIfPresent([String: FeatureFact].self, forKey: .featureFacts) ?? [:]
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
        try c.encodeIfPresent(howToGetURL, forKey: .howToGetURL)
        try c.encodeIfPresent(firmwareSource, forKey: .firmwareSource)
        if !featureFacts.isEmpty { try c.encode(featureFacts, forKey: .featureFacts) }
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PlayerIdentity: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case fullName, shortName, maker, symbolName, helpPage, aliases
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fullName = try c.decode(String.self, forKey: .fullName)
        shortName = try c.decode(String.self, forKey: .shortName)
        maker = try c.decodeIfPresent(String.self, forKey: .maker) ?? ""
        symbolName = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? "hifispeaker"
        helpPage = try c.decodeIfPresent(String.self, forKey: .helpPage)
        aliases = try c.decodeIfPresent([String].self, forKey: .aliases) ?? []
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fullName, forKey: .fullName)
        try c.encode(shortName, forKey: .shortName)
        try c.encode(maker, forKey: .maker)
        try c.encode(symbolName, forKey: .symbolName)
        try c.encodeIfPresent(helpPage, forKey: .helpPage)
        if !aliases.isEmpty { try c.encode(aliases, forKey: .aliases) }
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension Recognition: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case usbSignatures, isFallback, cardReaderOnly, connectSteps, cardReaderNote, firmwareHint, otherFirmwareNote
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        usbSignatures = try c.decodeIfPresent([USBSignature].self, forKey: .usbSignatures) ?? []
        isFallback = try c.decodeIfPresent(Bool.self, forKey: .isFallback) ?? false
        cardReaderOnly = try c.decodeIfPresent(Bool.self, forKey: .cardReaderOnly) ?? false
        connectSteps = try c.decodeIfPresent([String].self, forKey: .connectSteps) ?? []
        cardReaderNote = try c.decodeIfPresent(String.self, forKey: .cardReaderNote)
        firmwareHint = try c.decodeIfPresent(String.self, forKey: .firmwareHint)
        otherFirmwareNote = try c.decodeIfPresent(String.self, forKey: .otherFirmwareNote)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(usbSignatures, forKey: .usbSignatures)
        if isFallback { try c.encode(isFallback, forKey: .isFallback) }
        if cardReaderOnly { try c.encode(cardReaderOnly, forKey: .cardReaderOnly) }
        try c.encode(connectSteps, forKey: .connectSteps)
        try c.encodeIfPresent(cardReaderNote, forKey: .cardReaderNote)
        try c.encodeIfPresent(firmwareHint, forKey: .firmwareHint)
        try c.encodeIfPresent(otherFirmwareNote, forKey: .otherFirmwareNote)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension StorageFacts: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case fileSystems, mountPath, stateFolderName, partitionTableHiddenOverUSB, partitionScheme,
             partitionSchemeVerifiedOnDevice, keepsFirmwarePartition, nameRules, reservedFreeBytes, cardOnlyMusicScope, drives
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fileSystems = try c.decode([FileSystemKind].self, forKey: .fileSystems)
        mountPath = try c.decode(String.self, forKey: .mountPath)
        stateFolderName = try c.decodeIfPresent(String.self, forKey: .stateFolderName) ?? ".queuesync"
        partitionTableHiddenOverUSB = try c.decodeIfPresent(Bool.self, forKey: .partitionTableHiddenOverUSB) ?? false
        partitionScheme = try c.decodeIfPresent(PartitionScheme.self, forKey: .partitionScheme)
        partitionSchemeVerifiedOnDevice = try c.decodeIfPresent(Bool.self, forKey: .partitionSchemeVerifiedOnDevice) ?? false
        keepsFirmwarePartition = try c.decodeIfPresent(Bool.self, forKey: .keepsFirmwarePartition) ?? false
        nameRules = try c.decodeIfPresent(NameRules.self, forKey: .nameRules) ?? NameRules()
        reservedFreeBytes = try c.decodeIfPresent(Int64.self, forKey: .reservedFreeBytes)
            ?? StorageFacts.defaultReservedFreeBytes
        cardOnlyMusicScope = try c.decodeIfPresent(CardOnlyMusicScope.self, forKey: .cardOnlyMusicScope) ?? .musicFolder
        drives = try c.decodeIfPresent([DriveDefinition].self, forKey: .drives) ?? []
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fileSystems, forKey: .fileSystems)
        try c.encode(mountPath, forKey: .mountPath)
        try c.encode(stateFolderName, forKey: .stateFolderName)
        try c.encode(partitionTableHiddenOverUSB, forKey: .partitionTableHiddenOverUSB)
        try c.encodeIfPresent(partitionScheme, forKey: .partitionScheme)
        if partitionSchemeVerifiedOnDevice { try c.encode(true, forKey: .partitionSchemeVerifiedOnDevice) }
        // Left out when false, so other players' JSON is unchanged.
        if keepsFirmwarePartition { try c.encode(true, forKey: .keepsFirmwarePartition) }
        try c.encode(nameRules, forKey: .nameRules)
        try c.encode(reservedFreeBytes, forKey: .reservedFreeBytes)
        try c.encode(cardOnlyMusicScope, forKey: .cardOnlyMusicScope)
        // Left out for a player with one drive, so its JSON is unchanged.
        if !drives.isEmpty { try c.encode(drives, forKey: .drives) }
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension NameRules: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case maximumBytes, caseSensitive
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maximumBytes = try c.decodeIfPresent(Int.self, forKey: .maximumBytes) ?? NameRules.defaultMaximumBytes
        caseSensitive = try c.decodeIfPresent(Bool.self, forKey: .caseSensitive) ?? false
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(maximumBytes, forKey: .maximumBytes)
        try c.encode(caseSensitive, forKey: .caseSensitive)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension CardOnlyMusicScope: Codable {
    /// A scope this version doesn't know reads as `.musicFolder`, the
    /// cautious one (principle 7).
    init(from decoder: Decoder) throws {
        self = CardOnlyMusicScope(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .musicFolder
    }
}

extension Instructions: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case libraryScan, playlistImport, versionLocation, coverRefresh, firmwareUpdateMenuPath,
             firmwareUpdateBattery, firmwareRecovery, coversNote, missingKindReasons
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        libraryScan = try c.decodeIfPresent(String.self, forKey: .libraryScan)
        playlistImport = try c.decodeIfPresent(String.self, forKey: .playlistImport)
        versionLocation = try c.decodeIfPresent(String.self, forKey: .versionLocation)
        coverRefresh = try c.decodeIfPresent([String].self, forKey: .coverRefresh) ?? []
        firmwareUpdateMenuPath = try c.decodeIfPresent(String.self, forKey: .firmwareUpdateMenuPath)
        firmwareUpdateBattery = try c.decodeIfPresent(Int.self, forKey: .firmwareUpdateBattery)
        firmwareRecovery = try c.decodeIfPresent(String.self, forKey: .firmwareRecovery)
        coversNote = try c.decodeIfPresent(String.self, forKey: .coversNote)
        missingKindReasons = try c.decodeIfPresent([String: String].self, forKey: .missingKindReasons) ?? [:]
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(libraryScan, forKey: .libraryScan)
        try c.encodeIfPresent(playlistImport, forKey: .playlistImport)
        try c.encodeIfPresent(versionLocation, forKey: .versionLocation)
        try c.encode(coverRefresh, forKey: .coverRefresh)
        try c.encodeIfPresent(firmwareUpdateMenuPath, forKey: .firmwareUpdateMenuPath)
        try c.encodeIfPresent(firmwareUpdateBattery, forKey: .firmwareUpdateBattery)
        try c.encodeIfPresent(firmwareRecovery, forKey: .firmwareRecovery)
        try c.encodeIfPresent(coversNote, forKey: .coversNote)
        if !missingKindReasons.isEmpty { try c.encode(missingKindReasons, forKey: .missingKindReasons) }
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension Features: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case music, playlists, albumCovers, audiobooks, podcasts, photos
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        music = try c.decodeIfPresent(MusicFeature.self, forKey: .music)
        playlists = try c.decodeIfPresent(PlaylistFeature.self, forKey: .playlists)
        albumCovers = try c.decodeIfPresent(AlbumCoverFeature.self, forKey: .albumCovers)
        audiobooks = try c.decodeIfPresent(AudiobookFeature.self, forKey: .audiobooks)
        podcasts = try c.decodeIfPresent(PodcastFeature.self, forKey: .podcasts)
        photos = try c.decodeIfPresent(PhotoFeature.self, forKey: .photos)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(music, forKey: .music)
        try c.encodeIfPresent(playlists, forKey: .playlists)
        try c.encodeIfPresent(albumCovers, forKey: .albumCovers)
        try c.encodeIfPresent(audiobooks, forKey: .audiobooks)
        try c.encodeIfPresent(podcasts, forKey: .podcasts)
        try c.encodeIfPresent(photos, forKey: .photos)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension MusicFeature: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case folderName, playableFormats, maximumSampleRate, maximumBitDepth
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folderName = try c.decode(String.self, forKey: .folderName)
        // A file saved before formats existed: the player plays all five.
        playableFormats = try c.decodeIfPresent([AudioFormat].self, forKey: .playableFormats) ?? AudioFormat.all
        // Optional player facts (#165): most definitions state neither.
        limits = AudioLimits(maximumSampleRate: try c.decodeIfPresent(Int.self, forKey: .maximumSampleRate),
                             maximumBitDepth: try c.decodeIfPresent(Int.self, forKey: .maximumBitDepth))
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try c.encode(playableFormats, forKey: .playableFormats)
        try c.encodeIfPresent(limits.maximumSampleRate, forKey: .maximumSampleRate)
        try c.encodeIfPresent(limits.maximumBitDepth, forKey: .maximumBitDepth)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension AlbumCoverFeature: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case fileName, maximumPixels, folderArtworkNames, style
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fileName = try c.decode(String.self, forKey: .fileName)
        maximumPixels = try c.decode(Int.self, forKey: .maximumPixels)
        // A player reads at least the cover QueueSync writes.
        folderArtworkNames = try c.decodeIfPresent([String].self, forKey: .folderArtworkNames) ?? [fileName]
        style = try c.decodeIfPresent(Style.self, forKey: .style) ?? .folderImage
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fileName, forKey: .fileName)
        try c.encode(maximumPixels, forKey: .maximumPixels)
        try c.encode(folderArtworkNames, forKey: .folderArtworkNames)
        try c.encode(style, forKey: .style)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension AudiobookFeature: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case folderName, maximumFileBytes, longFileWarningSeconds
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folderName = try c.decode(String.self, forKey: .folderName)
        maximumFileBytes = try c.decodeIfPresent(UInt64.self, forKey: .maximumFileBytes)
        longFileWarningSeconds = try c.decodeIfPresent(Double.self, forKey: .longFileWarningSeconds)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try c.encodeIfPresent(maximumFileBytes, forKey: .maximumFileBytes)
        try c.encodeIfPresent(longFileWarningSeconds, forKey: .longFileWarningSeconds)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PodcastFeature: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case folderName, allowsVideo
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folderName = try c.decode(String.self, forKey: .folderName)
        allowsVideo = try c.decodeIfPresent(Bool.self, forKey: .allowsVideo) ?? false
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try c.encode(allowsVideo, forKey: .allowsVideo)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PhotoFeature: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case folderName, screenSize, outputSize, maximumPerAlbum, maximumAlbums
    }

    /// The screen size is required: a player can't have photos without
    /// one (principle 3). The output size defaults to twice the screen.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folderName = try c.decode(String.self, forKey: .folderName)
        screenSize = try c.decode(PixelSize.self, forKey: .screenSize)
        outputSize = try c.decodeIfPresent(PixelSize.self, forKey: .outputSize)
            ?? PixelSize(width: screenSize.width * 2, height: screenSize.height * 2)
        maximumPerAlbum = try c.decodeIfPresent(Int.self, forKey: .maximumPerAlbum)
        maximumAlbums = try c.decodeIfPresent(Int.self, forKey: .maximumAlbums)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try c.encode(screenSize, forKey: .screenSize)
        try c.encode(outputSize, forKey: .outputSize)
        try c.encodeIfPresent(maximumPerAlbum, forKey: .maximumPerAlbum)
        try c.encodeIfPresent(maximumAlbums, forKey: .maximumAlbums)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PlaylistFeature: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case folderName, format, maximumCount, maximumNameBytes, loading
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folderName = try c.decode(String.self, forKey: .folderName)
        format = try c.decode(PlaylistFormat.self, forKey: .format)
        maximumCount = try c.decode(Int.self, forKey: .maximumCount)
        maximumNameBytes = try c.decode(Int.self, forKey: .maximumNameBytes)
        loading = try c.decodeIfPresent(Loading.self, forKey: .loading) ?? .direct
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(folderName, forKey: .folderName)
        try c.encode(format, forKey: .format)
        try c.encode(maximumCount, forKey: .maximumCount)
        try c.encode(maximumNameBytes, forKey: .maximumNameBytes)
        try c.encode(loading, forKey: .loading)
        try encoder.encodeUnknownFields(unknownFields)
    }
}

extension PlaylistFeature.Loading: Codable {
    /// A way this version doesn't know reads as `.direct`: QueueSync then
    /// rewrites every playlist and offers no import steps.
    init(from decoder: Decoder) throws {
        self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .direct
    }
}

extension PlaylistFormat: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case fileExtension, pathStyle, lineEnding, includesExtendedInfo, includesByteOrderMark, isVerifiedOnDevice
        case usesBackslashes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fileExtension = try c.decode(String.self, forKey: .fileExtension)
        pathStyle = try c.decode(PlaylistPathStyle.self, forKey: .pathStyle)
        lineEnding = try c.decode(String.self, forKey: .lineEnding)
        includesExtendedInfo = try c.decode(Bool.self, forKey: .includesExtendedInfo)
        includesByteOrderMark = try c.decode(Bool.self, forKey: .includesByteOrderMark)
        isVerifiedOnDevice = try c.decodeIfPresent(Bool.self, forKey: .isVerifiedOnDevice) ?? false
        usesBackslashes = try c.decodeIfPresent(Bool.self, forKey: .usesBackslashes) ?? false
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
        // Written only when on, so definitions without it stay as they were.
        if usesBackslashes { try c.encode(true, forKey: .usesBackslashes) }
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

extension AlbumCoverFeature.Style: Codable {
    /// A style this version doesn't know reads as `.folderImage`: a cover
    /// file the player may ignore costs one small file per album, never a
    /// changed song.
    init(from decoder: Decoder) throws {
        self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .folderImage
    }
}
