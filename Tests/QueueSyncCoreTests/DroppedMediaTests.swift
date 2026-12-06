//
//  DroppedMediaTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests how files dropped on the main window are sorted by the app they
//  belong in (#107).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Files dropped on the window")
struct DroppedMediaTests {

    private func kind(_ name: String) -> DropDestination {
        DroppedMedia.destination(of: URL(filePath: "/Drops/\(name)"))
    }

    @Test("Songs go in Music, whatever the format or case")
    func songs() {
        for name in ["a.mp3", "b.FLAC", "c.m4a", "d.wav", "e.aiff", "f.ogg"] {
            #expect(kind(name) == .music, "\(name)")
        }
    }

    @Test("Audiobook files go in Books, not Music")
    func audiobooks() {
        #expect(kind("Book.m4b") == .books)
        #expect(kind("Book.AAX") == .books)
    }

    @Test("Pictures go in Photos, movies aren't synced, the rest is other")
    func others() {
        #expect(kind("IMG_1.HEIC") == .photos)
        #expect(kind("pic.jpg") == .photos)
        #expect(kind("clip.mov") == .video)
        #expect(kind("clip.mp4") == .video)
        #expect(kind("notes.txt") == .other)
        #expect(kind("no-extension") == .other)
    }

    @Test("A folder counts the files inside it, skipping hidden ones")
    func folder() throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "DroppedMediaTests-\(UUID().uuidString)")
        let album = root.appending(path: "Album")
        try FileManager.default.createDirectory(at: album, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["1.mp3", "2.mp3", "cover.jpg", ".DS_Store"] {
            try Data().write(to: album.appending(path: name))
        }
        let loose = root.appending(path: "Book.m4b")
        try Data().write(to: loose)

        let counts = DroppedMedia.sort([root])
        #expect(counts == [.music: 2, .photos: 1, .books: 1])
        #expect(DroppedMedia.sort([loose]) == [.books: 1])
    }
}
