//
//  CardFileSystem.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The ONLY code in the app that creates, overwrites, moves or deletes
//  files on the card. Every method asks `PathGuard` first.
//
//  HOW IT FITS
//      SyncExecutor ──▶ CardFileSystem ──check──▶ PathGuard
//                              │
//                              └──▶ FileManager / POSIX calls
//
//  COPYING, STEP BY STEP (`copyFromMac`)
//  1. Open the Mac file READ-ONLY (`FileHandle(forReadingFrom:)`).
//  2. Write into a temp file in `.queuesync/tmp/` on the card, in 1 MB chunks,
//     checking for Cancel between chunks.
//  3. Flush it to the card (`synchronize`), so the data is really there.
//  4. Check the temp file's size equals the Mac file's size.
//  5. Copy the Mac file's creation/modification dates (Q2 Pod sorts
//     "Recently Added" by creation date).
//  6. Remove extended attributes macOS attached to the new file, then
//     rename the temp file into place. A rename is all-or-nothing, so the
//     card never holds a half-written song under its real name.
//  7. Delete any leftover `._` companion file (see "AppleDouble" below).
//  The SHA-256 of the bytes is worked out on the way (`CardStamp`, #346).
//
//  Photos, covers, playlists (#363) and the sync record (#349) are flushed
//  before their rename too (`writeAtomically`).
//
//  APPLEDOUBLE ("._") FILES
//  FAT and exFAT can't store macOS extended attributes, so macOS keeps them
//  in a hidden companion file, e.g. `._01 Hello.m4a`. macOS adds such an
//  attribute to every file a sandboxed app creates, and some players list
//  these companions as broken songs. So after each copy or move we strip
//  the attributes and remove the companion of OUR file, via the guard's
//  narrow `checkAppleDoubleCompanion` exception. Covers, playlists and
//  photos keep theirs until the sync has written 100 of that kind, or the
//  last one (`CompanionBatch`): on a nearly full card, creating a file right
//  after deleting one can take a third of a second (#287). At the end of
//  each sync, `removeStrayAppleDoubleFiles` also sweeps the folders
//  QueueSync uses for any other `._` file (folders' own companions, #261;
//  music copied in Finder; songs since deleted).
//

import Foundation

/// Problems copying files, beyond guard refusals.
enum CardFileError: LocalizedError, Equatable {
    case sizeMismatch(expected: UInt64, actual: UInt64)
    case sourceUnreadable(String)
    /// macOS doesn't let QueueSync read the file on the Mac (#279).
    case sourceNotAllowed
    /// The file on the Mac became empty after the sync was planned (#283).
    case sourceEmpty
    case notEmptyFolder(String)
    case emptyConversion
    /// The card has no room even for an empty file (`OutOfSpace` words it).
    case outOfSpace
    /// A file that isn't QueueSync's took this name after the sync was planned.
    case nameTaken
    /// The same for a cover: the folder now has the user's own picture.
    case coverNameTaken

    var errorDescription: String? {
        switch self {
        case .sizeMismatch(let expected, let actual):
            return "The copy on the card has the wrong size (\(actual) bytes, expected \(expected))."
        case .sourceUnreadable(let reason):
            return "The file on your Mac couldn't be read: \(reason)"
        case .sourceNotAllowed:
            return "QueueSync isn't allowed to read this file on your Mac."
        case .sourceEmpty:
            return TrackAvailability.emptyFileExplanation
        case .notEmptyFolder(let path):
            return "The folder isn't empty: \(path)"
        case .emptyConversion:
            return "The converted song came out empty."
        case .outOfSpace:
            return "There isn't enough space."
        case .nameTaken:
            return "Another file took this name after the sync was planned, so it wasn't replaced. Sync again to copy this one."
        case .coverNameTaken:
            return "Another picture took this name after the sync was planned, so it was kept instead of adding a cover."
        }
    }
}

extension CardFileError {

    /// The error for a Mac file that can't be opened. macOS's own text for
    /// one without read permission talks about SAVING it (#279).
    static func reading(_ error: Error) -> CardFileError {
        var current: NSError? = error as NSError
        for _ in 0..<4 {
            guard let level = current else { break }
            switch (level.domain, level.code) {
            case (NSCocoaErrorDomain, NSFileReadNoPermissionError), (NSCocoaErrorDomain, NSFileWriteNoPermissionError),
                 (NSPOSIXErrorDomain, Int(EACCES)), (NSPOSIXErrorDomain, Int(EPERM)):
                return .sourceNotAllowed
            default:
                current = level.userInfo[NSUnderlyingErrorKey] as? NSError
            }
        }
        return .sourceUnreadable(error.localizedDescription)
    }
}

/// Guarded file operations on the card.
struct CardFileSystem: Sendable {

    /// The gatekeeper consulted before every change.
    let pathGuard: PathGuard

