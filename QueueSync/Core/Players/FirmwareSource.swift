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
    /// Files of this firmware recognised by their SHA-256 alone.
    var knownFiles: [KnownFile] = []
    /// Set when `downloadPage` isn't the maker's (e.g. "a community copy
    /// on GitHub"): the wording then names it instead of "<maker>'s page".
    var downloadPageName: String?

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

    /// How a firmware's files are recognised. The format says how the
    /// file is laid out; every format has a file name and a size range.
    enum ImageCheck: Hashable, Sendable {
        /// A tar archive whose first entry is a short text file: the
        /// model, then the version (the Shanling Q2). The default when
        /// `format` is left out.
        case shanlingTar(TarCheck)
        /// A HiBy OTA update: an ISO 9660 image holding the kernel and
        /// root file system in checksummed pieces (the HiBy R1).
        case hibyOTA(OTACheck)

        /// The `format` value in the JSON.
        enum Format: String, Hashable, Sendable, Codable {
            case shanlingTar, hibyOTA
        }

        var format: Format {
            switch self {
            case .shanlingTar: return .shanlingTar
            case .hibyOTA: return .hibyOTA
            }
        }

        /// The file name the player's updater looks for at the card root.
        var fileName: String {
            switch self {
            case .shanlingTar(let check): return check.fileName
            case .hibyOTA(let check): return check.fileName
            }
        }

        /// Sizes outside `minSize...maxSize` are refused, in bytes.
        var minSize: Int64 {
            switch self {
            case .shanlingTar(let check): return check.minSize
            case .hibyOTA(let check): return check.minSize
            }
        }

        var maxSize: Int64 {
            switch self {
            case .shanlingTar(let check): return check.maxSize
            case .hibyOTA(let check): return check.maxSize
            }
        }

        /// The tar check, for a `shanlingTar` firmware.
        var tar: TarCheck? {
            if case .shanlingTar(let check) = self { return check }
            return nil
        }

        /// The OTA check, for a `hibyOTA` firmware.
        var ota: OTACheck? {
            if case .hibyOTA(let check) = self { return check }
            return nil
        }
    }

    /// What's inside a Shanling firmware file (a tar archive whose first
    /// entry is a short text file: the model, then the version).
    struct TarCheck: Hashable, Sendable, Codable {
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

    /// What's inside a HiBy OTA update (docs/research/HIBY_R1.md): an ISO
    /// 9660 image whose `ota_v0` folder holds the kernel and root file
    /// system cut into pieces. It carries no version, so a file is only
    /// confirmed by its SHA-256 (`knownFiles`, or a release's digest).
    struct OTACheck: Hashable, Sendable {
        /// The file name the player's updater looks for at the card root.
        var fileName: String
        /// Sizes outside this range are refused, in bytes.
        var minSize: Int64
        var maxSize: Int64
        /// The largest each image may be, in bytes.
        var partitions: Partitions
        /// If the file has `ota_compatibility.in`, its line must start
        /// with this (e.g. "hiby_r1"). Its absence is allowed.
        var compatibility: String

        /// The largest kernel and root file system the player takes.
        struct Partitions: Hashable, Sendable, Codable {
            var kernel: Int64
            var rootfs: Int64
        }
    }

    /// A firmware file recognised by its checksum, because the file
    /// itself carries no version (the R1's stock 1.6).
    struct KnownFile: Hashable, Sendable, Codable {
        /// The version it is, as shown ("1.6").
        var version: String
        /// Its size in bytes.
        var size: Int64
        /// Its SHA-256, 64 lowercase hex digits.
        var sha256: String
        /// Where QueueSync may download this exact file itself (https).
        /// Set only for a fixed file, e.g. the R1's stock 1.6 (#93); the
        /// download is kept only if its size and SHA-256 match.
        var url: URL? = nil
    }

    /// A known file QueueSync can download itself, if there is one: the
    /// stock copy offered by "Download <maker>'s Firmware" (#93).
    var directDownload: KnownFile? { knownFiles.first { $0.url != nil } }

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
        case downloadPage, downloadPageName, summary, isStock, versionPrefix, updateCheck, recoveryHelp, image,
             knownFiles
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
        knownFiles = try c.decodeIfPresent([KnownFile].self, forKey: .knownFiles) ?? []
        downloadPageName = try c.decodeIfPresent(String.self, forKey: .downloadPageName)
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
        if !knownFiles.isEmpty { try c.encode(knownFiles, forKey: .knownFiles) }
        try c.encodeIfPresent(downloadPageName, forKey: .downloadPageName)
    }
}

/// `image` is one flat object: `format` (left out for `shanlingTar`) and
/// that format's fields.
extension FirmwareSource.ImageCheck: Codable {
    private enum CodingKeys: String, CodingKey { case format }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decodeIfPresent(Format.self, forKey: .format) ?? .shanlingTar {
        case .shanlingTar: self = .shanlingTar(try FirmwareSource.TarCheck(from: decoder))
        case .hibyOTA: self = .hibyOTA(try FirmwareSource.OTACheck(from: decoder))
        }
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case .shanlingTar(let check):
            try check.encode(to: encoder)
        case .hibyOTA(let check):
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(Format.hibyOTA, forKey: .format)
            try check.encode(to: encoder)
        }
    }
}

/// A missing `partitions` or `compatibility` decodes as zero or empty, so
/// the checker can say what's wrong instead of the file not loading.
extension FirmwareSource.OTACheck: Codable {
    private enum CodingKeys: String, CodingKey { case fileName, minSize, maxSize, partitions, compatibility }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fileName = try c.decode(String.self, forKey: .fileName)
        minSize = try c.decode(Int64.self, forKey: .minSize)
        maxSize = try c.decode(Int64.self, forKey: .maxSize)
        partitions = try c.decodeIfPresent(Partitions.self, forKey: .partitions) ?? Partitions(kernel: 0, rootfs: 0)
        compatibility = try c.decodeIfPresent(String.self, forKey: .compatibility) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fileName, forKey: .fileName)
        try c.encode(minSize, forKey: .minSize)
        try c.encode(maxSize, forKey: .maxSize)
        try c.encode(partitions, forKey: .partitions)
        try c.encode(compatibility, forKey: .compatibility)
    }
}
