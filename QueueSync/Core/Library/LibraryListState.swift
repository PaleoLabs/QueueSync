//
//  LibraryListState.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  Where reading Apple Books, the Podcasts app or Photos stands, and what a
//  re-read leaves on screen: the old list stays while it runs, and also if it
//  fails (#317), as Music's does.
//
//  HOW IT FITS
//  `AudiobookLibraryModel`, `PodcastLibraryModel` and `PhotoLibraryModel` keep
//  one each. Why a read failed is in their `readError`, which the box at the
//  bottom of the sidebar shows, also over a list that stayed.
//

/// How far a library's list has got.
enum LibraryListState<Contents: Equatable & Sendable>: Equatable, Sendable {
    case idle
    /// The first read: there's no list yet.
    case loading
    case loaded(Contents)
    /// The read failed, and there's no list from before.
    case failed(String)

    /// The state while a read runs: a list that's there stays.
    var whileReading: Self {
        if case .loaded = self { return self }
        return .loading
    }

    /// The state after a read that failed: a list that's there stays.
    func afterFailure(_ message: String) -> Self {
        if case .loaded = self { return self }
        return .failed(message)
    }
}
