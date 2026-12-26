//
//  SongAccessPlacesTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Which songs may be opened (#361): those in Downloads wait for Allow
//  Access… like those in Documents, a folder that holds several places counts
//  only for the places where a song was opened, and nothing looks inside a
//  song that waits. Whether and when macOS asks can't be tested here.
//
//  SAFETY
//  Temporary folders and made-up paths only. No question can come up.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Places songs may be opened in")
struct SongAccessPlacesTests {

    private static let home = URL(filePath: "/Users/sam", directoryHint: .isDirectory)

    private func isHeldBack(_ path: String, folders: [String] = [], opened: Set<String> = []) -> Bool {
        let access = SongAccess(home: Self.home)
        access.update(SongAccess.Allowed(folders: folders, openedPlaces: opened))
        return access.isHeldBack(URL(filePath: path))
    }

    // MARK: Which songs wait

    @Test("Nothing is held back until the app says what's allowed")
    func notSet() {
        #expect(!SongAccess(home: Self.home).isHeldBack(URL(filePath: "/Users/sam/Downloads/a.mp3")))
    }

    @Test("Only the Music folder needs no permission", arguments: [
        ("/Users/sam/Music/Media/a.mp3", false), ("/Users/sam/Downloads/a.mp3", true),
        ("/Users/sam/Documents/a.mp3", true), ("/Users/sam/Desktop/a.mp3", true),
        ("/Volumes/Music Drive/a.mp3", true), ("/Users/sam/Music 2/a.mp3", true), ("/Users/Shared/a.mp3", true),
    ])
    func nothingAllowed(path: String, held: Bool) {
        #expect(isHeldBack(path) == held)
    }

    @Test("Downloads, or a folder in it, is allowed on its own")
    func downloads() {
        let downloads = "/Users/sam/Downloads"
        #expect(!isHeldBack(downloads + "/Album/a.mp3", folders: [downloads]))
        #expect(isHeldBack("/Users/sam/Documents/a.mp3", folders: [downloads]))
        #expect(isHeldBack("/Users/sam/Downloads 2/a.mp3", folders: [downloads]))
        #expect(!isHeldBack(downloads + "/Album/a.mp3", folders: [downloads + "/Album"]))
        #expect(isHeldBack(downloads + "/a.mp3", folders: [downloads + "/Album"]))
    }

    @Test("The home folder allowed: only the places where a song was opened")
    func homeFolder() {
        let folders = ["/Users/sam"]
        #expect(!isHeldBack("/Users/sam/a.mp3", folders: folders)) // Its own place.
        #expect(isHeldBack("/Users/sam/Downloads/a.mp3", folders: folders))
        #expect(!isHeldBack("/Users/sam/Downloads/a.mp3", folders: folders, opened: ["/Users/sam/Downloads"]))
        #expect(isHeldBack("/Users/sam/Documents/a.mp3", folders: folders, opened: ["/Users/sam/Downloads"]))
        // Opened once, but the folder isn't allowed (anymore).
        #expect(isHeldBack("/Users/sam/Downloads/a.mp3", opened: ["/Users/sam/Downloads"]))
    }

