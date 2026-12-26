//
//  SongAccessTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Songs outside the Mac's Music folder that QueueSync may not open yet
//  (#284): which drive or folder is named, that they're listed under Can't
//  Sync and never copied, and that everything they have on the card stays.
//  (`MissingFilesTests` runs its card, cover and playlist tests with them,
//  too.) That the sandbox really answers `EPERM` can't be tested here: the
//  tests run without it.
//
//  SAFETY
//  Temporary folders only. Never a real library or drive.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Songs QueueSync needs access to")
struct SongAccessTests {

    private static let home = URL(filePath: "/Users/sam", directoryHint: .isDirectory)

    private func blocked(_ id: String, _ path: String) -> Track {
        makeCopyableTrack(id: id, title: "Song \(id)", fileURL: URL(filePath: path), availability: .noAccess)
    }

    // MARK: The drive or folder

    @Test("The drive, or the folder in the home folder, is named", arguments: [
        ("/Volumes/Music Drive/Media/Artist/a.mp3", "/Volumes/Music Drive", "Music Drive"),
        ("/Volumes/Music Drive/a.mp3", "/Volumes/Music Drive", "Music Drive"),
        ("/Users/sam/Documents/Old/Artist/a.mp3", "/Users/sam/Documents", "Documents"),
        ("/Users/sam/Desktop/a.mp3", "/Users/sam/Desktop", "Desktop"),
        ("/Users/sam/a.mp3", "/Users/sam", "sam"),
        ("/Users/sam/Library/Mobile Documents/com~apple~CloudDocs/Songs/a.mp3",
         "/Users/sam/Library/Mobile Documents/com~apple~CloudDocs", "iCloud Drive"),
        ("/Users/sam/Library/CloudStorage/Dropbox/Songs/a.mp3", "/Users/sam/Library/CloudStorage/Dropbox", "Dropbox"),
        ("/Users/samantha/Songs/a.mp3", "/Users/samantha", "samantha"),
        ("/Users/Shared/Songs/a.mp3", "/Users/Shared", "Shared"),
    ])
    func place(file: String, folder: String, name: String) {
        let place = SongPlace.holding(URL(filePath: file), home: Self.home)
        #expect(place.url.path == folder && place.name == name)
        #expect(SongPlace.isFile(URL(filePath: file), in: place.url.path))
    }

