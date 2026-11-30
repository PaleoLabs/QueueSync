//
//  FirmwareKind.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  The Q2's two firmware FILES, as the firmware install and update-check
//  extensions see them (docs/PLAYERS.md §5.5). Which firmware a card's
//  player runs is a `FirmwareID` in the player definition; this enum is
//  only for code that reads, downloads or installs a Q2 firmware image.
//

import Foundation

/// A Q2 firmware image: which firmware a file or download is.
enum FirmwareKind: String, Codable, Sendable, CaseIterable, Identifiable {
    /// DiamondBond's "Q2 Pod" custom firmware.
    case q2Pod
    /// Shanling's own firmware.
    case stock

    var id: String { rawValue }

    /// Name shown in the UI.
    var displayName: String {
        switch self {
        case .q2Pod: return "Q2 Pod"
        case .stock: return "Shanling (stock)"
        }
    }

    /// The firmware in the Q2's definition this image installs.
    var firmwareID: FirmwareID {
        switch self {
        case .q2Pod: return .q2Pod
        case .stock: return .q2Stock
        }
    }

    /// The image kind a profile's firmware installs from, or `nil` unless
    /// the profile is the Q2 on a firmware with the firmware install
    /// extension. (A firmware ID alone isn't enough: another player's
    /// "stock" isn't the Q2's.)
    init?(profile: DeviceProfile) {
        guard profile.playerID == .shanlingQ2, profile.extensions.contains(.firmwareInstall),
              let kind = Self.allCases.first(where: { $0.firmwareID == profile.firmwareID }) else { return nil }
        self = kind
    }

    /// The profile of the Q2 running this firmware.
    var profile: DeviceProfile? {
        BuiltInPlayers.shanlingQ2.profile(firmware: firmwareID)
    }
}
