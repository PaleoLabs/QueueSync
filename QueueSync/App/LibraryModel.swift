//
//  LibraryModel.swift
//  QueueSync › App
//
//  PURPOSE
//  Holds the app's current view of the Apple Music library for the UI:
//  whether it's loading, the latest snapshot, its health, and any error.
//
//  HOW IT FITS
//      LibrarySource (Core) ──loadSnapshot()──▶ LibraryModel ──observed by──▶ Views
//
//  Opening the Music library brings up macOS's permission question, so
//  every way to it goes through here and waits for `access` (#274): only
//  the Allow Access button (`allowAccess`) may bring the question up.
//
//  SWIFT FEATURES USED HERE
//  • `@Observable` (a macro from the Observation framework) makes SwiftUI
//    automatically redraw any view that reads a property of this class
//    when that property changes. No manual "publish" calls needed.
//  • `@MainActor` means every property and method runs on the main
//    thread. UI state must only change on the main thread, and marking the
//    whole class guarantees that at compile time.
//

import Foundation
import Observation
import OSLog

/// UI-facing state for the Apple Music library.
@MainActor
@Observable
final class LibraryModel {

    /// The loading lifecycle, shown by the views.
    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    /// Where loading currently stands.
    private(set) var state: LoadState = .idle

    /// The most recently loaded snapshot, if any.
    private(set) var snapshot: LibrarySnapshot?

    /// Result of the "Mac looks empty" check from the last read; `nil` until
    /// read, or if it failed.
    private(set) var health: LibraryHealth?

    /// How long the last load took, for the prototype's diagnostics.
    private(set) var lastLoadDuration: Duration?

    /// Goes up by one each time a snapshot loads, so views can tell a new
    /// read from the old one cheaply (snapshots aren't `Equatable`).
    private(set) var loadCount = 0

    /// The source we read from. Real library in the app; fixtures in previews.
    private let source: any LibrarySource

    /// Access to the Music library.
    let access: MusicAccess

    /// Access to drives and folders outside the Mac's Music folder that hold
    /// songs (#284).
    let songFolders: SongFoldersAccess

    /// The snapshot, for the lists: `nil` too while QueueSync may not read
    /// the library, even if an earlier read left one.
    var listedSnapshot: LibrarySnapshot? { access.status == .allowed ? snapshot : nil }

    /// A read-only reader for these tracks' artwork (for album covers),
    /// or `nil` if the source has none or access was never asked for.
    func artworkReader(for trackIDs: Set<PersistentID>) -> (any AlbumArtworkProviding)? {
        access.status == .notAllowed ? nil : source.artworkReader(for: trackIDs)
    }

    /// One song's artwork for the song inspector, read off the main thread.
    /// The reader covers the whole library and is opened on first use (a
    /// second or two), then kept until the library is read again.
    ///
    /// - Parameter trackID: The song.
    /// - Returns: Image data, or `nil` if it has none.
    func artworkData(for trackID: PersistentID) async -> Data? {
        if browserArtwork == nil, let ids = snapshot.map({ Set($0.tracksByID.keys) }) {
            browserArtwork = artworkReader(for: ids)
        }
        guard let reader = browserArtwork else { return nil }
        return await Task.detached(priority: .userInitiated) { reader.artworkData(for: trackID) }.value
    }

    /// The inspector's artwork reader (see `artworkData(for:)`).
    @ObservationIgnored private var browserArtwork: (any AlbumArtworkProviding)?

    /// Creates the model. Nothing is read yet.
    ///
    /// - Parameters:
    ///   - source: Where to read the library from. Defaults to the real
    ///     Apple Music library (read-only).
    ///   - access: Whether it may be read. Defaults to macOS's answer.
    ///   - songFolders: The drives and folders already allowed.
    init(source: any LibrarySource = ITunesLibrarySource(), access: MusicAccess = MusicAccess(),
         songFolders: SongFoldersAccess = SongFoldersAccess()) {
        self.source = source
        self.access = access
        self.songFolders = songFolders
    }

    /// Asks macOS for access to Music (its privacy prompt, the first time),
    /// then reads the library.
    func allowAccess() async {
        await access.allow()
        await load()
    }

