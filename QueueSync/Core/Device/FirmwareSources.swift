//
//  FirmwareSources.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Where each firmware comes from.
//
//  THE SOURCES (facts in each firmware's `firmwareSource`, BuiltInPlayers.json)
//  • Q2 Pod (checked 2026-11-21): the latest GitHub release's `update.tar`,
//    with GitHub's own SHA-256 of it (see `FirmwareRelease`). The download
//    must match. GitHub's releases API is stable, so QueueSync downloads it.
//  • Shanling stock: Shanling's Q2 download page
//    (https://en.shanling.com/download/150) links a zip with one
//    `update.tar` inside. QueueSync does NOT read that page or download from
//    it: the page and its download host can change at any time. You
//    download the zip yourself and choose it; `FirmwareImage.inspect` and
//    the zip's CRC-32 check it, and `SavedStockFirmware` keeps a copy so
//    going back to stock doesn't depend on the page.
//
//  Q2 Pod's README describes going back to stock the same way: install
//  Shanling's official firmware from that page.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (every build does; the switch
//  is there so firmware installs can be turned off).
//

import Foundation

#if FIRMWARE_INSTALL

/// One firmware the user can install.
struct FirmwareOffer: Equatable, Sendable {
    /// Which firmware.
    let firmware: InstallableFirmware
    /// Its version for people, e.g. "1.8.9" or "1.36".
    let version: String
    /// The download link.
    let downloadURL: URL
    /// The expected SHA-256 of the `update.tar`, when the source gives one.
    let expectedSHA256: String?
    /// The expected download size, when known.
    let expectedSize: Int64?
    /// A web page about this firmware (release notes / download page).
    let infoPage: URL

    /// e.g. "Q2 Pod 1.8.9".
    var displayName: String {
        firmware.displayName(version: version)
    }
}

/// Problems finding a download.
enum FirmwareSourceError: LocalizedError, Equatable {
    case noUpdateFile(name: String, asset: String)

    var errorDescription: String? {
        switch self {
        case .noUpdateFile(let name, let asset): return "The latest \(name) release has no \(asset) to download."
        }
    }
}

/// Building offers from each source's answer.
enum FirmwareSources {

    /// The offer for a firmware's latest release.
    ///
    /// - Parameters:
    ///   - firmware: A firmware with a release feed (`updateCheck`).
    ///   - release: Its latest release, from `FirmwareUpdateChecker`.
    /// - Returns: The offer.
    /// - Throws: `FirmwareSourceError.noUpdateFile` if the release lacks
    ///   the feed's file.
    static func offer(for firmware: InstallableFirmware, from release: FirmwareRelease) throws -> FirmwareOffer {
        guard let file = release.updateFile else {
            throw FirmwareSourceError.noUpdateFile(name: firmware.name,
                                                   asset: firmware.source.updateCheck?.asset ?? "file")
        }
        return FirmwareOffer(firmware: firmware, version: FirmwareVersion(release.tag)?.description ?? release.tag,
                             downloadURL: file.url, expectedSHA256: file.sha256,
                             expectedSize: file.size, infoPage: release.pageURL)
    }

    /// Fetches a firmware's latest release and makes its offer.
    ///
    /// - Side effects: One request to the firmware's release feed.
    static func latestOffer(for firmware: InstallableFirmware) async throws -> FirmwareOffer {
        guard let check = firmware.source.updateCheck else {
            throw FirmwareSourceError.noUpdateFile(name: firmware.name, asset: "file")
        }
        return try offer(for: firmware, from: try await FirmwareUpdateChecker.fetchLatest(check))
    }
}

#endif
