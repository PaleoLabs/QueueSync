//
//  SavedStockFirmware.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Keeps a copy of each player's stock firmware on the Mac, so going back
//  to stock never depends on the maker's download page still being there.
//
//  WHAT'S SAVED
//  For each player, one file: the latest stock firmware QueueSync has
//  checked, from a file you chose or put on the card, under the name the
//  player's updater looks for. A newer copy replaces it. Beside it,
//  `Saved Stock Firmware.json` records the version, size, SHA-256 and when
//  it was saved:
//
//      Application Support/QueueSync/Firmware/shanling.q2/update.tar
//      Application Support/QueueSync/Firmware/shanling.q2/Saved Stock Firmware.json
//
//  Only files that passed `FirmwareImage.inspect` as stock are saved, and
//  a saved copy is checked again (`verifiedFile`) before it's used. (Before
//  #68 there was one copy, straight in `Firmware`; it isn't moved.)
//
//  HOW IT FITS
//  `FirmwareInstaller` (App) saves every stock file it checks, and offers
//  the saved copy when installing stock. QueueSync can't read firmware back
//  off a player, so a copy exists only if QueueSync saw the file; that's
//  why installing a custom firmware first offers to get stock firmware.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (every build does; the switch
//  is there so firmware installs can be turned off).
//

import Foundation

#if FIRMWARE_INSTALL

/// What's known about the saved stock firmware.
struct SavedStockFirmwareRecord: Codable, Equatable, Sendable {
    /// The firmware, as `FirmwareImage.inspect` read it.
    let image: FirmwareImageInfo
    /// SHA-256 of the saved file, lowercase hex.
    let sha256: String
    /// When it was saved.
    let savedAt: Date
}

/// Problems with the saved stock firmware.
enum SavedStockFirmwareError: LocalizedError, Equatable {
    case notStock
    case missing
    case damaged

    var errorDescription: String? {
        switch self {
        case .notStock: return "Only a player's stock firmware is saved on your Mac."
        case .missing: return "The saved stock firmware is missing from your Mac."
        case .damaged: return "The saved stock firmware has changed since it was saved, so QueueSync won't use it. Delete it and choose the stock firmware file again."
        }
    }
}

/// The saved copies of each player's stock firmware.
struct SavedStockFirmware: Sendable {

    /// The folder holding a folder per player.
    let folder: URL

    /// - Parameter folder: Where to keep them. Defaults to
    ///   `Application Support/QueueSync/Firmware`; tests pass a temp folder.
    init(folder: URL = DeviceStore.defaultDirectory.appending(path: "Firmware", directoryHint: .isDirectory)) {
        self.folder = folder
    }

    /// The folder for one player's copy, named by its ID ("shanling.q2").
    func folder(for player: PlayerID) -> URL {
        folder.appending(path: player.rawValue.replacingOccurrences(of: "/", with: "_"), directoryHint: .isDirectory)
    }

    /// A player's saved file, named as its stock firmware's file
    /// ("update.tar", "r1.upt").
    func fileURL(for player: PlayerID) -> URL {
        folder(for: player).appending(path: InstallableFirmware.stock(for: player)?.source.image.fileName ?? "firmware")
    }

    private func recordURL(for player: PlayerID) -> URL {
        folder(for: player).appending(path: "Saved Stock Firmware.json")
    }

    /// A player's saved copy's record, or `nil` if there's none (or its
    /// file is gone, or the record is another player's).
    func record(for player: PlayerID) -> SavedStockFirmwareRecord? {
        guard let data = try? Data(contentsOf: recordURL(for: player)),
              let record = try? JSONDecoder().decode(SavedStockFirmwareRecord.self, from: data),
              record.image.playerID == player,
              FileManager.default.fileExists(atPath: fileURL(for: player).path) else { return nil }
        return record
    }

    /// Every saved copy, by player.
    func records() -> [PlayerID: SavedStockFirmwareRecord] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        var records: [PlayerID: SavedStockFirmwareRecord] = [:]
        for name in names {
            let player = PlayerID(rawValue: name)
            if let record = record(for: player) { records[player] = record }
        }
        return records
    }

    /// Saves a checked stock file in its player's folder, replacing any
    /// earlier copy. Does nothing if the same file is already saved.
    ///
    /// - Parameters:
    ///   - file: The firmware file (not a zip).
    ///   - image: What `FirmwareImage.inspect` read from it.
    ///   - sha256: Its SHA-256.
    /// - Returns: The saved record.
    /// - Throws: `SavedStockFirmwareError.notStock`, or file errors.
    /// - Side effects: Writes to the player's folder. The file is copied
    ///   beside the old one first, then swapped in, so a failed copy leaves
    ///   the old copy as it was.
    @discardableResult
    func save(_ file: URL, image: FirmwareImageInfo, sha256: String, now: Date = .now) throws -> SavedStockFirmwareRecord {
        guard image.isStock else { throw SavedStockFirmwareError.notStock }
        let player = image.playerID
        if let existing = record(for: player), existing.sha256 == sha256 { return existing }
        let manager = FileManager.default
        let target = fileURL(for: player)
        try manager.createDirectory(at: folder(for: player), withIntermediateDirectories: true)
        let incoming = target.appendingPathExtension("incoming")
        try? manager.removeItem(at: incoming)
        try manager.copyItem(at: file, to: incoming)
        if manager.fileExists(atPath: target.path) {
            _ = try manager.replaceItemAt(target, withItemAt: incoming)
        } else {
            try manager.moveItem(at: incoming, to: target)
        }
        let record = SavedStockFirmwareRecord(image: image, sha256: sha256, savedAt: now)
        try JSONEncoder().encode(record).write(to: recordURL(for: player), options: .atomic)
        return record
    }

    /// A player's saved file, after checking it's still what was saved.
    ///
    /// - Returns: The file and what it is.
    /// - Throws: `SavedStockFirmwareError.missing` or `.damaged`.
    /// - Side effects: Reads the whole file (to check its SHA-256).
    func verifiedFile(for player: PlayerID) throws -> (url: URL, image: FirmwareImageInfo) {
        guard let record = record(for: player) else { throw SavedStockFirmwareError.missing }
        let file = fileURL(for: player)
        guard let checksum = try? FirmwareImage.sha256(of: file), checksum == record.sha256,
              let image = try? FirmwareImage.inspect(file, among: InstallableFirmware.all(for: player),
                                                     sha256: checksum),
              image.isStock, image.playerID == player else {
            throw SavedStockFirmwareError.damaged
        }
        return (file, image)
    }

    /// Deletes a player's saved copy.
    func delete(for player: PlayerID) throws {
        let manager = FileManager.default
        for url in [fileURL(for: player), recordURL(for: player)] where manager.fileExists(atPath: url.path) {
            try manager.removeItem(at: url)
        }
    }
}

#endif
