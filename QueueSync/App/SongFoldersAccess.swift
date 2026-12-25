//
//  SongFoldersAccess.swift
//  QueueSync › App
//
//  PURPOSE
//  Permission to read songs outside the Mac's Music folder, such as on an
//  external drive (#284). The sandbox covers ~/Music only, so the user picks
//  the drive or folder once in an Open panel (Allow Access… on the Music
//  tab). It's then remembered with a read-only security-scoped bookmark in
//  UserDefaults, like Apple Books' folder (`BooksAccess`).
//
//  DIFFERENT FROM `BooksAccess`
//  • There can be several: songs may be on two drives and in Documents.
//  • A drive can be connected after QueueSync was opened, so the bookmarks
//    are tried again at each library read (`renew`), not only at launch.
//  • They're resolved without mounting: the usual way attaches an ejected
//    disk image again by itself, and could ask for a server's password.
//
//  SAFETY
//  The bookmarks are read-only, so nothing can be written there even by
//  mistake. Holding access doesn't keep a drive from being ejected (tested).
//
//  HOW IT FITS
//  Owned by `LibraryModel`. `SongFileFacts.isBlocked` finds the songs that
//  need it.
//

import AppKit
import Foundation

/// The drives and folders outside ~/Music that QueueSync may read songs from.
@MainActor
final class SongFoldersAccess {

    /// How asking went.
    enum Answer: Equatable {
        case allowed
        case cancelled
        /// Refused, or couldn't be saved: why.
        case refused(String)

        var problem: String? {
            if case .refused(let why) = self { why } else { nil }
        }
    }

    /// UserDefaults key for the bookmarks, an array.
    static let bookmarksKey = "songFolderBookmarks"

    private let defaults: UserDefaults

    /// The folders access is started for, by bookmark.
    private var held: [Data: URL] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private var bookmarks: [Data] {
        get { defaults.array(forKey: Self.bookmarksKey) as? [Data] ?? [] }
        set { defaults.set(newValue, forKey: Self.bookmarksKey) }
    }

    /// Starts access to each allowed folder that can be reached now. One on
    /// a drive that isn't connected is kept for next time.
    func renew() async {
        let saved = bookmarks
        guard !saved.isEmpty else { return }
        // Off the main thread: a drive that's slow to wake must not freeze
        // the window.
        let found = await Task.detached { saved.map(Self.resolve) }.value
        for (bookmark, resolved) in zip(saved, found) {
            guard let resolved, bookmarks.contains(bookmark) else { continue }
            // Still the same place, and still open to QueueSync. A drive that
            // was reconnected can come back under another path.
            if let old = held[bookmark], old.path == resolved.url.path, !SongFileFacts.isBlocked(old) { continue }
            guard resolved.url.startAccessingSecurityScopedResource() else { continue }
            held.removeValue(forKey: bookmark)?.stopAccessingSecurityScopedResource()
            var current = bookmark
            if resolved.isStale, let fresh = try? resolved.url.bookmarkData(options: Self.bookmarkOptions) {
                bookmarks = bookmarks.map { $0 == bookmark ? fresh : $0 }
                current = fresh
            }
            held[current] = resolved.url
        }
    }

    /// Asks for the place that holds most of these songs in an Open panel,
    /// and remembers what's chosen: the place itself, or a folder in it.
    func allow(for tracks: [Track]) -> Answer {
        guard let place = SongPlace.counts(of: tracks).first?.place else { return .cancelled }
        let panel = NSOpenPanel()
        panel.message = "To copy songs from “\(place.name)”, allow QueueSync to read it. It's already selected: click Allow Access. QueueSync only reads it."
        panel.prompt = "Allow Access"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.directoryURL = place.url
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }

        let picked = PathGuard.realPath(url.path) ?? url.standardizedFileURL.path
        guard tracks.contains(where: { SongPlace.isFile($0.fileURL, in: picked) }) else {
            return .refused("None of these songs are in “\(url.lastPathComponent)”. Click Allow Access… again and choose “\(place.name)”, which it opens at.")
        }
        guard url.startAccessingSecurityScopedResource() else {
            return .refused("Couldn't get access to “\(url.lastPathComponent)”.")
        }
        let bookmark: Data
        do {
            bookmark = try url.bookmarkData(options: Self.bookmarkOptions)
        } catch {
            url.stopAccessingSecurityScopedResource()
            return .refused("Couldn't remember access to “\(url.lastPathComponent)”: \(error.localizedDescription)")
        }
        // A folder allowed before that's inside this one isn't needed anymore.
        for (old, folder) in held where SongPlace.isFile(folder, in: picked) {
            held.removeValue(forKey: old)?.stopAccessingSecurityScopedResource()
            bookmarks.removeAll { $0 == old }
        }
        bookmarks.append(bookmark)
        held[bookmark] = url
        return .allowed
    }

    /// Finds a bookmark's folder without mounting anything or showing a
    /// dialog; `nil` if it isn't there now.
    private nonisolated static func resolve(_ bookmark: Data) -> (url: URL, isStale: Bool)? {
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark,
                                 options: [.withSecurityScope, .withoutMounting, .withoutUI],
                                 bookmarkDataIsStale: &isStale) else { return nil }
        return (url, isStale)
    }

    /// Read-only: QueueSync never writes where your songs are.
    private nonisolated static let bookmarkOptions: URL.BookmarkCreationOptions = [
        .withSecurityScope, .securityScopeAllowOnlyReadAccess,
    ]
}
