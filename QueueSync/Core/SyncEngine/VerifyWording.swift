//
//  VerifyWording.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  What the Verify Card window says about a check: the same words for songs,
//  audiobooks, podcast episodes, photos, covers and playlists ("files": a
//  book has several, and covers and playlists count too).
//

import Foundation

extension VerifyResult {

    /// The bold line at the top.
    var headline: String {
        if !problems.isEmpty {
            return "\(pluralized(problems.count, "file")) \(problems.count == 1 ? "is" : "are") damaged or missing."
        }
        let checked = pluralized(verified, "file")
        if wasCancelled { return "Stopped. The \(checked) checked so far \(verified == 1 ? "is" : "are") fine." }
        if !notChecked.isEmpty || !changedOnCard.isEmpty {
            return verified == 0 ? "No files could be checked." : "\(checked) checked, and \(verified == 1 ? "it's" : "they're") fine."
        }
        return verified == 1 ? "The 1 file is fine." : "All \(checked) are fine.\(verified == 0 ? " 😃" : "")"
    }

    /// How far a stopped check got, if it found problems: the headline then
    /// says only those, as after a full check.
    var stoppedLine: String? {
        guard wasCancelled, !problems.isEmpty else { return nil }
        return "Stopped after \(filesDone.formatted()) of \(pluralized(totalFiles, "file"))."
    }

    /// After fixing the rest: how many couldn't be.
    ///
    /// - Parameter fixable: How many could be made again.
    func unfixableLine(fixable: Int) -> String? {
        let left = problems.count - fixable
        return left > 0 ? "\(pluralized(left, "file")) couldn't be fixed." : nil
    }

    /// `true` if there's something the check says nothing about.
    var isIncomplete: Bool { wasCancelled || (verified == 0 && !(notChecked.isEmpty && changedOnCard.isEmpty)) }

    /// Files left alone because somebody changed them.
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    func changedLine(on drive: String) -> String? {
        guard !changedOnCard.isEmpty else { return nil }
        let one = changedOnCard.count == 1
        return "\(pluralized(changedOnCard.count, "file")) \(one ? "was" : "were") changed on the \(drive), so \(one ? "it was" : "they were") left alone."
    }

    /// Over the reasons in `notCheckedLines`.
    var notCheckedTitle: String? {
        let count = notChecked.values.reduce(0, +)
        return count == 0 ? nil : "\(pluralized(count, "file")) \(count == 1 ? "wasn't" : "weren't") checked:"
    }

    /// One line per reason, most files first.
    var notCheckedLines: [String] {
        notChecked.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { "\($0.value.formatted()) · \($0.key)" }
    }
}

extension SyncReport {

    /// After fixing: why not every file is known to be fixed, or `nil` if
    /// all are.
    ///
    /// - Parameters:
    ///   - count: How many files were to be fixed.
    ///   - unfixable: How many more had failed but couldn't be made again.
    ///   - recheck: What reading them again found. That can be stopped too,
    ///     and then says nothing about the files it didn't get to.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    func unfixedLine(of count: Int, unfixable: Int, recheck: VerifyResult, drive: String) -> String? {
        let left = count - recheck.verified
        guard left > 0 else { return nil }
        if let abortReason { return abortReason }
        if wasCancelled || recheck.wasCancelled { return "Stopped." }
        if recheck.wasDisconnected { return "The \(drive) was disconnected." }
        return "\(pluralized(left + unfixable, "file")) couldn't be fixed."
    }
}
