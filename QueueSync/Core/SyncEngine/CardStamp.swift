//
//  CardStamp.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  What QueueSync remembers about each file it writes on the card, so that
//  Verify Card can tell later whether it's still the same (#346): the
//  SHA-256 of its bytes, and its date as the card keeps it.
//
//  MADE WHILE WRITING
//  `CardFileSystem` works the SHA-256 out from the bytes it hands to the
//  card, not by reading the file back: right after writing, a read comes
//  from the Mac's memory and says nothing about the card. It adds about half
//  a millisecond per MB (measured on an M1 Pro).
//
//  DAMAGED, OR CHANGED?
//  Storage that goes bad doesn't touch a file's date; saving, replacing or
//  copying over a file gives it another one. So bytes that differ under the
//  same date are damage, and under another date somebody's change.
//

import CryptoKit
import Darwin
import Foundation

/// The SHA-256 of a file on the card, and the file's date there.
struct CardStamp: Codable, Sendable, Hashable {

    /// SHA-256, as base64 without the padding (shorter than hex: the
    /// record has one for every file).
    var sha: String
    /// When the file was last changed, in whole seconds since 1970, as the
    /// card gives it back: FAT keeps only every other second, and neither
    /// FAT nor exFAT has dates before 1980.
    var date: Int

    /// `true` if a file with this date hasn't been saved or replaced since.
    ///
    /// FAT keeps local time, so daylight saving or another time zone moves
    /// every date by a multiple of 15 minutes, at most 26 hours in all.
    func isSameDate(_ other: Int) -> Bool {
        let difference = abs(other - date)
        guard difference <= 26 * 3_600 + 3 else { return false }
        let rest = difference % 900
        return rest <= 3 || rest >= 897
    }

    /// A file's date now, or `nil` if there's no file.
    static func date(of url: URL) -> Int? {
        var info = stat()
        guard stat(url.path, &info) == 0 else { return nil }
        return info.st_mtimespec.tv_sec
    }
}

/// Works out a file's SHA-256 piece by piece.
struct FileHasher {
    private var hash = SHA256()

    mutating func add(_ data: Data) { hash.update(data: data) }

    /// The SHA-256 as `CardStamp.sha` has it.
    func finish() -> String {
        String(Data(hash.finalize()).base64EncodedString().prefix { $0 != "=" })
    }

    static func sha(of data: Data) -> String {
        var hasher = FileHasher()
        hasher.add(data)
        return hasher.finish()
    }
}

/// A file just written on the card.
struct WrittenFile: Sendable, Equatable {
    let size: UInt64
    let stamp: CardStamp
}