    /// Makes sure the bytes `writeAtomically` wrote are on the card. Only
    /// tests replace it, to see when it's called.
    var flush: @Sendable (FileHandle) throws -> Void = { try $0.synchronize() }

    /// Size of each read/write chunk when copying.
    static let chunkSize = 1 << 20 // 1 MB

    /// Card folder for temp files (inside the app's own hidden folder).
    var tempFolder: CardPath { "\(pathGuard.profile.appStateFolderName)/tmp" }

    // MARK: - Reading (no guard needed: reading changes nothing)

    /// The absolute URL for a card path, WITHOUT approval. Only for reading.
    func urlForReading(_ path: CardPath) -> URL {
        pathGuard.cardRoot.appending(path: path)
    }

    /// The size of a card file, or `nil` if it doesn't exist.
    func fileSize(at path: CardPath) -> UInt64? {
        let values = try? urlForReading(path).resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values?.isRegularFile == true, let size = values?.fileSize else { return nil }
        return UInt64(size)
    }

    /// When a card file was last changed, or `nil` if it doesn't exist.
    func modifiedDate(at path: CardPath) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: urlForReading(path).path))?[.modificationDate] as? Date
    }

    /// `true` if the file at a recorded cover's path is the user's own
    /// picture, not the cover QueueSync wrote (`AlbumCovers.isOurs`, #350).
    /// Reads the file only if its date is another one. `false` if there's
    /// no file.
    func coverWasReplaced(at path: CardPath, entry: SyncManifest.CoverEntry) -> Bool {
        guard fileExists(at: path) else { return false }
        guard let date = modifiedDate(at: path) else { return true }
        return !AlbumCovers.isOurs(entry, fileDate: date) {
            (try? Data(contentsOf: urlForReading(path))).map(FileHasher.sha(of:))
        }
    }

    /// `true` if a playlist's file on the card is damaged (#364): other bytes
    /// than were written, or none that can be read, under the date it was
    /// written with. Under another date it's somebody's change, and without a
    /// stamp there's no telling: both are `false`, as is no file at all.
    ///
    /// The date is compared as for covers (`AlbumCovers.isOurs`), not with
    /// `CardStamp.isSameDate`: a playlist somebody saved some quarter hours
    /// later would pass for the one that was written.
    func playlistIsDamaged(at path: CardPath, stamp: CardStamp?) -> Bool {
        let url = urlForReading(path)
        guard let stamp, let date = CardStamp.date(of: url), abs(date - stamp.date) <= 3 else { return false }
        return (try? Data(contentsOf: url)).map(FileHasher.sha(of:)) != stamp.sha
    }

    /// `true` if anything is at a card path. `stat` finds a name in either
    /// Unicode form, and exFAT ignores case, so this sees the file however
    /// its name is spelled.
    func fileExists(at path: CardPath) -> Bool {
        FileManager.default.fileExists(atPath: urlForReading(path).path)
    }

    // MARK: - Folders

    /// Creates a folder and any missing parents, each one approved.
    ///
    /// - Parameter path: e.g. `"Music/Adele/25"`.
    /// - Returns: The folders it made, outermost first.
    /// - Throws: `PathGuard.Violation` or file-system errors. Also
    ///   `ManifestError` rather than making the state folder on a card that
    ///   only has Q2 Sync's (#388): with both, it would pass for a new card.
    ///   A sync stops before this; firmware and Pod data come here first.
    @discardableResult
    func createDirectory(_ path: CardPath) throws -> [CardPath] {
        var built: [String] = []
        var created: [CardPath] = []
        for component in path.split(separator: "/").map(String.init) {
            built.append(component)
            let partial = built.joined(separator: "/")
            let url = try pathGuard.check(partial, for: .createDirectory)
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) {
                if !isDirectory.boolValue { throw CocoaError(.fileWriteFileExists) }
                continue
            }
            if partial == pathGuard.profile.appStateFolderName {
                try Q2SyncCard.check(cardRoot: pathGuard.cardRoot, profile: pathGuard.profile)
            }
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
            created.append(partial)
        }
        return created
    }

    /// Takes away the folders a copy made when it failed or was cancelled,
    /// if they're still empty (#279). Never a top-level folder, as in
    /// `removeEmptyFolders`.
    private func removeCreatedFolders(_ created: [CardPath]) {
        for folder in created.reversed() where folder.contains("/") {
            guard let url = try? pathGuard.check(folder, for: .delete),
                  Self.inEitherNameForm(url.path, Darwin.rmdir) == 0 else { return }
        }
    }

    // MARK: - Copying

    /// Copies a song from the Mac to the card safely (see file header).
    ///
    /// - Parameters:
    ///   - source: The Mac file. Opened read-only; never modified.
    ///   - destination: Card path to create or replace.
    ///   - pieces: The file to write as pieces of the source and new bytes
    ///     (an added cover, `EmbeddedCoverWriter`); `nil` copies the source as it is.
    ///   - onProgress: Called with the bytes written by each chunk.
    ///   - datesFrom: The file whose dates the copy gets, if not `source`.
    /// - Returns: The copy's size, and its stamp for the record.
    /// - Throws: Guard violations, `CardFileError`, `CancellationError`,
    ///   or file-system errors. The temp file is removed on any failure.
    @discardableResult
    func copyFromMac(source: URL, to destination: CardPath, pieces: [CopyPiece]? = nil, datesFrom: URL? = nil,
                     onProgress: (Int) -> Void = { _ in }) throws -> WrittenFile {
        // Approve both the temp file and the final destination up front.
        try createDirectory(tempFolder)
        let tempPath = "\(tempFolder)/\(UUID().uuidString).part"
        let tempURL = try pathGuard.check(tempPath, for: .write)
        let destinationURL = try pathGuard.check(destination, for: .write)
        let parent = (destination as NSString).deletingLastPathComponent
        let createdFolders = parent.isEmpty ? [] : try createDirectory(parent)

        do {
            let sourceAttributes = try FileManager.default.attributesOfItem(atPath: source.path)
            let sourceSize = (sourceAttributes[.size] as? NSNumber)?.uint64Value ?? 0
            let parts = pieces ?? [.source(offset: 0, length: sourceSize)]
            let expectedSize = parts.reduce(0) { $0 + $1.length }

            // Step 1: read-only source handle.
            let input: FileHandle
            do { input = try FileHandle(forReadingFrom: source) }
            catch { throw CardFileError.reading(error) }
            defer { try? input.close() }

            // Step 2: write the temp file chunk by chunk.
            guard FileManager.default.createFile(atPath: tempURL.path, contents: nil) else {
                if errno == ENOSPC { throw CardFileError.outOfSpace }
                throw CocoaError(.fileWriteUnknown)
            }
            let output = try FileHandle(forWritingTo: tempURL)
            var written: UInt64 = 0
            var hasher = FileHasher()
            do {
                // A pool per chunk: FileHandle's reads return autoreleased
                // buffers, which would otherwise pile up for the whole sync
                // (gigabytes) until macOS kills the app.
                for part in parts {
                    switch part {
                    case .bytes(let data):
                        try Task.checkCancellation()
                        try output.write(contentsOf: data)
                        hasher.add(data)
                        written += UInt64(data.count)
                        onProgress(data.count)
                    case .source(let offset, let length):
                        try input.seek(toOffset: offset)
                        var left = length
                        while left > 0 {
                            let count: Int = try autoreleasepool {
                                let want = Int(min(UInt64(Self.chunkSize), left))
                                guard let chunk = try input.read(upToCount: want), !chunk.isEmpty else { return 0 }
                                try Task.checkCancellation()
                                try output.write(contentsOf: chunk)
                                hasher.add(chunk)
                                return chunk.count
                            }
                            guard count > 0 else { break }
                            left -= UInt64(count)
                            written += UInt64(count)
                            onProgress(count)
                        }
                    }
                }
                // Step 3: make sure the bytes are on the card.
                try output.synchronize()
                try output.close()
            } catch {
                try? output.close()
                throw error
            }

            // Step 4: verify the size on the card.
            let tempSize = (try FileManager.default.attributesOfItem(atPath: tempURL.path)[.size] as? NSNumber)?
                .uint64Value ?? 0
            guard tempSize == expectedSize, written == expectedSize else {
                throw CardFileError.sizeMismatch(expected: expectedSize, actual: tempSize)
            }

            // Step 5: keep the original dates.
            let original = try datesFrom.map { try FileManager.default.attributesOfItem(atPath: $0.path) } ?? sourceAttributes
            var dates: [FileAttributeKey: Any] = [:]
            if let created = original[.creationDate] { dates[.creationDate] = created }
            if let modified = original[.modificationDate] { dates[.modificationDate] = modified }
            if !dates.isEmpty { try? FileManager.default.setAttributes(dates, ofItemAtPath: tempURL.path) }

            // Step 6: drop extended attributes, then atomic rename into place
            // (replaces an older copy).
            Self.removeExtendedAttributes(at: tempURL)
            try Self.rename(tempURL, to: destinationURL)

            // Step 7: remove a `._` companion if macOS made one anyway.
            removeAppleDoubleCompanion(of: destination)
            return WrittenFile(size: tempSize, stamp: stamp(hasher.finish(), at: destinationURL))
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            removeCreatedFolders(createdFolders)
            throw error
        }
    }

    /// The stamp for a file just written.
    private func stamp(_ sha: String, at url: URL) -> CardStamp {
        CardStamp(sha: sha, date: CardStamp.date(of: url) ?? Int(Date.now.timeIntervalSince1970))
    }

    /// Converts a song from the Mac onto the card (#14, #118): into a temp
    /// file on the Mac, then onto the card with `copyFromMac`.
    ///
    /// Not straight onto the card: the encoder goes back to fill in the
    /// file's header, so its bytes can't be hashed as they're written, and it
    /// doesn't say when they're really on the card. It takes no longer
    /// (measured, #346).
    ///
    /// - Parameters:
    ///   - source: The Mac file. Opened read-only; never modified.
    ///   - destination: Card path to create or replace.
    ///   - target: What to convert it to.
    ///   - tags: The library's tags, for sources that aren't MPEG-4.
    ///   - cover: A cover to add if the source has no artwork (#111).
    ///   - onFraction: Called with how much is done (0…1).
    /// - Returns: The converted file's size, and its stamp for the record.
    /// - Throws: Guard violations, `ConversionError`, `CardFileError`,
    ///   `CancellationError`. The temp files are removed on any failure.
    @discardableResult
    func convertFromMac(source: URL, to destination: CardPath, target: ConversionTarget, tags: ConversionTags,
                        cover: Data? = nil, onFraction: (Double) -> Void = { _ in }) async throws -> WrittenFile {
        // Refused before the slow part, not after it.
        _ = try pathGuard.check(destination, for: .write)
        // The decoder only gives a number for a file it may not read.
        do { try FileHandle(forReadingFrom: source).close() } catch { throw CardFileError.reading(error) }

        let made = FileManager.default.temporaryDirectory.appending(path: "QueueSync-\(UUID().uuidString).part")
        defer { try? FileManager.default.removeItem(at: made) }
        try await AudioConverter.convert(source, to: made, target: target, tags: tags, cover: cover,
                                         onFraction: onFraction)
        guard let size = SongFileFacts(of: made)?.size, size > 0 else { throw CardFileError.emptyConversion }
        return try copyFromMac(source: made, to: destination, datesFrom: source)
    }

    // MARK: - Moving and deleting

    /// Renames a card file from one approved path to another.
    ///
    /// - Throws: Guard violations or file-system errors. Refuses to
    ///   overwrite an existing file at the destination, but may give a file
    ///   other capitals: then both paths are that same file (#289).
    func move(_ source: CardPath, to destination: CardPath) throws {
        let sourceURL = try pathGuard.check(source, for: .delete)
        let destinationURL = try pathGuard.check(destination, for: .write)
        if isSameItem(source, destination) {
            try respell(sourceURL, as: (destination as NSString).lastPathComponent)
            removeAppleDoubleCompanion(of: destination)
            return
        }
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            throw CocoaError(.fileWriteFileExists)
        }
        let parent = (destination as NSString).deletingLastPathComponent
        if !parent.isEmpty { try createDirectory(parent) }
        try Self.rename(sourceURL, to: destinationURL)
        removeAppleDoubleCompanion(of: destination)
    }

    /// Gives a folder on the card a new name (#351) or other capitals
    /// (#289), with everything in it.
    ///
    /// - Parameter allowingNewName: `true` only for a photo album's
    ///   folder. Artist and album folders only get capitals.
    /// - Throws: Guard violations or file-system errors. Refuses a name
    ///   that's taken, another parent folder, and anything that isn't a folder.
    func renameFolder(_ rename: FolderRename, allowingNewName: Bool = false) throws {
        let source = try pathGuard.check(rename.from, for: .delete)
        _ = try pathGuard.check(rename.to, for: .createDirectory)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: source.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw CocoaError(.fileNoSuchFile)
        }
        let parents = [rename.from, rename.to].map { CardLayout.caseKey(($0 as NSString).deletingLastPathComponent) }
        guard parents[0] == parents[1],
              isSameItem(rename.from, rename.to) || (allowingNewName && !fileExists(at: rename.to)) else {
            throw CocoaError(.fileWriteFileExists)
        }
        try respell(source, as: (rename.to as NSString).lastPathComponent)
    }

    /// `true` if two paths that differ only in capitals are one item on the
    /// card, as FAT and exFAT have it. Never for two files.
    private func isSameItem(_ a: CardPath, _ b: CardPath) -> Bool {
        guard CardLayout.caseKey(a) == CardLayout.caseKey(b) else { return false }
        var first = stat(), second = stat()
        guard lstat(urlForReading(a).path, &first) == 0, lstat(urlForReading(b).path, &second) == 0 else { return false }
        return first.st_dev == second.st_dev && first.st_ino == second.st_ino
    }

    /// Renames an approved item to `name`, in the folder it's in. The guard
    /// gives an item that exists the name it has on the card, so the new one
    /// can't come from there.
    private func respell(_ item: URL, as name: String) throws {
        try Self.rename(item, to: item.deletingLastPathComponent().appending(path: name))
    }

    /// Deletes one card file.
    ///
    /// - Parameters:
    ///   - path: The file to delete.
    ///   - confirmedByUser: `true` only for card-only files the user chose
    ///     to delete in the confirmation dialog (allows paths outside the
    ///     app's folders, but never reserved items).
    func removeFile(_ path: CardPath, confirmedByUser: Bool = false) throws {
        let url = try pathGuard.check(path, for: confirmedByUser ? .deleteConfirmedByUser : .delete)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return }
        guard !isDirectory.boolValue else { throw CardFileError.notEmptyFolder(path) }
        try Self.unlink(url)
    }

    /// Removes empty folders left behind by moves/deletes, walking up from
    /// `path`'s folder but never removing the top-level managed folder.
    ///
    /// Only truly empty folders go (`rmdir` refuses non-empty ones), so a
    /// folder holding anything at all, even a `.DS_Store`, stays.
    func removeEmptyFolders(above path: CardPath) {
        var folder = (path as NSString).deletingLastPathComponent
        while folder.contains("/") {
            guard let url = try? pathGuard.check(folder, for: .delete),
                  Self.inEitherNameForm(url.path, Darwin.rmdir) == 0 else { return }
            folder = (folder as NSString).deletingLastPathComponent
        }
    }

    // MARK: - Small files (photos, covers, playlists, manifest)

    /// Writes data to a card file via a temp file, a flush and a rename, so
    /// that a pulled card or lost power can't leave half a file under its
    /// real name (#363). One flush per file: on a slow card it added no
    /// time that could be measured. For the sync record it's only a
    /// safeguard: macOS seems to write a file out when it's closed anyway,
    /// and a failing card can still damage it (#349). Then removes
    /// the `._` companion macOS may make for it on a FAT or exFAT card
    /// (some players choke on them, e.g. the Snowsky Echo Mini's scan).
    ///
    /// - Parameter leavingCompanion: `true` leaves the companion, for a file
    ///   written as one of many (#287). The caller must then add `path` to a
    ///   `CompanionBatch`, and empty it once they're all written, or the
    ///   writing stopped.
    /// - Returns: The file's stamp for the record.
    @discardableResult
    func writeAtomically(_ data: Data, to path: CardPath, leavingCompanion: Bool = false) throws -> CardStamp {
        try createDirectory(tempFolder)
        let tempURL = try pathGuard.check("\(tempFolder)/\(UUID().uuidString).part", for: .write)
        let destinationURL = try pathGuard.check(path, for: .write)
        let parent = (path as NSString).deletingLastPathComponent
        if !parent.isEmpty { try createDirectory(parent) }
        do {
            try data.write(to: tempURL)
            do {
                let written = try FileHandle(forWritingTo: tempURL)
                defer { try? written.close() }
                try flush(written)
            }
            try Self.rename(tempURL, to: destinationURL)
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            throw error
        }
        if !leavingCompanion { removeAppleDoubleCompanion(of: path) }
        return stamp(FileHasher.sha(of: data), at: destinationURL)
    }

