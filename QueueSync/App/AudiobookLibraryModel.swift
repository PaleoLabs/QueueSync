//
//  AudiobookLibraryModel.swift
//  QueueSync › App
//
//  PURPOSE
//  The audiobooks in Apple Books, for the Audiobooks tab and for syncing.
//  Reads them (read-only) once access to Apple Books has been allowed.
//
//  HOW IT FITS
//  Owned by `AutoSyncController` with `BooksAccess`. The tab calls
//  `load()` when shown; `SyncCoordinator` reads the books again at each
//  sync through `source`, so a sync never uses an old list, and hands them
//  to `show(_:readBy:)` (#292).
//

import Foundation
import Observation

@MainActor
@Observable
final class AudiobookLibraryModel {

    typealias State = LibraryListState<[Audiobook]>

    private(set) var state: State = .idle {
        didSet { loadCount += 1 }
    }

    /// Counts changes to `state`, so the browser's cache can tell a re-read
    /// apart without comparing whole libraries.
    private(set) var loadCount = 0

    /// Why the last read failed, or `nil`. The list from before stays in
    /// `state` if there is one (#317).
    private(set) var readError: String?

    /// `true` while Apple Books is being read, including re-reads (which
    /// keep the old list showing in `state`).
    private(set) var isReading = false

    /// How far the read has got (books checked, of those in Books' list),
    /// while one runs; `nil` otherwise (#235).
    private(set) var readProgress: AudiobookReadProgress?

    /// The last read's "OK to sync" check; `nil` until read.
    private(set) var health: LibraryHealth?

    /// `true` if the last read found no list of books at all, which shows as
    /// no audiobooks. A sync then leaves the card's alone; with a list that's
    /// empty it removes them (#324).
    private(set) var isListMissing = false

    /// How long the last read took, for the sidebar's box; `nil` after a
    /// sync's read, which isn't timed.
    private(set) var readDuration: Duration?

    /// Access to Apple Books' folder.
    let access: BooksAccess

    init(access: BooksAccess) {
        self.access = access
    }

    /// The books last read, or none.
    var books: [Audiobook] {
        if case .loaded(let books) = state { return books }
        return []
    }

    /// A source reading Apple Books now, or `nil` without access.
    var source: (any AudiobookSource)? {
        guard access.status == .allowed, let folder = access.folder else { return nil }
        return AppleBooksSource(folder: folder,
                                usesFileTags: UserDefaults.standard.bool(forKey: Self.fileTagsKey))
    }

    /// Settings › General › Use the tags in audiobook files (#147): off
    /// until turned on. Every read, a sync's included, follows it.
    static let fileTagsKey = "audiobooksUseFileTags"

    /// Counts reads, so one that a newer read overtook is dropped: the
    /// setting above can change while books are being read.
    @ObservationIgnored private var readNumber = 0

    /// Reads (or re-reads) the audiobooks.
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
            let books = try await source.loadAudiobooks { progress in
                Task { @MainActor in self.show(progress, forRead: number) }
            }
            guard number == readNumber else { return }
            health = source.health()
            isListMissing = false
            readDuration = clock.now - started
            state = .loaded(books)
        } catch AudiobookError.noBooksList {
            guard number == readNumber else { return }
            health = source.health()
            isListMissing = true
            readDuration = clock.now - started
            state = .loaded([])
        } catch {
            guard number == readNumber else { return }
            health = nil // An old list stays, but says nothing about now.
            readError = error.localizedDescription
            state = state.afterFailure(error.localizedDescription)
        }
    }

    /// Shows the books a sync just read (#292), in place of a read still
    /// running here. Not if the file tags setting changed since: `load` is
    /// reading them again then.
    func show(_ books: [Audiobook], readBy source: any AudiobookSource) {
        if let source = source as? AppleBooksSource,
           source.usesFileTags != UserDefaults.standard.bool(forKey: Self.fileTagsKey) { return }
        readNumber += 1
        isReading = false
        readProgress = nil
        readError = nil
        readDuration = nil // The sync's read wasn't timed.
        health = .healthy // A sync hands over only a list it trusts.
        isListMissing = false
        state = .loaded(books)
    }

    /// Shows `progress` if it's for the read still running and further on
    /// than what's shown (updates hop here from other threads and may
    /// arrive late or out of order). Copies `PhotoLibraryModel`.
    private func show(_ progress: AudiobookReadProgress, forRead number: Int) {
        guard isReading, number == readNumber, progress.done >= (readProgress?.done ?? 0) else { return }
        readProgress = progress
    }

    /// Asks for access to Apple Books, then reads the books.
    ///
    /// - Returns: A message if access wasn't given.
    func allowAccess() async -> String? {
        let problem = access.allow()
        await load()
        return problem
    }
}
