//
//  HiByOTAImage.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Checks a HiBy OTA update (`r1.upt`) is whole and for the right player,
//  before QueueSync puts it on the card. The file carries no version, so
//  this only checks its layout; which firmware it is comes from its
//  SHA-256 (`FirmwareImage.inspect`, design on #68 §3).
//
//  WHAT'S INSIDE AN r1.upt (checked 2026-12-04, Sonix 1.3.3 and stock
//  1.6; docs/research/HIBY_R1.md)
//  An ISO 9660 image. Its `ota_v0` folder holds:
//
//      ota_update.in            img_type / img_name / img_size / img_md5
//                               for `kernel` (xImage) and `rootfs`
//      ota_compatibility.in     "compatibility=hiby_r1_…" (Sonix only)
//      ota_md5_<img>.<md5>      each piece's MD5, one per line, in order
//      <img>.0000.<md5>  …      the image in 512 KB pieces
//
//  Piece 0000 is named with the whole image's MD5; piece N with piece
//  N−1's. The plain ISO names are cut short (`ROOTFS_S.10D;1`), so names
//  come from the Rock Ridge `NM` records.
//
//  HOW IT FITS
//  `FirmwareImage.inspect` calls `check` for a `hibyOTA` firmware.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (the direct download).
//

#if FIRMWARE_INSTALL

import CryptoKit
import Foundation

/// A file or folder in an ISO 9660 image.
struct ISOEntry: Equatable, Sendable {
    /// Its full name (Rock Ridge), or the plain ISO name without ";1".
    let name: String
    /// Where its contents start in the image, in bytes.
    let start: Int64
    /// Its size in bytes.
    let size: Int64
    let isFolder: Bool
}

/// Reads folders and small files from an ISO 9660 image. Read-only; only
/// what an OTA update uses (the primary descriptor and Rock Ridge names).
struct ISOReader {
    /// The image isn't an ISO 9660 image QueueSync can read.
    struct Malformed: Error {}

    static let sectorSize: Int64 = 2048
    /// Folders and text files above this are refused (an OTA's are a few KB).
    static let largestRead = 1 << 20

    private let handle: FileHandle
    private let fileSize: Int64

    /// - Parameters:
    ///   - handle: The open image.
    ///   - fileSize: Its size in bytes.
    init(handle: FileHandle, fileSize: Int64) {
        self.handle = handle
        self.fileSize = fileSize
    }

    /// `true` if `head` (the image from byte 0) has an ISO 9660 descriptor
    /// at sector 16.
    static func looksLikeISO(_ head: Data) -> Bool {
        let at = Int(16 * sectorSize) + 1
        return head.count >= at + 5 && Array(head[at..<(at + 5)]) == Array("CD001".utf8)
    }

    /// Bytes of the image.
    ///
    /// - Throws: `Malformed` if they lie outside the file.
    func read(at offset: Int64, count: Int) throws -> Data {
        guard offset >= 0, count >= 0, offset + Int64(count) <= fileSize else { throw Malformed() }
        try handle.seek(toOffset: UInt64(offset))
        let data = try handle.read(upToCount: count) ?? Data()
        guard data.count == count else { throw Malformed() }
        return data
    }

    /// The root folder, from the primary volume descriptor at sector 16.
    func root() throws -> ISOEntry {
        let sector = [UInt8](try read(at: 16 * Self.sectorSize, count: Int(Self.sectorSize)))
        guard sector[0] == 1, Array(sector[1..<6]) == Array("CD001".utf8),
              Self.le16(sector, 128) == Int(Self.sectorSize) else { throw Malformed() }
        let record = Array(sector[156..<190])
        return ISOEntry(name: "", start: Int64(Self.le32(record, 2)) * Self.sectorSize,
                        size: Int64(Self.le32(record, 10)), isFolder: true)
    }

