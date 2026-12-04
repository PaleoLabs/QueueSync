//
//  FirmwareSource.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Where a firmware comes from and how its file is recognised, as data in
//  the player definition (`firmwareSource`, docs/PLAYERS.md §5.6). The
//  firmware install and update-check extensions keep the mechanics
//  (download, checksum, unzip, copy to the card); this says where and what,
//  so the catalog can fix a moved page without an app release (#50).
//
//  Built-in players only: it means nothing without the `firmwareInstall`
//  extension, which a custom player can't have.
//

import Foundation

/// Where one firmware comes from and how its file is recognised.
struct FirmwareSource: Hashable, Sendable {
    /// The page people get this firmware from. A link only: QueueSync
    /// never reads it or downloads from it.
    var downloadPage: URL
    /// A sentence or two on what this firmware is, for the install sheet.
    var summary = ""
    /// The maker's own firmware: a checked copy is kept on the Mac, and
    /// it's offered before a custom firmware goes on.
    var isStock = false
    /// Written before the version in names, e.g. "V" for "Shanling (stock)
    /// V1.36".
    var versionPrefix = ""
    /// A stable release feed to check for new versions, if there is one.
    var updateCheck: UpdateCheck?
    /// A page on recovering a player that won't start after an install.
    var recoveryHelp: URL?
    /// How a file of this firmware is recognised.
    var image: ImageCheck

    /// A release feed QueueSync may read.
    struct UpdateCheck: Hashable, Sendable, Codable {
        /// The only kind so far: a GitHub repository's latest release.
        enum Kind: String, Hashable, Sendable, Codable { case githubRelease }
        var kind: Kind
        /// "owner/name" on GitHub.
        var repo: String
        /// The release file to download, e.g. "update.tar".
        var asset: String

        /// GitHub's "latest release" API address for the repository.
        var latestReleaseAPI: URL? { URL(string: "https://api.github.com/repos/\(repo)/releases/latest") }
    }

    /// What's inside a firmware file (a tar archive whose first entry is a
    /// short text file: the model, then the version).
    struct ImageCheck: Hashable, Sendable, Codable {
        /// The file name the player's updater looks for at the card root.
        var fileName: String
        /// The info entry at the start of the archive.
        var infoEntry: String
        /// The model line the info entry must start with.
        var model: String
        /// How this firmware writes its version, which tells it apart
        /// from the player's other firmwares.
        var versionStyle: VersionStyle
        /// Sizes outside this range are refused, in bytes.
        var minSize: Int64
        var maxSize: Int64
    }

    /// How a version line is written.
    enum VersionStyle: String, Hashable, Sendable, Codable, CaseIterable {
        /// "V1.36": dotted.
        case dotted
        /// "V1890" for 1.8.9: digits only, one per part.
        case compact
    }
}

extension FirmwareSource: Codable {
    enum CodingKeys: String, CodingKey {
        case downloadPage, summary, isStock, versionPrefix, updateCheck, recoveryHelp, image
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        downloadPage = try c.decode(URL.self, forKey: .downloadPage)
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        isStock = try c.decodeIfPresent(Bool.self, forKey: .isStock) ?? false
        versionPrefix = try c.decodeIfPresent(String.self, forKey: .versionPrefix) ?? ""
        updateCheck = try c.decodeIfPresent(UpdateCheck.self, forKey: .updateCheck)
        recoveryHelp = try c.decodeIfPresent(URL.self, forKey: .recoveryHelp)
        image = try c.decode(ImageCheck.self, forKey: .image)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(downloadPage, forKey: .downloadPage)
        if !summary.isEmpty { try c.encode(summary, forKey: .summary) }
        if isStock { try c.encode(true, forKey: .isStock) }
        if !versionPrefix.isEmpty { try c.encode(versionPrefix, forKey: .versionPrefix) }
        try c.encodeIfPresent(updateCheck, forKey: .updateCheck)
        try c.encodeIfPresent(recoveryHelp, forKey: .recoveryHelp)
        try c.encode(image, forKey: .image)
    }
}
