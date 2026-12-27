//
//  Q2SyncChoices.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Everything about coming from Q2 Sync: noticing its cards (`Q2SyncCard`,
//  at the end) and reading its choices.
//  Reads what Q2 Sync, QueueSync's predecessor, was set to sync to a card,
//  so someone switching doesn't have to check everything again. Only the
//  choices on the four tabs are read. Firmware, auto-sync and the other
//  settings are left out: setup asks for the firmware (starting on one that
//  holds what's switched on, `firmware(for:on:selected:)`), and with
//  auto-sync on in both apps they'd go for the same card.
//
//  HOW IT FITS
//  The setup sheet offers it for a Shanling Q2, the only player Q2 Sync
//  knew, while Q2 Sync's settings are on this Mac (`exist`). `Q2SyncImport`
//  gets macOS's permission, then calls `read`. The choices go into the new
//  card's record, as if checked by hand.
//
//  Both apps save the same selection types, so nothing is converted.
//
//  AN ERASED CARD
//  A card from Q2 Sync has to be erased first (`Q2SyncCard`, below), and an
//  erased card normally has a new UUID. So for a card Q2 Sync doesn't know,
//  `find` gives the only saved card's choices, or all of them to pick from.
//

import Foundation

/// Q2 Sync's saved choices. Only ever read.
enum Q2SyncChoices {

    /// Q2 Sync's settings folder, inside its sandbox container. It stays
    /// there after the app is deleted.
    static var folder: URL {
        PathGuard.realHomeDirectory.appending(
            path: "Library/Containers/io.github.q2sync.Q2Sync/Data/Library/Application Support/Q2 Sync",
            directoryHint: .isDirectory)
    }

    /// The settings file inside that folder.
    static let fileName = "devices.json"

    /// The parts of Q2 Sync's file that are read. A kind it never saved is
    /// `nil`, which means that kind's default in both apps.
    private struct SavedFile: Decodable {
        struct Card: Decodable {
            let volumeUUID: String
            let name: String?
            let addedDate: Date?
            let selection: SyncSelection?
            let audiobooks: AudiobookSelection?
            let podcasts: PodcastSelection?
            let photos: PhotoSelection?
        }
        let knownDevices: [Card]
    }

    /// `true` for the Shanling Q2, the only player Q2 Sync synced.
    static func apply(to player: PlayerID?) -> Bool { player == .shanlingQ2 }

    /// `true` if Q2 Sync has settings on this Mac. Works before macOS's
    /// permission: the sandbox lets the app see the file is there, not read it.
    static func exist(in folder: URL = Q2SyncChoices.folder) -> Bool {
        FileManager.default.fileExists(atPath: folder.appending(path: fileName).path)
    }

    /// One card's choices, with a title to tell it by.
    struct SavedCard: Equatable, Identifiable, Sendable {
        /// The card's volume UUID in Q2 Sync.
        let id: String
        /// The card's name; with the day it was set up in Q2 Sync if another
        /// saved card has the same name.
        let title: String
        let choices: DeviceSyncSettings
    }

    /// Whose choices to use for a card.
    enum Found: Equatable, Sendable {
        /// The card's own, or those of the only card Q2 Sync knows.
        case choices(DeviceSyncSettings)
        /// Q2 Sync doesn't know this card, but several others.
        case several([SavedCard])
        /// Q2 Sync has no card saved.
        case none
    }

    /// Finds the choices to use for one card.
    ///
    /// - Parameters:
    ///   - cardUUID: The card's volume UUID.
    ///   - folder: Q2 Sync's settings folder, already accessible.
    /// - Returns: The choices, or the cards to pick from.
    /// - Throws: If the file can't be read or isn't in the expected shape.
    static func find(cardUUID: String, in folder: URL = Q2SyncChoices.folder) throws -> Found {
        let data = try Data(contentsOf: folder.appending(path: fileName))
        let saved = try JSONDecoder().decode(SavedFile.self, from: data)
        let cards = saved.knownDevices
        if let card = cards.first(where: { $0.volumeUUID == cardUUID }) { return .choices(choices(of: card)) }
        guard let first = cards.first else { return .none }
        guard cards.count > 1 else { return .choices(choices(of: first)) }
        return .several(cards.map { card in
            let isOnlyOne = cards.count { $0.name == card.name } == 1
            return SavedCard(id: card.volumeUUID, title: title(of: card, withDate: !isOnlyOne), choices: choices(of: card))
        })
    }

