//
//  OutOfSpace.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Says plainly that a drive is full. macOS words it differently for each
//  way of writing a file, and for some it names the file being written: for
//  QueueSync that's a temp file ("You can't save the file “F65B….part”…"),
//  which means nothing to anyone (#273).
//
//  HOW IT FITS
//  `SyncExecutor` words every error it reports through `message(for:…)`.
//  Only the words change here: which errors stop a sync is
//  `SyncExecutor.isPerSongError`, and the log keeps macOS's own text.
//

import AVFoundation
import Foundation

/// Recognizes and words errors from a full drive.
enum OutOfSpace {

    /// `true` if the error, or one underneath it, says a drive is full.
    static func isCause(of error: Error) -> Bool {
        if error as? ConversionError == .outOfSpace || error as? CardFileError == .outOfSpace { return true }
        var current: NSError? = error as NSError
        var depth = 0
        while let level = current, depth < 4 {
            switch (level.domain, level.code) {
            case (NSCocoaErrorDomain, NSFileWriteOutOfSpaceError), (NSPOSIXErrorDomain, Int(ENOSPC)),
                 (AVFoundationErrorDomain, AVError.Code.diskFull.rawValue):
                return true
            default:
                current = level.userInfo[NSUnderlyingErrorKey] as? NSError
                depth += 1
            }
        }
        return false
    }

    /// An error in words: "There isn't enough space on the card." for a full
    /// drive, else its own description.
    ///
    /// - Parameters:
    ///   - error: What went wrong.
    ///   - cardRoot: The top of the card.
    ///   - drive: The drive, as `PlayerWording.drive` says it.
    ///   - freeBytes: Reads a volume's free space (tests pass their own).
    static func message(for error: Error, cardRoot: URL, drive: String,
                        freeBytes: (URL) -> Int64? = Self.freeBytes(at:)) -> String {
        guard isCause(of: error) else { return error.localizedDescription }
        return "There isn't enough space on \(isCardFull(error, cardRoot: cardRoot, freeBytes: freeBytes) ? "the \(drive)" : "your Mac")."
    }

    /// A sync writes to the Mac too: files moved there, and songs on their
    /// way to another format. The error's path tells which drive is full;
    /// without one (not every error has it), it's the one with less space.
    private static func isCardFull(_ error: Error, cardRoot: URL, freeBytes: (URL) -> Int64?) -> Bool {
        if let path = (error as NSError).userInfo[NSFilePathErrorKey] as? String {
            return path == cardRoot.path || path.hasPrefix(cardRoot.path + "/")
        }
        guard let card = freeBytes(cardRoot),
              let mac = freeBytes(FileManager.default.temporaryDirectory) else { return true }
        return card <= mac
    }

    private static func freeBytes(at url: URL) -> Int64? {
        let values = try? FileManager.default.attributesOfFileSystem(forPath: url.path)
        return (values?[.systemFreeSize] as? NSNumber)?.int64Value
    }
}