    @Test("A link in the Music folder counts where it leads")
    func link() throws {
        let made = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: made) }
        let home = URL(filePath: try #require(PathGuard.realPath(made.path)), directoryHint: .isDirectory)
        let files = FileManager.default
        for folder in ["Downloads/Album", "Music"] {
            try files.createDirectory(at: home.appending(path: folder), withIntermediateDirectories: true)
        }
        try Data("x".utf8).write(to: home.appending(path: "Downloads/Album/a.mp3"))
        try Data("x".utf8).write(to: home.appending(path: "Music/b.mp3"))
        try files.createSymbolicLink(at: home.appending(path: "Music/link"),
                                     withDestinationURL: home.appending(path: "Downloads/Album"))
        let access = SongAccess(home: home)
        access.update(SongAccess.Allowed())
        #expect(access.isHeldBack(home.appending(path: "Music/link/a.mp3")))
        #expect(!access.isHeldBack(home.appending(path: "Music/b.mp3")))
        access.update(SongAccess.Allowed(folders: [home.appending(path: "Downloads").path]))
        #expect(!access.isHeldBack(home.appending(path: "Music/link/a.mp3")))
    }

    // MARK: Opening one song in each place

    @Test("One song is opened in each place, and Don't Allow counts only for its own")
    func openEach() {
        let files = ["Downloads/1.mp3", "Downloads/2.mp3", "Documents/3.mp3", "Documents/4.mp3"]
            .map { Self.home.appending(path: $0) }
        nonisolated(unsafe) var tried: [String] = []
        let result = SongAccess.open(files, home: Self.home) { file in
            tried.append(file.lastPathComponent)
            return file.path.contains("Documents") ? EPERM : 0
        }
        #expect(result.opened.map(\.name) == ["Downloads"] && result.refused.map(\.name) == ["Documents"])
        #expect(tried.sorted() == ["1.mp3", "3.mp3"])
    }

    @Test("A song that's gone or has its own permissions says nothing: the next one is tried")
    func openNext() {
        let files = ["1.mp3", "2.mp3", "3.mp3"].map { Self.home.appending(path: "Downloads/\($0)") }
        let refused = SongAccess.open(files, home: Self.home) { file in
            ["1.mp3": ENOENT, "2.mp3": EACCES][file.lastPathComponent] ?? EPERM
        }
        #expect(refused.opened.isEmpty && refused.refused.map(\.name) == ["Downloads"])
        // macOS never refused: allowed, as far as anyone can tell.
        let unsure = SongAccess.open(files, home: Self.home) { _ in EACCES }
        #expect(unsure.opened.map(\.name) == ["Downloads"] && unsure.refused.isEmpty)
        #expect(SongAccess.open([], home: Self.home) == SongAccess.Opening())
    }

    @Test("Opening a file: no error, or why not")
    func openFile() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        #expect(SongAccess.openAndClose(url) == ENOENT)
        try Data("x".utf8).write(to: url)
        #expect(SongAccess.openAndClose(url) == 0)
    }

    @Test("The words after Don't Allow")
    func words() {
        func place(_ name: String) -> SongPlace { SongPlace(url: Self.home.appending(path: name), name: name) }
        #expect(SongPlace.refusedByMacOS([place("Downloads")])
                == "macOS doesn't let QueueSync open the songs in \u{201C}Downloads\u{201D}. Allow it in System Settings › Privacy & Security › Files & Folders, then click Allow Access… again.")
        #expect(SongPlace.refusedByMacOS([place("Downloads"), place("Documents")])
            .contains("in \u{201C}Documents\u{201D} and \u{201C}Downloads\u{201D}."))
    }

    // MARK: Looking inside a song

    @Test("A song that waits is never opened to look inside, and is read once it's allowed")
    func readers() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.m4a")
        try Data("not a song".utf8).write(to: url)
        var song = makeCopyableTrack(id: "1", title: "One", fileURL: url, availability: .noAccess)
        let reader = AudioFormatReader()
        let chooser = AudioOutputChooser(playable: [.aac], limits: AudioLimits(maximumSampleRate: 48_000, maximumBitDepth: 16),
                                         playerName: "Player", reader: reader)
        #expect(!song.mayOpenFile)
        _ = chooser.choose(for: song)
        #expect(reader.readCount == 0)
        song.availability = .available
        #expect(song.mayOpenFile)
        _ = chooser.choose(for: song)
        #expect(reader.readCount > 0)
    }

    @Test("A song's own picture isn't looked for while it waits")
    func artwork() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        // An ID3 tag with no picture, then sound: certain when it's read.
        try (Data([0x49, 0x44, 0x33, 3, 0, 0, 0, 0, 0, 0]) + Data([0xFF, 0xFB, 0x90, 0]) + Data(count: 500)).write(to: url)
        var song = makeCopyableTrack(id: "1", title: "One", fileURL: url)
        #expect(FileArtwork.isInFile(of: song) == false)
        song.availability = .noAccess
        #expect(FileArtwork.isInFile(of: song) == nil && !EmbeddedCovers.fileHasArtwork(song))
    }

    @Test("The closed reader opens nothing")
    func closedReader() {
        let url = URL(filePath: "/tmp/queuesync-no-such-song.m4a"), closed = AudioFormatReader.closed
        #expect(closed.mpeg4Format(of: url, modified: nil) == nil && closed.bitRate(of: url, modified: nil) == nil)
        #expect(closed.shape(of: url, modified: nil) == nil && closed.artworkProof(url, modified: nil) == nil)
        #expect(!closed.hasArtwork(url, modified: nil) && closed.readCount == 0)
    }
}