    @Test("A link is followed to where the file really is")
    func link() throws {
        let made = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: made) }
        let home = URL(filePath: try #require(PathGuard.realPath(made.path)), directoryHint: .isDirectory)
        let files = FileManager.default
        try files.createDirectory(at: home.appending(path: "Elsewhere/Album"), withIntermediateDirectories: true)
        try files.createDirectory(at: home.appending(path: "Music"), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: home.appending(path: "Elsewhere/Album/a.mp3"))
        try files.createSymbolicLink(at: home.appending(path: "Music/link"), withDestinationURL: home.appending(path: "Elsewhere"))
        let song = home.appending(path: "Music/link/Album/a.mp3")
        #expect(SongPlace.holding(song, home: home).name == "Elsewhere")
        #expect(SongPlace.isFile(song, in: home.appending(path: "Elsewhere").path))
        #expect(!SongPlace.isFile(song, in: home.appending(path: "Music").path))
    }

    @Test("A folder isn't taken for another whose name starts the same")
    func similarNames() {
        let song = URL(filePath: "/Volumes/Music Drive 2/a.mp3")
        #expect(!SongPlace.isFile(song, in: "/Volumes/Music Drive"))
        #expect(SongPlace.isFile(song, in: "/"))
        #expect(SongPlace.isFile(URL(filePath: "/Volumes/Music Drive"), in: "/Volumes/Music Drive"))
        #expect(!SongPlace.isFile(nil, in: "/"))
    }

    @Test("The place with the most songs comes first")
    func counts() {
        let songs = [blocked("1", "/Users/sam/Documents/1.mp3"), blocked("2", "/Volumes/Music Drive/2.mp3"),
                     blocked("3", "/Volumes/Music Drive/A/3.mp3")]
        let counts = SongPlace.counts(of: songs, home: Self.home)
        #expect(counts.map(\.place.name) == ["Music Drive", "Documents"] && counts.map(\.count) == [2, 1])
        #expect(SongPlace.counts(of: []).isEmpty)
    }

    // MARK: The words

    @Test("The line counts the songs, and the reason names the place")
    func words() {
        #expect(SongPlace.needsAccessNote(songs: 312)
                == "312 songs are outside your Music folder. QueueSync needs access to copy them.")
        #expect(SongPlace.needsAccessNote(songs: 1)
                == "1 song is outside your Music folder. QueueSync needs access to copy it.")
        #expect(blocked("1", "/Volumes/No Such Drive/a.mp3").unavailableReason
                == "QueueSync needs access to \u{201C}No Such Drive\u{201D}")
        // Ejected: it isn't there, so it still says so.
        var ejected = blocked("1", "/Volumes/No Such Drive/a.mp3")
        ejected.availability = .fileMissing
        #expect(ejected.unavailableReason == "On \u{201C}No Such Drive\u{201D}, which isn't connected")
    }

    @Test("In a sentence, only a reason's first letter becomes small, and names keep their capitals (#360)")
    func reasonInSentence() {
        func reason(_ availability: TrackAvailability) -> String {
            makeTrack(id: "1", availability: availability).unavailableReason.midSentence
        }
        #expect(reason(.cloudOnly) == "in the cloud only (not downloaded)")
        #expect(reason(.drmProtected) == "protected (DRM)")
        #expect(Track.missingFileReason(for: nil).midSentence == "file not found on disk")
        #expect(reason(.fileEmpty) == "empty file")
        #expect(reason(.unsupported) == "not a supported audio file")
        #expect(TrackAvailability.noAccess.reportDescription.midSentence == "QueueSync needs access to its folder")
        #expect(blocked("1", "/Volumes/No Such Drive/a.mp3").unavailableReason.midSentence
                == "QueueSync needs access to \u{201C}No Such Drive\u{201D}")

        func missing(_ path: String) -> String { Track.missingFileReason(for: URL(filePath: path)).midSentence }
        #expect(missing("/Users/x/.Trash/a.mp3") == "in the Trash")
        #expect(missing("/Volumes/No Such Drive/a.mp3") == "on \u{201C}No Such Drive\u{201D}, which isn't connected")
        #expect(missing("/tmp/a.mp3") == "moved or renamed (its folder is still there)")
        #expect(missing("/No Such Folder/a.mp3") == "moved or deleted (its folder is gone)")
        #expect("DRM protected".midSentence == "DRM protected")
        #expect("".midSentence == "")
    }

    // MARK: The file

    @Test("Only the sandbox's refusal counts, not a missing file or its own permissions")
    func blockedFile() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        #expect(!SongFileFacts.isBlocked(url))
        try Data("x".utf8).write(to: url)
        #expect(!SongFileFacts.isBlocked(url))
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        #expect(!SongFileFacts.isBlocked(url))
    }

    @Test("Access given: the song can be copied; an empty file stays an empty file")
    func currentFacts() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        try Data("x".utf8).write(to: url)
        #expect(blocked("1", url.path).withCurrentFileFacts().availability == .available)
        let facts = try #require(SongFileFacts(of: url))
        #expect(TrackAvailability.ofFile(facts, isBlocked: true) == .noAccess)
        #expect(TrackAvailability.ofFile(facts, isBlocked: false) == .available)
        try Data().write(to: url)
        #expect(TrackAvailability.ofFile(try #require(SongFileFacts(of: url)), isBlocked: true) == .fileEmpty)
    }

    // MARK: Syncing

    @Test("Chosen songs are skipped and counted; an automatic sync copies the rest without stopping",
          arguments: SyncProfiles.all)
    func automaticSync(profile: DeviceProfile) {
        let songs = [blocked("1", "/Volumes/Music Drive/1.mp3"), makeCopyableTrack(id: "2", title: "Two")]
        let library = LibrarySnapshot(tracks: songs, playlists: [], mediaFolderURL: nil)
        let chosen = SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: library)
        #expect(chosen.tracksToSync.map(\.id) == ["2"])
        #expect(chosen.tracksNeedingAccess.map(\.id) == ["1"] && chosen.cantSyncCount == 1)

        let mixed = plan(profile, chosen.tracksToSync, skipped: chosen.skippedTracks)
        #expect(mixed.copies.map(\.track.id) == ["2"] && mixed.skipped.map(\.id) == ["1"])
        #expect(AutoSyncPolicy.decide(plan: mixed, assessment: SafetyAssessment(), on: "card") == .apply)
        // Nothing but songs it may not open: nothing to do, not a question.
        #expect(AutoSyncPolicy.decide(plan: plan(profile, [], skipped: [songs[0]]), assessment: SafetyAssessment(),
                                      on: "card") == .nothingToDo)
    }

    @Test("Songs not chosen for the player need nothing")
    func notChosen() {
        let library = LibrarySnapshot(tracks: [blocked("1", "/Volumes/Music Drive/1.mp3")], playlists: [], mediaFolderURL: nil)
        #expect(SelectionResolver.resolve(SyncSelection(isEnabled: true), in: library).tracksNeedingAccess.isEmpty)
        #expect(SelectionResolver.resolve(SyncSelection(isEnabled: false, mode: .entireLibrary), in: library)
            .tracksNeedingAccess.isEmpty)
    }

    // MARK: The card

    @Test("Verify Card counts them apart, with the same reason")
    func verify() throws {
        let card = try TestCard(profile: .q2Pod); defer { card.cleanUp() }
        var manifest = SyncManifest()
        let songs = [blocked("1", "/Volumes/No Such Drive/1.mp3"), blocked("2", "/Volumes/No Such Drive/2.mp3")]
        for song in songs { manifest.entries[song.id] = makeEntry("Music/\(song.id).mp3") }
        manifest.entries["gone"] = makeEntry("Music/gone.mp3")
        for path in manifest.entries.values.map(\.path) { try card.fileSystem.writeAtomically(Data([1]), to: path) }
        var sources = VerifySources()
        for song in songs { sources.tracks[song.id] = song }
        let result = CardVerifier.verify(manifest: manifest, sources: sources, fileSystem: card.fileSystem)
        #expect(result.notChecked == ["QueueSync needs access to \u{201C}No Such Drive\u{201D}": 2, VerifySources.gone: 1])
        #expect(result.verified == 0 && result.problems.isEmpty)
    }

    @Test("A copy put on the card by hand is still known as one from your library")
    func handCopied() {
        let song = makeCopyableTrack(id: "1", title: "Hello", artist: "Sam", seconds: 200, availability: .noAccess)
        var items = [CardOnlyItem(path: "a.mp3", size: 1, title: "Hello", artist: "Sam", durationSeconds: 200)]
        CardOnlyFinder.markLibraryMatches(&items, snapshot: LibrarySnapshot(tracks: [song], playlists: [], mediaFolderURL: nil))
        #expect(items[0].isInLibrary)
    }
}
