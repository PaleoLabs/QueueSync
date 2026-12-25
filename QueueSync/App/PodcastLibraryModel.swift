//
//  PodcastLibraryModel.swift
//  QueueSync › App
//
//  PURPOSE
//  The episodes the Podcasts app has downloaded, grouped by show, for the
//  Podcasts tab and the capacity bar. Reads them (read-only) once access
//  to the Podcasts app has been allowed.
//
//  HOW IT FITS
//  Owned by `AutoSyncController` with `PodcastsAccess`, like
//  `AudiobookLibraryModel`. The tab calls `load()` when shown;
//  `SyncCoordinator` reads the episodes again at each sync through
//  `source`, so a sync never uses an old list, and hands them to
//  `show(_:)` (#292).
//

import Foundation
import Observation

@MainActor
@Observable
final class PodcastLibraryModel {

    typealias State = LibraryListState<[PodcastShow]>

    private(set) var state: State = .idle {
        didSet { loadCount += 1 }
    }

    /// Counts changes to `state`, so the browser's cache can tell a re-read
    /// apart without comparing whole libraries.
    private(set) var loadCount = 0

    /// Why the last read failed, or `nil`. The list from before stays in
    /// `state` if there is one (#317).
    private(set) var readError: String?

    /// `true` while the Podcasts app is being read, including re-reads.
    private(set) var isReading = false

    /// How far the read has got (episode lengths read, of those to read),
    /// while one runs; `nil` otherwise (#235).
    private(set) var readProgress: PodcastReadProgress?

    /// Counts reads, so one that a newer read overtook is dropped.
    @ObservationIgnored private var readNumber = 0

    /// The "OK to sync" check from the last read; `nil` until read.
    private(set) var health: LibraryHealth?

    /// How long the last read took, for the sidebar's box; `nil` after a
    /// sync's read, which isn't timed.
    private(set) var readDuration: Duration?

    /// Access to the Podcasts app's folder.
    let access: PodcastsAccess

    init(access: PodcastsAccess) {
        self.access = access
    }

    /// The shows last read (only those with downloaded episodes), or none.
    var shows: [PodcastShow] {
        if case .loaded(let shows) = state { return shows }
        return []
    }

    /// A source reading the Podcasts app now, or `nil` without access.
    var source: (any PodcastSource)? {
        guard access.status == .allowed, let folder = access.folder else { return nil }
        return ApplePodcastsSource(folder: folder)
    }

    /// Reads (or re-reads) the downloaded episodes.
    func load() async {
        readNumber += 1
        let number = readNumber
        guard let source else {
            isReading = false
            readError = nil
            state = .idle
            return
        }
        state = state.whileReading
        readError = nil
        isReading = true
        readProgress = nil
        defer {
            if number == readNumber {
                isReading = false
                readProgress = nil
            }
        }
        let clock = ContinuousClock()
        let started = clock.now
        do {
            let shows = try await source.loadPodcasts { progress in
                Task { @MainActor in self.show(progress, forRead: number) }
            }
            guard number == readNumber else { return }
            health = source.health()
            readDuration = clock.now - started
            state = .loaded(shows)
        } catch {
            guard number == readNumber else { return }
            health = nil // An old list stays, but says nothing about now.
            readError = error.localizedDescription
            state = state.afterFailure(error.localizedDescription)
        }
    }

    /// Shows the episodes a sync just read (#292), in place of a read still
    /// running here.
    func show(_ shows: [PodcastShow]) {
        readNumber += 1
        isReading = false
        readProgress = nil
        readError = nil
        readDuration = nil // The sync's read wasn't timed.
        health = .healthy // A sync hands over only a list it trusts.
        state = .loaded(shows)
    }

    /// Shows `progress` if it's for the read still running and further on
    /// than what's shown (updates hop here from other threads and may
    /// arrive late or out of order). Copies `PhotoLibraryModel`.
    private func show(_ progress: PodcastReadProgress, forRead number: Int) {
        guard isReading, number == readNumber, progress.done >= (readProgress?.done ?? 0) else { return }
        readProgress = progress
    }

    /// Asks for access to the Podcasts app, then reads the episodes.
    ///
    /// - Returns: A message if access wasn't given.
    func allowAccess() async -> String? {
        let problem = access.allow()
        await load()
        return problem
    }
}
