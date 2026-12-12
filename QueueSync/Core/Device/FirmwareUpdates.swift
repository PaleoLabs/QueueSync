//
//  FirmwareUpdates.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Optional check for new Q2 Pod firmware releases on GitHub: version,
//  notes, link, and the release's `update.tar` with GitHub's SHA-256 of it.
//  Checking only reads release information. Downloading and putting the
//  file on the card is a separate, user-started step (`FirmwareInstaller`);
//  the Q2 itself does the actual update.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (every build does; the switch
//  is there so firmware installs can be turned off). `FirmwareCheckError` is also used by the
//  app update check, so it's kept when either flag is set.
//  `FirmwareVersion` lives in its own file because both use it.
//
//  WHAT WE KNOW (checked 2026-11-15)
//  • Releases (Q2 Pod's `firmwareSource.updateCheck` in BuiltInPlayers.json):
//    https://api.github.com/repos/DiamondBond/q2-pod/releases/latest
//    Tags look like "1.8.5"; release notes sometimes mention an internal
//    number like "V1850".
//  • The installed version is stored on the Q2 itself, NOT on the card, so
//    QueueSync can't read it. You can type it in (the Q2 shows it under
//    About as "CFW. Version"); otherwise QueueSync tells you about releases
//    newer than the last one you dismissed.
//  • Stock firmware has no release feed, so it isn't checked; see
//    `FirmwareSources`.
//

import Foundation

#if FIRMWARE_INSTALL || UPDATE_CHECK

/// Problems checking for firmware.
enum FirmwareCheckError: LocalizedError, Equatable {
    case unexpectedResponse
    case httpStatus(Int)

    var errorDescription: String? {
        switch self {
        case .unexpectedResponse: return "GitHub's answer couldn't be read."
        case .httpStatus(let code): return "GitHub answered with an error (\(code)). Try again later."
        }
    }
}

#endif

#if FIRMWARE_INSTALL

/// One firmware release from GitHub.
struct FirmwareRelease: Codable, Sendable, Equatable {
    /// The release tag, e.g. "1.8.5".
    let tag: String
    /// The release title.
    let name: String
    /// Release notes (Markdown).
    let notes: String
    /// The release's web page.
    let pageURL: URL
    /// When it was published.
    let publishedAt: Date?
    /// The release's `update.tar`, if it has one. Optional so releases
    /// saved by older versions of the app still load.
    var updateFile: ReleaseFile?

    /// A downloadable file attached to a release.
    struct ReleaseFile: Codable, Sendable, Equatable {
        /// The download link.
        let url: URL
        /// Size in bytes, as GitHub recorded it.
        let size: Int64
        /// GitHub's SHA-256 of the uploaded file (64 lowercase hex digits),
        /// if GitHub gave one.
        let sha256: String?
    }

    /// The fields we read from GitHub's JSON. `CodingKeys` maps GitHub's
    /// snake_case names to our Swift names.
    private struct GitHubJSON: Decodable {
        let tag_name: String
        let name: String?
        let body: String?
        let html_url: URL
        let published_at: Date?
        let draft: Bool?
        let prerelease: Bool?
        let assets: [Asset]?

        struct Asset: Decodable {
            let name: String
            let size: Int64?
            let browser_download_url: URL?
            /// e.g. "sha256:3841f8c4…".
            let digest: String?
        }
    }

    /// Parses GitHub's "latest release" JSON.
    ///
    /// - Parameter data: The API response body.
    /// - Returns: The release.
    /// - Throws: `FirmwareCheckError.unexpectedResponse` for drafts,
    ///   pre-releases or unreadable JSON.
    static func parseGitHub(_ data: Data, asset: String) throws -> FirmwareRelease {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let json = try? decoder.decode(GitHubJSON.self, from: data),
              json.draft != true, json.prerelease != true else {
            throw FirmwareCheckError.unexpectedResponse
        }
        let file = json.assets?.first { $0.name == asset }.flatMap { asset -> ReleaseFile? in
            guard let url = asset.browser_download_url, let size = asset.size else { return nil }
            return ReleaseFile(url: url, size: size, sha256: parseDigest(asset.digest))
        }
        return FirmwareRelease(tag: json.tag_name, name: json.name ?? json.tag_name, notes: json.body ?? "",
                               pageURL: json.html_url, publishedAt: json.published_at, updateFile: file)
    }

