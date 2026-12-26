//
//  SongAccess.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Which songs QueueSync may open (#361): those in the Mac's Music folder,
//  and those in a drive or folder the user allowed with Allow Access…. Every
//  other song waits under Can't Sync, even where the sandbox would let
//  QueueSync open it.
//
//  WHY THE SANDBOX'S ANSWER ISN'T ENOUGH
//  • The sandbox covers the Downloads folder, for Q2 Pod data backups, but
//    macOS has a privacy question of its own for it. It comes up when a file
//    there is opened, and the opening waits for the answer: a sync would
//    stop at the first song until someone clicked.
//  • Documents, Desktop, drives and network drives can have such a question,
//    too. A folder that holds several of them, such as the home folder, can
//    be allowed in one go, but each place in it has its own question.
//
//  So Allow Access… opens one song in each place while the user is there
//  (`open(_:)`), and only a place where that worked counts as allowed.
//
//  HOW IT FITS
//  `SongFoldersAccess` (App) tells `shared` what's allowed. `SongFileFacts
//  .isBlocked` asks it. Under `swift test` nothing is held back, unless a
//  test makes its own.
//
//  SAFETY
//  `isHeldBack` only works out paths. `open` opens read-only, reads nothing
//  and closes, so a file that's only in iCloud isn't downloaded.
//

import Darwin
import Foundation
import Synchronization

/// The places songs may be opened in. Safe to use from any thread.
final class SongAccess: Sendable {

    /// The app's one list.
    static let shared = SongAccess()

    /// What was allowed, links resolved.
    struct Allowed: Equatable, Sendable {
        /// The drives and folders the user chose.
        var folders: [String] = []
        /// The places (`SongPlace`) one of whose songs was opened. Only
        /// matters for a folder that holds several places.
        var openedPlaces: Set<String> = []
    }

    private struct State {
        var allowed: Allowed?
        var musicFolders: [String] = []
    }

    private let state = Mutex(State())
    private let home: URL

    /// - Parameter home: The user's real home folder. Injectable for tests.
    init(home: URL = PathGuard.realHomeDirectory) {
        self.home = home
    }

    /// Sets what's allowed. From then on, songs elsewhere are held back.
    func update(_ allowed: Allowed) {
        let music = home.appending(path: "Music", directoryHint: .isDirectory).path
        // As it's written, and where it really is if it's a link.
        let folders = [music, PathGuard.realPath(music)].compactMap { $0 }
        state.withLock { $0 = State(allowed: allowed, musicFolders: folders) }
    }

    /// `true` if this song mustn't be opened: it's outside the Music folder,
    /// and its place wasn't allowed. Links are followed, so a song reached
    /// through one in the Music folder counts where it really is.
    func isHeldBack(_ file: URL) -> Bool {
        let state = state.withLock { $0 }
        guard let allowed = state.allowed else { return false }
        let path = PathGuard.realPath(file.path) ?? file.standardizedFileURL.path
        if state.musicFolders.contains(where: { Self.isIn(path, $0) }) { return false }
        let folders = allowed.folders.filter { Self.isIn(path, $0) }
        guard !folders.isEmpty else { return true }
        let place = SongPlace.holding(file, home: home).url.path
        // The place itself, or a folder in it: opening one of its songs was
        // part of allowing it.
        return !folders.contains { Self.isIn($0, place) } && !allowed.openedPlaces.contains(place)
    }

    private static func isIn(_ path: String, _ folder: String) -> Bool {
        path == folder || path.hasPrefix(folder == "/" ? "/" : folder + "/")
    }

    // MARK: - Opening one song in each place

    /// What came of opening a song in each place.
    struct Opening: Equatable, Sendable {
        var opened: Set<SongPlace> = []
        /// macOS said no (`EPERM`): Don't Allow, now or earlier.
        var refused: Set<SongPlace> = []
    }

    /// Opens one of these songs in each place, so that macOS asks its own
    /// question now, if it has one.
    ///
    /// A song that can't be opened for another reason (it's gone, or its own
    /// permissions) says nothing about the place, so the next one is tried.
    /// If none says anything, the place counts as opened: macOS didn't refuse.
    ///
    /// - Parameter tryFile: Opens a file, `0` or the error. For tests.
    /// - Side effects: Waits as long as a question is on screen, so never
    ///   call it on the main thread.
    static func open(_ files: [URL], home: URL = PathGuard.realHomeDirectory,
                     tryFile: (URL) -> Int32 = SongAccess.openAndClose) -> Opening {
        var result = Opening()
        for (place, songs) in Dictionary(grouping: files, by: { SongPlace.holding($0, home: home) }) {
            var isRefused = false
            for song in songs {
                let error = tryFile(song)
                isRefused = error == EPERM
                if error == 0 || isRefused { break }
            }
            if isRefused { result.refused.insert(place) } else { result.opened.insert(place) }
        }
        return result
    }

    static func openAndClose(_ file: URL) -> Int32 {
        let descriptor = Darwin.open(file.path, O_RDONLY | O_CLOEXEC)
        guard descriptor >= 0 else { return errno }
        close(descriptor)
        return 0
    }
}
