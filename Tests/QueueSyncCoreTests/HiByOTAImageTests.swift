//
//  HiByOTAImageTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for reading a HiBy OTA update (`r1.upt`, #68): the ISO reader,
//  the layout check (pieces, name chain, sizes, compatibility) and
//  confirming a file by its SHA-256. The images are tiny ISOs built here
//  (`makeOTAImage`), laid out like the real files (docs/research/HIBY_R1.md).
//
//  One check reads the real files and runs only when
//  QUEUESYNC_R1_FIRMWARE names a folder holding `sonix/r1.upt` (1.3.3) and
//  `stock/r1.upt` (1.6).
//

import CryptoKit
import Foundation
import Testing
@testable import QueueSyncCore

// MARK: - Building a tiny OTA image

/// One file in the image's `ota_v0` folder.
struct OTAFile {
    var name: String
    var data: Data
}

private func md5(_ data: Data) -> String {
    Insecure.MD5.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

/// The files of an OTA update holding `kernel` and `rootfs`, cut into
/// pieces of `pieceSize` and named as HiBy's packer does.
func makeOTAFiles(kernel: Data, rootfs: Data, pieceSize: Int = 1000,
                  compatibility: String? = "hiby_r1_x1600_auto_rf_auto") -> [OTAFile] {
    var files: [OTAFile] = []
    var update = "ota_version=0\n"
    for (type, name, image) in [("kernel", "xImage", kernel), ("rootfs", "rootfs.squashfs", rootfs)] {
        let whole = md5(image)
        update += "\nimg_type=\(type)\nimg_name=\(name)\nimg_size=\(image.count)\nimg_md5=\(whole)\n"
        var list = ""
        var nameMD5 = whole
        for (index, start) in stride(from: 0, to: image.count, by: pieceSize).enumerated() {
            let piece = image.subdata(in: start..<min(start + pieceSize, image.count))
            files.append(OTAFile(name: "\(name).\(String(format: "%04d", index)).\(nameMD5)", data: piece))
            nameMD5 = md5(piece)
            list += nameMD5 + "\n"
        }
        files.append(OTAFile(name: "ota_md5_\(name).\(whole)", data: Data(list.utf8)))
    }
    files.append(OTAFile(name: "ota_update.in", data: Data(update.utf8)))
    files.append(OTAFile(name: "ota_v0.ok", data: Data([0x31])))
    if let compatibility {
        files.append(OTAFile(name: "ota_compatibility.in", data: Data("compatibility=\(compatibility)\n".utf8)))
    }
    return files
}

/// An ISO 9660 image: a primary descriptor (sector 16), a terminator, the
/// root folder holding `ota_config.in` and `ota_v0`, then the files. Every
/// name is also a Rock Ridge `NM` entry; the plain ISO names are cut short,
/// as in the real files.
func makeOTAImage(_ files: [OTAFile]) -> Data {
    let sector = 2048
    func le16(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF)] }
    func both32(_ v: Int) -> [UInt8] {
        let le = (0..<4).map { UInt8(v >> (8 * $0) & 0xFF) }
        return le + le.reversed()
    }
    func record(_ name: String, extent: Int, size: Int, folder: Bool, special: UInt8? = nil) -> [UInt8] {
        let plain: [UInt8] = special.map { [$0] } ?? Array(name.uppercased().utf8.prefix(8)) + Array(";1".utf8)
        var bytes: [UInt8] = [0, 0] + both32(extent) + both32(size) + [UInt8](repeating: 0, count: 7)
        bytes += [folder ? 2 : 0, 0, 0] + [1, 0, 0, 1] + [UInt8(plain.count)] + plain
        if plain.count % 2 == 0 { bytes.append(0) }
        if special == nil {
            let nm = Array(name.utf8)
            bytes += Array("NM".utf8) + [UInt8(5 + nm.count), 1, 0] + nm
        }
        if bytes.count % 2 == 1 { bytes.append(0) }
        bytes[0] = UInt8(bytes.count)
        return bytes
    }
    /// Records packed into sectors; none crosses a sector boundary.
    func folder(_ records: [[UInt8]]) -> [UInt8] {
        var bytes: [UInt8] = []
        for record in records {
            if bytes.count % sector + record.count > sector {
                bytes += [UInt8](repeating: 0, count: sector - bytes.count % sector)
            }
            bytes += record
        }
        return bytes + [UInt8](repeating: 0, count: (sector - bytes.count % sector) % sector)
    }
    func sectors(_ count: Int) -> Int { max(1, (count + sector - 1) / sector) }

    // Lay out: 16 empty, descriptor, terminator, root, ota_v0, config, files.
    let rootSector = 18
    let otaSector = 19
    let otaRecordsGuess = files.count * 120 + 200
    let otaSize = sectors(otaRecordsGuess) * sector
    var next = otaSector + otaSize / sector
    let configSector = next; next += 1
    var placed: [(OTAFile, Int)] = []
    for file in files {
        placed.append((file, next))
        next += sectors(file.data.count)
    }

    let otaFolder = folder([record("", extent: otaSector, size: otaSize, folder: true, special: 0),
                            record("", extent: rootSector, size: sector, folder: true, special: 1)]
                           + placed.map { record($0.0.name, extent: $0.1, size: $0.0.data.count, folder: false) })
    precondition(otaFolder.count <= otaSize)
    let rootFolder = folder([record("", extent: rootSector, size: sector, folder: true, special: 0),
                             record("", extent: rootSector, size: sector, folder: true, special: 1),
                             record("ota_config.in", extent: configSector, size: 18, folder: false),
                             record("ota_v0", extent: otaSector, size: otaSize, folder: true)])

    var image = [UInt8](repeating: 0, count: next * sector)
    func put(_ bytes: [UInt8], at sectorNumber: Int) {
        image.replaceSubrange((sectorNumber * sector)..<(sectorNumber * sector + bytes.count), with: bytes)
    }
    var descriptor = [UInt8](repeating: 0, count: sector)
    descriptor.replaceSubrange(0..<7, with: [1] + Array("CD001".utf8) + [1])
    descriptor.replaceSubrange(128..<130, with: le16(sector))
    let rootRecord = record("", extent: rootSector, size: sector, folder: true, special: 0)
    descriptor.replaceSubrange(156..<(156 + rootRecord.count), with: rootRecord)
    put(descriptor, at: 16)
    put([255] + Array("CD001".utf8) + [1], at: 17)
    put(rootFolder, at: rootSector)
    put(otaFolder, at: otaSector)
    put(Array("current_version=0\n".utf8), at: configSector)
    for (file, at) in placed { put([UInt8](file.data), at: at) }
    return Data(image)
}

