//
//  FirmwareImage.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Checks a firmware file before it goes anywhere near the card: is it
//  really firmware for the player, and which firmware and version is it?
//  What to look for comes from each installable firmware's
//  `firmwareSource.image` (BuiltInPlayers.json). Two formats:
//  `shanlingTar` (the Q2's `update.tar`, below) and `hibyOTA` (the R1's
//  `r1.upt`, in `HiByOTAImage`). An OTA update carries no version, so it's
//  confirmed by its SHA-256 alone: a `knownFiles` entry or a release's
//  digest.
//
//  WHAT'S INSIDE AN update.tar (checked 2026-11-21, stock V1.36 and
//  Q2 Pod 1.8.9)
//  Both are GNU tar archives whose FIRST entry is `firmware_v20.info`, a
//  few lines of text:
//
//      Shanling Q2                ← the model it's for
//      V1.36                      ← stock writes a dotted version
//      9c13…  recovery-update/xImage
//      e0ed…  recovery-update/rootfs.squashfs
//
//  Q2 Pod writes its version without dots and one digit per part:
//  "V1890" is 1.8.9 (the same style its About screen and releases use).
//  So the second line tells the two apart. Anything else is refused: a file
//  for another player, an unknown layout, or something that isn't a tar.
//
//  HOW IT FITS
//  `FirmwareInstaller` (App) calls `sha256` on every file, downloaded or
//  chosen by the user, then `inspect` with it; the checksum is also
//  compared with GitHub's digest and used to check the copy on the card.
//
//  BUILDS
//  `FirmwareImageInfo` is in every build: a Q2's saved record keeps the
//  firmware put on its card last. Checking files is only in builds that
//  set FIRMWARE_INSTALL (the direct download).
//

import CryptoKit
import Foundation

/// What a firmware file says about itself.
struct FirmwareImageInfo: Hashable, Sendable {
    /// The player it's for.
    let playerID: PlayerID
    /// Which of the player's firmwares it is.
    let firmwareID: FirmwareID
    /// Its version for people, e.g. "1.36" or "1.8.9".
    let version: String
    /// Size in bytes.
    let size: Int64

    /// The firmware, from the player's definition.
    var firmware: InstallableFirmware? { InstallableFirmware(playerID: playerID, firmwareID: firmwareID) }

    /// `true` for the player's stock firmware.
    var isStock: Bool { firmware?.source.isStock ?? false }

    /// e.g. "Q2 Pod 1.8.9" or "Shanling (stock) V1.36".
    var displayName: String { firmware?.displayName(version: version) ?? "\(firmwareID) \(version)" }
}

extension FirmwareImageInfo: Codable {
    enum CodingKeys: String, CodingKey { case playerID, firmwareID, version, size, kind }

    /// Before player definitions held firmware facts, a saved image had
    /// only `kind`; `KnownDevice.legacyFirmware(kind:)` says which it was.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let player = try c.decodeIfPresent(PlayerID.self, forKey: .playerID),
           let id = try c.decodeIfPresent(FirmwareID.self, forKey: .firmwareID) {
            playerID = player
            firmwareID = id
        } else {
            (playerID, firmwareID) = KnownDevice.legacyFirmware(kind: try c.decode(String.self, forKey: .kind))
        }
        version = try c.decode(String.self, forKey: .version)
        size = try c.decode(Int64.self, forKey: .size)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(playerID, forKey: .playerID)
        try c.encode(firmwareID, forKey: .firmwareID)
        try c.encode(version, forKey: .version)
        try c.encode(size, forKey: .size)
    }
}

#if FIRMWARE_INSTALL

/// Why a file isn't acceptable firmware.
enum FirmwareImageError: LocalizedError, Equatable {
    case notFirmware(fileName: String)
    case missingInfo(player: String)
    case wrongModel(found: String, expected: String)
    case unknownVersion(String)
    case implausibleSize(Int64, player: String)
    case checksumMismatch
    case unexpectedFirmware(expected: String, found: String)
    case nothingToCheck
    /// Laid out as firmware, but its checksum isn't one QueueSync knows.
    case notConfirmed(player: String, fileName: String)

