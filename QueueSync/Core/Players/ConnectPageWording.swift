//
//  ConnectPageWording.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The words on the "Connect Your Player" page and its sidebar row while no
//  player is connected. They follow the player models set up on this Mac
//  (two cards of one player count once), not the "Your player:" menu, which
//  only picks the connect steps shown. With many players the line under the
//  title gives a count instead of a long list of names.
//
//  HOW IT FITS
//  `ConnectPlayerView` and `RootView`'s sidebar read it, with
//  `DeviceMonitor.setUpPlayers` and the menu's choice.
//

import Foundation

/// The title, sidebar row and line under the title of the Connect page.
struct ConnectPageWording: Equatable, Sendable {

    /// The page's title.
    let title: String
    /// The line under the title.
    let subtitle: String
    /// The sidebar's Devices row.
    let sidebarTitle: String

    /// - Parameters:
    ///   - setUpPlayers: The player models with a card set up on this Mac,
    ///     in catalog order, each once.
    ///   - hasSetUpBefore: `true` if any card has been set up, even one for a
    ///     player this version doesn't know.
    ///   - chosen: The player picked in the "Your player:" menu, if any. Used
    ///     only before anything is set up.
    init(setUpPlayers: [PlayerDefinition], hasSetUpBefore: Bool, chosen: PlayerDefinition?) {
        let names = setUpPlayers.map(\.identity.shortName)
        guard hasSetUpBefore else {
            title = "Welcome to QueueSync"
            subtitle = chosen.map { "Let's connect your \($0.identity.fullName)." } ?? "Which player do you have?"
            sidebarTitle = "Connect Your \(chosen?.identity.shortName ?? "Player")"
            return
        }
        switch names.count {
        case 0:
            title = "Connect Your Player"
            subtitle = "Your player isn't connected right now."
        case 1:
            title = "Connect Your \(names[0])"
            subtitle = "Your \(names[0]) isn't connected right now."
        case 2:
            title = "Connect Your Player"
            subtitle = "Your \(names[0]) and \(names[1]) aren't connected right now."
        default:
            title = "Connect Your Player"
            subtitle = "None of your \(names.count) players are connected right now."
        }
        sidebarTitle = title
    }
}

extension PlayerCatalog {

    /// The catalog split for the "Your player:" menus: the players with a
    /// card set up come first, then every other player, each in catalog order.
    /// A retired player is left out of the others, but stays in yours while
    /// a card is set up with it (docs/PLAYERS.md §16.2).
    func splitForMenu(setUp: Set<PlayerID>) -> (yours: [PlayerDefinition], others: [PlayerDefinition]) {
        (players.filter { setUp.contains($0.id) }, players.filter { !setUp.contains($0.id) && !$0.retired })
    }

    /// The player the setup window starts on for a new drive whose USB
    /// identity matched `matched`: that player, unless it's retired and no
    /// card is set up with it, since the menu doesn't list it then.
    func preselection(matched: PlayerID?, setUp: Set<PlayerID>) -> PlayerID? {
        guard let matched, let player = definition(matched) else { return nil }
        return !player.retired || setUp.contains(matched) ? matched : nil
    }

    /// The firmware the setup window starts on for `player`, when the
    /// drive's USB identity proves which one runs (#181): a matching
    /// signature names it (Rockbox's "Rockbox.org"). `nil` when nothing
    /// proves it (no identity, or a signature without a firmware, as on
    /// the HiBy R1), so the user still chooses.
    func provenFirmware(of player: PlayerID, identity: DriveIdentity?) -> FirmwareID? {
        guard let identity, let definition = definition(player) else { return nil }
        let proven = Set(definition.recognition.usbSignatures.filter { $0.matches(identity) }.map(\.firmware))
        // Two matching signatures that disagree prove nothing.
        guard proven.count == 1, let firmware = proven.first ?? nil,
              definition.firmware(firmware) != nil else { return nil }
        return firmware
    }

    /// Why a set-up drive can't sync now, or `nil` if it can (#182): its
    /// player has an "other firmware" note, the drive was set up on a
    /// firmware one of the player's USB signatures names (Rockbox), and the
    /// drive is connected by USB without that proof (an iPod in Apple's
    /// disk mode or on Apple's firmware). A card is never held (it may be
    /// in a card reader), nor a drive whose details couldn't be read.
    ///
    /// - Parameters:
    ///   - player: The drive's player.
    ///   - firmware: The firmware the drive was set up on.
    ///   - isCard: `true` if the drive is a card (`PlayerWording.isCard`).
    ///   - connection: How the drive is connected.
    ///   - identity: What the drive reported over USB.
    /// - Returns: The notice for the device page.
    func otherFirmwareNotice(player: PlayerID, firmware: FirmwareID, isCard: Bool,
                             connection: CardConnection, identity: DriveIdentity?) -> OtherFirmwareNotice? {
        guard !isCard, connection != .unknown, let definition = definition(player),
              let note = definition.recognition.otherFirmwareNote,
              definition.recognition.usbSignatures.contains(where: { $0.firmware == firmware }),
              let firmwareName = definition.firmware(firmware)?.name,
              provenFirmware(of: player, identity: identity) != firmware else { return nil }
        return OtherFirmwareNotice(problem: "This \(definition.identity.shortName) isn't running \(firmwareName) right now.",
                                   note: note)
    }
}

/// The device page's notice for a player started in another firmware
/// (#182): syncing waits until it runs the one it was set up on.
struct OtherFirmwareNotice: Equatable, Sendable {
    /// "This iPod isn't running Rockbox right now."
    var problem: String
    /// The player's own note: which firmware it's probably on, and what to do.
    var note: String
}