    /// Reads GitHub's "sha256:<64 hex digits>" digest.
    ///
    /// - Parameter digest: The asset's `digest` field.
    /// - Returns: The lowercase hex digest, or `nil` if missing or malformed.
    static func parseDigest(_ digest: String?) -> String? {
        guard let digest, digest.lowercased().hasPrefix("sha256:") else { return nil }
        let hex = digest.dropFirst("sha256:".count).lowercased()
        return hex.wholeMatch(of: /[0-9a-f]{64}/) != nil ? String(hex) : nil
    }
}

/// What the check found, compared with what you have.
enum FirmwareUpdateStatus: Equatable, Sendable {
    /// Your installed version is the latest (or newer).
    case upToDate
    /// A newer version than your installed one is available.
    case updateAvailable
    /// Your installed version is unknown, and this release is newer than
    /// the last one you dismissed (or you haven't dismissed any).
    case newRelease
    /// Nothing to tell you: you dismissed this release (or a newer one).
    case dismissed
    /// This release (or a newer one) is already on the card, waiting for
    /// you to install it on the player: nothing to offer.
    case onCard

    /// `true` if it's worth a notification / highlight.
    var shouldNotify: Bool { self == .updateAvailable || self == .newRelease }
}

/// Firmware update checking.
enum FirmwareUpdateChecker {

    /// Fetches a firmware's latest release (read-only HTTPS request).
    ///
    /// - Parameters:
    ///   - check: The firmware's release feed, from its `firmwareSource`.
    ///   - session: The URL session (tests could inject one).
    /// - Returns: The latest release.
    /// - Throws: Network or parsing errors.
    /// - Side effects: One request to api.github.com. No personal details
    ///   are sent; the User-Agent is just "QueueSync".
    static func fetchLatest(_ check: FirmwareSource.UpdateCheck, session: URLSession = .shared) async throws -> FirmwareRelease {
        guard let url = check.latestReleaseAPI else { throw FirmwareCheckError.unexpectedResponse }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("QueueSync", forHTTPHeaderField: "User-Agent") // GitHub requires one.
        request.timeoutInterval = 20
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw FirmwareCheckError.httpStatus(http.statusCode)
        }
        return try FirmwareRelease.parseGitHub(data, asset: check.asset)
    }

    /// Compares a release with what the user has.
    ///
    /// - Parameters:
    ///   - latest: The latest release.
    ///   - installed: The version the user typed in, if any.
    ///   - dismissedTag: The release the user last dismissed, if any.
    ///   - onCard: The version of the same firmware waiting on the card, if any.
    /// - Returns: The status.
    static func status(latest: FirmwareRelease, installed: String?, dismissedTag: String?,
                       onCard: String? = nil) -> FirmwareUpdateStatus {
        guard let latestVersion = FirmwareVersion(latest.tag) else { return .dismissed }
        let installedVersion = installed.flatMap(FirmwareVersion.init)
        if let installedVersion, installedVersion >= latestVersion { return .upToDate }
        // Already put on the card: don't offer it again.
        if let waiting = onCard.flatMap(FirmwareVersion.init), waiting >= latestVersion { return .onCard }
        // Dismissed this release, or a newer one: stay quiet.
        if let dismissedTag, let dismissed = FirmwareVersion(dismissedTag), dismissed >= latestVersion {
            return .dismissed
        }
        return installedVersion != nil ? .updateAvailable : .newRelease
    }
}

#endif
