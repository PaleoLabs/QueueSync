//
//  FirmwareImage.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Checks a firmware file (`update.tar`) before it goes anywhere near the
//  card: is it really firmware for the player, and which firmware and
//  version is it? What to look for comes from each installable firmware's
//  `firmwareSource.image` (BuiltInPlayers.json); the Q2's is below.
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
//  `FirmwareInstaller` (App) calls `inspect` on every file, downloaded or
//  chosen by the user, and `sha256` to compare with GitHub's digest and to
//  check the copy on the card.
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
    case notATar(fileName: String)
    case missingInfo(player: String)
    case wrongModel(found: String, expected: String)
    case unknownVersion(String)
    case implausibleSize(Int64, player: String)
    case checksumMismatch
    case unexpectedFirmware(expected: String, found: String)
    case nothingToCheck

    var errorDescription: String? {
        switch self {
        case .notATar(let fileName):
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
        }
    }
}

/// Reading and checking firmware files.
enum FirmwareImage {

    /// Checks a firmware file and reads what it is.
    ///
    /// - Parameters:
    ///   - url: A firmware file on the Mac.
    ///   - firmwares: The player's installable firmwares, whose
    ///     `firmwareSource.image` say how their files look.
    /// - Returns: Its firmware, version and size.
    /// - Throws: `FirmwareImageError` if it isn't one of them.
    /// - Side effects: Reads the first few kilobytes of the file.
    static func inspect(_ url: URL, among firmwares: [InstallableFirmware]) throws -> FirmwareImageInfo {
        guard !firmwares.isEmpty else { throw FirmwareImageError.nothingToCheck }
        let size = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
        let smallest = firmwares.map(\.source.image.minSize).min() ?? 0
        let largest = firmwares.map(\.source.image.maxSize).max() ?? 0
        let player = firmwares[0].playerShortName
        guard (smallest...largest).contains(size), size % 512 == 0 else {
            throw FirmwareImageError.implausibleSize(size, player: player)
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let head = try handle.read(upToCount: 8192) ?? Data()
        let (firmware, version) = try readInfo(fromTarHead: head, among: firmwares)
        let image = firmware.source.image
        guard (image.minSize...image.maxSize).contains(size) else {
            throw FirmwareImageError.implausibleSize(size, player: player)
        }
        return FirmwareImageInfo(playerID: firmware.playerID, firmwareID: firmware.id, version: version, size: size)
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
            throw FirmwareImageError.notATar(fileName: firmwares.first?.source.image.fileName ?? "firmware file")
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
