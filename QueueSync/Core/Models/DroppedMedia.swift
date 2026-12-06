//
//  DroppedMedia.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Sorts files dropped on the main window by where they belong (#107).
//  QueueSync syncs from the Apple apps and never imports files, so a drop
//  only explains which app takes each kind: songs go in Music, audiobooks
//  in Books, pictures in Photos. Video and other files aren't synced.
//
//  HOW IT FITS
//  `DroppedMediaSheet` (Views) shows the result. This file only reads
//  names and folder listings; it never opens, copies or changes a file.
//

import Foundation
import UniformTypeIdentifiers

/// Where a dropped file belongs, in the order the sheet lists them.
enum DropDestination: Int, CaseIterable, Comparable, Sendable {
    /// Songs and other audio: the Music app.
    case music
    /// Audiobook files (.m4b, Audible's .aa/.aax): the Books app.
    case books
    /// Pictures: the Photos app.
    case photos
    /// Movies: QueueSync doesn't sync video (#15).
    case video
    /// Anything else.
    case other

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    /// The Apple app's bundle ID, for an "Open …" button, or `nil` when no
    /// app takes these files for QueueSync.
    var appBundleID: String? {
        switch self {
        case .music: return "com.apple.Music"
        case .books: return "com.apple.iBooksX"
        case .photos: return "com.apple.Photos"
        case .video, .other: return nil
        }
    }
}

/// Sorting dropped files by `DropDestination`.
enum DroppedMedia {

    /// Most files looked at inside dropped folders, so a whole drive
    /// dropped by mistake doesn't keep the window busy.
    static let folderFileLimit = 2_000

    /// Audiobook file extensions. They're audio too, so they're checked
    /// before the audio type.
    static let audiobookExtensions: Set<String> = ["m4b", "aa", "aax"]

    /// Where one file belongs, from its name alone.
    ///
    /// - Parameter url: A file (not a folder).
    /// - Returns: Its destination.
    static func destination(of url: URL) -> DropDestination {
        let ext = url.pathExtension.lowercased()
        if audiobookExtensions.contains(ext) { return .books }
        guard let type = UTType(filenameExtension: ext) else { return .other }
        if type.conforms(to: .audio) { return .music }
        if type.conforms(to: .image) { return .photos }
        if type.conforms(to: .movie) { return .video }
        return .other
    }

    /// How many of the dropped files belong where. Folders count the files
    /// inside them (hidden files and packages skipped), up to
    /// `folderFileLimit` in all.
    ///
    /// - Parameter urls: The dropped files and folders.
    /// - Returns: A count for each destination that has any.
    static func sort(_ urls: [URL]) -> [DropDestination: Int] {
        var counts: [DropDestination: Int] = [:]
        var folderFiles = 0
        for url in urls {
            let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]))
                .map { $0.isDirectory == true && $0.isPackage != true } ?? false
            guard isFolder else {
                counts[destination(of: url), default: 0] += 1
                continue
            }
            let files = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants])
            while folderFiles < folderFileLimit, let file = files?.nextObject() as? URL {
                guard (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { continue }
                counts[destination(of: file), default: 0] += 1
                folderFiles += 1
            }
        }
        return counts
    }
}
