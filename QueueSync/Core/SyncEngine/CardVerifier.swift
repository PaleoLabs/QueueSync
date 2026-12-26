//
//  CardVerifier.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  "Verify Card": reads every file QueueSync put on the card (songs,
//  audiobooks, podcast episodes, photos, covers and playlists) and checks
//  that it's still what was written, to catch files a microSD card damaged
//  silently (#346). `CardRepair` then plans making the bad ones again.
//
//  HOW A FILE IS JUDGED
//  With a stamp in the record (`CardStamp`), the Mac isn't needed:
//  • the same bytes: fine, whatever happened to the Mac's file since;
//  • other bytes, same date: damaged;
//  • other bytes, another date: somebody changed it on the card. It's only
//    counted, never replaced.
//  Without one (a file that was already on the card, or a record from before
//  stamps), a plain copy is compared with the Mac's file, byte for byte. A
//  file that isn't a plain copy, or whose Mac file is gone, changed or can't
//  be read, isn't checked, and the result says why (#329, #352, #359).
//
//  FROM THE CARD, NOT FROM MEMORY
//  macOS keeps what was just written in memory and answers reads from there,
//  even with `F_NOCACHE`: a check right after a sync passed damaged files.
//  `openOnCard` makes it forget the file first.
//
//  SAFETY
//  Read-only: Mac files are opened read-only, card files are only read.
//  Nothing changes until the user chooses to fix them.
//

import Darwin
import Foundation

/// One file in QueueSync's record of the card.
enum CardFileRef: Sendable, Hashable {
    case song(PersistentID)
    /// One part of a book, by its path.
    case audiobook(String, CardPath)
    case episode(String)
    /// By its manifest key (`PhotoPlanner.key`).
    case photo(String)
    case cover(CardPath)
    case playlist(PersistentID)
}

/// One file that failed the check.
struct VerifyProblem: Sendable, Hashable, Identifiable {
    enum Kind: String, Sendable {
        /// Its bytes aren't the ones that were written.
        case damaged
        /// It's gone.
        case missing
        /// It couldn't be read.
        case unreadable
    }
    let file: CardFileRef
    let path: CardPath
    let title: String
    let kind: Kind
    var id: CardFileRef { file }

    /// For the results list.
    var explanation: String {
        switch kind {
        case .damaged: "Damaged"
        case .missing: "Missing"
        case .unreadable: "Can't be read"
        }
    }
}

/// What a check found.
struct VerifyResult: Sendable, Equatable {
    /// Files checked and found as they were written.
    var verified = 0
    /// Files that failed.
    var problems: [VerifyProblem] = []
    /// Files somebody changed on the card.
    var changedOnCard: [CardPath] = []
    /// Files not checked, counted by reason.
    var notChecked: [String: Int] = [:]
    /// Bytes read from the card.
    var bytesRead: UInt64 = 0
    /// Files gone through, of how many, as the progress counts them.
    var filesDone = 0
    var totalFiles = 0
    /// `true` if the user stopped it early.
    var wasCancelled = false
    /// `true` if the card went away, which ended the check.
    var wasDisconnected = false
}

/// Progress for the UI.
struct VerifyProgress: Sendable, Equatable {
    var bytesDone: UInt64 = 0
    var totalBytes: UInt64 = 0
    var filesDone = 0
    var totalFiles = 0
    var current = ""
    var fraction: Double { totalBytes == 0 ? 0 : min(1, Double(bytesDone) / Double(totalBytes)) }
}

/// What's on the Mac, for files without a stamp and for making files again.
struct VerifySources: Sendable {
    var tracks: [PersistentID: Track] = [:]
    var playlists: [PersistentID: Playlist] = [:]
    var books: [Audiobook] = []
    var shows: [PodcastShow] = []
    var photos: [String: PhotoAsset] = [:]
    /// Why a kind's library wasn't read.
    var unread: [ContentKind: String] = [:]

    /// A file the Mac no longer has, in the same words for every kind.
    static let gone = "No longer on your Mac"

    func reasonGone(_ kind: ContentKind) -> String { unread[kind] ?? Self.gone }

    /// The part of a book that's at `path` on the card.
    func part(of book: Audiobook, at path: CardPath, nameBytes: Int) -> AudiobookPart? {
        let name = CardLayout.caseKey((path as NSString).lastPathComponent)
        return zip(book.parts, AudiobookPlanner.partNames(book, nameBytes: nameBytes))
            .first { CardLayout.caseKey($1) == name }?.0
    }

    func episode(_ id: String) -> PodcastEpisode? {
        shows.lazy.flatMap(\.episodes).first { $0.id == id }
    }
}

