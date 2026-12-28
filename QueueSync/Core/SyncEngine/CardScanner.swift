//
//  CardScanner.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Lists the files currently on the card (read-only), so the planner can
//  compare reality with the manifest: is each managed song really there
//  and the right size? Is there an unmanaged file in the way?
//
//  HOW IT FITS
//  Called by the sync coordinator before planning. The card-only finder
//  also uses it to find "card-only" music anywhere on the card.
//
//  Reserved items (hidden folders, firmware files…) are skipped entirely.
//

import Foundation

/// One file found on the card.
struct CardFile: Sendable, Hashable {
    /// Path relative to the card root (NFC-normalised).
    let path: CardPath
    /// Size in bytes.
    let size: UInt64
}

/// Folders a listing of the card couldn't read. Their files are missing
/// from the listing, so a plan made from it would take them for gone: copy
/// songs again, and give names that aren't free (#153).
struct CardReadProblems {

    /// Each folder's card path (`""` for the card itself), and why.
    private(set) var folders: [(path: CardPath, reason: String)] = []

    /// Notes a folder that couldn't be read. One that isn't there (or isn't
    /// a folder) is no problem: a new card has none of QueueSync's folders.
    mutating func add(_ path: CardPath, _ error: Error) {
        guard !Self.meansNotThere(error) else { return }
        folders.append((path, error.localizedDescription))
    }

    mutating func add(_ other: CardReadProblems) { folders += other.folders }

    /// Stops the sync if a folder QueueSync syncs to couldn't be read, or
    /// the card itself. Other folders on the card don't matter.
    ///
    /// - Throws: `CardReadError`, naming the first such folder.
    func check(profile: DeviceProfile) throws {
        let synced = ([profile.musicFolderName, profile.playlists?.folderName].compactMap { $0 }
            + profile.contentFolderRules.map(\.folderName)).filter { !$0.isEmpty }.map(CardLayout.caseKey)
        let problem = folders.first { folder in
            let key = CardLayout.caseKey(folder.path)
            return key.isEmpty || synced.contains {
                key == $0 || key.hasPrefix($0 + "/") || $0.hasPrefix(key + "/")
            }
        }
        guard let problem else { return }
        throw CardReadError(path: problem.path, reason: problem.reason, drive: PlayerWording.drive(profile))
    }

