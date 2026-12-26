//
//  SongPlace.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Where a song outside the Mac's Music folder is kept: the drive, or the
//  folder in your home folder. It's what QueueSync names, and asks for
//  access to, when macOS doesn't let it open the song (#284).
//
//  WHY NOT THE MUSIC APP'S MEDIA FOLDER
//  macOS doesn't say where that is: `ITLibrary.mediaFolderLocation` comes
//  back empty. The songs' own places are known.
//
//  HOW IT FITS
//  `Track.unavailableReason` and Verify Card name it; `SongFoldersAccess` (App)
//  opens its Open panel there.
//
//  SAFETY
//  Only works out paths. Nothing is opened.
//

import Foundation

/// A drive or folder that holds songs.
struct SongPlace: Hashable, Sendable {

    let url: URL
    /// Its name, as people know it: "Music Drive", "Documents".
    let name: String

    /// The place that holds a file. A link is followed, so a song reached
    /// through one in the Music folder is where its file really is.
    ///
    /// - Parameter home: The user's real home folder. Injectable for tests.
    static func holding(_ file: URL, home: URL = PathGuard.realHomeDirectory) -> SongPlace {
        let path = PathGuard.realPath(file.path) ?? file.standardizedFileURL.path
        let folders = Array(URL(filePath: path).deletingLastPathComponent().pathComponents.dropFirst())
        let homeFolders = Array(home.pathComponents.dropFirst())

        let depth: Int
        if folders.first == "Volumes" {
            depth = 2 // A drive.
        } else if folders.starts(with: homeFolders) {
            // iCloud Drive and other cloud folders are two levels inside Library.
            let isInLibrary = folders.dropFirst(homeFolders.count).first == "Library"
            depth = homeFolders.count + (isInLibrary ? 3 : 1)
        } else {
            depth = 2 // Such as /Users/Shared.
        }
        let place = Array(folders.prefix(depth))
        let name = place.last == "com~apple~CloudDocs" ? "iCloud Drive" : place.last ?? "/"
        return SongPlace(url: URL(filePath: "/" + place.joined(separator: "/"), directoryHint: .isDirectory), name: name)
    }

    /// The places of these songs' files, the one with the most songs first.
    static func counts(of tracks: [Track], home: URL = PathGuard.realHomeDirectory) -> [(place: SongPlace, count: Int)] {
        Dictionary(grouping: tracks.compactMap(\.fileURL)) { holding($0, home: home) }
            .map { ($0.key, $0.value.count) }
            .sorted { ($1.count, $0.place.url.path) < ($0.count, $1.place.url.path) }
    }

    /// `true` if a file (or folder) is in the folder at `folderPath`, or is
    /// that folder. Links are followed.
    ///
    /// - Parameter folderPath: With its own links already resolved.
    static func isFile(_ file: URL?, in folderPath: String) -> Bool {
        guard let file else { return false }
        let path = PathGuard.realPath(file.path) ?? file.standardizedFileURL.path
        return path == folderPath || path.hasPrefix(folderPath == "/" ? "/" : folderPath + "/")
    }

    /// Why its songs can't sync.
    var needsAccessReason: String { "QueueSync needs access to \u{201C}\(name)\u{201D}" }

    /// After Allow Access…, when macOS itself refused to open the songs in
    /// these places (Don't Allow, now or earlier). It asks only once, so
    /// clicking again isn't enough.
    static func refusedByMacOS(_ places: Set<SongPlace>) -> String {
        let names = places.map { "\u{201C}\($0.name)\u{201D}" }.sorted().formatted(.list(type: .and))
        return "macOS doesn't let QueueSync open the songs in \(names). Allow it in System Settings › Privacy & Security › "
            + "Files & Folders, then click Allow Access… again."
    }

    /// The Music tab's line about chosen songs that need access.
    static func needsAccessNote(songs count: Int) -> String {
        "\(pluralized(count, "song")) \(count == 1 ? "is" : "are") outside your Music folder. "
            + "QueueSync needs access to copy \(count == 1 ? "it" : "them")."
    }
}
