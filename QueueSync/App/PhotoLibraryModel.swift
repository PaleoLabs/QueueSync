//
//  PhotoLibraryModel.swift
//  QueueSync › App
//
//  PURPOSE
//  The Photos library's photos and albums, for the Photos tab, the
//  sidebar's Photos browser and the capacity bar (issue #68). Reads them
//  (read-only) once access to Photos has been allowed.
//
//  HOW IT FITS
//  Owned by `AutoSyncController` with `PhotosAccess`, like
//  `PodcastLibraryModel`. The tab calls `load()` when shown;
//  `SyncCoordinator` reads the library again at each sync through
//  `source`, so a sync never uses an old list, and hands it to `show(_:)`
//  (#292).
//

import Foundation
import Observation

@MainActor
@Observable
final class PhotoLibraryModel {

    typealias State = LibraryListState<PhotoLibraryContents>

    private(set) var state: State = .idle

    /// Why the last read failed, or `nil`. The list from before stays in
    /// `state` if there is one (#317).
    private(set) var readError: String?

    /// `true` while the library is being read, including re-reads.
    private(set) var isReading = false

    /// How far a first read has got (photos looked up of those to look
    /// up), while one runs; `nil` otherwise and on quick re-reads.
    private(set) var readProgress: PhotoReadProgress?

    /// The "OK to sync" check from the last read; `nil` until read.
    private(set) var health: LibraryHealth?

    /// How long the last read took, for the sidebar footer.
    private(set) var readDuration: Duration?

    /// Counts finished reads, so views can tell a re-read apart (comparing
    /// whole libraries would be slow).
    private(set) var loadCount = 0

    /// Counts started reads, so one that a newer read overtook is dropped.
    @ObservationIgnored private var readNumber = 0

    /// Access to the Photos library.
    let access: PhotosAccess

    init(access: PhotosAccess) {
        self.access = access
    }

    /// The library last read, or `nil`.
    var contents: PhotoLibraryContents? {
        if case .loaded(let contents) = state { return contents }
        return nil
    }

    /// A source reading the Photos library now, or `nil` without access.
    /// It also renders photos for the card (`PhotoRendering`). Call
    /// `access.refresh()` first if the answer may have changed.
    var source: PhotoKitSource? {
        access.isAllowed ? PhotoKitSource() : nil
    }

    /// Reads (or re-reads) the photos and albums.
    func load() async {
        access.refresh() // Access may have changed in System Settings.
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
            let contents = try await source.loadPhotos { progress in
                Task { @MainActor in self.show(progress, forRead: number) }
            }
            guard number == readNumber else { return }
            health = source.health()
            readDuration = clock.now - started
            state = .loaded(contents)
        } catch {
            guard number == readNumber else { return }
            health = nil // An old list stays, but says nothing about now.
            readError = error.localizedDescription
            state = state.afterFailure(error.localizedDescription)
        }
        loadCount += 1
    }

    /// Shows the library a sync just read (#292), in place of a read still
    /// running here.
    func show(_ contents: PhotoLibraryContents) {
        readNumber += 1
        isReading = false
        readProgress = nil
        readDuration = nil // The sync's read wasn't timed.
        readError = nil
        health = .healthy // A sync hands over only a list it trusts.
        state = .loaded(contents)
        loadCount += 1
    }

    /// Shows `progress` if it's for the read still running and further on
    /// than what's shown (updates hop here from PhotoKit's thread and may
    /// arrive late or out of order).
    private func show(_ progress: PhotoReadProgress, forRead number: Int) {
        guard isReading, number == readNumber, progress.done >= (readProgress?.done ?? 0) else { return }
        readProgress = progress
    }

    /// Asks macOS for access to Photos (its privacy prompt, the first
    /// time), then reads the library.
    func allowAccess() async {
        await access.allow()
        await load()
    }
}