    /// `true` for "no such file" and "not a folder", at any level of the error.
    static func meansNotThere(_ error: Error) -> Bool {
        var current: NSError? = error as NSError
        for _ in 0..<4 {
            guard let error = current else { return false }
            if error.domain == NSCocoaErrorDomain,
               [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(error.code) { return true }
            if error.domain == NSPOSIXErrorDomain, [Int(ENOENT), Int(ENOTDIR)].contains(error.code) { return true }
            current = error.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return false
    }
}

/// A folder QueueSync syncs to couldn't be read.
struct CardReadError: LocalizedError, Equatable {
    /// The folder's card path; `""` for the card itself.
    let path: CardPath
    let reason: String
    /// The drive, as `PlayerWording.drive` says it.
    let drive: String

    var errorDescription: String? {
        let what = path.isEmpty ? "the \(drive)" : "“\(path)” on the \(drive)"
        return "QueueSync couldn't read \(what), so nothing was changed. Eject the \(drive), connect it again and try once more. (\(reason))"
    }
}

/// How far the card check's walk has got: files found so far (#235). The
/// total isn't known until the walk ends, so there's no ring, only a
/// climbing count under the spinner, until `CardCheckProgress` takes over.
struct CardListingProgress: Equatable, Sendable {
    let files: Int

    /// "1,240 files".
    var countLine: String { "\(files.formatted()) \(files == 1 ? "file" : "files")" }
}

/// Read-only listing of card files.
enum CardScanner {

    /// How often a walk reports its count: often enough to look alive,
    /// rarely enough not to flood the main thread.
    static let listingReportInterval: Duration = .milliseconds(100)

    /// Lists every non-reserved file under a card folder.
    ///
    /// - Parameters:
    ///   - folder: Card path to scan, e.g. `"Music"`; `""` scans the whole card.
    ///   - fileSystem: The card.
    /// - Returns: Files keyed by `CardLayout.caseKey` of their path.
    /// - Side effects: None (reads directory listings and sizes only).
    static func scan(folder: CardPath, on fileSystem: CardFileSystem) -> [String: CardFile] {
        var ignored = CardReadProblems()
        return scan(folder: folder, on: fileSystem, problems: &ignored)
    }

    /// `scan(folder:on:)`, also noting the folders that couldn't be read.
    /// A sync uses this one, and checks them before planning.
    ///
    /// - Parameter onListed: Called with the count of files found so far,
    ///   at most every `listingReportInterval` and once at the end (#235):
    ///   the total isn't known until the walk ends, so it's a count only.
    static func scan(folder: CardPath, on fileSystem: CardFileSystem,
                     problems: inout CardReadProblems,
                     onListed: ((Int) -> Void)? = nil) -> [String: CardFile] {
        let root = fileSystem.pathGuard.cardRoot
        let start = folder.isEmpty ? root : root.appending(path: folder)
        let rules = fileSystem.pathGuard.profile.reservedItems
        var result: [String: CardFile] = [:]

        let rootPrefix = root.path.hasSuffix("/") ? root.path : root.path + "/"
        // Left to itself, the enumerator skips a folder it can't read
        // without a word. Reserved ones are skipped anyway.
        var unread = CardReadProblems()
        defer { problems.add(unread) }

        guard let enumerator = FileManager.default.enumerator(
            at: start,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey],
            options: [], // Hidden items are checked by the reserved rules below.
            errorHandler: { url, error in
                let path = url.path
                let relative = path.hasPrefix(rootPrefix)
                    ? String(path.dropFirst(rootPrefix.count)).precomposedStringWithCanonicalMapping : ""
                if !rules.isReserved(components: relative.split(separator: "/").map(String.init)) {
                    unread.add(relative, error)
                }
                return true // Carry on with the rest.
            }
        ) else { return result }

        let clock = ContinuousClock()
        var lastReport = clock.now
        defer { onListed?(result.count) }

        // `for case let x as T in` loops over items, keeping only those of type T.
        for case let url as URL in enumerator {
            if let onListed, clock.now - lastReport >= listingReportInterval {
                lastReport = clock.now
                onListed(result.count)
            }
            let fullPath = url.path
            guard fullPath.hasPrefix(rootPrefix) else { continue }
            let relative = String(fullPath.dropFirst(rootPrefix.count)).precomposedStringWithCanonicalMapping
            let components = relative.split(separator: "/").map(String.init)

            // Fetched with the listing, so asking costs no read of the card.
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey,
                                                           .isDirectoryKey, .isSymbolicLinkKey])

            // Don't descend into reserved folders at all. Only for a folder:
            // after a file, `skipDescendants()` skips the NEXT folder instead,
            // such as Music, without an error (#404). If the type can't be
            // read, a folder is walked for nothing: all in it is reserved too.
            if rules.isReserved(components: components) {
                if values?.isDirectory == true { enumerator.skipDescendants() }
                continue
            }
            // Symlinks are never counted (a FAT card shouldn't have any; if one
            // appears, we leave it completely alone). The enumerator doesn't
            // go into one, so there's nothing to skip here either (#404).
            if values?.isSymbolicLink == true { continue }
            guard values?.isRegularFile == true else { continue }
            result[CardLayout.caseKey(relative)] = CardFile(path: relative, size: UInt64(values?.fileSize ?? 0))
        }
        return result
    }

    /// The files under one top-level folder, taken from a whole-card scan
    /// (so the card is listed once, not once per folder). Gives exactly
    /// what `scan(folder:on:)` would: same reserved rules, same keys.
    ///
    /// - Parameters:
    ///   - folder: A top-level folder, e.g. `"Music"` (case-insensitive,
    ///     as on FAT), or `""` for the files directly at the top of the
    ///     card (playlists there, #163).
    ///   - allFiles: The result of `scan(folder: "", on:)`.
    static func files(in folder: CardPath, from allFiles: [String: CardFile]) -> [String: CardFile] {
        if folder.isEmpty { return allFiles.filter { !$0.key.contains("/") } }
        let prefix = CardLayout.caseKey(folder) + "/"
        return allFiles.filter { $0.key.hasPrefix(prefix) }
    }

    /// The files in the player's playlist folder, taken from a whole-card
    /// scan. Playlists inside the music folder (#180) give only the files
    /// directly in it, not the songs below.
    ///
    /// - Parameters:
    ///   - profile: The player; `[:]` if it has no playlists.
    ///   - allFiles: The result of `scan(folder: "", on:)`.
    static func playlistFolderFiles(for profile: DeviceProfile, from allFiles: [String: CardFile]) -> [String: CardFile] {
        guard let folder = profile.playlists?.folderName else { return [:] }
        let files = files(in: folder, from: allFiles)
        guard profile.playlistsInMusicFolder else { return files }
        let depth = folder.split(separator: "/").count + 1
        return files.filter { $0.key.split(separator: "/").count == depth }
    }
}
