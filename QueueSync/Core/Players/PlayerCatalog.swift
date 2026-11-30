//
//  PlayerCatalog.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The players QueueSync knows: the built-in ones, and (with the custom
//  player wizard, #12) the user's own from `players.json`. The app finds a
//  player's definition and profile here by ID, and asks which player a
//  drive's USB identity matches.
//

import Foundation

/// The players QueueSync knows, in the order the app lists them.
struct PlayerCatalog: Sendable {

    /// Every known player.
    let players: [PlayerDefinition]

    /// The players built into this version of QueueSync.
    static let builtIn = PlayerCatalog(players: BuiltInPlayers.all)

    /// The player with this ID, if known.
    func definition(_ id: PlayerID) -> PlayerDefinition? {
        players.first { $0.id == id }
    }

    /// The profile for a player running one of its firmwares, or `nil` if
    /// either isn't known (a card set up by a newer QueueSync, say).
    func profile(player: PlayerID, firmware: FirmwareID) -> DeviceProfile? {
        definition(player)?.profile(firmware: firmware)
    }

    /// The first player whose USB signatures match what a drive reports.
    func player(matching identity: DriveIdentity) -> PlayerDefinition? {
        players.first { $0.recognition.usbSignatures.contains { $0.matches(identity) } }
    }

    /// `true` if some known player reads a volume in this format, so the
    /// drive is worth offering (docs/PLAYERS.md §8).
    func anyPlayerReads(_ volume: VolumeInfo) -> Bool {
        players.contains { player in
            player.storage.fileSystems.contains { $0.matches(formatDescription: volume.formatDescription) }
        }
    }
}
