//
//  Q2SyncChoices.swift
//  QueueSync › Core › Device
//
//  PURPOSE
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

    /// Reads the choices saved for one card.
    ///
    /// - Parameters:
    ///   - cardUUID: The card's volume UUID.
    ///   - folder: Q2 Sync's settings folder, already accessible.
    /// - Returns: The choices, or `nil` if Q2 Sync doesn't know the card.
    /// - Throws: If the file can't be read or isn't in the expected shape.
    static func read(cardUUID: String, in folder: URL = Q2SyncChoices.folder) throws -> DeviceSyncSettings? {
        let data = try Data(contentsOf: folder.appending(path: fileName))
        let saved = try JSONDecoder().decode(SavedFile.self, from: data)
        guard let card = saved.knownDevices.first(where: { $0.volumeUUID == cardUUID }) else { return nil }
        return DeviceSyncSettings(music: card.selection ?? SyncSelection(),
                                  audiobooks: card.audiobooks ?? AudiobookSelection(),
                                  podcasts: card.podcasts ?? PodcastSelection(),
                                  photos: card.photos ?? PhotoSelection())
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