    /// The files and folders in a folder (without "." and "..").
    func list(_ folder: ISOEntry) throws -> [ISOEntry] {
        guard folder.isFolder, folder.size <= Self.largestRead else { throw Malformed() }
        let bytes = [UInt8](try read(at: folder.start, count: Int(folder.size)))
        let sector = Int(Self.sectorSize)
        var entries: [ISOEntry] = []
        var offset = 0
        while offset < bytes.count {
            let length = Int(bytes[offset])
            if length == 0 { // records don't cross sectors: the rest of this one is padding
                offset = (offset / sector + 1) * sector
                continue
            }
            guard length >= 34, offset + length <= bytes.count else { throw Malformed() }
            let record = Array(bytes[offset..<(offset + length)])
            offset += length
            let nameLength = Int(record[32])
            guard 33 + nameLength <= length else { throw Malformed() }
            let plain = Array(record[33..<(33 + nameLength)])
            if nameLength == 1, plain[0] <= 1 { continue } // "." and ".."
            let systemUse = 33 + nameLength + (nameLength % 2 == 0 ? 1 : 0)
            let name = Self.rockRidgeName(record, from: systemUse)
                ?? String(decoding: plain, as: UTF8.self).split(separator: ";").first.map(String.init) ?? ""
            entries.append(ISOEntry(name: name, start: Int64(Self.le32(record, 2)) * Self.sectorSize,
                                    size: Int64(Self.le32(record, 10)), isFolder: record[25] & 0x02 != 0))
        }
        return entries
    }

    /// A small file's contents.
    func contents(of file: ISOEntry) throws -> Data {
        guard !file.isFolder, file.size <= Self.largestRead else { throw Malformed() }
        return try read(at: file.start, count: Int(file.size))
    }

    /// The name from a record's Rock Ridge `NM` entries (joined, as a long
    /// name may be split across several), or `nil` if it has none.
    static func rockRidgeName(_ record: [UInt8], from start: Int) -> String? {
        var name: [UInt8]?
        var index = start
        while index + 4 <= record.count {
            let length = Int(record[index + 2])
            guard length >= 4, index + length <= record.count else { break }
            if record[index] == UInt8(ascii: "N"), record[index + 1] == UInt8(ascii: "M"), length >= 5 {
                name = (name ?? []) + record[(index + 5)..<(index + length)]
            }
            index += length
        }
        return name.map { String(decoding: $0, as: UTF8.self) }
    }

    private static func le16(_ bytes: [UInt8], _ at: Int) -> Int {
        Int(bytes[at]) | Int(bytes[at + 1]) << 8
    }

    private static func le32(_ bytes: [UInt8], _ at: Int) -> Int {
        (0..<4).reduce(0) { $0 | Int(bytes[at + $1]) << (8 * $1) }
    }
}

/// Checking the layout of a HiBy OTA update.
enum HiByOTAImage {

    /// One image listed in `ota_update.in`.
    struct Image: Equatable {
        /// "kernel" or "rootfs".
        var type: String
        /// The piece names' start, e.g. "xImage".
        var name: String
        var size: Int64
        /// Lowercase hex.
        var md5: String
    }

    /// Checks an OTA update is whole and fits the player.
    ///
    /// - Parameters:
    ///   - url: The `.upt` file.
    ///   - check: The firmware's `OTACheck`.
    ///   - player: The player's short name, for messages ("R1").
    ///   - model: The player's full name, for messages ("HiBy R1").
    /// - Throws: `FirmwareImageError`: `.notFirmware` if it isn't laid out
    ///   as an OTA update, `.wrongModel` if it names another player,
    ///   `.implausibleSize` if an image is too big for its partition,
    ///   `.checksumMismatch` if a piece or image is damaged.
    /// - Side effects: Reads the whole file once.
    static func check(_ url: URL, against check: FirmwareSource.OTACheck, player: String, model: String) throws {
        let notFirmware = FirmwareImageError.notFirmware(fileName: check.fileName)
        let size = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let reader = ISOReader(handle: handle, fileSize: size)
        do {
            guard let folder = try reader.list(try reader.root()).first(where: { $0.name == "ota_v0" && $0.isFolder })
            else { throw notFirmware }
            let entries = try reader.list(folder)
            func file(_ name: String) -> ISOEntry? { entries.first { $0.name == name && !$0.isFolder } }

            guard let update = file("ota_update.in"),
                  let images = parseUpdate(String(decoding: try reader.contents(of: update), as: UTF8.self))
            else { throw notFirmware }

            if let compatibility = file("ota_compatibility.in") {
                let found = parseCompatibility(String(decoding: try reader.contents(of: compatibility), as: UTF8.self))
                guard found.hasPrefix(check.compatibility) else {
                    throw FirmwareImageError.wrongModel(found: found, expected: model)
                }
            }

            for image in images {
                let limit = image.type == "kernel" ? check.partitions.kernel : check.partitions.rootfs
                guard image.size <= limit else { throw FirmwareImageError.implausibleSize(image.size, player: player) }
                guard let list = file("ota_md5_\(image.name).\(image.md5)"),
                      let md5s = parseMD5List(String(decoding: try reader.contents(of: list), as: UTF8.self)),
                      let pieces = self.pieces(of: image.name, in: entries), pieces.count == md5s.count
                else { throw notFirmware }
                try checkPieces(pieces, md5s: md5s, of: image, reader: reader)
            }
        } catch is ISOReader.Malformed {
            throw notFirmware
        }
    }