    private static func choices(of card: SavedFile.Card) -> DeviceSyncSettings {
        DeviceSyncSettings(music: card.selection ?? SyncSelection(),
                           audiobooks: card.audiobooks ?? AudiobookSelection(),
                           podcasts: card.podcasts ?? PodcastSelection(),
                           photos: card.photos ?? PhotoSelection())
    }

    private static func title(of card: SavedFile.Card, withDate: Bool) -> String {
        let name = card.name.flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled"
        guard withDate, let date = card.addedDate else { return name }
        return "\(name) (set up \(date.formatted(date: .abbreviated, time: .omitted)))"
    }

    /// The firmware setup should have selected once the choices are in: one
    /// that holds every kind they switch on. Otherwise audiobooks, podcasts
    /// and photos would silently stop syncing on the maker's firmware, which
    /// setup starts on.
    ///
    /// - Parameters:
    ///   - choices: What was brought over.
    ///   - player: The player being set up.
    ///   - selected: The firmware selected now.
    /// - Returns: `selected` if it holds them all, or if only music is on.
    static func firmware(for choices: DeviceSyncSettings, on player: PlayerDefinition,
                         selected: FirmwareID?) -> FirmwareID? {
        let kinds = ContentKind.allCases.filter { $0 != .music && $0.choice(in: choices).isEnabled }
        func holdsAll(_ id: FirmwareID) -> Bool {
            guard let profile = player.profile(firmware: id) else { return false }
            return kinds.allSatisfy { $0.isSupported(by: profile) }
        }
        guard !kinds.isEmpty else { return selected }
        if let selected, holdsAll(selected) { return selected }
        return player.firmwares.map(\.id).first(where: holdsAll) ?? selected
    }
}

/// Notices a card set up by Q2 Sync (#388).
///
/// Q2 Sync kept its record in a folder of its own on the card. QueueSync
/// doesn't read it: such a card has no fingerprints for Verify Card, so it's
/// erased and synced fresh. Until then it's neither synced nor changed. Taken
/// for a new card, photos, playlists and converted songs would end up on it
/// twice.
///
/// It goes by the folder, not by who wrote the record in it, and for every
/// player: a Q2 may be set up as a custom player. With QueueSync's own folder
/// on the card too, that one counts and the old one is left alone.
/// `SyncManifest.load` checks it, so nothing that needs the record misses it.
enum Q2SyncCard {

    /// The hidden folder Q2 Sync kept its record in.
    static let folderName = ".q2sync"

    /// Throws if the card has Q2 Sync's folder and not QueueSync's. Only
    /// looks whether they're there, so it works before access is granted.
    ///
    /// - Throws: `ManifestError.setUpByQ2Sync`, or `.cannotRead` if macOS
    ///   can't say whether a folder, or the card, is there.
    static func check(cardRoot: URL, profile: DeviceProfile) throws {
        guard try !isFolder(profile.appStateFolderName, cardRoot: cardRoot, profile: profile) else { return }
        if try isFolder(folderName, cardRoot: cardRoot, profile: profile) {
            throw ManifestError.setUpByQ2Sync(drive: PlayerWording.drive(profile))
        }
        // On a card that's gone, nothing is there.
        guard try isFolder("", cardRoot: cardRoot, profile: profile) else {
            throw ManifestError.cannotRead(SyncManifest.path(for: profile), ErrorDetail.posix(ENOENT),
                                           drive: PlayerWording.drive(profile))
        }
    }

    private static func isFolder(_ name: String, cardRoot: URL, profile: DeviceProfile) throws -> Bool {
        var info = stat()
        guard stat(name.isEmpty ? cardRoot.path : cardRoot.appending(path: name).path, &info) == 0 else {
            let code = errno
            if code == ENOENT || code == ENOTDIR { return false }
            throw ManifestError.cannotRead(SyncManifest.path(for: profile), ErrorDetail.posix(code),
                                           drive: PlayerWording.drive(profile))
        }
        return info.st_mode & S_IFMT == S_IFDIR
    }
}
