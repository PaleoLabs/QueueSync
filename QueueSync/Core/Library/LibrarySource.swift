//
//  LibrarySource.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  Defines the one question the rest of the app may ask the Mac's music
//  library: "give me a read-only snapshot of yourself".
//
//  HOW IT FITS
//  There are two implementations:
//    • `ITunesLibrarySource`  – the real Apple Music library (via ITLibrary)
//    • `FixtureLibrarySource` – a fake library for tests and SwiftUI previews
//
//  Code that needs library data depends on the `LibrarySource` *protocol*,
//  not a concrete type. That lets tests swap in fixtures so they never touch
//  the real library, which is one of this project's safety rules.
//
//  Notice what the protocol does NOT have: no save, no edit, no delete.
//  There is simply no way to ask a `LibrarySource` to change anything.
//

import Foundation

/// Something that can produce a read-only `LibrarySnapshot`.
///
/// `Sendable` means instances can be safely shared across threads, which
/// Swift's strict concurrency checking requires for anything we use from
/// background tasks.
protocol LibrarySource: Sendable {

    /// Reads the library and returns an immutable snapshot of it.
    ///
    /// `async` means callers must `await` this function: it may take a few
    /// seconds for a large library, and awaiting lets the UI stay responsive
    /// while it runs.
    ///
    /// - Returns: A snapshot of all music tracks and playlists.
    /// - Throws: `LibraryError` if the library can't be read.
    /// - Parameter watch: Where to report progress (#216), or `nil`.
    /// - Side effects: None. Reading only.
    func loadSnapshot(watch: LibraryReadWatch?) async throws -> LibrarySnapshot

    /// Something that reads album artwork for these tracks, or `nil` if
    /// this source has no artwork. Reading only.
    func artworkReader(for trackIDs: Set<PersistentID>) -> (any AlbumArtworkProviding)?
}

extension LibrarySource {
    /// Reads the library without reporting progress.
    func loadSnapshot() async throws -> LibrarySnapshot { try await loadSnapshot(watch: nil) }

    /// By default, no artwork (fixtures, tests).
    func artworkReader(for trackIDs: Set<PersistentID>) -> (any AlbumArtworkProviding)? { nil }
}

/// Problems that can happen while reading the library.
///
/// `LocalizedError` lets SwiftUI show `errorDescription` directly in alerts.
enum LibraryError: LocalizedError, Equatable {

    /// macOS was never asked whether QueueSync may read the library, so it
    /// wasn't opened: opening it brings up the question (#274).
    case accessNotAsked

    /// Access is turned off in System Settings › Privacy & Security › Media
    /// & Apple Music (#304).
    case accessRefused(underlying: String)

    /// ITLibrary couldn't open the library for another reason, such as its
    /// drive not being connected (#286).
    case accessDenied(underlying: String)

    /// A fixture file couldn't be read or decoded (tests/previews only).
    case fixtureUnreadable(underlying: String)

    /// What an error from opening `ITLibrary` means. With access turned off
    /// it's Cocoa's 4097, "Couldn't communicate with a helper application";
    /// with the library's drive missing it's OSStatus 7011 (tested on
    /// macOS 27).
    static func opening(_ error: any Error) -> LibraryError {
        let error = error as NSError
        return error.domain == NSCocoaErrorDomain && error.code == NSXPCConnectionInterrupted
            ? .accessRefused(underlying: error.localizedDescription)
            : .accessDenied(underlying: error.localizedDescription)
    }

    /// `true` if access is turned off in System Settings.
    var isRefusal: Bool {
        if case .accessRefused = self { return true }
        return false
    }

    var errorDescription: String? {
        switch self {
        case .accessNotAsked:
            return "QueueSync can't read your Music library, so nothing was synced. Allow access on the Music tab."
        case .accessRefused:
            // Copies `PhotoError.notAllowed`.
            return "QueueSync isn't allowed to read your Music library. You can allow it in System Settings › Privacy & Security › Media & Apple Music."
        case .accessDenied:
            return "QueueSync couldn't open your Music library. If it's on an external drive, connect it and try again."
        case .fixtureUnreadable(let underlying):
            return "The test library file couldn't be read. (\(underlying))"
        }
    }

    /// The message with macOS's own error text, for the log: it helps nobody
    /// on screen (#286, #296).
    var logDescription: String {
        switch self {
        case .accessRefused(let underlying), .accessDenied(let underlying):
            return "\(errorDescription ?? "") (\(underlying))"
        case .accessNotAsked, .fixtureUnreadable:
            return errorDescription ?? ""
        }
    }
}