/// Checks the files QueueSync put on the card.
enum CardVerifier {

    /// Reasons a file isn't checked (`Track.unavailableReason` has more).
    static let noStamp = "Copied without a fingerprint"
    static let changedOnMac = "Changed on your Mac since it was copied"
    static let macUnreadable = "The file on your Mac couldn't be read"

    /// A file to check, from the record.
    private struct Item {
        let file: CardFileRef
        let path: CardPath
        let title: String
        /// Its size when written; `nil` if the record doesn't say.
        var size: UInt64?
        var stamp: CardStamp?
    }

    /// Everything in the record, in the card's order.
    private static func items(in manifest: SyncManifest) -> [Item] {
        func name(_ path: CardPath) -> String { ((path as NSString).lastPathComponent as NSString).deletingPathExtension }
        var items = manifest.entries.map { id, entry in
            Item(file: .song(id), path: entry.path, title: entry.title, size: entry.cardSize, stamp: entry.stamp)
        }
        for (id, book) in manifest.audiobooks ?? [:] {
            items += book.files.map {
                Item(file: .audiobook(id, $0.path), path: $0.path, title: book.title, size: $0.cardSize, stamp: $0.stamp)
            }
        }
        items += (manifest.podcasts ?? [:]).map { id, episode in
            Item(file: .episode(id), path: episode.path, title: episode.title, size: episode.cardSize, stamp: episode.stamp)
        }
        items += (manifest.photos ?? [:]).map { key, photo in
            Item(file: .photo(key), path: photo.path, title: name(photo.path), size: photo.cardSize, stamp: photo.stamp)
        }
        items += (manifest.albumCovers ?? [:]).map { path, cover in
            let folder = ((path as NSString).deletingLastPathComponent as NSString).lastPathComponent
            return Item(file: .cover(path), path: path, title: "Cover for “\(folder)”", stamp: cover.stamp)
        }
        items += manifest.playlistFiles.map { id, path in
            Item(file: .playlist(id), path: path, title: name(path), stamp: manifest.playlistStamps?[id])
        }
        return items.sorted { SortKey.compare($0.path, $1.path) }
    }

    /// The kinds with files that can only be compared with the Mac's, so
    /// their library is worth reading before `verify`.
    static func kindsToCompare(in manifest: SyncManifest) -> Set<ContentKind> {
        var kinds = Set<ContentKind>()
        if manifest.entries.values.contains(where: { $0.stamp == nil && $0.isPlainCopy }) { kinds.insert(.music) }
        if (manifest.audiobooks ?? [:]).values.contains(where: { $0.files.contains { $0.stamp == nil } }) {
            kinds.insert(.audiobooks)
        }
        if (manifest.podcasts ?? [:]).values.contains(where: { $0.stamp == nil }) { kinds.insert(.podcasts) }
        return kinds
    }

