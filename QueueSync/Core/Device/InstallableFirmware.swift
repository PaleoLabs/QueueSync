//
//  InstallableFirmware.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  A firmware QueueSync can put on a player's card: a built-in firmware
//  with the firmware install extension and a `firmwareSource`
//  (docs/PLAYERS.md §5.5, §5.6). The firmware install and update-check
//  code works on these, for whichever player is connected, instead of
//  naming one player's firmwares.
//

import Foundation

/// A built-in firmware that QueueSync can install, with where it comes
/// from.
struct InstallableFirmware: Hashable, Sendable, Identifiable {
    /// The player it runs on.
    let playerID: PlayerID
    /// Its definition.
    let firmware: FirmwareDefinition
    /// Where it comes from and how its file is recognised.
    let source: FirmwareSource

    var id: FirmwareID { firmware.id }

    /// Name shown in the UI, e.g. "Q2 Pod".
    var name: String { firmware.name }

    /// The player's definition (built in: a source is built-in only).
    var player: PlayerDefinition? { ActivePlayerCatalog.shared.player(playerID) }

    /// The player's short name, e.g. "Q2".
    var playerShortName: String { player?.identity.shortName ?? PlayerWording.anyPlayer }

    /// The profile of the player running this firmware.
    var profile: DeviceProfile? { player?.profile(firmware: id) }

    /// e.g. "Q2 Pod 1.8.9" or "Shanling (stock) V1.36".
    func displayName(version: String) -> String {
        "\(name) \(source.versionPrefix)\(version)"
    }

    /// `nil` unless the firmware has the firmware install extension and a
    /// source, on a built-in player.
    init?(player: PlayerDefinition, firmware: FirmwareDefinition) {
        guard player.origin != .custom, firmware.extensions.contains(.firmwareInstall),
              let source = firmware.firmwareSource else { return nil }
        playerID = player.id
        self.firmware = firmware
        self.source = source
    }

    /// The firmware a profile runs, if QueueSync can install it.
    init?(profile: DeviceProfile) {
        self.init(playerID: profile.playerID, firmwareID: profile.firmwareID)
    }

    /// A built-in player's firmware, if QueueSync can install it.
    init?(playerID: PlayerID, firmwareID: FirmwareID) {
        guard let player = ActivePlayerCatalog.shared.player(playerID),
              let firmware = player.firmware(firmwareID) else { return nil }
        self.init(player: player, firmware: firmware)
    }

    /// Every firmware QueueSync can install on a built-in player, in the
    /// definition's order; empty for other players.
    static func all(for playerID: PlayerID) -> [InstallableFirmware] {
        guard let player = ActivePlayerCatalog.shared.player(playerID) else { return [] }
        return player.firmwares.compactMap { InstallableFirmware(player: player, firmware: $0) }
    }

    /// The player's stock firmware, if QueueSync can install it.
    static func stock(for playerID: PlayerID) -> InstallableFirmware? {
        all(for: playerID).first { $0.source.isStock }
    }

    /// Every installable firmware whose releases are checked for update
    /// notices: one with a release feed and the `firmwareUpdateCheck`
    /// extension, across `players`, in their order. A feed alone only
    /// downloads the latest release when switching to the firmware (Sonix,
    /// which updates itself).
    static func withUpdateNotices(in players: [PlayerDefinition]) -> [InstallableFirmware] {
        players.flatMap { player in
            player.firmwares.compactMap { InstallableFirmware(player: player, firmware: $0) }
        }.filter { $0.source.updateCheck != nil && $0.firmware.extensions.contains(.firmwareUpdateCheck) }
    }

    /// `withUpdateNotices(in:)` across the built-in players.
    static var withUpdateNotices: [InstallableFirmware] {
        withUpdateNotices(in: ActivePlayerCatalog.shared.players)
    }

    /// The firmwares update notices watch (#84): those in
    /// `withUpdateNotices(in:)` that at least one saved card runs, so a
    /// firmware nobody uses is never asked about.
    ///
    /// - Parameters:
    ///   - cards: The saved cards, with the player and firmware each runs.
    ///   - players: The players to look in.
    /// - Returns: The watched firmwares, in the players' order, once each.
    static func watched(by cards: [KnownDevice], in players: [PlayerDefinition]) -> [InstallableFirmware] {
        let running = Set(cards.map { UpdateKey(playerID: $0.playerID, firmwareID: $0.firmwareID) })
        return withUpdateNotices(in: players).filter { running.contains($0.updateKey) }
    }

    /// `watched(by:in:)` across the built-in players.
    static func watched(by cards: [KnownDevice]) -> [InstallableFirmware] {
        watched(by: cards, in: ActivePlayerCatalog.shared.players)
    }

    /// What a firmware's saved release and announcement are kept under:
    /// its player and firmware, as firmware IDs alone repeat across
    /// players.
    struct UpdateKey: Hashable, Sendable, Codable, CustomStringConvertible {
        let playerID: PlayerID
        let firmwareID: FirmwareID
        /// e.g. "shanling.q2/q2pod": the key in the saved dictionaries.
        var description: String { "\(playerID)/\(firmwareID)" }
    }

    /// This firmware's key for saved update-check state.
    var updateKey: UpdateKey { UpdateKey(playerID: playerID, firmwareID: id) }
}
