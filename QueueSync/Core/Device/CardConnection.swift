//
//  CardConnection.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Tells whether a drive is connected THROUGH A PLAYER (a USB cable, the
//  player in storage mode) or some other way (a card reader, the Mac's SD
//  slot, a USB stick), from what the drive reports about itself.
//
//  HOW IT'S USED
//  • A drive whose USB identity matches a player's signature (in its
//    definition's `recognition`) pops up the setup sheet with that player
//    picked. Other drives are listed quietly in the sidebar with
//    "Set Up…", so a camera card or USB stick doesn't nag.
//  • Steps after a sync or firmware install differ: "unplug the player"
//    versus "put the card back in your player".
//  It is a HINT, never a safety check: a card is still recognised only by
//  its volume UUID, which the user confirmed once (see `DeviceStore`).
//  Players that share hardware can report the same identity, so the user
//  still confirms which player it is.
//

import Foundation

/// What a connected drive says about its hardware. Every field is optional:
/// macOS doesn't report all of them for every kind of drive.
struct DriveIdentity: Equatable, Sendable {
    /// USB vendor ID, e.g. 0x0525.
    var usbVendorID: Int?
    /// USB product ID, e.g. 0xa4a5.
    var usbProductID: Int?
    /// USB manufacturer string, e.g. "ingenic".
    var usbManufacturer: String?
    /// USB product string, e.g. "composite-storage".
    var usbProduct: String?
    /// The disk's vendor (from the storage protocol), e.g. "Linux".
    var diskVendor: String?
    /// The disk's model, e.g. "File-Stor Gadget".
    var diskModel: String?
    /// How the disk is attached, e.g. "USB", "Secure Digital".
    var busProtocol: String?
    /// Where the USB device sits on the Mac's USB bus. Two drives with the
    /// same location ID hang off the same USB device: a player's built-in
    /// memory and its card (docs/PLAYERS.md §7.1).
    var usbLocationID: Int?
    /// The USB device's serial number, if it reports one.
    var usbSerialNumber: String?
}

/// How a card is connected to the Mac.
enum CardConnection: Hashable, Sendable {
    /// Through the player itself, by USB cable: its USB identity matched
    /// this player's signature.
    case player(PlayerID)
    /// Through a player by USB cable, but several players report this
    /// identity (players on the same chip can), so none is assumed.
    case lookalikePlayers([PlayerID])
    /// Some other way: a card reader, the Mac's SD slot, a USB drive.
    case otherDrive
    /// The drive's details couldn't be read.
    case unknown

    /// Decides from what the drive reports.
    ///
    /// - Parameters:
    ///   - identity: What macOS reported, or `nil` if nothing.
    ///   - catalog: The players whose USB signatures are checked.
    /// - Returns: The connection.
    static func classify(_ identity: DriveIdentity?, catalog: PlayerCatalog) -> CardConnection {
        guard let identity else { return .unknown }
        let matches = catalog.players(matching: identity).map(\.id)
        if matches.count == 1 { return .player(matches[0]) }
        if matches.count > 1 { return .lookalikePlayers(matches) }
        let knowsAnything = [identity.usbManufacturer, identity.diskVendor, identity.diskModel, identity.busProtocol]
            .contains { $0 != nil } || identity.usbVendorID != nil
        return knowsAnything ? .otherDrive : .unknown
    }

    /// The player whose signature matched, if exactly one did.
    var matchedPlayer: PlayerID? {
        if case .player(let id) = self { return id }
        return nil
    }

    /// Every player whose signature matched: none, one, or several
    /// lookalikes.
    var matchedPlayers: [PlayerID] {
        switch self {
        case .player(let id): return [id]
        case .lookalikePlayers(let ids): return ids
        case .otherDrive, .unknown: return []
        }
    }

    /// `true` if connected through a player by USB.
    var isThroughPlayer: Bool { !matchedPlayers.isEmpty }

    /// For the log.
    var logName: String {
        switch self {
        case .player(let id): return "player \(id)"
        case .lookalikePlayers(let ids): return "lookalike players \(ids.map(\.rawValue).joined(separator: ", "))"
        case .otherDrive: return "otherDrive"
        case .unknown: return "unknown"
        }
    }

    /// Short text for the UI, e.g. in the device header.
    var label: String {
        switch self {
        case .player, .lookalikePlayers: return "Connected by USB"
        case .otherDrive: return "In a card reader"
        case .unknown: return "Connected"
        }
    }

    /// The first step of "now go to your player" instructions.
    ///
    /// - Parameter playerName: The player's short name, e.g. "Q2".
    func ejectStep(playerName: String) -> String {
        switch self {
        case .otherDrive: return "Eject the card and put it back in your \(playerName)."
        case .player, .lookalikePlayers, .unknown: return "Eject, then unplug the \(playerName) from your Mac."
        }
    }

    /// The warning shown while a sync runs.
    ///
    /// - Parameter playerName: The player's short name, e.g. "Q2".
    func syncingWarning(playerName: String) -> String {
        switch self {
        case .otherDrive: return "Don't remove the card while syncing."
        case .player, .lookalikePlayers, .unknown: return "Don't disconnect the \(playerName) while syncing."
        }
    }

    /// What you can do once the card has been ejected.
    ///
    /// - Parameter playerName: The player's short name, e.g. "Q2".
    func ejectedMessage(playerName: String) -> String {
        switch self {
        case .otherDrive: return "You can take the card out now."
        case .player, .lookalikePlayers, .unknown: return "You can unplug your \(playerName) now."
        }
    }

    /// The connection as the app's text says it for a drive. A drive that
    /// isn't a card (an iPod's disk in Apple's disk mode) isn't in a card
    /// reader, so it's worded as a plain connection: "Connected", "Eject,
    /// then unplug". A drive QueueSync couldn't identify, set up for a
    /// player that only syncs through a card reader, is a card in one.
    /// Only the words change; recognition still uses `self`.
    ///
    /// - Parameter profile: The drive's profile (`PlayerWording.isCard`).
    func worded(for profile: DeviceProfile?) -> CardConnection {
        if self == .otherDrive && !PlayerWording.isCard(profile) { return .unknown }
        if self == .unknown && profile?.cardReaderOnly == true { return .otherDrive }
        return self
    }

    /// `true` if the setup sheet should pop up for a new drive on this
    /// connection. Unknown drives still ask, as before.
    var promptsForSetUp: Bool { self != .otherDrive }
}
