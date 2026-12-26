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
//  MACOS'S OWN QUESTION (#361)
//  macOS can ask a privacy question of its own when a song in Downloads,
//  Documents, Desktop or on a drive is opened, and the opening waits for the
//  answer. So `allow` opens one of the songs right away, while the user is
//  there. After Don't Allow nothing is remembered, and the songs stay under
//  Can't Sync. `SongAccess` holds back every song whose place wasn't allowed
//  this way, Downloads included, though the sandbox covers it for backups.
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
        /// Allowed, but macOS refused another place in the chosen folder: why.
        case partlyAllowed(String)

        var problem: String? {
            switch self {
            case .allowed, .cancelled: nil
            case .refused(let why), .partlyAllowed(let why): why
            }
        }
    }

    /// UserDefaults key for the bookmarks, an array.
    static let bookmarksKey = "songFolderBookmarks"

    /// UserDefaults key for the places one of whose songs was opened
    /// (`SongAccess.Allowed.openedPlaces`), an array of paths.
    static let openedPlacesKey = "openedSongPlaces"

    private let defaults: UserDefaults

    /// A folder access is started for, and where it really is.
    private struct Held {
        let url: URL
        let realPath: String
    }

    /// The folders access is started for, by bookmark.
    private var held: [Data: Held] = [:]

    /// `true` while `allow` waits for macOS's own question.
    private var isOpeningSongs = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Before the first read, so nothing outside ~/Music is opened yet.
        tellSongAccess()
    }

    private var openedPlaces: Set<String> {
        get { Set(defaults.stringArray(forKey: Self.openedPlacesKey) ?? []) }
        set { defaults.set(newValue.sorted(), forKey: Self.openedPlacesKey) }
    }

    /// Tells the rest of the app which songs may be opened.
    private func tellSongAccess() {
        SongAccess.shared.update(SongAccess.Allowed(folders: held.values.map(\.realPath), openedPlaces: openedPlaces))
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
            if let old = held[bookmark], old.url.path == resolved.url.path,
               !SongFileFacts.isRefusedBySandbox(old.url) { continue }
            guard resolved.url.startAccessingSecurityScopedResource() else { continue }
            held.removeValue(forKey: bookmark)?.url.stopAccessingSecurityScopedResource()
            var current = bookmark
            if resolved.isStale, let fresh = try? resolved.url.bookmarkData(options: Self.bookmarkOptions) {
                bookmarks = bookmarks.map { $0 == bookmark ? fresh : $0 }
                current = fresh
            }
            held[current] = Held(url: resolved.url, realPath: resolved.realPath)
        }
        tellSongAccess()
    }

    /// Asks for the place that holds most of these songs in an Open panel,
    /// opens one of them, and remembers what's chosen: the place itself, a
    /// folder in it, or one that holds several places.
    ///
    /// - Parameters:
    ///   - tracks: The chosen songs that need access.
    ///   - library: Every song that does. In a folder that holds several
    ///     places, macOS's question for each comes up now, and not when one
    ///     of its songs is chosen later.
    func allow(for tracks: [Track], library: [Track]) async -> Answer {
        // Clicked again while macOS's question is still on screen.
        guard !isOpeningSongs else { return .cancelled }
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
        // Until this is done, the songs are still held back, so a sync that
        // starts meanwhile doesn't open them. Off the main thread: opening
        // waits while macOS's question is on screen.
        isOpeningSongs = true
        let songs = (tracks + library).compactMap(\.fileURL)
        let opening = await Task.detached(priority: .userInitiated) {
            SongAccess.open(songs.filter { SongPlace.isFile($0, in: picked) })
        }.value
        isOpeningSongs = false
        guard !opening.opened.isEmpty else {
            url.stopAccessingSecurityScopedResource()
            return .refused(SongPlace.refusedByMacOS(opening.refused))
        }
        let bookmark: Data
        do {
            bookmark = try url.bookmarkData(options: Self.bookmarkOptions)
        } catch {
            url.stopAccessingSecurityScopedResource()
            return .refused("Couldn't remember access to “\(url.lastPathComponent)”: \(error.localizedDescription)")
        }
        var places = openedPlaces.union(opening.opened.map(\.url.path))
        // A folder allowed before that's inside this one isn't needed anymore.
        // One of its songs was opened then, so its place still counts.
        for (old, folder) in held where SongPlace.isFile(folder.url, in: picked) {
            places.insert(SongPlace.holding(URL(filePath: folder.realPath + "/song")).url.path)
            held.removeValue(forKey: old)?.url.stopAccessingSecurityScopedResource()
            bookmarks.removeAll { $0 == old }
        }
        openedPlaces = places.subtracting(opening.refused.map(\.url.path))
        bookmarks.append(bookmark)
        held[bookmark] = Held(url: url, realPath: picked)
        tellSongAccess()
        // Only the places of the songs asked about: the others weren't chosen.
        let refused = opening.refused.intersection(SongPlace.counts(of: tracks).map(\.place))
        return refused.isEmpty ? .allowed : .partlyAllowed(SongPlace.refusedByMacOS(refused))
    }

    /// Finds a bookmark's folder without mounting anything or showing a
    /// dialog; `nil` if it isn't there now.
    private nonisolated static func resolve(_ bookmark: Data) -> (url: URL, realPath: String, isStale: Bool)? {
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark,
                                 options: [.withSecurityScope, .withoutMounting, .withoutUI],
                                 bookmarkDataIsStale: &isStale) else { return nil }
        return (url, PathGuard.realPath(url.path) ?? url.standardizedFileURL.path, isStale)
    }

    /// Read-only: QueueSync never writes where your songs are.
    private nonisolated static let bookmarkOptions: URL.BookmarkCreationOptions = [
        .withSecurityScope, .securityScopeAllowOnlyReadAccess,
    ]
}
