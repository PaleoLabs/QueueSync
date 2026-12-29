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
    /// its chosen name, firmware, auto-sync and its answers, the hidden Sync
    /// Complete steps, album covers and the firmware update state.
    /// Selections, playlists, import settings and a firmware file waiting
    /// on this drive stay its own.
    mutating func takePlayerSettings(from other: KnownDevice) {
        customName = other.customName
        firmwareID = other.firmwareID
        autoSync = other.autoSync
        autoSyncAnswers = other.autoSyncAnswers
        hidesSyncSteps = other.hidesSyncSteps
        albumCovers = other.albumCovers
        extensions.firmwareUpdateCheck = other.extensions.firmwareUpdateCheck
    }

    /// What names this card's player while it's connected, whichever of
    /// its drives is showing: its player group, or (a player with one
    /// drive) its own volume UUID. The sidebar selects the player by this,
    /// so showing another drive doesn't leave the player's page.
    var playerKey: String {
        playerGroupID?.uuidString ?? volumeUUID
    }
}

/// One line under a player with more than one drive in the sidebar.
struct PlayerDriveLine: Identifiable, Equatable, Sendable {

    /// Where the drive is.
    enum State: Equatable, Sendable {
        /// The drive whose page is showing.
        case showing
        /// Connected too, but another drive is showing: click to show it.
        case connected(volumeName: String)
        /// Set up, but not mounted.
        case notConnected(savedName: String)
        /// Never set up (a card set up in a card reader, say, before the
        /// player's built-in memory was connected).
        case notSetUp
    }

    let drive: DriveDefinition
    let state: State
    /// The connected volume's UUID, for `.showing` and `.connected`.
    let volumeUUID: String?

    var id: DriveID { drive.id }

    /// The lines for the connected player, in the definition's drive
    /// order, or none for a player with one drive (it looks as before).
    ///
    /// - Parameters:
    ///   - showing: The drive whose page is showing.
    ///   - siblings: Its player's other saved drives (`DeviceStore.siblings`).
    ///   - connectedUUIDs: The volume UUIDs of the player's connected drives.
    ///   - storage: The player's storage facts.
    static func lines(showing: KnownDevice, siblings: [KnownDevice], connectedUUIDs: Set<String>,
                      storage: StorageFacts) -> [PlayerDriveLine] {
        guard storage.hasManyDrives else { return [] }
        let showingDrive = storage.drive(showing.driveID).id
        return storage.effectiveDrives.map { drive in
            if drive.id == showingDrive {
                return PlayerDriveLine(drive: drive, state: .showing, volumeUUID: showing.volumeUUID)
            }
            // Connected first: a drive set up twice (an old card, say) shows
            // the one that's here.
            let saved = siblings.filter { storage.drive($0.driveID).id == drive.id }
            if let here = saved.first(where: { connectedUUIDs.contains($0.volumeUUID) }) {
                return PlayerDriveLine(drive: drive, state: .connected(volumeName: here.volumeName),
                                       volumeUUID: here.volumeUUID)
            }
            if let away = saved.first {
                return PlayerDriveLine(drive: drive, state: .notConnected(savedName: away.volumeName), volumeUUID: nil)
            }
            return PlayerDriveLine(drive: drive, state: .notSetUp, volumeUUID: nil)
        }
    }
}
