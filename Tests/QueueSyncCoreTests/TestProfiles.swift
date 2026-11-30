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

/// The Q2 Pod profile's limits and blocks, for tests that call a planner
/// or helper directly.
enum TestQ2 {
    /// Longest name (`NameRules.maximumBytes`).
    static let nameBytes = DeviceProfile.q2Pod.nameRules.maximumBytes
    /// The album covers block.
    static let covers = DeviceProfile.q2Pod.albumCovers!
    /// The audiobooks block.
    static let books = DeviceProfile.q2Pod.audiobooks!
    /// The photos block.
    static let photos = DeviceProfile.q2Pod.photos!
    /// The estimated size of one photo copy.
    static let copyBytes = PhotoPlanner.estimatedCopyBytes(for: photos)
    /// The box photos are fitted to.
    static let photoBox = photos.outputSize
}
