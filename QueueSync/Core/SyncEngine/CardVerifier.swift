//
//  CardVerifier.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  "Verify Card": reads every song QueueSync put on the card and compares it,
//  byte for byte, with the song on the Mac, to catch files a microSD card
//  damaged silently. Damaged or missing songs can then be copied again
//  (`repairPlan`, applied by the normal `SyncExecutor`).
//
//  WHAT'S CHECKED
//  Songs in the manifest whose Mac file is available and unchanged since it
//  was copied. A song changed on the Mac is skipped (the next sync updates
//  it anyway), as is one whose Mac file isn't there (e.g. a disconnected
//  music drive), or can't be opened until its drive or folder is allowed
//  (#284). Converted copies and copies with a cover added inside
//  (#111) aren't the Mac's bytes, so they're skipped too.
//  Music can rewrite a song's file (e.g. to add artwork) and still report its
//  old size and date, so a sync doesn't notice. Those differ here, and are
//  reported as changed on the Mac, not as damage (`macFileChanged`).
//
//  SAFETY
//  Read-only: the Mac file is opened read-only, the card file is only read.
//  Nothing changes until the user chooses to re-copy.
//

import Foundation

/// One song that failed the check.
struct VerifyProblem: Sendable, Hashable, Identifiable {
    enum Kind: String, Sendable {
        /// The bytes on the card differ from the Mac file.
        case damaged
        /// The card file has the wrong size.
        case wrongSize
        /// The card file is gone.
        case missing
        /// The card file couldn't be read.
        case unreadable
        /// The Mac's file changed after the copy, without Music noticing.
        case changedOnMac
    }
    let trackID: PersistentID
    let path: CardPath
    let title: String
    let kind: Kind
    var id: PersistentID { trackID }

    /// For the results list.
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    func explanation(on drive: String) -> String {
        switch kind {
        case .damaged: return "Damaged: the \(drive)'s copy differs from your Mac's"
        case .wrongSize: return "Damaged: the \(drive)'s copy is the wrong size"
        case .missing: return "Missing from the \(drive)"
        case .unreadable: return "The \(drive)'s copy couldn't be read"
        case .changedOnMac: return "Changed on your Mac since it was copied"
        }
    }
}

/// What a check found.
struct VerifyResult: Sendable, Equatable {
    /// Songs checked and found identical.
    var verified = 0
    /// Songs that failed.
    var problems: [VerifyProblem] = []
    /// Skipped: changed on the Mac since copying (the next sync updates them).
    var skippedChanged = 0
    /// Skipped: converted on the way (#14, #118), so not the same bytes as the Mac file.
    var skippedConverted = 0
    /// Skipped: a cover was added inside the copy (#111), so not the same bytes as the Mac file.
    var skippedCovered = 0
    /// Skipped: the Mac file isn't available (cloud-only, missing, drive off).
    var skippedNoMacFile = 0
    /// Skipped: QueueSync may not open the Mac file (#284), by the reason
    /// that names its drive or folder (`Track.unavailableReason`).
    var skippedNoAccess: [String: Int] = [:]
    /// Bytes read from the card.
    var bytesRead: UInt64 = 0
    /// `true` if the user stopped it early.
    var wasCancelled = false

    /// `true` if any problem is the drive's, not just a song changed on the Mac.
    var foundDamage: Bool { problems.contains { $0.kind != .changedOnMac } }
}

/// Progress for the UI.
struct VerifyProgress: Sendable, Equatable {
    var bytesDone: UInt64 = 0
    var totalBytes: UInt64 = 0
    var songsDone = 0
    var totalSongs = 0
    var current = ""
    var fraction: Double { totalBytes == 0 ? 0 : min(1, Double(bytesDone) / Double(totalBytes)) }
}

/// Checks the card's songs against the Mac.
enum CardVerifier {

    /// Compares every checkable managed song.
    ///
    /// - Parameters:
    ///   - manifest: The card's manifest.
    ///   - tracks: The Mac library's tracks, by ID.
    ///   - fileSystem: The card (read only).
    ///   - onProgress: Called after each chunk (from the calling thread).
    /// - Returns: What was found. Cancelling returns what was found so far.
    static func verify(manifest: SyncManifest, tracks: [PersistentID: Track], fileSystem: CardFileSystem,
                       onProgress: (VerifyProgress) -> Void = { _ in }) -> VerifyResult {
        var result = VerifyResult()
        var checkable: [(id: PersistentID, entry: SyncManifest.Entry, track: Track, source: URL)] = []
        for (id, entry) in manifest.entries.sorted(by: { SortKey.compare($0.value.path, $1.value.path) }) {
            if let track = tracks[id], track.availability == .noAccess {
                result.skippedNoAccess[track.unavailableReason, default: 0] += 1
                continue
            }
            guard let track = tracks[id], track.isCopyable, let source = track.fileURL else {
                result.skippedNoMacFile += 1
                continue
            }
            // Copied again after the last library read: that read's size and
            // date are out of date, but the file is the one that was copied.
            if changedOnMac(track: track, entry: entry),
               changedOnMac(track: track.withCurrentFileFacts(), entry: entry) {
                result.skippedChanged += 1
                continue
            }
            if entry.conversion != nil {
                result.skippedConverted += 1
                continue
            }
            if entry.embeddedCover != nil {
                result.skippedCovered += 1
                continue
            }
            checkable.append((id, entry, track, source))
        }

        var progress = VerifyProgress(totalBytes: checkable.reduce(0) { $0 + $1.track.fileSize },
                                      totalSongs: checkable.count)
        onProgress(progress)
        var expectedDone: UInt64 = 0
        for item in checkable {
            if Task.isCancelled { result.wasCancelled = true; break }
            progress.current = item.track.title
            onProgress(progress)
            let card = fileSystem.urlForReading(item.entry.path)
            var kind = compare(card: card, mac: item.source, expectedSize: item.track.fileSize) { bytes in
                progress.bytesDone += UInt64(bytes)
                result.bytesRead += UInt64(bytes)
                onProgress(progress)
            }
            if Task.isCancelled && kind == nil { result.wasCancelled = true; break }
            if kind == .wrongSize || kind == .damaged, macFileChanged(card: card, mac: item.source, entry: item.entry) {
                kind = .changedOnMac
            }
            switch kind {
            case nil: result.verified += 1
            case .some(let kind):
                result.problems.append(VerifyProblem(trackID: item.id, path: item.entry.path,
                                                     title: item.track.title, kind: kind))
            }
            progress.songsDone += 1
            // Keep the byte total honest when a file was cut short.
            expectedDone += item.track.fileSize
            progress.bytesDone = max(progress.bytesDone, expectedDone)
            onProgress(progress)
        }
        return result
    }

