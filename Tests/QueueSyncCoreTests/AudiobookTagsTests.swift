//
//  AudiobookTagsTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Naming audiobooks by the tags in their files (#147): which tag names the
//  book, when Apple Books' title and author are kept, reading real `.m4b`
//  and `.mp3` files, and what a changed name does at a sync.
//
//  SAFETY
//  Every book is made up and in a temp folder; the real Apple Books folder
//  is never read.
//

import AVFoundation
import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Audiobook file tags")
struct AudiobookTagsTests {

    // MARK: - Made-up books

    /// A Books folder with one book, "file name - Someone", whose files are
    /// `files`, in order.
    private static func makeBooks(_ files: [(name: String, data: Data)], author: String? = nil) throws -> URL {
        let folder = try makeTempFolder().appending(path: "Books", directoryHint: .isDirectory)
        let bookFolder = folder.appending(path: "Audiobooks/sha1-a", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: bookFolder, withIntermediateDirectories: true)
        var parts: [[String: Any]] = []
        for (index, file) in files.enumerated() {
            let url = bookFolder.appending(path: file.name)
            try file.data.write(to: url)
            parts.append(["path": url.path, "BKTrackNumber": index + 1, "BKDuration": 60])
        }
        var entry: [String: Any] = ["BKBookType": "audiobook", "BKGeneratedItemId": "sha1-a",
                                    "itemName": "file name - Someone", "path": bookFolder.path, "BKParts": parts]
        if let author { entry["artistName"] = author }
        let list = try PropertyListSerialization.data(fromPropertyList: ["Books": [entry]], format: .binary, options: 0)
        try list.write(to: folder.appending(path: "Books.plist"))
        return folder
    }

    /// Reads that folder with stand-ins for protection, artwork and tags.
    private static func load(_ folder: URL, usesFileTags: Bool = true, protected: Bool? = false,
                             tags: AudiobookTags?) async throws -> Audiobook {
        let source = AppleBooksSource(folder: folder, isProtected: { _ in protected }, hasArtwork: { _ in false },
                                      usesFileTags: usesFileTags, readTags: { _ in tags })
        return try #require(try await source.loadAudiobooks().first)
    }

    private static let onePart = [(name: "a.m4b", data: Data(count: 10))]

