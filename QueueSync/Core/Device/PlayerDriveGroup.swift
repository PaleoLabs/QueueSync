//
//  PlayerDriveGroup.swift
//  QueueSync
//
//  A player's drives together (docs/PLAYERS.md §7.1, step 3): which
//  saved cards are one player's drives, the settings they share, and the
//  sidebar lines under the player.
//

import Foundation

extension KnownDevice {

    /// `true` if `other` is another saved drive of this card's player: the
    /// same player group (and player), and not this card.
    func isSiblingDrive(of other: KnownDevice) -> Bool {
        guard let group = playerGroupID else { return false }
        return other.playerGroupID == group && other.playerID == playerID && other.volumeUUID != volumeUUID
    }

    /// Copies the settings that belong to the player rather than one drive:
    /// firmware, auto-sync, album covers and the firmware update state.
    /// Selections, playlists, import settings and a firmware file waiting
    /// on this drive stay its own.
    mutating func takePlayerSettings(from other: KnownDevice) {
        firmwareID = other.firmwareID
        autoSync = other.autoSync
        albumCovers = other.albumCovers
        extensions.firmwareUpdateCheck = other.extensions.firmwareUpdateCheck
    }
}

/// One line under a player with more than one drive in the sidebar.
struct PlayerDriveLine: Identifiable, Equatable, Sendable {

    /// Where the drive is.
    enum State: Equatable, Sendable {
        /// The drive whose page is showing.
        case connected
        /// Mounted and set up, but another drive is showing: click to switch.
        case mounted(volumeName: String)
        /// Set up, but not mounted.
        case notConnected(savedName: String)
        /// Never set up (a card set up in a card reader, say, before the
        /// player's built-in memory was connected).
        case notSetUp
    }

    let drive: DriveDefinition
    let state: State
    /// The mounted volume's UUID, for `.connected` and `.mounted`.
    let volumeUUID: String?

    var id: DriveID { drive.id }

    /// The lines for the connected card's player, in the definition's drive
    /// order, or none for a player with one drive (it looks as before).
    ///
    /// - Parameters:
    ///   - connected: The connected card.
    ///   - siblings: Its player's other saved drives (`DeviceStore.siblings`).
    ///   - mountedUUIDs: The volume UUIDs mounted now.
    ///   - storage: The player's storage facts.
    static func lines(connected: KnownDevice, siblings: [KnownDevice], mountedUUIDs: Set<String>,
                      storage: StorageFacts) -> [PlayerDriveLine] {
        guard storage.hasManyDrives else { return [] }
        let connectedDrive = storage.drive(connected.driveID).id
        return storage.effectiveDrives.map { drive in
            if drive.id == connectedDrive {
                return PlayerDriveLine(drive: drive, state: .connected, volumeUUID: connected.volumeUUID)
            }
            // Mounted first: a drive set up twice (an old card, say) shows
            // the one that's here.
            let saved = siblings.filter { storage.drive($0.driveID).id == drive.id }
            if let here = saved.first(where: { mountedUUIDs.contains($0.volumeUUID) }) {
                return PlayerDriveLine(drive: drive, state: .mounted(volumeName: here.name),
                                       volumeUUID: here.volumeUUID)
            }
            if let away = saved.first {
                return PlayerDriveLine(drive: drive, state: .notConnected(savedName: away.name), volumeUUID: nil)
            }
            return PlayerDriveLine(drive: drive, state: .notSetUp, volumeUUID: nil)
        }
    }
}
