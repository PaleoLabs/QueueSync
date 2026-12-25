//
//  AudiobookMarks.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Where each audiobook stands relative to a player, for the sidebar's Books
//  browser: on the player, copied at the next sync, not chosen, or can't sync.
//  The audiobook counterpart of `LibraryMarks`. Also says when the
//  sidebar's Audiobooks section shows (#70).
//
//  HOW IT FITS
//  Built by `AudiobookBrowserView` from the books in Apple Books, the
//  Mac-side record of the card (`CardContentsRecord.audiobookIDs`) and the
//  Q2's saved audiobook settings. Read-only: nothing here plans a sync.
//

import Foundation

/// Audiobook marks for the Books browser.
struct AudiobookMarks: Sendable, Equatable {

    /// Books on the player, or `nil` when there's no record of its books
    /// (no player read yet, or a record saved before audiobooks were recorded).
    let onPlayerIDs: Set<String>?

    /// The player's saved audiobook settings, or `nil` without a player.
    let selection: AudiobookSelection?

    /// What the connected card's format can hold, if that's limited (#278).
    let fileSizeLimit: FileSizeLimit?

    /// `true` when there's a player's books to compare with.
    var hasPlayer: Bool { onPlayerIDs != nil }

    /// Builds the marks.
    ///
    /// - Parameters:
    ///   - record: The player's last known contents, if any.
    ///   - selection: Its saved audiobook settings, if any.
    ///   - fileSizeLimit: The biggest file its card can hold.
    init(record: CardContentsRecord?, selection: AudiobookSelection?, fileSizeLimit: FileSizeLimit? = nil) {
        self.fileSizeLimit = fileSizeLimit
        onPlayerIDs = record?.audiobookIDs
        self.selection = onPlayerIDs == nil ? nil : selection
    }

    /// `true` if a book can be copied to this player's card.
    func canSync(_ book: Audiobook) -> Bool {
        book.availability == .available && fileSizeLimit?.refuses(book) != true
    }

    /// Where one book stands, or `nil` when there's no player to compare with
    /// and the book can be copied.
    func placement(of book: Audiobook) -> TrackPlacement? {
        // A book can be on the card yet no longer copyable (removed from
        // Books, say); the card still has it.
        if onPlayerIDs?.contains(book.id) == true { return .onPlayer }
        guard canSync(book) else { return .cantSync }
        guard onPlayerIDs != nil else { return nil }
        return selection?.includes(book) == true ? .nextSync : .notChosen
    }
}