    /// The AAC fixture with `tags` inside, as a file's data.
    private static func m4b(_ tags: [AVMetadataIdentifier: String]) async throws -> Data {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let source = try #require(Bundle.module.url(forResource: "aac", withExtension: "m4a"))
        let export = try #require(AVAssetExportSession(asset: AVURLAsset(url: source),
                                                       presetName: AVAssetExportPresetPassthrough))
        export.metadata = tags.map { identifier, value in
            let item = AVMutableMetadataItem()
            item.identifier = identifier
            item.value = value as NSString
            item.extendedLanguageTag = "und"
            return item
        }
        let url = folder.appending(path: "book.m4a")
        try await export.export(to: url, as: .m4a)
        return try Data(contentsOf: url)
    }

    // MARK: - Which tag

    @Test("Title: the album, then the title, but a part's title never names a split book")
    func titleOrder() {
        #expect(AudiobookTags(album: "Emma", title: "Chapter 1").bookTitle(partCount: 1) == "Emma")
        #expect(AudiobookTags(album: "  ", title: " Emma ").bookTitle(partCount: 1) == "Emma")
        #expect(AudiobookTags(title: "Part 1 of 2").bookTitle(partCount: 2) == nil)
        #expect(AudiobookTags(album: "Emma", title: "Part 1 of 2").bookTitle(partCount: 2) == "Emma")
        #expect(AudiobookTags().bookTitle(partCount: 1) == nil)
    }

    @Test("Author: the author, then the album artist, then the artist")
    func authorOrder() {
        #expect(AudiobookTags(author: "A", albumArtist: "B", artist: "C").bookAuthor == "A")
        #expect(AudiobookTags(author: " ", albumArtist: "B", artist: "C").bookAuthor == "B")
        #expect(AudiobookTags(artist: " C\n").bookAuthor == "C")
        #expect(AudiobookTags(artist: "").bookAuthor == nil)
    }

    // MARK: - When they're used

    @Test("Off by default: the file's tags are never read")
    func offByDefault() async throws {
        let folder = try Self.makeBooks(Self.onePart)
        #expect(!AppleBooksSource(folder: folder).usesFileTags)
        let book = try await Self.load(folder, usesFileTags: false, tags: AudiobookTags(album: "Emma", artist: "Jane Austen"))
        #expect(book.title == "file name - Someone")
        #expect(book.author == nil)
    }

    @Test("On: the tags name the book; its id, which ticks and the card's record use, stays")
    func on() async throws {
        let folder = try Self.makeBooks(Self.onePart)
        let book = try await Self.load(folder, tags: AudiobookTags(album: "Emma", artist: "Jane Austen"))
        #expect(book.title == "Emma")
        #expect(book.author == "Jane Austen")
        #expect(book.id == "sha1-a")
    }

    @Test("A missing tag, or a file whose tags can't be read, keeps Apple Books' value")
    func fallsBack() async throws {
        let folder = try Self.makeBooks(Self.onePart, author: "Someone")
        let noAuthor = try await Self.load(folder, tags: AudiobookTags(album: "Emma"))
        #expect(noAuthor.title == "Emma" && noAuthor.author == "Someone")
        let noTitle = try await Self.load(folder, tags: AudiobookTags(artist: "Jane Austen"))
        #expect(noTitle.title == "file name - Someone" && noTitle.author == "Jane Austen")
        let unreadable = try await Self.load(folder, tags: nil)
        #expect(unreadable.title == "file name - Someone" && unreadable.author == "Someone")
    }

    @Test("A protected or unreadable book keeps Apple Books' names", arguments: [true, nil] as [Bool?])
    func cannotCopy(protected: Bool?) async throws {
        let folder = try Self.makeBooks(Self.onePart)
        let book = try await Self.load(folder, protected: protected, tags: AudiobookTags(album: "Emma"))
        #expect(book.availability != .available)
        #expect(book.title == "file name - Someone")
    }

    // MARK: - Real files

    @Test("Real .m4b files: the first part's tags name the book")
    func realM4B() async throws {
        let first = try await Self.m4b([.iTunesMetadataAlbum: "Emma", .iTunesMetadataSongName: "Part 1 of 2",
                                        .iTunesMetadataAlbumArtist: "Jane Austen", .iTunesMetadataArtist: "A Narrator"])
        let second = try await Self.m4b([.iTunesMetadataAlbum: "Wrong", .iTunesMetadataArtist: "Wrong"])
        let folder = try Self.makeBooks([("1.m4b", first), ("2.m4b", second)])
        let off = try #require(try await AppleBooksSource(folder: folder).loadAudiobooks().first)
        #expect(off.availability == .available)
        #expect(off.title == "file name - Someone" && off.author == nil)
        let on = try #require(try await AppleBooksSource(folder: folder, usesFileTags: true).loadAudiobooks().first)
        #expect(on.title == "Emma")
        #expect(on.author == "Jane Austen")
    }

    @Test("A real .m4b with no tags keeps Apple Books' names")
    func realUntagged() async throws {
        let plain = try Data(contentsOf: #require(Bundle.module.url(forResource: "aac", withExtension: "m4a")))
        let folder = try Self.makeBooks([("a.m4b", plain)], author: "Someone")
        let book = try #require(try await AppleBooksSource(folder: folder, usesFileTags: true).loadAudiobooks().first)
        #expect(await AudiobookTags.read(book.parts[0].fileURL) == AudiobookTags(), "Readable, with no tags")
        #expect(book.title == "file name - Someone")
        #expect(book.author == "Someone")
    }

    @Test("Real .mp3 files: ID3 album, title, album artist and artist", arguments: [UInt8(3), 4])
    func realMP3(version: UInt8) async throws {
        func file(_ tags: [(String, String)]) -> Data {
            ID3CoverTests.file(version: version, tags.map {
                ID3CoverTests.frame($0.0, ID3CoverTests.text($0.1), version: version)
            })
        }
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        try file([("TALB", "Emma"), ("TIT2", "Chapter 1"), ("TPE2", "Jane Austen"), ("TPE1", "A Narrator")]).write(to: url)
        #expect(await AudiobookTags.read(url) == AudiobookTags(album: "Emma", title: "Chapter 1",
                                                               albumArtist: "Jane Austen", artist: "A Narrator"))
    }

    // MARK: - At a sync

    @Test("A new name for a book already on the card copies, renames and removes nothing")
    func bookOnCardStays() {
        func book(_ title: String) -> Audiobook {
            Audiobook(id: "sha1-a", title: title, author: "Jane Austen", durationSeconds: 60,
                      parts: [AudiobookPart(fileURL: URL(filePath: "/b/a.m4b"), trackNumber: 1, discNumber: 0,
                                            durationSeconds: 60, fileSize: 10)], availability: .available)
        }
        let path = "Audiobooks/file name - Someone/a.m4b"
        var manifest = SyncManifest()
        manifest.audiobooks = ["sha1-a": AudiobookRecord(
            folder: "Audiobooks/file name - Someone", title: "file name - Someone",
            files: [AudiobookFileRecord(path: path, sourceSize: 10, cardSize: 10, syncedAt: .now)])]
        let card = CardFolderListing(files: [CardLayout.caseKey(path): CardFile(path: path, size: 10)],
                                     folders: [CardLayout.caseKey("Audiobooks/file name - Someone")])
        let plan = AudiobookPlanner.plan(books: [book("Emma")],
                                         selection: AudiobookSelection(isEnabled: true, includesAll: true),
                                         manifest: manifest, card: card, folderName: "Audiobooks", nameBytes: 255)
        #expect(plan.isEmpty)
        #expect(plan.unchangedBooks == 1)
        // A book not on the card yet gets a folder with the new name.
        let fresh = AudiobookPlanner.plan(books: [book("Emma")],
                                          selection: AudiobookSelection(isEnabled: true, includesAll: true),
                                          manifest: SyncManifest(), card: CardFolderListing(),
                                          folderName: "Audiobooks", nameBytes: 255)
        #expect(fresh.copies.map(\.destination) == ["Audiobooks/Emma/a.m4b"])
    }
}
