//
//  PlayerCatalog.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The players QueueSync knows: the built-in ones, then the user's own from
//  `players.json` (CustomPlayerStore). The app finds a player's definition
//  and profile here by ID, and asks which player a drive's USB identity
//  matches.
//

import Foundation

/// The players QueueSync knows, in the order the app lists them.
struct PlayerCatalog: Sendable {

    /// Every known player.
    let players: [PlayerDefinition]

    /// The players bundled with this version of QueueSync (not a
    /// downloaded catalog): for tests.
    static let builtIn = PlayerCatalog(players: BuiltInPlayers.all)

    /// The built-in players in use (`ActivePlayerCatalog`: the bundled
    /// catalog, or a downloaded one applied), then `extra` (the Debug-only players, which
    /// only the app passes), then `custom` in its order. A custom player is
    /// left out if it isn't marked custom, the checker finds a problem in
    /// it, or its ID is already taken: a hand-edited `players.json` can't
    /// replace a built-in player or bring in an unsafe one.
    static func withCustom(_ custom: [PlayerDefinition], extra: [PlayerDefinition] = [],
                           builtIn: [PlayerDefinition] = ActivePlayerCatalog.shared.players) -> PlayerCatalog {
        var players = builtIn + extra
        for player in custom where player.origin == .custom
            && PlayerDefinitionChecker.problems(in: player).isEmpty
            && !players.contains(where: { $0.id == player.id }) {
            players.append(player)
        }
        return PlayerCatalog(players: players)
    }

    /// The user's own players, in the order they were made.
    var customPlayers: [PlayerDefinition] { players.filter { $0.origin == .custom } }

    /// The player with this ID, if known.
    func definition(_ id: PlayerID) -> PlayerDefinition? {
        players.first { $0.id == id }
    }

    /// The profile for a player running one of its firmwares, on one of
    /// its drives (`nil`: its Card drive), or `nil` if the player or
    /// firmware isn't known (a card set up by a newer QueueSync, say).
    func profile(player: PlayerID, firmware: FirmwareID, drive: DriveID? = nil) -> DeviceProfile? {
        definition(player)?.profile(firmware: firmware, drive: drive)
    }

    /// Every player whose USB signatures match what a drive reports, in
    /// catalog order. Players on the same chip can report the same identity,
    /// so there can be more than one. The first of these that has a match
    /// wins: a model's own definition; a catch-all player (`isFallback`, the
    /// generic Rockbox player); a retired model; a retired catch-all. So a
    /// retired player (docs/PLAYERS.md §16.2) is still recognised for the
    /// cards set up with it, but never beats a current one.
    func players(matching identity: DriveIdentity) -> [PlayerDefinition] {
        let matched = players.filter { $0.recognition.usbSignatures.contains { $0.matches(identity) } }
        let tiers: [(PlayerDefinition) -> Bool] = [
            { !$0.retired && !$0.recognition.isFallback },
            { !$0.retired && $0.recognition.isFallback },
            { $0.retired && !$0.recognition.isFallback },
            { $0.retired && $0.recognition.isFallback },
        ]
        return tiers.lazy.map { matched.filter($0) }.first { !$0.isEmpty } ?? []
    }

    /// `true` if some known player reads a volume in this format, so the
    /// drive is worth offering (docs/PLAYERS.md §8).
    func anyPlayerReads(_ volume: VolumeInfo) -> Bool {
        players.contains { player in
            player.storage.fileSystemsOnAnyDrive.contains { $0.matches(formatDescription: volume.formatDescription) }
        }
    }

    /// `true` if a drive is worth offering for setup: some player reads its
    /// format, or it's removable media formatted NTFS, most likely a card
    /// formatted on a Windows PC. That one is offered only to say why it
    /// can't be used (`DeviceProfile.formatProblem(with:)`, #110); an NTFS
    /// external disk (ejectable, not removable media) is still left alone.
    func isWorthOffering(_ volume: VolumeInfo) -> Bool {
        anyPlayerReads(volume) || (volume.isNTFS && volume.isRemovable)
    }
}