    /// Compares one card file with its Mac file.
    ///
    /// - Returns: `nil` if identical, otherwise what's wrong. A cancelled
    ///   comparison returns `nil` (the caller checks `Task.isCancelled`).
    static func compare(card: URL, mac: URL, expectedSize: UInt64, onBytes: (Int) -> Void = { _ in }) -> VerifyProblem.Kind? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: card.path) else { return .missing }
        let cardSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
        let macSize = ((try? FileManager.default.attributesOfItem(atPath: mac.path))?[.size] as? NSNumber)?.uint64Value
            ?? expectedSize
        guard cardSize == macSize else { return .wrongSize }
        guard let cardHandle = try? FileHandle(forReadingFrom: card) else { return .unreadable }
        defer { try? cardHandle.close() }
        // Read from the card itself, not from macOS's file cache: songs
        // copied earlier in this session may still be cached, and a check
        // against the cache would miss damage on the card.
        _ = fcntl(cardHandle.fileDescriptor, F_NOCACHE, 1)
        guard let macHandle = try? FileHandle(forReadingFrom: mac) else { return nil } // Mac side unreadable: can't judge
        defer { try? macHandle.close() }
        // One step per chunk pair: keep going, or stop with an answer.
        enum Step { case next(Int), done(VerifyProblem.Kind?) }
        while true {
            if Task.isCancelled { return nil }
            // FileHandle's reads hand back autoreleased buffers. Without a
            // pool per chunk they pile up until the whole check ends: a
            // full card's worth of memory, until macOS kills the app.
            let step: Step = autoreleasepool {
                let cardChunk: Data
                do { cardChunk = try cardHandle.read(upToCount: 1 << 20) ?? Data() } catch { return .done(.unreadable) }
                let macChunk = (try? macHandle.read(upToCount: 1 << 20)) ?? Data()
                if cardChunk.isEmpty && macChunk.isEmpty { return .done(nil) }
                if cardChunk != macChunk { return .done(.damaged) }
                return .next(cardChunk.count)
            }
            switch step {
            case .next(let count): onBytes(count)
            case .done(let answer): return answer
            }
        }
    }

    /// For a copy that differs from the Mac's file: `true` if the Mac's file
    /// is what changed. The copy still has the size it was written with, and
    /// the Mac's file has another size or was modified after the copy.
    static func macFileChanged(card: URL, mac: URL, entry: SyncManifest.Entry) -> Bool {
        func attributes(_ url: URL) -> [FileAttributeKey: Any]? {
            try? FileManager.default.attributesOfItem(atPath: url.path)
        }
        guard let onCard = (attributes(card)?[.size] as? NSNumber)?.uint64Value, onCard == entry.cardSize,
              let macAttributes = attributes(mac),
              let macSize = (macAttributes[.size] as? NSNumber)?.uint64Value else { return false }
        if macSize != entry.cardSize { return true }
        guard let modified = macAttributes[.modificationDate] as? Date else { return false }
        // Dates go through JSON, so allow sub-second rounding.
        return modified.timeIntervalSince(entry.syncedAt) > 1
    }

    /// `true` if the song's file had changed since it was copied when the
    /// library was last read. Changes after that: `macFileChanged`.
    static func changedOnMac(track: Track, entry: SyncManifest.Entry) -> Bool {
        if track.fileSize != entry.sourceSize { return true }
        guard let now = track.modifiedDate, let then = entry.sourceModified else { return false }
        return abs(now.timeIntervalSince(then)) > 1
    }

    /// Why a song is copied again, for the log.
    private static func repairReason(_ kind: VerifyProblem.Kind, on drive: String) -> String {
        switch kind {
        case .missing: "Missing from the \(drive)"
        case .changedOnMac: "Changed on your Mac"
        case .damaged, .wrongSize, .unreadable: "Damaged on the \(drive)"
        }
    }

    /// A plan that copies the failed songs again, over their card copies.
    ///
    /// - Parameters:
    ///   - problems: From `verify`.
    ///   - tracks: The library's tracks, by ID.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    /// - Returns: A plan with only those copies.
    static func repairPlan(for problems: [VerifyProblem], tracks: [PersistentID: Track], on drive: String) -> SyncPlan {
        var plan = SyncPlan()
        for problem in problems {
            // The file as it is now, not at the last library read: that's
            // what's copied, and what the next sync compares with.
            guard let track = tracks[problem.trackID]?.withCurrentFileFacts(), track.isCopyable else { continue }
            plan.copies.append(CopyOperation(kind: .update, track: track, destination: problem.path,
                                             obsoletePath: nil,
                                             reason: repairReason(problem.kind, on: drive)))
            plan.tracksByID[track.id] = track
        }
        return plan
    }
}
