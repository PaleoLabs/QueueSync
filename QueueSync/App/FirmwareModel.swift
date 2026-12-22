//
//  FirmwareModel.swift
//  QueueSync › App
//
//  PURPOSE
//  Holds the firmware update check for the UI: whether the automatic check
//  is on (one switch for every player), the latest release found for each
//  watched firmware, when it last checked, and any error. Watched: every
//  firmware with a release feed and the update-check extension that at
//  least one saved player runs (`InstallableFirmware.watched`, #84), e.g.
//  Q2 Pod. Stock firmware isn't checked: it has no stable source to ask
//  (see `FirmwareSources`), so the General tab links to the maker's page.
//
//  HOW IT FITS
//  Owned by `AutoSyncController`, which supplies the saved players, checks
//  (at most once a day, or sooner for a firmware never checked) when such
//  a player connects, and posts a notification naming it for a new
//  release. Each player's General tab shows its firmware's details and a
//  "Check Now" button; Player › Check for Firmware Updates checks them
//  all. The request lives in Core (`FirmwareUpdateChecker`).
//
//  It only reads release information; `FirmwareInstaller` downloads
//  firmware, and only when you ask.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (every build does; the switch
//  is there so firmware installs can be turned off).
//

import Foundation
import Observation

#if FIRMWARE_INSTALL

/// UI state for firmware update checks.
@MainActor
@Observable
final class FirmwareModel {

    /// UserDefaults keys.
    static let enabledKey = "checkFirmwareUpdates"
    private static let latestKey = "latestFirmwareReleases"
    private static let lastCheckedKey = "lastFirmwareCheck"
    private static let notifiedKey = "notifiedFirmwareReleases"
    /// Left by earlier versions, which checked one firmware (or read
    /// Shanling's page); removed on launch.
    private static let oldKeys = ["latestFirmwareRelease", "notifiedFirmwareRelease", "latestStockFirmwareVersion"]

    /// How often automatic checks may run.
    static let checkInterval: TimeInterval = 24 * 60 * 60

    /// The latest release found for each watched firmware, by
    /// `InstallableFirmware.updateKey` (kept between launches).
    private(set) var latestReleases: [String: FirmwareRelease] = [:]

    /// When the last successful check happened.
    private(set) var lastChecked: Date?

    /// `true` while a check is running.
    private(set) var isChecking = false

    /// The last check's error, if it failed (for any firmware).
    private(set) var errorMessage: String?

    /// `true` once Check for Firmware Updates was chosen from the menu, so
    /// the result shows even with automatic checking off.
    private(set) var wasCheckedOnRequest = false

    /// The firmwares to check: set by `AutoSyncController` to those its
    /// saved players run.
    var watchedFirmwares: @MainActor () -> [InstallableFirmware] = { [] }

    private let defaults = UserDefaults.standard

    /// Whether checking is turned on (off until the user turns it on).
    var isEnabled: Bool { defaults.bool(forKey: Self.enabledKey) }

    init() {
        if let data = defaults.data(forKey: Self.latestKey),
           let saved = try? JSONDecoder().decode([String: FirmwareRelease].self, from: data) {
            latestReleases = saved
        }
        lastChecked = defaults.object(forKey: Self.lastCheckedKey) as? Date
        Self.oldKeys.forEach(defaults.removeObject(forKey:))
    }

    /// Checks if checking is on and the last check was over a day ago, or
    /// a watched firmware (a newly added player's) was never checked.
    func checkIfDue() async {
        guard isEnabled else { return }
        let neverChecked = watchedFirmwares().contains { latestReleases[$0.updateKey.description] == nil }
        if !neverChecked, let lastChecked, Date.now.timeIntervalSince(lastChecked) < Self.checkInterval { return }
        await checkNow()
    }

    /// Player › Check for Firmware Updates: checks right away, and shows
    /// the result even with automatic checking off.
    func checkOnRequest() async {
        wasCheckedOnRequest = true
        await checkNow()
    }

    /// Checks every watched firmware's release feed right away. One that
    /// fails doesn't stop the others; the error names it.
    func checkNow() async {
        guard !isChecking else { return }
        let firmwares = watchedFirmwares().filter { $0.source.updateCheck != nil }
        guard !firmwares.isEmpty else { return }
        isChecking = true
        defer { isChecking = false }
        var failures: [String] = []
        for firmware in firmwares {
            guard let check = firmware.source.updateCheck else { continue }
            do {
                latestReleases[firmware.updateKey.description] = try await FirmwareUpdateChecker.fetchLatest(check)
            } catch {
                failures.append(firmwares.count > 1 ? "\(firmware.name): \(error.localizedDescription)"
                                                    : error.localizedDescription)
            }
        }
        if failures.count < firmwares.count {
            lastChecked = .now
            defaults.set(try? JSONEncoder().encode(latestReleases), forKey: Self.latestKey)
            defaults.set(lastChecked, forKey: Self.lastCheckedKey)
        }
        errorMessage = failures.isEmpty ? nil : "Couldn't check for updates: \(failures.joined(separator: "; "))"
    }

    /// The latest release found for the firmware a player runs, or `nil`
    /// if it hasn't been checked or has no update check.
    ///
    /// - Parameter profile: The player and firmware.
    func latest(for profile: DeviceProfile) -> FirmwareRelease? {
        guard profile.extensions.contains(.firmwareUpdateCheck),
              let firmware = InstallableFirmware(profile: profile) else { return nil }
        return latestReleases[firmware.updateKey.description]
    }

    /// The status for a device, or `nil` if its firmware hasn't been
    /// checked yet or has no update check.
    ///
    /// - Parameters:
    ///   - device: The card, with its installed version and dismissed release.
    ///   - profile: The card's player and firmware.
    func status(for device: KnownDevice, profile: DeviceProfile) -> FirmwareUpdateStatus? {
        guard let latest = latest(for: profile) else { return nil }
        let onCard = device.pendingFirmwareInstall.flatMap {
            $0.image.playerID == profile.playerID && $0.image.firmwareID == profile.firmwareID ? $0.image.version : nil
        }
        return FirmwareUpdateChecker.status(latest: latest, installed: device.installedFirmwareVersion,
                                            dismissedTag: device.dismissedFirmwareRelease, onCard: onCard)
    }

    /// `true` the first time a firmware's release is worth a notification,
    /// so each release is announced only once.
    ///
    /// - Parameters:
    ///   - release: The release.
    ///   - profile: The player and firmware it's for.
    func shouldAnnounce(_ release: FirmwareRelease, for profile: DeviceProfile) -> Bool {
        guard let firmware = InstallableFirmware(profile: profile) else { return false }
        let key = firmware.updateKey.description
        var notified = defaults.dictionary(forKey: Self.notifiedKey) as? [String: String] ?? [:]
        guard notified[key] != release.tag else { return false }
        notified[key] = release.tag
        defaults.set(notified, forKey: Self.notifiedKey)
        return true
    }
}

#endif