    /// Asks for the drive or folder that holds most of these songs, then
    /// reads the library again, so they can be copied.
    ///
    /// - Returns: A message if the chosen folder, or a place in it, was refused.
    func allowSongAccess(for tracks: [Track]) async -> String? {
        let waiting = snapshot?.tracks.filter { $0.availability == .noAccess } ?? []
        let result = await songFolders.allow(for: tracks, library: waiting)
        switch result {
        case .cancelled, .refused: return result.problem
        case .allowed, .partlyAllowed: break
        }
        // A read already under way may have passed these songs.
        if let loadTask { await loadTask.value }
        await load()
        return result.problem
    }

    /// Loads (or reloads) the library snapshot. Does nothing while access was
    /// never asked for; once refused it still tries, as only a read notices
    /// that access was turned on again (see `MusicAccess`).
    ///
    /// The `await` hands the slow work to the source's background thread;
    /// while it runs, the main thread stays free to draw the spinner.
    ///
    /// - Side effects: Updates `state`, `snapshot`, `health`. Read-only
    ///   toward the library itself.
    func load() async {
        guard access.status != .notAllowed else { return }
        // Already loading (a double-click, or a sync starting during a
        // read): wait for that load instead of starting another, so the
        // caller sees its result rather than an old or missing snapshot.
        if let loadTask {
            await loadTask.value
            return
        }
        let task = Task { await performLoad() }
        loadTask = task
        await task.value
        loadTask = nil
    }

    /// The load in progress, shared by everyone who asks for one meanwhile.
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    /// How long a read may go without progress before QueueSync says the
    /// library isn't responding. A read that keeps moving is waited for,
    /// however long it takes: macOS's library service can answer slowly for
    /// minutes, then quickly again (#216, see `ITunesLibrarySource`).
    static let stallLimit: Duration = .seconds(30)

    /// Shown when the read makes no progress for `stallLimit` after the
    /// songs were listed.
    static let notRespondingMessage = "The Music library isn't responding. Try again in a moment. If it keeps happening, open the Music app, or restart your Mac."

    /// Shown instead when the read stalls before the songs are listed. While
    /// macOS asks for access to Music, opening the library waits for the
    /// answer, and QueueSync can't tell that from a stuck library service.
    static let stillWaitingMessage = "QueueSync is still waiting for the Music library. If macOS is asking for access, click Allow. Otherwise, open the Music app, or restart your Mac."

    /// How far the current read has got, once its songs are listed (the
    /// sidebar, the Music browser and the sync sheet show it); `nil` when
    /// not reading.
    private(set) var readProgress: LibraryReadProgress?

    /// A read that stalled and may still finish, with its progress.
    /// `ITLibrary` can't be cancelled, so Try Again waits for this one
    /// instead of starting another, and if it finishes on its own, its
    /// result is used.
    @ObservationIgnored private var slowRead: (task: Task<LibrarySnapshot, any Error>, watch: LibraryReadWatch)?

