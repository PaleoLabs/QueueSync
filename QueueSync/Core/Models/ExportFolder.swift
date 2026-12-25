//
//  ExportFolder.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Where a save window for an export starts (#307): Documents the first time,
//  then the folder last used for an export. Left alone, macOS starts it in
//  the last folder any window of QueueSync's used, which may be the Podcasts
//  app's hidden one that access was given to.
//
//  HOW IT FITS
//  Export Song List (`SongListCommands`) and Export Players
//  (`CustomPlayerExportSheet`) share it.
//

import Foundation

/// The folder a save window for an export starts in.
enum ExportFolder {

    /// Where the folder last used is kept.
    static let key = "exportFolder"

    /// The folder to start in.
    ///
    /// - Parameters:
    ///   - defaults: Where the last one is kept.
    ///   - home: The user's home folder, for Documents.
    static func start(defaults: UserDefaults = .standard, home: URL = PathGuard.realHomeDirectory) -> URL {
        let documents = home.appending(path: "Documents", directoryHint: .isDirectory)
        guard let path = defaults.string(forKey: key) else { return documents }
        // Only a folder that's surely gone (deleted, or its drive unplugged):
        // the sandbox may refuse to answer for one that's there.
        var info = stat()
        if stat(path, &info) != 0, errno == ENOENT || errno == ENOTDIR { return documents }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    /// Remembers the folder a file was exported to.
    static func remember(for file: URL, defaults: UserDefaults = .standard) {
        defaults.set(file.deletingLastPathComponent().path(percentEncoded: false), forKey: key)
    }
}
