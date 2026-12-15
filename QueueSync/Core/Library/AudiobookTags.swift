//
//  AudiobookTags.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  Reads the title and author inside an audiobook's own file, for Settings ›
//  General › Use the tags in audiobook files (#147). Apple Books often names
//  a book from its file name when it's added, and keeps that name after the
//  file is retagged.
//
//  WHICH TAG NAMES THE BOOK
//  • Title: Album, then Title. Album first, because in a book split into
//    several files each file's title is often "Part 1 of 2", while the album
//    names the book. For the same reason Title is used only for a book with
//    one file.
//  • Author: Author, then Album Artist, then Artist.
//  A missing or blank tag gives `nil`, and Apple Books' value is kept.
//
//  SAFETY
//  Opens the Mac file read-only through AVFoundation. Nothing is written.
//
//  HOW IT FITS
//  `AppleBooksSource` reads the first part's tags when the setting is on.
//

import AVFoundation
import Foundation

/// The tags inside one audiobook file that can name the book.
struct AudiobookTags: Equatable, Sendable {

    var album: String?
    var title: String?
    var author: String?
    var albumArtist: String?
    var artist: String?

    /// The book's title by its tags, or `nil` to keep Apple Books'.
    ///
    /// - Parameter partCount: How many files the book has.
    func bookTitle(partCount: Int) -> String? {
        Self.cleaned(album) ?? (partCount == 1 ? Self.cleaned(title) : nil)
    }

    /// The book's author by its tags, or `nil` to keep Apple Books'.
    var bookAuthor: String? {
        Self.cleaned(author) ?? Self.cleaned(albumArtist) ?? Self.cleaned(artist)
    }

    /// `text` trimmed, or `nil` if nothing is left.
    private static func cleaned(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// The tags in the file at `url`: MPEG-4 (`.m4b`, `.m4a`) and ID3
    /// (`.mp3`). `nil` if the file can't be read.
    @Sendable static func read(_ url: URL) async -> AudiobookTags? {
        guard let items = try? await AVURLAsset(url: url).load(.metadata) else { return nil }
        func text(_ identifiers: AVMetadataIdentifier...) async -> String? {
            for identifier in identifiers {
                for item in AVMetadataItem.metadataItems(from: items, filteredByIdentifier: identifier) {
                    if let text = cleaned(try? await item.load(.stringValue)) { return text }
                }
            }
            return nil
        }
        return AudiobookTags(
            album: await text(.iTunesMetadataAlbum, .id3MetadataAlbumTitle),
            title: await text(.iTunesMetadataSongName, .id3MetadataTitleDescription),
            author: await text(.iTunesMetadataAuthor),
            albumArtist: await text(.iTunesMetadataAlbumArtist, .id3MetadataBand),
            artist: await text(.iTunesMetadataArtist, .id3MetadataLeadPerformer))
    }
}
