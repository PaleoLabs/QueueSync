//
//  ActivePlayerCatalog.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The built-in players the app uses right now: the bundled catalog, or
//  the bundled catalog with a downloaded one applied (CatalogSelection,
//  docs/PLAYERS.md §16.4). Starts as the bundled catalog; the catalog
//  download (#50, step 4) applies a verified download here.
//
//  HOW IT FITS
//  `PlayerCatalog.withCustom`, `InstallableFirmware` and `FirmwareWording`
//  read `ActivePlayerCatalog.shared.players`. `BuiltInPlayers.all` stays
//  the bundled list: the README's table, the Help pages, the ID look-ups
//  and the tests read it. After applying, the app rebuilds its catalog
//  (`DeviceMonitor.refreshCatalog()`).
//

import Foundation
import Synchronization

/// The built-in players in use. Safe to read from any thread.
final class ActivePlayerCatalog: Sendable {

    /// The app's one active catalog.
    static let shared = ActivePlayerCatalog(bundled: BuiltInPlayers.bundled)

    private let bundled: BuiltInPlayerCatalog.Contents
    private let state: Mutex<CatalogSelection.Result>

    init(bundled: BuiltInPlayerCatalog.Contents) {
        self.bundled = bundled
        state = Mutex(CatalogSelection.bundledOnly(bundled))
    }

    /// How the players in use were chosen.
    var current: CatalogSelection.Result { state.withLock { $0 } }

    /// The built-in players in use, in the order the app lists them.
    var players: [PlayerDefinition] { current.players }

    /// The built-in player in use with this ID, if any.
    func player(_ id: PlayerID) -> PlayerDefinition? {
        players.first { $0.id == id }
    }

    /// Chooses the players again with `downloaded` (signature already
    /// verified; `nil` for the bundled catalog alone), and uses them.
    ///
    /// - Parameter appVersion: This app's version; by default the running
    ///   app's.
    /// - Returns: How they were chosen.
    @discardableResult
    func apply(downloaded: BuiltInPlayerCatalog.Contents?,
               appVersion: String = ActivePlayerCatalog.runningAppVersion) -> CatalogSelection.Result {
        let result = CatalogSelection.choose(bundled: bundled, downloaded: downloaded, appVersion: appVersion)
        state.withLock { $0 = result }
        return result
    }

    /// The running app's version (MARKETING_VERSION), e.g. "0.5"; empty
    /// under `swift test`, where no entry with a minimum version is used.
    static var runningAppVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}
