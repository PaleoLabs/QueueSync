//
//  LeftoverContent.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Finds audiobooks, podcasts and photos QueueSync copied under one
//  firmware that are still on the card after the player switched to a
//  firmware that can't use them (Q2 Pod → stock on a Shanling Q2, Sonix →
//  stock on a HiBy R1), so the device page's tabs and Ready to Sync can
//  say how much is left and where (#46).
//
//  HOW IT FITS
//  `DeviceMonitor` runs `LeftoverContentFinder.find` when it reads the
//  card's manifest, off the main thread. Data-driven: the firmwares and
//  their folders come from the profile (`kindFoldersOnOtherFirmwares`),
//  never from code. QueueSync never deletes these files: syncing on a
//  firmware without the kind doesn't touch its folder, and the user
//  deletes them in Finder or keeps them for switching back. If they're
//  deleted and the player goes back to that firmware, the next sync
//  copies them again (a recorded file missing from the card is copied,
//  or its record dropped).
//
//  Only files the manifest records and that are still on the card count,
//  so files the user put there themselves are never included.
//

import Foundation

/// Content of one kind left on the card by another firmware.
struct LeftoverContent: Equatable, Sendable, Identifiable {
    /// What it is (never `.music`: every firmware holds music).
    let kind: ContentKind
    /// The firmware it was synced for, e.g. "Q2 Pod".
    let firmwareName: String
    /// Its card folder, e.g. `Audiobooks`.
    let folder: CardPath
    /// Size on the card of the recorded files still there.
    let bytes: UInt64

    var id: ContentKind { kind }

    /// e.g. "11.1 GB".
    var sizeText: String { Int64(bytes).formatted(ByteCountFormatStyle(style: .file)) }
}

/// Finds `LeftoverContent`. Pure apart from the listing it's given.
enum LeftoverContentFinder {

    /// The card paths and sizes of every file the manifest records for a
    /// kind. Empty for music, which no firmware lacks.
    static func recordedFiles(_ kind: ContentKind, in manifest: SyncManifest) -> [(path: CardPath, size: UInt64)] {
        switch kind {
        case .music:
            return []
        case .audiobooks:
            return (manifest.audiobooks ?? [:]).values.flatMap { $0.files.map { ($0.path, $0.cardSize) } }
        case .podcasts:
            return (manifest.podcasts ?? [:]).values.map { ($0.path, $0.cardSize) }
        case .photos:
            return (manifest.photos ?? [:]).values.map { ($0.path, $0.cardSize) }
        }
    }

    /// - Parameters:
    ///   - profile: The card's current firmware.
    ///   - manifest: The card's manifest.
    ///   - listFolder: The files now in a card folder (and below), as
    ///     `CardLayout.caseKey`s of their card paths, or `nil` if the
    ///     folder isn't there.
    /// - Returns: One entry per kind the current firmware can't use, that
    ///   another firmware of the player can, whose folder is on the card
    ///   with recorded files still in it. In `ContentKind` order.
    static func find(profile: DeviceProfile, manifest: SyncManifest,
                     listFolder: (CardPath) -> Set<String>?) -> [LeftoverContent] {
        ContentKind.allCases.compactMap { kind in
            guard kind != .music, kind.folderName(in: profile) == nil else { return nil }
            let files = recordedFiles(kind, in: manifest)
            guard !files.isEmpty else { return nil }
            for other in profile.kindFoldersOnOtherFirmwares[kind] ?? [] {
                guard let present = listFolder(other.folder) else { continue }
                let prefix = CardLayout.caseKey(other.folder) + "/"
                let bytes = files.reduce(UInt64(0)) { sum, file in
                    let key = CardLayout.caseKey(file.path)
                    return key.hasPrefix(prefix) && present.contains(key) ? sum + file.size : sum
                }
                if bytes > 0 {
                    return LeftoverContent(kind: kind, firmwareName: other.firmwareName, folder: other.folder, bytes: bytes)
                }
            }
            return nil
        }
    }

    /// Lists a card folder's files for `find`, from the real card.
    ///
    /// - Parameters:
    ///   - folder: The card folder, e.g. `Audiobooks`.
    ///   - cardRoot: The card's root folder.
    /// - Returns: The case keys of the files' card paths, or `nil` if the
    ///   folder isn't there. Hidden files are skipped.
    static func listFiles(in folder: CardPath, cardRoot: URL) -> Set<String>? {
        let url = cardRoot.appending(path: folder, directoryHint: .isDirectory)
        var isFolder: ObjCBool = false
        // Relative paths, so a card root reached through a symlink can't
        // throw off where each file's card path starts.
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue,
              let walker = FileManager.default.enumerator(atPath: url.path) else { return nil }
        var keys = Set<String>()
        while let relative = walker.nextObject() as? String {
            guard !relative.split(separator: "/").contains(where: { $0.hasPrefix(".") }),
                  walker.fileAttributes?[.type] as? FileAttributeType == .typeRegular else { continue }
            keys.insert(CardLayout.caseKey("\(folder)/\(relative)"))
        }
        return keys
    }

    /// One sentence for Ready to Sync, e.g. "The card still has 11.1 GB of
    /// audiobooks and 2 GB of podcasts from Q2 Pod. Shanling (stock) can't
    /// use them. You can delete them in Finder, or keep them for switching
    /// back." `nil` if there's nothing left.
    static func summary(_ leftovers: [LeftoverContent], current: DeviceProfile) -> String? {
        guard !leftovers.isEmpty else { return nil }
        let parts = leftovers.map { "\($0.sizeText) of \($0.kind.title.lowercased())" }
        let list = parts.count <= 2 ? parts.joined(separator: " and ")
            : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
        var firmwares: [String] = []
        for name in leftovers.map(\.firmwareName) where !firmwares.contains(name) { firmwares.append(name) }
        return "The \(PlayerWording.drive(current)) still has \(list) from \(firmwares.joined(separator: " and ")). \(current.firmwareName) can't use them. You can delete them in Finder, or keep them for switching back."
    }

    /// One sentence for a tab, e.g. "The card still has 11.1 GB of
    /// audiobooks from Q2 Pod in the Audiobooks folder. Shanling (stock)
    /// can't use them. You can delete them in Finder, or keep them for
    /// switching back."
    static func tabMessage(_ leftover: LeftoverContent, current: DeviceProfile) -> String {
        "The \(PlayerWording.drive(current)) still has \(leftover.sizeText) of \(leftover.kind.title.lowercased()) from \(leftover.firmwareName) in the \(leftover.folder) folder. \(current.firmwareName) can't use them. You can delete them in Finder, or keep them for switching back."
    }
}