// MARK: - Tests

@Suite("HiBy OTA updates (#68)")
struct HiByOTAImageTests {

    static let kernel = Data((0..<2500).map { UInt8($0 % 251) })
    static let rootfs = Data((0..<1500).map { UInt8($0 % 241) })

    /// The Q2 with HiBy OTA images, tiny limits for the tiny images, and
    /// stock known by `stockFile`'s checksum.
    static func firmwares(stockFile: FirmwareSource.KnownFile? = nil, kernelLimit: Int64 = 4000,
                          partitions: FirmwareSource.OTACheck.Partitions? = nil,
                          compatibility: String = "hiby_r1") -> [InstallableFirmware] {
        var player = BuiltInPlayers.shanlingQ2
        let check = FirmwareSource.OTACheck(fileName: "r1.upt", minSize: 2048, maxSize: 60_000_000,
                                            partitions: partitions ?? .init(kernel: kernelLimit, rootfs: 4000),
                                            compatibility: compatibility)
        for index in player.firmwares.indices { player.firmwares[index].firmwareSource?.image = .hibyOTA(check) }
        player.firmwares[0].firmwareSource?.knownFiles = stockFile.map { [$0] } ?? []
        return player.firmwares.compactMap { InstallableFirmware(player: player, firmware: $0) }
    }

    /// Writes an image to a temp folder; returns it, its SHA-256 and the
    /// stock known file matching it.
    static func write(_ files: [OTAFile], in folder: URL) throws -> (url: URL, sha: String, known: FirmwareSource.KnownFile) {
        let data = makeOTAImage(files)
        let url = folder.appending(path: "r1.upt")
        try data.write(to: url)
        let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return (url, sha, .init(version: "1.6", size: Int64(data.count), sha256: sha))
    }

    @Test("A known stock checksum is stock 1.6; a release's digest is that release")
    func confirms() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = try Self.write(makeOTAFiles(kernel: Self.kernel, rootfs: Self.rootfs), in: folder)

        let stock = try FirmwareImage.inspect(file.url, among: Self.firmwares(stockFile: file.known), sha256: file.sha)
        #expect(stock.firmwareID == .q2Stock && stock.version == "1.6" && stock.size == file.known.size)

