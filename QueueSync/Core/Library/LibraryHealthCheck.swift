//
//  LibraryHealthCheck.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  The "Mac looks empty" guard. Before any sync is planned, this check
//  decides whether the library snapshot can be trusted as the source of
//  truth.
//
//  WHY IT MATTERS
//  If the library failed to load properly, the Mac might *look* like it has
//  no songs. A naive sync would then think every song on the card should be
//  removed.
//  This check stops that from ever happening: an untrustworthy library
//  aborts the sync before anything is planned.
//
//  HOW IT FITS
//  The SyncEngine calls `LibraryHealthCheck.evaluate(_:)` first and refuses
//  to continue on any `.unsafe` result. The UI also shows the result.
//

import Foundation

/// The outcome of checking a library snapshot.
enum LibraryHealth: Equatable, Sendable {
    /// The library looks normal; syncing may proceed.
    case healthy

    /// The library can't be trusted. Syncing must stop. The string is a
    /// user-facing explanation.
    case unsafe(String)

    /// `true` if syncing may proceed.
    var isHealthy: Bool { self == .healthy }
}

/// Decides whether a library snapshot is trustworthy enough to sync from.
enum LibraryHealthCheck {

    /// Checks a snapshot. Missing song files don't count, however many: the
    /// songs are still in the library, so they're listed under Can't Sync
    /// and their copies on the card stay (#322).
    ///
    /// - Parameters:
    ///   - snapshot: The library snapshot to check.
    ///   - fileManager: Used to check the media folder is reachable.
    ///     Injectable so tests can use temp folders.
    /// - Returns: `.healthy`, or `.unsafe` with the reason.
    /// - Side effects: None. Only checks whether a folder exists.
    static func evaluate(_ snapshot: LibrarySnapshot, fileManager: FileManager = .default) -> LibraryHealth {
        // Rule 1: zero tracks means something is wrong, not "delete everything".
        guard !snapshot.tracks.isEmpty else {
            return .unsafe("Your Music library appears to have no songs. "
                + "Nothing will be synced, so nothing on the card is removed.")
        }

        // Rule 2: the media folder must be present (it may live on an
        // external drive that's currently disconnected). macOS doesn't give
        // the folder (`ITLibrary.mediaFolderLocation` comes back empty), so
        // this never runs with the real library: songs on a drive that isn't
        // connected are listed under Can't Sync instead (#284).
        if let mediaFolder = snapshot.mediaFolderURL {
            var isDirectory: ObjCBool = false
            let exists = fileManager.fileExists(atPath: mediaFolder.path, isDirectory: &isDirectory)
            guard exists, isDirectory.boolValue else {
                return .unsafe("Your Apple Music media folder isn't available "
                    + "(\(mediaFolder.path)). If your music is on an external drive, connect it and try again.")
            }
        }

        return .healthy
    }
}