#if FIRMWARE_INSTALL

    // MARK: - Firmware file

    /// The size of `update.tar` at the card root, or `nil` if there's none.
    func firmwareUpdateFileSize() -> UInt64? {
        fileSize(at: PathGuard.firmwareFileName(for: pathGuard.profile))
    }

    /// Puts a checked firmware file on the card as `update.tar`.
    ///
    /// Steps: copy into `.queuesync/tmp/` (the same safe copy songs use), read
    /// the copy back from the card and compare its SHA-256 with the Mac
    /// file's, then rename it into place at the card root (replacing an
    /// older `update.tar`) and tidy any `._update.tar`.
    ///
    /// - Parameters:
    ///   - source: The `update.tar` on the Mac, already checked by
    ///     `FirmwareImage.inspect`.
    ///   - expectedSHA256: The source's SHA-256 (lowercase hex).
    ///   - onProgress: Called with bytes copied, then bytes re-read.
    /// - Throws: Guard violations, `FirmwareImageError.checksumMismatch`,
    ///   `CancellationError` or file errors. Nothing is left in place on failure.
    func placeFirmwareUpdate(from source: URL, expectedSHA256: String,
                             onProgress: (Int) -> Void = { _ in }) throws {
        let target = try pathGuard.checkFirmwareUpdateFile(for: .write)
        let staged = "\(tempFolder)/firmware-\(UUID().uuidString).part"
        try copyFromMac(source: source, to: staged, onProgress: onProgress)
        let stagedURL = try pathGuard.check(staged, for: .delete)
        do {
            let copied = try FirmwareImage.sha256(of: stagedURL, onProgress: onProgress)
            guard copied == expectedSHA256.lowercased() else { throw FirmwareImageError.checksumMismatch }
            Self.removeExtendedAttributes(at: stagedURL)
            // Re-check right before the rename: the card must still be the card.
            _ = try pathGuard.checkFirmwareUpdateFile(for: .write)
            try Self.rename(stagedURL, to: target)
        } catch {
            try? FileManager.default.removeItem(at: stagedURL)
            throw error
        }
        if let companion = try? pathGuard.checkFirmwareUpdateCompanion() {
            _ = Darwin.unlink(companion.path)
        }
    }

    /// Deletes `update.tar` from the card root (and its `._` companion).
    func removeFirmwareUpdate() throws {
        let url = try pathGuard.checkFirmwareUpdateFile(for: .delete)
        if let companion = try? pathGuard.checkFirmwareUpdateCompanion() {
            _ = Darwin.unlink(companion.path)
        }
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

#endif

    // MARK: - Q2 Pod data

    /// Puts files from a Q2 Pod data backup back on the card.
    ///
    /// Each file is copied into `.queuesync/tmp/` with the usual safe copy,
    /// then renamed onto its place, approved by `PathGuard.checkPodDataPath`
    /// (so only Q2 Pod's data paths can be written). Existing files there
    /// are replaced.
    ///
    /// - Parameters:
    ///   - backupFolder: The backup on the Mac (only read).
    ///   - files: The backed-up card paths to restore.
    /// - Returns: How many files were restored.
    /// - Throws: Guard violations or file errors (stops at the first).
    @discardableResult
    func restorePodData(from backupFolder: URL, files: [CardPath]) throws -> Int {
        // First, as its folders are made before the first copy.
        try createDirectory(tempFolder)
        var restored = 0
        for path in files {
            try Task.checkCancellation()
            let target = try pathGuard.checkPodDataPath(path, for: .write)
            // Parent folders, each approved (e.g. ".q2", "EQ/Presets").
            var built: [String] = []
            for component in path.split(separator: "/").dropLast().map(String.init) {
                built.append(component)
                let folder = try pathGuard.checkPodDataPath(built.joined(separator: "/"), for: .createDirectory)
                if !FileManager.default.fileExists(atPath: folder.path) {
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
                }
            }
            let staged = "\(tempFolder)/restore-\(UUID().uuidString).part"
            try copyFromMac(source: backupFolder.appending(path: path), to: staged)
            let stagedURL = try pathGuard.check(staged, for: .delete)
            do {
                Self.removeExtendedAttributes(at: stagedURL)
                _ = try pathGuard.checkPodDataPath(path, for: .write) // still the card, still a plain file
                try Self.rename(stagedURL, to: target)
            } catch {
                try? FileManager.default.removeItem(at: stagedURL)
                throw error
            }
            restored += 1
        }
        return restored
    }

    // MARK: - AppleDouble companions

    /// What happened when tidying a `._` companion.
    enum CompanionRemoval: Equatable {
        /// There was no companion file.
        case none
        /// The companion was deleted.
        case removed
        /// It couldn't be deleted; the reason goes in the sync log.
        case failed(String)
    }

    /// Deletes the `._` companion of a managed file, if there is one.
    ///
    /// - Parameter path: The main file, e.g. `"Music/A/B/01 X.m4a"`.
    /// - Returns: What happened, so the sync log can explain failures.
    @discardableResult
    func removeAppleDoubleCompanion(of path: CardPath) -> CompanionRemoval {
        let folder = (path as NSString).deletingLastPathComponent
        let name = (path as NSString).lastPathComponent
        let companionPath = urlForReading(folder.isEmpty ? "._\(name)" : "\(folder)/._\(name)").path
        // `lstat` returns -1 when there's nothing there: the normal case.
        var info = stat()
        guard lstat(companionPath, &info) == 0 else { return .none }
        do {
            let companion = try pathGuard.checkAppleDoubleCompanion(of: path)
            guard Self.inEitherNameForm(companion.path, Darwin.unlink) == 0 else {
                return .failed("\(path): \(ErrorDetail.posix(errno))")
            }
            return .removed
        } catch {
            return .failed("\(path): \(ErrorDetail.forLog(error))")
        }
    }

    /// Files written with `leavingCompanion`, whose `._` companions are
    /// deleted together (#287).
    struct CompanionBatch {
        /// The most companions left on the card at once. Each takes at least
        /// one allocation block, which a full card may not have for thousands.
        static let limit = 100
        private var paths: [CardPath] = []

        /// Adds a file just written; the `limit`th deletes them all.
        mutating func add(_ path: CardPath, on fileSystem: CardFileSystem) {
            paths.append(path)
            if paths.count >= Self.limit { removeCompanions(on: fileSystem) }
        }

        /// Deletes the companions, each approved on its own. One that can't
        /// be deleted is left to the end-of-sync sweep, which logs why.
        mutating func removeCompanions(on fileSystem: CardFileSystem) {
            for path in paths { fileSystem.removeAppleDoubleCompanion(of: path) }
            paths = []
        }
    }

    /// What the end-of-sync `._` sweep did.
    struct StrayAppleDoubleSweep: Equatable {
        var removed = 0
        /// Files that looked like `._` files but couldn't be removed, with
        /// the reason, for the sync log.
        var failures: [String] = []
    }

    /// Deletes every macOS `._` file in Music/ (any depth), directly in the
    /// playlist folder, and in the audiobook, podcast and photo folders
    /// (down to `<folder>/<group>/<file>`), including ones next to files
    /// copied in Finder and ones whose file is gone; and, at the top of the
    /// card, those folders' own companions (#261). Hidden folders are never
    /// entered, and each file must pass `PathGuard.checkStrayAppleDouble`.
    ///
    /// - Returns: How many were removed, and why any couldn't be.
    func removeStrayAppleDoubleFiles() -> StrayAppleDoubleSweep {
        var sweep = StrayAppleDoubleSweep()
        let profile = pathGuard.profile
        var candidates: [CardPath] = []

        // Foundation's directory listings silently leave out `._` files, so
        // folders are read with `readdir`. Music/ is walked recursively,
        // never entering hidden folders or following symlinks.
        var folders: [CardPath] = [profile.musicFolderName]
        while let folder = folders.popLast() {
            for (name, kind) in Self.rawEntries(of: urlForReading(folder).path) {
                if kind == DT_DIR {
                    if !name.hasPrefix(".") { folders.append("\(folder)/\(name)") }
                } else if kind == DT_REG, name.hasPrefix("._") {
                    candidates.append("\(folder)/\(name)")
                }
            }
        }
        // The playlist folder, top level only, if the player has one (the
        // walk above already covered playlists inside the music folder, #180).
        if let playlists = profile.playlists, !profile.playlistsInMusicFolder {
            let playlistFolder = playlists.folderName
            let ext = "." + playlists.format.fileExtension.lowercased()
            for (name, kind) in Self.rawEntries(of: urlForReading(playlistFolder).path)
            where kind == DT_REG && name.hasPrefix("._") {
                // At the top of the card (#163), only playlist companions.
                if playlistFolder.isEmpty {
                    if name.lowercased().hasSuffix(ext) { candidates.append(name) }
                } else {
                    candidates.append("\(playlistFolder)/\(name)")
                }
            }
        }

        // The audiobook, podcast and photo folders, two levels. Two kinds
        // may share one folder (#184), so each is read once.
        var seen: Set<String> = [profile.musicFolderName.lowercased()]
        for rule in profile.contentFolderRules where seen.insert(rule.folderName.lowercased()).inserted {
            for (name, kind) in Self.rawEntries(of: urlForReading(rule.folderName).path) {
                let path = "\(rule.folderName)/\(name)"
                if kind == DT_REG, name.hasPrefix("._") {
                    candidates.append(path)
                } else if kind == DT_DIR, !profile.reservedItems.isReservedInside(components: [rule.folderName, name]) {
                    for (file, kind) in Self.rawEntries(of: urlForReading(path).path)
                    where kind == DT_REG && file.hasPrefix("._") {
                        candidates.append("\(path)/\(file)")
                    }
                }
            }
        }
        // The top of the card: only our own folders' companions.
        for (name, kind) in Self.rawEntries(of: urlForReading("").path)
        where kind == DT_REG && pathGuard.isOwnFolderCompanion(name) {
            candidates.append(name)
        }

        // A plain file someone named "._…" that isn't macOS metadata is
        // simply left alone (not an error); the guard re-checks the rest.
        for path in candidates where PathGuard.startsWithAppleDoubleMagic(urlForReading(path).path) {
            do {
                let url = try pathGuard.checkStrayAppleDouble(path)
                if Self.inEitherNameForm(url.path, Darwin.unlink) == 0 {
                    sweep.removed += 1
                } else {
                    sweep.failures.append("\(path): \(ErrorDetail.posix(errno))")
                }
            } catch {
                sweep.failures.append("\(path): \(ErrorDetail.forLog(error))")
            }
        }
        return sweep
    }

    /// Every entry in a folder (except "." and "..") with its `d_type`,
    /// read with `readdir`, which, unlike `FileManager`, includes `._`
    /// files. Empty if the folder can't be opened.
    static func rawEntries(of folderPath: String) -> [(name: String, kind: Int32)] {
        guard let dir = opendir(folderPath) else { return [] }
        defer { closedir(dir) }
        var entries: [(name: String, kind: Int32)] = []
        while let entry = readdir(dir) {
            let name = withUnsafeBytes(of: entry.pointee.d_name) { raw in
                String(decoding: raw.prefix(Int(entry.pointee.d_namlen)), as: UTF8.self)
            }
            guard name != ".", name != ".." else { continue }
            var kind = Int32(entry.pointee.d_type)
            if kind == DT_UNKNOWN {
                // Some file systems don't fill in d_type: ask lstat.
                var info = stat()
                if lstat(folderPath + "/" + name, &info) == 0 {
                    kind = (info.st_mode & S_IFMT) == S_IFDIR ? DT_DIR : DT_REG
                }
            }
            entries.append((name, kind))
        }
        return entries
    }

    /// Removes every extended attribute from a file we just created on the
    /// card (so macOS has nothing to put in a `._` companion).
    /// Attributes macOS won't let us remove are simply left; step 7 then
    /// cleans up the companion file instead.
    ///
    /// - Parameter url: An approved card file.
    static func removeExtendedAttributes(at url: URL) {
        // First ask for the size of the name list, then fetch it. Names are
        // C strings separated by NUL bytes.
        let size = listxattr(url.path, nil, 0, XATTR_NOFOLLOW)
        guard size > 0 else { return }
        var buffer = [CChar](repeating: 0, count: size)
        guard listxattr(url.path, &buffer, size, XATTR_NOFOLLOW) == size else { return }
        let names = buffer.split(separator: 0).map { String(decoding: $0.map { UInt8(bitPattern: $0) }, as: UTF8.self) }
        for name in names {
            _ = removexattr(url.path, name, XATTR_NOFOLLOW)
        }
    }

    /// What `cleanTempFolder` will free: temp files from an interrupted sync.
    func leftoverTempBytes() -> Int64 {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: urlForReading(tempFolder).path)) ?? []
        return names.filter { $0.hasSuffix(".part") }
            .reduce(0) { $0 + Int64(fileSize(at: "\(tempFolder)/\($1)") ?? 0) }
    }

    /// Deletes leftover temp files from an interrupted sync, and the `._`
    /// file macOS makes for the temp folder itself: the sweep never enters
    /// hidden folders (#362).
    func cleanTempFolder() {
        defer {
            let state = pathGuard.profile.appStateFolderName
            if PathGuard.startsWithAppleDoubleMagic(urlForReading("\(state)/._tmp").path) {
                removeAppleDoubleCompanion(of: tempFolder)
            }
        }
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: urlForReading(tempFolder).path) else { return }
        for name in names where name.hasSuffix(".part") {
            if let url = try? pathGuard.check("\(tempFolder)/\(name)", for: .delete) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    /// POSIX `rename`, which replaces the destination in one step. Both URLs
    /// must already be approved by the guard. The source is tried in both
    /// Unicode forms (see `inEitherNameForm`).
    private static func rename(_ source: URL, to destination: URL) throws {
        let result = destination.path.withCString { target in
            inEitherNameForm(source.path) { Darwin.rename($0, target) }
        }
        guard result == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }

    // MARK: - Accented names (Unicode forms)

    /// Deletes one approved card file with `unlink`, trying both Unicode
    /// forms of its name (see `inEitherNameForm`).
    ///
    /// - Throws: `POSIXError` with the reason (e.g. `ENOENT`, `EIO`).
    static func unlink(_ url: URL) throws {
        guard inEitherNameForm(url.path, Darwin.unlink) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    /// Runs a POSIX call that removes or renames a name, first with the path
    /// composed (NFC), then, if that finds nothing (`ENOENT`), decomposed (NFD).
    ///
    /// WHY: macOS's exFAT driver FINDS a name in either form (`stat` works),
    /// but REMOVES it only in the form it was stored in, usually composed.
    /// `FileManager` and `readdir` hand us decomposed names, so `unlink`,
    /// `rmdir` and `rename` failed with "No such file or directory" for any
    /// accented name (issue #26). Plain ASCII names are the same in both
    /// forms and are tried once.
    ///
    /// - Parameters:
    ///   - path: An approved absolute card path.
    ///   - call: e.g. `Darwin.unlink`; returns 0 on success, sets `errno`.
    /// - Returns: The call's result; `errno` is from the last attempt.
    static func inEitherNameForm(_ path: String, _ call: (UnsafePointer<CChar>) -> Int32) -> Int32 {
        let composed = path.precomposedStringWithCanonicalMapping
        let decomposed = path.decomposedStringWithCanonicalMapping
        // Compare bytes: Swift's `==` treats the two forms as equal.
        var forms = [composed]
        if !decomposed.utf8.elementsEqual(composed.utf8) { forms.append(decomposed) }
        var result: Int32 = -1
        var error: Int32 = 0
        for form in forms {
            (result, error) = form.withCString { (call($0), errno) }
            if result == 0 || error != ENOENT { break }
        }
        errno = error
        return result
    }
}
