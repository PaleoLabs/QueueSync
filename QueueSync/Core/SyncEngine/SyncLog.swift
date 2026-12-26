//
//  SyncLog.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Writes a plain-text log of every sync: each add, update, move and
//  removal, with a summary. Dry runs are logged too, marked "DRY RUN",
//  listing what WOULD happen.
//
//  WHERE
//  On the Mac, in the app's sandbox container:
//    ~/Library/Containers/com.emediadesigns.QueueSync/Data/Library/
//        Application Support/QueueSync/Logs/Sync 2026-11-15 at 15.30.00.log
//  (The General tab will get a "Show Logs" button.)
//
//  Each line is written and flushed immediately, so the log is complete
//  up to the moment of any crash or cancel.
//

import Foundation

/// An append-only text log for one sync.
final class SyncLog {

    /// The log file.
    let fileURL: URL

    /// Open handle to the log file.
    private let handle: FileHandle?

    /// Formats timestamps at the start of each line.
    private let timeFormat = Date.FormatStyle(date: .omitted, time: .standard)

    /// The folder holding all sync logs.
    static var logsDirectory: URL {
        DeviceStore.defaultDirectory.appending(path: "Logs", directoryHint: .isDirectory)
    }

    /// A file-name-friendly timestamp in 24-hour time, e.g.
    /// "2026-11-15 at 13.19.51". A fixed format (not the user's locale) so
    /// names sort correctly and never contain ":" (not allowed on FAT).
    static func timestamp(_ date: Date = .now) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return formatter.string(from: date)
    }

    /// Creates a new log file and writes its header.
    ///
    /// - Parameters:
    ///   - title: e.g. "Sync" or "Dry run".
    ///   - deviceName: The player's name.
    ///   - directory: Where to write (tests pass a temp folder).
    init(title: String, deviceName: String, directory: URL = SyncLog.logsDirectory) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appending(path: "\(title) \(Self.timestamp()).log")
        FileManager.default.createFile(atPath: fileURL.path, contents: nil)
        handle = try? FileHandle(forWritingTo: fileURL)
        write("QueueSync — \(title) for “\(deviceName)” — \(Date.now.formatted(date: .complete, time: .standard))")
        write(String(repeating: "-", count: 72))
    }

    /// Opens an earlier sync's log to carry on in it: a sync of a player's
    /// next drive goes in the same file, under its own heading
    /// (docs/PLAYERS.md §7.1). A file that's gone is made again.
    ///
    /// - Parameters:
    ///   - existing: The log to add to.
    ///   - section: The drive's heading, e.g. "Card (“NO NAME”)".
    init(continuing existing: URL, section: String) {
        fileURL = existing
        if !FileManager.default.fileExists(atPath: existing.path) {
            FileManager.default.createFile(atPath: existing.path, contents: nil)
        }
        handle = try? FileHandle(forWritingTo: existing)
        _ = try? handle?.seekToEnd()
        writeSection(section)
    }

    deinit { try? handle?.close() }

    /// Starts a drive's part of the log.
    func writeSection(_ section: String) {
        write("")
        write("== \(section) ==")
    }

    /// Appends one timestamped line.
    func write(_ line: String) {
        let text = "\(Date.now.formatted(timeFormat))  \(line)\n"
        try? handle?.write(contentsOf: Data(text.utf8))
    }

    /// Logs every operation in a plan, prefixed (e.g. "WOULD ADD" for a dry run).
    ///
    /// - Parameters:
    ///   - plan: The plan to describe.
    ///   - dryRun: `true` to prefix lines with "WOULD".
    func describe(_ plan: SyncPlan, dryRun: Bool) {
        let would = dryRun ? "WOULD " : ""
        for copy in plan.copies {
            let verb = copy.kind == .add ? "ADD" : "UPDATE"
            let reason = copy.reason.map { " — \($0)" } ?? ""
            write("\(would)\(verb)  \(copy.destination)  (\(Self.size(copy.track.fileSize)))\(reason)")
        }
        for move in plan.moves { write("\(would)MOVE  \(move.from)  →  \(move.to)") }
        for rename in plan.photos.folderRenames {
            write("\(would)RENAME FOLDER  \(rename.folder.from)  →  \(rename.folder.to)")
        }
        for adoption in plan.adoptions { write("\(would)ADOPT  \(adoption.path)  (already on card)") }
        for removal in plan.removals { write("\(would)REMOVE  \(removal.entry.path)\(removal.isUnchecked ? " — Unchecked in Music" : "")") }
        for playlist in plan.playlistPlan.writes { write("\(would)WRITE PLAYLIST  \(playlist.path)") }
        for removal in plan.playlistPlan.removals { write("\(would)REMOVE PLAYLIST  \(removal.path)") }
        for playlist in plan.playlistPlan.overLimit {
            write("SKIP PLAYLIST  \(playlist.name): over the player's playlist limit")
        }
        for item in plan.cardOnly {
            write("CARD-ONLY  \(item.path)  (not put there by QueueSync)")
        }
        for track in plan.skipped {
            write("SKIP  \(track.displayArtist) — \(track.title): \(plan.fileSizeLimit.whySkipped(track)?.reason ?? track.unavailableReason)")
        }
        describeUnplayable(plan)
    }

    /// Logs the songs, audiobooks and episodes left out because the player
    /// can't play their format.
    func describeUnplayable(_ plan: SyncPlan) {
        for skipped in plan.unplayable {
            write("SKIP  \(skipped.item.displayArtist) — \(skipped.item.title): \(skipped.why.reason)")
        }
        for skipped in plan.audiobooks.unplayable {
            write("SKIP AUDIOBOOK  \(skipped.item.title): \(skipped.why.reason)")
        }
        for skipped in plan.podcasts.unplayable {
            write("SKIP PODCAST EPISODE  \(skipped.item.showTitle) — \(skipped.item.title): \(skipped.why.reason)")
        }
    }

    /// "5.2 MB" style sizes; "nothing" for zero (instead of "Zero kB").
    static func size(_ bytes: UInt64) -> String {
        bytes == 0 ? "nothing" : Int64(bytes).formatted(ByteCountFormatStyle(style: .file))
    }
}