    /// Reads the library once and updates `state`, `snapshot` and `health`.
    private func performLoad() async {
        state = .loading
        // Close the Song Info artwork reader's library connection before
        // opening a new one: two open at once may upset macOS's library
        // service (AMPLibraryAgent). It reopens on demand.
        browserArtwork = nil
        let clock = ContinuousClock()
        let start = clock.now
        let source = self.source
        let read: Task<LibrarySnapshot, any Error>
        let watch: LibraryReadWatch
        if let slowRead {
            // #216: a stuck read makes every retry wait on it; the log shows it.
            Self.logger.notice("Library read: waiting again for the earlier read that stopped moving")
            (read, watch) = slowRead
            watch.restartClock() // A fresh stall limit for this wait.
        } else {
            let newWatch = LibraryReadWatch()
            watch = newWatch
            // Groupings and orderings are worked out here too, off the main
            // thread, so the Music tab's first clicks don't pay for them.
            let songFolders = self.songFolders
            read = Task.detached(priority: .userInitiated) {
                // A music drive may have been connected since the last read.
                await songFolders.renew()
                let snapshot = try await source.loadSnapshot(watch: newWatch)
                SelectionResolver.prepare(snapshot)
                return snapshot
            }
        }
        slowRead = nil

        // The views show the count; checked a few times a second.
        let showProgress = Task { [weak self] in
            while !Task.isCancelled {
                self?.readProgress = watch.progress
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        defer {
            showProgress.cancel()
            readProgress = nil
        }

        switch await TimeLimit.result(of: read, stallingAfter: Self.stallLimit, watch: watch) {
        case .success(let loaded)?:
            apply(loaded, duration: clock.now - start)
        case .failure(let error)?:
            access.readEnded(refused: (error as? LibraryError)?.isRefusal == true)
            health = nil // The old snapshot stays, but says nothing about now.
            state = .failed(error.localizedDescription)
            // With macOS's own error text, which the message leaves out.
            let details = (error as? LibraryError)?.logDescription ?? error.localizedDescription
            Self.logger.error("Library load failed: \(details, privacy: .public)")
        case nil:
            // A refusal comes back at once, so this isn't one.
            access.readEnded(refused: false)
            health = nil
            slowRead = (read, watch)
            // No progress yet means the songs were never listed.
            let isOpening = watch.progress == nil
            state = .failed(isOpening ? Self.stillWaitingMessage : Self.notRespondingMessage)
            Self.logger.error("Library load made no progress for \(Self.stallLimit, privacy: .public), \(isOpening ? "before" : "after", privacy: .public) the songs were listed")
            // If it does finish later (and nobody is waiting on it again),
            // use it.
            Task { [weak self] in
                guard let loaded = try? await read.value else { return }
                Self.logger.notice("Library read: the read that stopped moving finished after \(clock.now - start, privacy: .public)")
                guard let self, self.slowRead?.task == read, case .failed = self.state else { return }
                self.slowRead = nil
                self.apply(loaded, duration: clock.now - start)
            }
        }
    }

    /// Publishes a freshly read snapshot.
    private func apply(_ loaded: LibrarySnapshot, duration: Duration) {
        access.readEnded(refused: false)
        snapshot = loaded
        loadCount += 1
        health = LibraryHealthCheck.evaluate(loaded)
        lastLoadDuration = duration
        state = .loaded
        logSummary(loaded)
    }

    // MARK: - Diagnostics

    /// Writes to the macOS unified log (view it in Console.app by
    /// filtering for subsystem "com.emediadesigns.QueueSync").
    private static let logger = Logger(subsystem: "com.emediadesigns.QueueSync", category: "library")

    /// Logs a short, counts-only summary of a loaded snapshot.
    ///
    /// Only counts and the health result are logged — never song titles or
    /// file paths — so the system log doesn't collect details of your
    /// library.
    ///
    /// - Parameter snapshot: The snapshot just loaded.
    private func logSummary(_ snapshot: LibrarySnapshot) {
        let counts = snapshot.availabilityCounts
        let byKind = TrackAvailability.allCases
            .map { "\($0.rawValue)=\(counts[$0, default: 0])" }
            .joined(separator: " ")
        let smart = snapshot.playlists.filter { $0.kind == .smart }.count
        let folders = snapshot.playlists.filter { $0.kind == .folder }.count
        let health = health.map { String(describing: $0) } ?? "unknown"
        let mediaFolderKnown = snapshot.mediaFolderURL != nil
        let duration = lastLoadDuration.map { String(describing: $0) } ?? "?"
        Self.logger.notice("""
            Library loaded: tracks=\(snapshot.tracks.count, privacy: .public) \
            \(byKind, privacy: .public) playlists=\(snapshot.playlists.count, privacy: .public) \
            smart=\(smart, privacy: .public) folders=\(folders, privacy: .public) \
            artists=\(snapshot.artistGroups.count, privacy: .public) \
            albums=\(snapshot.albumGroups.count, privacy: .public) \
            genres=\(snapshot.genreGroups.count, privacy: .public) \
            mediaFolderKnown=\(mediaFolderKnown, privacy: .public) \
            health=\(health, privacy: .public) duration=\(duration, privacy: .public)
            """)
    }
}
