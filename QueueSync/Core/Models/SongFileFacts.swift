//
//  SongFileFacts.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  A song file's own size and modification date, read from the file system.
//  They tell a sync whether the song changed since it was copied.
//
//  WHY NOT MUSIC'S
//  The Music library has a size and date for each song too, but:
//  • They can be old. Artwork added in Music's Get Info goes into the file,
//    and Music keeps reporting the earlier size and date until the song is
//    played (#264).
//  • The date moves with the Mac's clock. Music works it out with today's
//    offset from GMT, so a new time zone moves every song's date (#268).
//
//  SAFETY
//  Asks the file system only. The file is never opened or changed.
//

import Darwin
import Foundation

/// A song file's size and modification date, from the file itself.
struct SongFileFacts: Sendable, Equatable {

    let size: UInt64
    let modified: Date

    /// Reads them, or `nil` if there's no file there.
    ///
    /// `stat`, not `URL.resourceValues`: a URL keeps the values it read
    /// first, and song URLs are reused across library reads.
    init?(of url: URL) {
        var info = stat()
        guard stat(url.path, &info) == 0 else { return nil }
        size = UInt64(max(0, info.st_size))
        modified = Date(timeIntervalSince1970: Double(info.st_mtimespec.tv_sec)
                        + Double(info.st_mtimespec.tv_nsec) / 1_000_000_000)
    }
}

extension Track {

    /// This song with its file's size and date as they are now. Unchanged
    /// if it has no file on this Mac. A file that has become empty since the
    /// library was read can't be copied any more, and one that's no longer
    /// empty can (#283).
    func withCurrentFileFacts() -> Track {
        guard let fileURL, let facts = SongFileFacts(of: fileURL) else { return self }
        var track = self
        track.fileSize = facts.size
        track.modifiedDate = facts.modified
        if availability == .available, facts.size == 0 { track.availability = .fileEmpty }
        if availability == .fileEmpty, facts.size > 0 { track.availability = .available }
        return track
    }
}