    /// Reads `ota_update.in`: blank-line-separated blocks of `key=value`.
    ///
    /// - Returns: The kernel and rootfs, or `nil` unless there's exactly
    ///   one of each with a plain name, a size and an MD5.
    static func parseUpdate(_ text: String) -> [Image]? {
        var images: [Image] = []
        var current: [String: String] = [:]
        func finish() -> Bool {
            defer { current = [:] }
            guard current["img_type"] != nil else { return Set(current.keys).isSubset(of: ["ota_version"]) }
            guard let type = current["img_type"], let name = current["img_name"], !name.isEmpty, !name.contains("/"),
                  let size = current["img_size"].flatMap({ Int64($0) }), size > 0,
                  let md5 = current["img_md5"], isMD5(md5) else { return false }
            images.append(Image(type: type, name: name, size: size, md5: md5))
            return true
        }
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                guard finish() else { return nil }
                continue
            }
            guard let equals = trimmed.firstIndex(of: "=") else { return nil }
            let key = String(trimmed[..<equals])
            if key == "img_type", current["img_type"] != nil, !finish() { return nil }
            current[key] = String(trimmed[trimmed.index(after: equals)...])
        }
        guard finish() else { return nil }
        guard images.map(\.type).sorted() == ["kernel", "rootfs"],
              Set(images.map(\.name)).count == 2 else { return nil }
        return images
    }

    /// The value of `ota_compatibility.in`'s first line, e.g.
    /// "hiby_r1_x1600_auto_rf_auto".
    static func parseCompatibility(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        return line.hasPrefix("compatibility=") ? String(line.dropFirst("compatibility=".count)) : line
    }

    /// Reads an `ota_md5_*` list: one MD5 per line.
    static func parseMD5List(_ text: String) -> [String]? {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty, lines.allSatisfy(isMD5) else { return nil }
        return lines
    }

    /// An image's pieces `<name>.NNNN.<md5>` in order, or `nil` if their
    /// numbers don't run from 0000 with no gaps or repeats.
    static func pieces(of name: String, in entries: [ISOEntry]) -> [(entry: ISOEntry, nameMD5: String)]? {
        var byNumber: [Int: (entry: ISOEntry, nameMD5: String)] = [:]
        for entry in entries where !entry.isFolder && entry.name.hasPrefix(name + ".") {
            let parts = entry.name.dropFirst(name.count + 1).split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count == 2, parts[0].count == 4, let number = Int(parts[0]), isMD5(String(parts[1])) else { continue }
            guard byNumber[number] == nil else { return nil }
            byNumber[number] = (entry, String(parts[1]))
        }
        guard !byNumber.isEmpty, byNumber.keys.sorted() == Array(0..<byNumber.count) else { return nil }
        return (0..<byNumber.count).map { byNumber[$0]! }
    }

    /// Checks each piece against the list and the name chain, and the
    /// joined pieces against the image's size and MD5.
    private static func checkPieces(_ pieces: [(entry: ISOEntry, nameMD5: String)], md5s: [String], of image: Image,
                                    reader: ISOReader) throws {
        var whole = Insecure.MD5()
        var total: Int64 = 0
        for (index, piece) in pieces.enumerated() {
            try Task.checkCancellation()
            // Piece 0 is named with the whole image's MD5; piece N with N−1's.
            guard piece.nameMD5 == (index == 0 ? image.md5 : md5s[index - 1]) else {
                throw FirmwareImageError.checksumMismatch
            }
            var part = Insecure.MD5()
            var offset: Int64 = 0
            while offset < piece.entry.size {
                let count = Int(min(piece.entry.size - offset, 1 << 20))
                let data = try reader.read(at: piece.entry.start + offset, count: count)
                part.update(data: data)
                whole.update(data: data)
                offset += Int64(count)
            }
            guard hex(part.finalize()) == md5s[index] else { throw FirmwareImageError.checksumMismatch }
            total += piece.entry.size
        }
        guard total == image.size, hex(whole.finalize()) == image.md5 else { throw FirmwareImageError.checksumMismatch }
    }

    /// 32 lowercase hex digits.
    static func isMD5(_ text: String) -> Bool {
        text.utf8.count == 32 && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    private static func hex<D: Digest>(_ digest: D) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}

#endif