    /// Checks every file in the record.
    ///
    /// - Parameters:
    ///   - manifest: The card's manifest.
    ///   - sources: What's on the Mac, for files without a stamp.
    ///   - only: Check just these files; `nil` checks all.
    ///   - fileSystem: The card (read only).
    ///   - onProgress: Called after each chunk (from the calling thread).
    /// - Returns: What was found. Cancelling returns what was found so far.
    static func verify(manifest: SyncManifest, sources: VerifySources = VerifySources(),
                       only: Set<CardFileRef>? = nil, fileSystem: CardFileSystem,
                       onProgress: (VerifyProgress) -> Void = { _ in }) -> VerifyResult {
        var result = VerifyResult()
        var toCheck: [(item: Item, mac: URL?)] = []
        for item in items(in: manifest) where only?.contains(item.file) ?? true {
            if item.stamp != nil { toCheck.append((item, nil)); continue }
            if !fileSystem.fileExists(at: item.path) {
                // A playlist that was imported can have been taken off again.
                if case .playlist = item.file, fileSystem.pathGuard.profile.importsPlaylists { continue }
                toCheck.append((item, nil))
                continue
            }
            switch macFile(for: item.file, manifest: manifest, sources: sources,
                           nameBytes: fileSystem.pathGuard.profile.nameRules.maximumBytes) {
            case .file(let url): toCheck.append((item, url))
            case .none(let reason): result.notChecked[reason, default: 0] += 1
            }
        }

        var progress = VerifyProgress(totalBytes: toCheck.reduce(0) { $0 + ($1.item.size ?? 0) },
                                      totalFiles: toCheck.count)
        result.totalFiles = toCheck.count
        onProgress(progress)
        var expectedDone: UInt64 = 0
        for (item, mac) in toCheck {
            if Task.isCancelled { result.wasCancelled = true; break }
            progress.current = item.title
            onProgress(progress)
            let card = fileSystem.urlForReading(item.path)
            func count(_ bytes: Int) {
                progress.bytesDone += UInt64(bytes)
                result.bytesRead += UInt64(bytes)
                onProgress(progress)
            }
            let found = if let mac { compare(card: card, mac: mac, onBytes: count) }
                else { check(card, stamp: item.stamp, size: item.size, onBytes: count) }
            guard let finding = found else { result.wasCancelled = true; break }
            // On a card that's gone, every file looks missing.
            if [.missing, .unreadable].contains(finding), !fileSystem.pathGuard.isCardConnected {
                result.wasDisconnected = true
                break
            }
            func problem(_ kind: VerifyProblem.Kind) {
                result.problems.append(VerifyProblem(file: item.file, path: item.path, title: item.title, kind: kind))
            }
            switch finding {
            case .same: result.verified += 1
            case .missing: problem(.missing)
            case .unreadable: problem(.unreadable)
            case .changedOnCard: result.changedOnCard.append(item.path)
            case .macUnreadable: result.notChecked[macUnreadable, default: 0] += 1
            case .different:
                if let mac, let copied = copyFacts(of: item.file, in: manifest),
                   macFileChanged(card: card, mac: mac, cardSize: copied.size, copiedAt: copied.date) {
                    result.notChecked[changedOnMac, default: 0] += 1
                } else {
                    problem(.damaged)
                }
            }
            progress.filesDone += 1
            result.filesDone += 1
            // Keep the byte total honest when a file was cut short.
            expectedDone += item.size ?? 0
            progress.bytesDone = max(progress.bytesDone, expectedDone)
            onProgress(progress)
        }
        return result
    }

    // MARK: - One file

    /// What reading one file showed.
    enum Finding: Sendable, Equatable {
        case same, different, missing, unreadable
        /// Other bytes, and saved since QueueSync wrote it.
        case changedOnCard
        case macUnreadable
    }

    /// Checks one card file against its stamp. `nil` if cancelled.
    static func check(_ card: URL, stamp: CardStamp?, size: UInt64?, onBytes: (Int) -> Void = { _ in }) -> Finding? {
        guard let facts = SongFileFacts(of: card), let date = CardStamp.date(of: card) else { return .missing }
        guard let stamp else { return .same } // Only a missing file gets here without one.
        let mismatch: Finding = stamp.isSameDate(date) ? .different : .changedOnCard
        if let size, facts.size != size { return mismatch }
        guard let handle = openOnCard(card) else { return .unreadable }
        defer { try? handle.close() }
        var hasher = FileHasher()
        while true {
            if Task.isCancelled { return nil }
            // A pool per chunk: FileHandle's reads are autoreleased and
            // would otherwise pile up for a whole card, until macOS kills
            // the app.
            let read: Int? = autoreleasepool {
                guard let chunk = try? handle.read(upToCount: CardFileSystem.chunkSize) ?? Data() else { return nil }
                hasher.add(chunk)
                return chunk.count
            }
            guard let read else { return .unreadable }
            if read == 0 { return hasher.finish() == stamp.sha ? .same : mismatch }
            onBytes(read)
        }
    }

    /// Compares one card file with its Mac file. `nil` if cancelled.
    static func compare(card: URL, mac: URL, onBytes: (Int) -> Void = { _ in }) -> Finding? {
        guard let onCard = SongFileFacts(of: card) else { return .missing }
        guard let macHandle = try? FileHandle(forReadingFrom: mac), let onMac = SongFileFacts(of: mac) else {
            return .macUnreadable
        }
        defer { try? macHandle.close() }
        guard onCard.size == onMac.size else { return .different }
        guard let cardHandle = openOnCard(card) else { return .unreadable }
        defer { try? cardHandle.close() }
        // One step per chunk pair: keep going, or stop with an answer.
        enum Step { case next(Int), done(Finding) }
        while true {
            if Task.isCancelled { return nil }
            let step: Step = autoreleasepool {
                guard let cardChunk = try? cardHandle.read(upToCount: CardFileSystem.chunkSize) ?? Data() else {
                    return .done(.unreadable)
                }
                guard let macChunk = try? macHandle.read(upToCount: CardFileSystem.chunkSize) ?? Data() else {
                    return .done(.macUnreadable)
                }
                if cardChunk.isEmpty && macChunk.isEmpty { return .done(.same) }
                return cardChunk == macChunk ? .next(cardChunk.count) : .done(.different)
            }
            switch step {
            case .next(let count): onBytes(count)
            case .done(let answer): return answer
            }
        }
    }