    var errorDescription: String? {
        switch self {
        case .notFirmware(let fileName):
            return "This isn't a firmware file (\(fileName))."
        case .missingInfo(let player):
            return "This file doesn't say which player it's for, so it isn't \(player) firmware QueueSync recognizes."
        case .wrongModel(let model, let expected):
            return "This firmware is for “\(model)”, not a \(expected)."
        case .unknownVersion(let line):
            return "This firmware's version (“\(line)”) isn't one QueueSync recognizes."
        case .implausibleSize(let size, let player):
            return "This file is the wrong size for \(player) firmware (\(size.formatted(.byteCount(style: .file))))."
        case .checksumMismatch:
            return "The download was damaged (its checksum doesn't match). Try again."
        case .unexpectedFirmware(let expected, let found):
            return "This file is \(found) firmware, not \(expected)."
        case .nothingToCheck:
            return "QueueSync doesn't install firmware on this player."
        case .notConfirmed(let player, let fileName):
            return "QueueSync can't confirm this file is for the \(player), so it won't put it on the card. "
                + "If you're sure it is, you can copy it to the card yourself as \(fileName)."
        }
    }
}

/// Reading and checking firmware files.
enum FirmwareImage {

    /// Checks a downloaded known file (the R1's stock copy, #93) is the
    /// size it should be, before its checksum is worked out: a short or
    /// swapped download fails here with a clear message.
    ///
    /// - Throws: `FirmwareImageError.checksumMismatch` when the size differs.
    static func checkDownloadedSize(of file: URL, against known: FirmwareSource.KnownFile) throws {
        let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize.map(Int64.init) ?? -1
        guard size == known.size else { throw FirmwareImageError.checksumMismatch }
    }

    /// Checks a firmware file and reads what it is.
    ///
    /// The file's own layout says which reader to use: a tar for the
    /// player's `shanlingTar` firmwares, an ISO image for its `hibyOTA`
    /// ones. A tar names its firmware and version inside. An OTA update
    /// doesn't, so it's only accepted when its SHA-256 is a `knownFiles`
    /// entry or a release's digest (`offers`).
    ///
    /// - Parameters:
    ///   - url: A firmware file on the Mac.
    ///   - firmwares: The player's installable firmwares, whose
    ///     `firmwareSource.image` say how their files look.
    ///   - sha256: The file's SHA-256 (lowercase hex), needed to confirm
    ///     an OTA update; a tar doesn't use it.
    ///   - offers: Releases whose digest also confirms an OTA update as
    ///     that firmware and version.
    /// - Returns: Its firmware, version and size.
    /// - Throws: `FirmwareImageError` if it isn't one of them.
    /// - Side effects: Reads the first 34 KB of a tar; all of an OTA update.
    static func inspect(_ url: URL, among firmwares: [InstallableFirmware], sha256: String? = nil,
                        offers: [FirmwareOffer] = []) throws -> FirmwareImageInfo {
        guard !firmwares.isEmpty else { throw FirmwareImageError.nothingToCheck }
        let size = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
        let smallest = firmwares.map(\.source.image.minSize).min() ?? 0
        let largest = firmwares.map(\.source.image.maxSize).max() ?? 0
        let player = firmwares[0].playerShortName
        guard (smallest...largest).contains(size), size % 512 == 0 else {
            throw FirmwareImageError.implausibleSize(size, player: player)
        }
        let handle = try FileHandle(forReadingFrom: url)
        let head = try handle.read(upToCount: 34_816) ?? Data() // up to the end of ISO sector 16
        try? handle.close()

        let tars = firmwares.filter { $0.source.image.format == .shanlingTar }
        let otas = firmwares.filter { $0.source.image.format == .hibyOTA }
        let firmware: InstallableFirmware
        let version: String
        if !otas.isEmpty, ISOReader.looksLikeISO(head) {
            (firmware, version) = try inspectOTA(url, size: size, among: otas, sha256: sha256, offers: offers)
        } else if !tars.isEmpty {
            (firmware, version) = try readInfo(fromTarHead: head, among: tars)
        } else {
            throw FirmwareImageError.notFirmware(fileName: otas[0].source.image.fileName)
        }
        let image = firmware.source.image
        guard (image.minSize...image.maxSize).contains(size) else {
            throw FirmwareImageError.implausibleSize(size, player: player)
        }
        return FirmwareImageInfo(playerID: firmware.playerID, firmwareID: firmware.id, version: version, size: size)
    }

