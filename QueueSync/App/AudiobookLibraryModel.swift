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
//  sync through `source`, so a sync never uses an old list.
//

import Foundation
import Observation

@MainActor
@Observable
final class AudiobookLibraryModel {

    enum State: Equatable {
        case idle
        case loading
        case loaded([Audiobook])
        case failed(String)
    }

    private(set) var state: State = .idle {
        didSet { loadCount += 1 }
    }

    /// Counts changes to `state`, so the browser's cache can tell a re-read
    /// apart without comparing whole libraries.
    private(set) var loadCount = 0

    /// `true` while Apple Books is being read, including re-reads (which
    /// keep the old list showing in `state`).
    private(set) var isReading = false

    /// How far the read has got (books checked, of those in Books' list),
    /// while one runs; `nil` otherwise (#235).
    private(set) var readProgress: AudiobookReadProgress?

    /// The "looks healthy" check for every book last read; `nil` until read.
    private(set) var health: LibraryHealth?

    /// `true` if the last read found no list of books at all, which shows as
    /// no audiobooks. A sync then leaves the card's alone; with a list that's
    /// empty it removes them (#324).
    private(set) var isListMissing = false

    /// The source of the last read, for `health(for:)`.
    @ObservationIgnored private var lastSource: (any AudiobookSource)?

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
            state = .idle
            return
        }
        if case .loaded = state {} else { state = .loading }
        isReading = true
        readProgress = nil
        defer {
            if number == readNumber {
                isReading = false
                readProgress = nil
            }
        }
        do {
            let books = try await source.loadAudiobooks { progress in
                Task { @MainActor in self.show(progress, forRead: number) }
            }
            guard number == readNumber else { return }
            lastSource = source
            health = source.health(of: books, selection: nil)
            isListMissing = false
            state = .loaded(books)
        } catch AudiobookError.noBooksList {
            guard number == readNumber else { return }
            lastSource = source
            health = source.health(of: [], selection: nil)
            isListMissing = true
            state = .loaded([])
        } catch {
            guard number == readNumber else { return }
            health = nil
            state = .failed(error.localizedDescription)
        }
    }

    /// Shows `progress` if it's for the read still running and further on
    /// than what's shown (updates hop here from other threads and may
    /// arrive late or out of order). Copies `PhotoLibraryModel`.
    private func show(_ progress: AudiobookReadProgress, forRead number: Int) {
        guard isReading, number == readNumber, progress.done >= (readProgress?.done ?? 0) else { return }
        readProgress = progress
    }

    /// The "looks healthy" check for the books a Q2 chooses, or `nil` until read.
    ///
    /// - Parameter selection: That Q2's audiobook choice.
    func health(for selection: AudiobookSelection) -> LibraryHealth? {
        guard case .loaded(let books) = state, let lastSource else { return nil }
        return lastSource.health(of: books, selection: selection)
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
