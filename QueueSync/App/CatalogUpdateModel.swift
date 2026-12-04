//
//  CatalogUpdateModel.swift
//  QueueSync › App
//
//  PURPOSE
//  Keeps the built-in player list current without a new QueueSync (the
//  fetchable catalog, #50, docs/PLAYERS.md §16.5):
//    • at launch, uses the last downloaded list if it still verifies;
//    • then checks for a newer one if the last check was over a day ago,
//      and once a day while the app runs, unless turned off in Settings.
//  A new list is applied at once: the connected player's profile is read
//  again from it (a sync already running keeps the one it started with).
//  Nothing is shown when a check fails: it's logged, and the last good
//  list stays.
//
//  HOW IT FITS
//  Owned by `AutoSyncController`. The download, signature and cache are
//  `CatalogDownloader` (Core); choosing the players is `CatalogSelection`;
//  `ActivePlayerCatalog.shared` holds them; `DeviceMonitor.refreshCatalog()`
//  rebuilds the app's catalog. App Settings shows the toggle and which list
//  is in use.
//
//  BUILDS
//  Only in builds that set CATALOG_UPDATE: the direct download.
//

import Foundation
import Observation
import os

#if CATALOG_UPDATE

/// Downloads and applies new player lists.
@MainActor
@Observable
final class CatalogUpdateModel {

    /// UserDefaults key: whether to check for a new list (on unless turned
    /// off in Settings).
    static let automaticKey = "updatePlayerListAutomatically"

    private static let logger = Logger(subsystem: "com.emediadesigns.QueueSync", category: "catalog")

    /// When the list in use was downloaded; `nil` while the list that came
    /// with QueueSync is in use.
    private(set) var downloadedListDate: Date?

    @ObservationIgnored private let downloader = CatalogDownloader()
    @ObservationIgnored private let devices: DeviceMonitor
    private let defaults = UserDefaults.standard

    init(devices: DeviceMonitor) {
        self.devices = devices
    }

    private var checksAutomatically: Bool {
        defaults.object(forKey: Self.automaticKey) as? Bool ?? true
    }

    /// Uses the last downloaded list, if it still verifies and is newer
    /// than the one that came with QueueSync. Quick: reads two small files.
    func applyCached() {
        apply(downloader.cached(), downloadedOn: downloader.state().lastUpdated)
    }

    /// Checks when due, then daily, for as long as the app runs.
    func startAutomaticChecks() {
        Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if self.checksAutomatically, self.downloader.isDue() {
                    await self.checkNow()
                }
                // Wake hourly to see whether a day has passed: a Mac that
                // slept through the check catches up soon after it wakes.
                try? await Task.sleep(for: .seconds(60 * 60))
            }
        }
    }

    /// Asks for a new list and applies it if there is one.
    private func checkNow() async {
        let downloader = downloader
        let outcome = await downloader.check()
        switch outcome {
        case .updated(let contents):
            apply(contents, downloadedOn: downloader.state().lastUpdated)
        case .notModified:
            Self.logger.notice("Player list: unchanged")
        case .failed(let failure):
            Self.logger.notice("Player list: not updated (\(String(describing: failure), privacy: .public))")
        }
    }

    /// Chooses the players with `contents` and rebuilds the app's catalog.
    private func apply(_ contents: BuiltInPlayerCatalog.Contents?, downloadedOn date: Date?) {
        let result = ActivePlayerCatalog.shared.apply(downloaded: contents)
        downloadedListDate = result.verdict == .downloadUsed ? date : nil
        for skipped in result.skipped {
            Self.logger.notice("Player list: entry \(skipped.id.rawValue, privacy: .public) not used (\(String(describing: skipped.reason), privacy: .public))")
        }
        if contents != nil {
            Self.logger.notice("Player list: version \(result.catalogVersion), \(String(describing: result.verdict), privacy: .public)")
        }
        devices.refreshCatalog()
    }
}

#endif