    /// Opens a card file so that reads come from the card.
    ///
    /// `F_NOCACHE` only keeps new reads out of memory: what's there already,
    /// such as a file copied a minute ago, is still used. So the file's pages
    /// are written out (`fsync`: some may not be yet) and dropped first.
    static func openOnCard(_ url: URL) -> FileHandle? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        let descriptor = handle.fileDescriptor
        _ = fcntl(descriptor, F_NOCACHE, 1)
        var info = stat()
        if fstat(descriptor, &info) == 0, info.st_size > 0, fsync(descriptor) == 0,
           let pages = mmap(nil, Int(info.st_size), PROT_READ, MAP_SHARED, descriptor, 0), pages != MAP_FAILED {
            msync(pages, Int(info.st_size), MS_INVALIDATE)
            munmap(pages, Int(info.st_size))
        }
        return handle
    }

    // MARK: - Without a stamp

    private enum MacFile { case file(URL), none(String) }

    /// The Mac file a copy without a stamp can be compared with, or why
    /// there's none.
    private static func macFile(for file: CardFileRef, manifest: SyncManifest, sources: VerifySources,
                                nameBytes: Int) -> MacFile {
        switch file {
        case .song(let id):
            guard let entry = manifest.entries[id], entry.isPlainCopy else { return .none(noStamp) }
            guard let track = sources.tracks[id] else { return .none(sources.reasonGone(.music)) }
            guard track.isCopyable, let url = track.fileURL else { return .none(track.unavailableReason) }
            // Copied again after the last library read: that read's size and
            // date are out of date, but the file is the one that was copied.
            if changedOnMac(track: track, entry: entry),
               changedOnMac(track: track.withCurrentFileFacts(), entry: entry) { return .none(changedOnMac) }
            return .file(url)
        case .audiobook(let id, let path):
            guard let book = sources.books.first(where: { $0.id == id }) else { return .none(sources.reasonGone(.audiobooks)) }
            guard book.availability == .available else { return .none(book.availability.reportDescription) }
            guard let part = sources.part(of: book, at: path, nameBytes: nameBytes) else { return .none(VerifySources.gone) }
            return .file(part.fileURL)
        case .episode(let id):
            guard let episode = sources.episode(id) else { return .none(sources.reasonGone(.podcasts)) }
            return episode.isEmptyFile ? .none(TrackAvailability.emptyFileReason) : .file(episode.fileURL)
        case .photo, .cover, .playlist:
            return .none(noStamp)
        }
    }

    /// A copy's size and when it was made, from the record.
    private static func copyFacts(of file: CardFileRef, in manifest: SyncManifest) -> (size: UInt64, date: Date)? {
        switch file {
        case .song(let id): manifest.entries[id].map { ($0.cardSize, $0.syncedAt) }
        case .audiobook(let id, let path):
            manifest.audiobooks?[id]?.files.first { $0.path == path }.map { ($0.cardSize, $0.syncedAt) }
        case .episode(let id): manifest.podcasts?[id].map { ($0.cardSize, $0.syncedAt) }
        case .photo, .cover, .playlist: nil
        }
    }

    /// For a copy that differs from the Mac's file: `true` if the Mac's file
    /// is what changed. The copy still has the size it was written with, and
    /// the Mac's file has another size or was modified after the copy.
    static func macFileChanged(card: URL, mac: URL, cardSize: UInt64, copiedAt: Date) -> Bool {
        guard let onCard = SongFileFacts(of: card), onCard.size == cardSize,
              let onMac = SongFileFacts(of: mac) else { return false }
        if onMac.size != cardSize { return true }
        // Dates go through JSON, so allow sub-second rounding.
        return onMac.modified.timeIntervalSince(copiedAt) > 1
    }

    /// `true` if the song's file had changed since it was copied when the
    /// library was last read. Changes after that: `macFileChanged`.
    static func changedOnMac(track: Track, entry: SyncManifest.Entry) -> Bool {
        if track.fileSize != entry.sourceSize { return true }
        guard let now = track.modifiedDate, let then = entry.sourceModified else { return false }
        return abs(now.timeIntervalSince(then)) > 1
    }
}

extension SyncManifest.Entry {
    /// `true` if the copy is the Mac's file, byte for byte: not converted
    /// (#14, #118), and no cover added inside (#111).
    var isPlainCopy: Bool { conversion == nil && embeddedCover == nil }
}