        let firmwares = Self.firmwares()
        let offer = FirmwareOffer(firmware: firmwares[1], version: "1.3.3", downloadURL: URL(string: "https://example.com/r1.upt")!,
                                  expectedSHA256: file.sha.uppercased(), expectedSize: nil,
                                  infoPage: URL(string: "https://example.com")!)
        let release = try FirmwareImage.inspect(file.url, among: firmwares, sha256: file.sha, offers: [offer])
        #expect(release.firmwareID == firmwares[1].id && release.version == "1.3.3")
    }

    @Test("A whole file with an unknown checksum is refused as not confirmed")
    func unknownChecksum() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = try Self.write(makeOTAFiles(kernel: Self.kernel, rootfs: Self.rootfs), in: folder)
        let error = FirmwareImageError.notConfirmed(player: "Q2", fileName: "r1.upt")
        #expect(throws: error) { try FirmwareImage.inspect(file.url, among: Self.firmwares(), sha256: file.sha) }
        #expect(throws: error) { try FirmwareImage.inspect(file.url, among: Self.firmwares()) }
        #expect(error.errorDescription?.contains("copy it to the card yourself as r1.upt") == true)
    }

    @Test("No compatibility file is allowed; one naming another player is refused")
    func compatibility() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let none = try Self.write(makeOTAFiles(kernel: Self.kernel, rootfs: Self.rootfs, compatibility: nil), in: folder)
        #expect(try FirmwareImage.inspect(none.url, among: Self.firmwares(stockFile: none.known), sha256: none.sha).isStock)

        let other = try Self.write(makeOTAFiles(kernel: Self.kernel, rootfs: Self.rootfs,
                                                compatibility: "hiby_r3proii_x1600"), in: folder)
        #expect(throws: FirmwareImageError.wrongModel(found: "hiby_r3proii_x1600", expected: "Shanling Q2")) {
            try FirmwareImage.inspect(other.url, among: Self.firmwares(stockFile: other.known), sha256: other.sha)
        }
    }

    @Test("Damage is caught", arguments: ["piece changed", "piece missing", "chain broken", "list changed",
                                           "no list", "no update.in", "rootfs missing in update.in", "image too big"])
    func damage(_ fault: String) throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        var files = makeOTAFiles(kernel: Self.kernel, rootfs: Self.rootfs)
        let piece = files.firstIndex { $0.name.hasPrefix("xImage.0001.") }!
        var limit: Int64 = 4000
        let expected: FirmwareImageError
        switch fault {
        case "piece changed":
            files[piece].data[0] ^= 0xFF
            expected = .checksumMismatch
        case "piece missing":
            files.remove(at: piece)
            expected = .notFirmware(fileName: "r1.upt")
        case "chain broken":
            files[piece].name = "xImage.0001." + String(repeating: "0", count: 32)
            expected = .checksumMismatch
        case "list changed":
            let list = files.firstIndex { $0.name.hasPrefix("ota_md5_xImage.") }!
            files[list].data[0] = UInt8(ascii: files[list].data[0] == UInt8(ascii: "0") ? "1" : "0")
            expected = .checksumMismatch
        case "no list":
            files.removeAll { $0.name.hasPrefix("ota_md5_rootfs") }
            expected = .notFirmware(fileName: "r1.upt")
        case "no update.in":
            files.removeAll { $0.name == "ota_update.in" }
            expected = .notFirmware(fileName: "r1.upt")
        case "rootfs missing in update.in":
            let update = files.firstIndex { $0.name == "ota_update.in" }!
            let text = String(decoding: files[update].data, as: UTF8.self)
            files[update].data = Data(text[..<text.range(of: "\nimg_type=rootfs")!.lowerBound].utf8)
            expected = .notFirmware(fileName: "r1.upt")
        default:
            limit = 2499
            expected = .implausibleSize(2500, player: "Q2")
        }
        let file = try Self.write(files, in: folder)
        #expect(throws: expected) {
            try FirmwareImage.inspect(file.url, among: Self.firmwares(stockFile: file.known, kernelLimit: limit), sha256: file.sha)
        }
    }

    @Test("A file that isn't an ISO is refused as not firmware")
    func notAnISO() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "r1.upt")
        try Data(repeating: 0, count: 64 * 1024).write(to: url)
        #expect(throws: FirmwareImageError.notFirmware(fileName: "r1.upt")) {
            try FirmwareImage.inspect(url, among: Self.firmwares(), sha256: String(repeating: "a", count: 64))
        }
        // A Shanling tar offered to an OTA-only player isn't firmware either.
        let tar = try makeFirmwareFile(in: folder)
        #expect(throws: FirmwareImageError.notFirmware(fileName: "r1.upt")) {
            try FirmwareImage.inspect(tar, among: Self.firmwares())
        }
    }

    @Test("The ISO reader takes Rock Ridge names, across folder sectors")
    func readsNames() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        // Small pieces make the ota_v0 folder span several sectors.
        let file = try Self.write(makeOTAFiles(kernel: Self.kernel, rootfs: Self.rootfs, pieceSize: 40), in: folder)
        let handle = try FileHandle(forReadingFrom: file.url); defer { try? handle.close() }
        let reader = ISOReader(handle: handle, fileSize: file.known.size)
        let root = try reader.list(try reader.root())
        #expect(root.map(\.name) == ["ota_config.in", "ota_v0"])
        let ota = try reader.list(root[1])
        #expect(root[1].size > 2048)
        #expect(ota.contains { $0.name == "rootfs.squashfs.0000.\(md5(Self.rootfs))" })
        #expect(HiByOTAImage.pieces(of: "rootfs.squashfs", in: ota)?.count == 38)
        #expect(ota.count == 63 + 38 + 5)
        #expect(try FirmwareImage.inspect(file.url, among: Self.firmwares(stockFile: file.known), sha256: file.sha).isStock)
    }

    @Test("ota_update.in parses as the real files write it")
    func parsesUpdate() {
        let real = "ota_version=0\n\nimg_type=kernel\nimg_name=xImage\nimg_size=2940992\nimg_md5=b48580b0fb42504b2871414a54d0c068\n\n"
            + "img_type=rootfs\nimg_name=rootfs.squashfs\nimg_size=40939520\nimg_md5=10d48736ec8de728da1c03a2ade67c08\n\n"
        #expect(HiByOTAImage.parseUpdate(real) == [
            .init(type: "kernel", name: "xImage", size: 2_940_992, md5: "b48580b0fb42504b2871414a54d0c068"),
            .init(type: "rootfs", name: "rootfs.squashfs", size: 40_939_520, md5: "10d48736ec8de728da1c03a2ade67c08"),
        ])
        #expect(HiByOTAImage.parseUpdate(real.replacingOccurrences(of: "img_name=xImage", with: "img_name=../x")) == nil)
        #expect(HiByOTAImage.parseUpdate(real.replacingOccurrences(of: "rootfs\nimg_name", with: "kernel\nimg_name")) == nil)
        #expect(HiByOTAImage.parseUpdate("garbage") == nil)
        #expect(HiByOTAImage.parseCompatibility("compatibility=hiby_r1_x1600_auto_rf_auto\n") == "hiby_r1_x1600_auto_rf_auto")
    }

    // MARK: The real files (manual)

    static let realFolder = ProcessInfo.processInfo.environment["QUEUESYNC_R1_FIRMWARE"]

    @Test("The real Sonix 1.3.3 and stock 1.6 files pass the R1's definitions", .enabled(if: realFolder != nil))
    func realFiles() throws {
        let folder = URL(filePath: Self.realFolder!, directoryHint: .isDirectory)
        let firmwares = InstallableFirmware.all(for: .hibyR1)

        let stockURL = folder.appending(path: "stock/r1.upt")
        let stockSHA = try FirmwareImage.sha256(of: stockURL)
        let stockInfo = try FirmwareImage.inspect(stockURL, among: firmwares, sha256: stockSHA)
        #expect(stockInfo.isStock && stockInfo.version == "1.6" && stockInfo.playerID == .hibyR1)
        #expect(stockInfo.displayName == "HiBy (stock) 1.6")

        // Saved and checked again as the R1's stock copy.
        let temp = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: temp) }
        let saved = SavedStockFirmware(folder: temp)
        try saved.save(stockURL, image: stockInfo, sha256: stockSHA)
        #expect(try saved.verifiedFile(for: .hibyR1).image == stockInfo)

        let sonixURL = folder.appending(path: "sonix/r1.upt")
        let sonixSHA = try FirmwareImage.sha256(of: sonixURL)
        let offer = FirmwareOffer(firmware: firmwares[1], version: "1.3.3", downloadURL: sonixURL, expectedSHA256: sonixSHA,
                                  expectedSize: nil, infoPage: URL(string: "https://example.com")!)
        let sonix = try FirmwareImage.inspect(sonixURL, among: firmwares, sha256: sonixSHA, offers: [offer])
        #expect(sonix.firmwareID == firmwares[1].id && sonix.version == "1.3.3")
        #expect(throws: FirmwareImageError.notConfirmed(player: "R1", fileName: "r1.upt")) {
            try FirmwareImage.inspect(sonixURL, among: firmwares, sha256: sonixSHA)
        }
    }
}