    /// Checks an OTA update's layout and finds which firmware it is from
    /// its checksum.
    ///
    /// The checksum is looked up first, so the layout is checked against
    /// that firmware's `OTACheck`; the layout is checked either way, so a
    /// damaged file or one for another player gets that message rather
    /// than `notConfirmed`.
    private static func inspectOTA(_ url: URL, size: Int64, among firmwares: [InstallableFirmware], sha256: String?,
                                   offers: [FirmwareOffer]) throws -> (InstallableFirmware, String) {
        let checksum = sha256?.lowercased()
        let known = firmwares.lazy.compactMap { firmware in
            firmware.source.knownFiles.first { $0.sha256 == checksum && $0.size == size }.map { (firmware, $0.version) }
        }.first
        let released = offers.lazy.filter { offer in
            checksum != nil && offer.expectedSHA256?.lowercased() == checksum && firmwares.contains(offer.firmware)
        }.map { ($0.firmware, $0.version) }.first
        let confirmed = known ?? released

        let checked = confirmed?.0 ?? firmwares[0]
        guard let check = checked.source.image.ota else { throw FirmwareImageError.nothingToCheck }
        try HiByOTAImage.check(url, against: check, player: checked.playerShortName,
                               model: checked.player?.identity.fullName ?? checked.playerShortName)
        guard let confirmed else {
            throw FirmwareImageError.notConfirmed(player: checked.playerShortName, fileName: check.fileName)
        }
        return confirmed
    }

    /// Reads the info entry from the start of a tar archive.
    ///
    /// A tar file is a series of 512-byte blocks: a header (name at bytes
    /// 0–99, size in octal at 124–135, "ustar" at 257) then the contents.
    ///
    /// - Parameters:
    ///   - head: At least the first 1 KB of the archive.
    ///   - firmwares: The player's installable firmwares.
    /// - Returns: The firmware and its version.
    /// - Throws: `FirmwareImageError`.
    static func readInfo(fromTarHead head: Data, among firmwares: [InstallableFirmware]) throws -> (InstallableFirmware, String) {
        let bytes = [UInt8](head.prefix(8192))
        let missingInfo = FirmwareImageError.missingInfo(player: firmwares.first?.playerShortName ?? PlayerWording.anyPlayer)
        guard bytes.count >= 1024, Array(bytes[257..<262]) == Array("ustar".utf8) else {
            throw FirmwareImageError.notFirmware(fileName: firmwares.first?.source.image.fileName ?? "firmware file")
        }
        let name = String(decoding: bytes[0..<100].prefix { $0 != 0 }, as: UTF8.self)
        guard firmwares.contains(where: { $0.source.image.tar?.infoEntry == name }) else { throw missingInfo }
        let sizeText = String(decoding: bytes[124..<136].prefix { $0 != 0 && $0 != 32 }, as: UTF8.self)
        guard let size = Int(sizeText, radix: 8), size > 0, 512 + size <= bytes.count else {
            throw missingInfo
        }
        let text = String(decoding: bytes[512..<(512 + size)], as: UTF8.self)
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        guard lines.count >= 2 else { throw missingInfo }
        let candidates = firmwares.filter { $0.source.image.tar?.infoEntry == name }
        let models = candidates.filter { $0.source.image.tar?.model == lines[0] }
        guard !models.isEmpty else {
            throw FirmwareImageError.wrongModel(found: lines[0], expected: candidates[0].source.image.tar?.model ?? "")
        }
        guard let parsed = classify(versionLine: lines[1], among: models) else {
            throw FirmwareImageError.unknownVersion(lines[1])
        }
        return parsed
    }

    /// Tells a player's firmwares apart by how the version is written
    /// (each firmware's `versionStyle`):
    ///
    ///   "V1.36" → dotted, 1.36 (the Q2's stock)
    ///   "V1890" → compact, 1.8.9 (Q2 Pod: digits only, one per part)
    ///
    /// - Parameters:
    ///   - versionLine: The info entry's second line.
    ///   - firmwares: The firmwares it could be.
    /// - Returns: The firmware and display version, or `nil` if none
    ///   writes its version this way.
    static func classify(versionLine: String, among firmwares: [InstallableFirmware]) -> (InstallableFirmware, String)? {
        let line = versionLine.trimmingCharacters(in: .whitespaces)
        let style: FirmwareSource.VersionStyle
        let version: String
        if line.wholeMatch(of: /[Vv]\d+\.\d+(\.\d+)*/) != nil {
            style = .dotted
            version = String(line.dropFirst())
        } else if line.wholeMatch(of: /[Vv]\d{3,4}/) != nil, let parsed = FirmwareVersion(line) {
            style = .compact
            version = parsed.description
        } else {
            return nil
        }
        guard let firmware = firmwares.first(where: { $0.source.image.tar?.versionStyle == style }) else { return nil }
        return (firmware, version)
    }

    /// The SHA-256 of a file, as 64 lowercase hex digits.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - onProgress: Called with the bytes read by each chunk.
    /// - Throws: Read errors or `CancellationError`.
    static func sha256(of url: URL, onProgress: (Int) -> Void = { _ in }) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            try Task.checkCancellation()
            hasher.update(data: chunk)
            onProgress(chunk.count)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

#endif
