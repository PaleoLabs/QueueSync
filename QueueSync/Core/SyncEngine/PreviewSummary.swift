//
//  PreviewSummary.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The two lines at the top of Ready to Sync: the counts strip (an icon and
//  a number per kind of change, e.g. "⊕ 1,240 songs · ↻ 18 playlists · ⚠ 3
//  can't sync") and the storage line ("9.9 GB to add · about 12.4 GB free
//  afterwards"). They replace the summary sentence.
//
//  HOW IT FITS
//  `SyncPreviewView` draws them; the words and numbers come from here so
//  they can be tested. Like the old sentence, the strip leaves out what you
//  no longer sync whatever Remove Them says: the clean-up row says that, and
//  a strip that changed when you chose would move the row under the pointer.
//

import Foundation

/// The counts strip and storage line for a sync plan.
enum PreviewSummary {

    /// One item of the strip: an SF Symbol and its words. Only a warning
    /// keeps its colour; the others are drawn grey.
    struct Item: Equatable, Sendable {
        let symbol: String
        let text: String
        var isWarning = false
    }

    static let addSymbol = "plus.circle.fill"
    static let updateSymbol = "arrow.triangle.2.circlepath"
    static let renameSymbol = "pencil.circle.fill"
    static let removeSymbol = "minus.circle.fill"
    static let recordSymbol = "checkmark.circle"
    static let cantSyncSymbol = "exclamationmark.circle.fill"

    /// The strip's items, in the counts' order (songs, audiobooks, podcasts,
    /// photos, playlists, covers), then conversions, housekeeping, and last
    /// everything that can't sync, as one orange item.
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    static func items(for plan: SyncPlan, on drive: String) -> [Item] {
        var items: [Item] = []
        func add(_ n: Int, _ symbol: String, _ noun: String) {
            if n > 0 { items.append(Item(symbol: symbol, text: pluralized(n, noun))) }
        }
        let songAdds = plan.copies.lazy.filter { $0.kind == .add }.count
        add(songAdds, addSymbol, "song")
        add(plan.copies.count - songAdds, updateSymbol, "song")
        add(plan.moves.count, renameSymbol, "song")

        let books = plan.audiobooks
        add(books.booksToAdd, addSymbol, "audiobook")
        add(books.booksToUpdate, updateSymbol, "audiobook")
        add(plan.podcasts.episodesToAdd, addSymbol, "podcast episode")
        add(plan.podcasts.episodesToUpdate, updateSymbol, "podcast episode")
        add(plan.photos.photosToAdd, addSymbol, "photo")
        add(plan.photos.photosToUpdate, updateSymbol, "photo")

        // Playlists and covers that go are removed whatever Remove Them says.
        let playlists = plan.playlistPlan
        let newPlaylists = playlists.writes.lazy.filter(\.isNew).count
        add(newPlaylists, addSymbol, "playlist")
        add(playlists.writes.count - newPlaylists, updateSymbol, "playlist")
        add(playlists.removals.count, removeSymbol, "playlist")
        let updatedCovers = plan.coverWrites.lazy.filter(\.isUpdate).count
        add(plan.coverWrites.count - updatedCovers, addSymbol, "cover")
        add(updatedCovers, updateSymbol, "cover")
        add(plan.coverRemovals.count, removeSymbol, "cover")

        if let converting = conversionText(for: plan) {
            items.append(Item(symbol: ConversionTarget.symbolName, text: converting))
        }
        // Housekeeping that copies nothing, so the strip is never empty
        // while Sync has work.
        if !plan.adoptions.isEmpty {
            items.append(Item(symbol: recordSymbol, text: "\(pluralized(plan.adoptions.count, "song")) already on the \(drive)"))
        }
        if !books.adoptions.isEmpty {
            items.append(Item(symbol: recordSymbol, text: "\(pluralized(books.adoptions.count, "audiobook")) already on the \(drive)"))
        }
        if !plan.forgottenEntries.isEmpty {
            items.append(Item(symbol: recordSymbol, text: "\(pluralized(plan.forgottenEntries.count, "song")) to forget"))
        }

        let cantSync = plan.skipped.count + plan.unplayable.count
            + books.skipped.count + books.unplayable.count
            + plan.podcasts.skipped.count + plan.podcasts.unplayable.count
            + playlists.overLimit.count
        if cantSync > 0 {
            items.append(Item(symbol: cantSyncSymbol, text: "\(cantSync.formatted()) can't sync", isWarning: true))
        }
        return items
    }

    /// e.g. "540 songs converted to AAC 192 kbps (about 20 minutes)": the
    /// old summary's conversion sentence, made short. The target only when
    /// every converted song shares one; the time only from a minute.
    static func conversionText(for plan: SyncPlan) -> String? {
        let converted = plan.copies.compactMap(\.conversion)
        guard !converted.isEmpty else { return nil }
        var text = "\(pluralized(converted.count, "song")) converted"
        if Set(converted.map(\.normalized)).count == 1 { text += " to \(converted[0].displayName)" }
        let seconds = ConversionEstimate.seconds(plan.copies)
        if seconds >= ConversionEstimate.mentionLimit { text += " (\(ConversionEstimate.wording(seconds: seconds)))" }
        return text
    }

    /// The storage line: what the sync adds and what's left, e.g. "9.9 GB
    /// to add · about 12.4 GB free afterwards", or, when it doesn't fit,
    /// "136.2 GB to add · 4.2 GB more than the card's free space"
    /// (`doesNotFit` is then `true`, and the line is drawn red).
    ///
    /// - Parameters:
    ///   - projectedFreeBytes: `SafetyAssessment.projectedFreeBytes`.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    static func storageLine(for plan: SyncPlan, projectedFreeBytes: Int64,
                            on drive: String) -> (text: String, doesNotFit: Bool) {
        let style = ByteCountFormatStyle(style: .file)
        var parts: [String] = []
        let bytes = Int64(plan.allBytesToCopy)
        if bytes > 0 {
            let about = plan.hasConversions || !plan.photos.copies.isEmpty ? "about " : ""
            parts.append("\(about)\(bytes.formatted(style)) to add")
        }
        if projectedFreeBytes < 0 {
            parts.append("\((-projectedFreeBytes).formatted(style)) more than the \(drive)'s free space")
            return (parts.joined(separator: " · "), true)
        }
        parts.append("about \(projectedFreeBytes.formatted(style)) free afterwards")
        return (parts.joined(separator: " · "), false)
    }
}
