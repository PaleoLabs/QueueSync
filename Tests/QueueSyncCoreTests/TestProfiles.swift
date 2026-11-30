//
//  TestProfiles.swift
//  QueueSyncCoreTests
//
//  Shortcuts for the built-in Q2 profiles, for tests only. The app itself
//  has none: it always resolves a profile from a card's player and
//  firmware through the catalog.
//

import Foundation
@testable import QueueSyncCore

extension DeviceProfile {
    /// Shanling Q2 running Q2 Pod.
    static let q2Pod = PlayerCatalog.builtIn.profile(player: .shanlingQ2, firmware: .q2Pod)!
    /// Shanling Q2 running Shanling's stock firmware.
    static let stock = PlayerCatalog.builtIn.profile(player: .shanlingQ2, firmware: .q2Stock)!
}
