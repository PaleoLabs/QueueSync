//
//  PreviewSummary.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The lines under the counts table at the top of Ready to Sync: the notes
//  the table has no column for (songs converted, songs to forget) and the
//  storage line ("9.9 GB to add · about 12.4 GB free afterwards").
//
//  HOW IT FITS
//  `SyncPreviewView` draws them under its counts table, which says what's
//  added, updated, renamed, removed and can't sync; the words and numbers
//  come from here so they can be tested.
//

import Foundation

/// The notes and storage line under Ready to Sync's counts table.
enum PreviewSummary {

    /// One note under the counts table: what it's about, and its words.
    struct Item: Equatable, Sendable {
        let role: Role
        let text: String
        var symbol: String { role.symbol }
    }

    /// What a note is about. Converting songs are already counted under
    /// Add or Update, so it's a note, not a column; the view draws it blue
    /// like Update. Forgetting changes only QueueSync's record, so it's
    /// grey. Songs already on the card that are only recorded need no
    /// note: the table's "Already on the card" line counts them.
    enum Role: Equatable, Sendable {
        case convert, forget

        var symbol: String {
            switch self {
            case .convert: ConversionTarget.symbolName
            case .forget: forgetSymbol
            }
        }
    }

    static let forgetSymbol = "checkmark.circle"

    /// The notes under the counts table: conversions, then songs to
    /// forget. Empty when there's neither.
    static func notes(for plan: SyncPlan) -> [Item] {
        var notes: [Item] = []
        if let converting = conversionText(for: plan) {
            notes.append(Item(role: .convert, text: converting))
        }
        if !plan.forgottenEntries.isEmpty {
            notes.append(Item(role: .forget, text: "\(pluralized(plan.forgottenEntries.count, "song")) to forget"))
        }
        return notes
    }

    /// e.g. "540 songs converted to AAC 192 kbps (about 20 minutes)": the
    /// old summary's conversion sentence, made short. The target only when
    /// every converted song shares one; the time only from a minute.
    static func conversionText(for plan: SyncPlan) -> String? {
        let converted = plan.copies.compactMap(\.conversion)
        guard !converted.isEmpty else { return nil }
        // Lossless to the same format: only its sample rate or bit depth
        // changes, to fit the player's limits.
        let resampled = plan.copies.allSatisfy { copy in
            guard let target = copy.conversion else { return true }
            return !target.format.isLossyTarget
                && copy.track.fileURL?.pathExtension.lowercased() == target.cardExtension
        }
        var text = "\(pluralized(converted.count, "song")) \(resampled ? "resampled" : "converted")"
        if !resampled, Set(converted.map(\.normalized)).count == 1 { text += " to \(converted[0].displayName)" }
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
    ///   - reserved: What's kept free, left out as in the capacity bar.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    static func storageLine(for plan: SyncPlan, projectedFreeBytes: Int64, reserved: Int64 = 0,
                            on drive: String) -> (text: String, doesNotFit: Bool) {
        let style = ByteCountFormatStyle(style: .file)
        var parts: [String] = []
        let free = projectedFreeBytes - reserved
        let bytes = Int64(plan.allBytesToCopy)
        if bytes > 0 {
            let about = plan.hasConversions || !plan.photos.copies.isEmpty ? "about " : ""
            parts.append("\(about)\(bytes.formatted(style)) to add")
        }
        if free < 0 {
            parts.append("\((-free).formatted(style)) more than the \(drive)'s free space")
            return (parts.joined(separator: " · "), true)
        }
        parts.append("about \(free.formatted(style)) free afterwards")
        return (parts.joined(separator: " · "), false)
    }
}
