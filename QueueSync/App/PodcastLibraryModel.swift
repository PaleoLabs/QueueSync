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
//  `source`, so a sync never uses an old list.
//

import Foundation
import Observation

@MainActor
@Observable
final class PodcastLibraryModel {

    enum State: Equatable {
        case idle
        case loading
        case loaded([PodcastShow])
        case failed(String)
    }

    private(set) var state: State = .idle {
        didSet { loadCount += 1 }
    }

    /// Counts changes to `state`, so the browser's cache can tell a re-read
    /// apart without comparing whole libraries.
    private(set) var loadCount = 0

    /// `true` while the Podcasts app is being read, including re-reads.
    private(set) var isReading = false

    /// How far the read has got (episode lengths read, of those to read),
    /// while one runs; `nil` otherwise (#235).
    private(set) var readProgress: PodcastReadProgress?

    /// Counts reads, so a late count from an older read is dropped.
    @ObservationIgnored private var readNumber = 0

    /// The "looks healthy" check from the last read; `nil` until read.
    private(set) var health: LibraryHealth?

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
        guard let source else {
            state = .idle
            return
        }
        if case .loaded = state {} else { state = .loading }
        readNumber += 1
        let number = readNumber
        isReading = true
        readProgress = nil
        defer {
            isReading = false
            if number == readNumber { readProgress = nil }
        }
        do {
            let shows = try await source.loadPodcasts { progress in
                Task { @MainActor in self.show(progress, forRead: number) }
            }
            health = source.health()
            state = .loaded(shows)
        } catch {
            health = nil
            state = .failed(error.localizedDescription)
        }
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
