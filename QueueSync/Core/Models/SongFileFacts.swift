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
//  ACCESS (#284)
//  Also tells whether macOS lets QueueSync open the file. The sandbox covers
//  the Mac's Music folder; a song elsewhere has a size and date like any
//  other, but can't be opened until its drive or folder is allowed.
//  `SongAccess` adds the places where macOS would ask first (#361).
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

    /// `true` if QueueSync mustn't open this song: the sandbox doesn't let
    /// it, or its drive or folder wasn't allowed yet (`SongAccess`, #361).
    static func isBlocked(_ url: URL) -> Bool {
        isRefusedBySandbox(url) || SongAccess.shared.isHeldBack(url)
    }

    /// `true` if the sandbox doesn't let QueueSync open this file or folder.
    ///
    /// `access` asks without opening it: about 0.2 seconds for 12,000 songs.
    /// The sandbox answers `EPERM`; a file whose own permissions are in the
    /// way answers `EACCES`, which allowing its folder wouldn't change.
    static func isRefusedBySandbox(_ url: URL) -> Bool {
        access(url.path, R_OK) != 0 && errno == EPERM
    }
}

extension TrackAvailability {

    /// What a song file that's there counts as.
    static func ofFile(_ facts: SongFileFacts, isBlocked: Bool) -> TrackAvailability {
        if facts.size == 0 { return .fileEmpty }
        return isBlocked ? .noAccess : .available
    }
}

extension Track {

    /// Whether the song's file may be opened to look inside it (its format,
    /// its artwork). Not while QueueSync needs access to its folder: macOS
    /// could ask, and a sync would wait for the answer (#361). A protected
    /// song is listed as that wherever it is, so its folder is asked about.
    var mayOpenFile: Bool {
        switch availability {
        case .noAccess: false
        case .drmProtected: fileURL.map { !SongFileFacts.isBlocked($0) } ?? false
        default: true
        }
    }

    /// This song with its file's size and date as they are now. Unchanged
    /// if it has no file on this Mac. A file that has become empty since the
    /// library was read can't be copied any more, and one that's no longer
    /// empty can (#283). The same goes for access to it (#284).
    func withCurrentFileFacts() -> Track {
        guard let fileURL, let facts = SongFileFacts(of: fileURL) else { return self }
        var track = self
        track.fileSize = facts.size
        track.modifiedDate = facts.modified
        if [.available, .fileEmpty, .noAccess].contains(availability) {
            track.availability = .ofFile(facts, isBlocked: SongFileFacts.isBlocked(fileURL))
        }
        return track
    }
}
