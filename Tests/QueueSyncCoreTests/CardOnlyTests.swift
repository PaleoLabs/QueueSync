//
//  CardOnlyTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for finding card-only music and applying the user's choices.
//

import Foundation
import Synchronization
import Testing
@testable import QueueSyncCore

/// Writes a file on the test card, creating folders.
func putOnCard(_ card: TestCard, _ path: String, bytes: Int = 100) throws {
    let url = card.root.appending(path: path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data((0..<bytes).map { UInt8($0 % 200) }).write(to: url)
}

@Suite("Card-only finder")
struct CardOnlyFinderTests {

    @Test("Folders taken from one whole-card scan match scanning each folder", arguments: SyncProfiles.all)
    func oneScan(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let reserved = try #require(profile.reservedItems.reservedRootNames.sorted().first)
        var paths = [profile.music("A/B/1.mp3"), profile.music("A/B/._1.mp3"), profile.music("Live/database.ignore"),
                     "\(profile.musicFolderName.lowercased())2/x.mp3", "Old Rips/x.mp3",
                     "\(profile.appStateFolderName)/manifest.json", "\(reserved)/ep.mp3"]
        var folders = [profile.musicFolderName]
        if let playlists = profile.playlists {
            paths.append(profile.playlist("Mix.\(playlists.format.fileExtension)"))
            folders.append(playlists.folderName)
        }
        for path in paths { try putOnCard(card, path) }
        let whole = CardScanner.scan(folder: "", on: card.fileSystem)
        for folder in folders {
            // An empty folder (playlists at the top of the card, #163) means
            // the files directly at the root.
            let expected = folder.isEmpty ? whole.filter { !$0.key.contains("/") }
                : CardScanner.scan(folder: folder, on: card.fileSystem)
            #expect(CardScanner.files(in: folder, from: whole) == expected)
        }
        // "database.ignore" is reserved on some firmwares, a plain file on others.
        let ignore = profile.music("Live/database.ignore")
        let reservedHere = profile.reservedItems.isReserved(components: ignore.split(separator: "/").map(String.init))
        // Playlists inside the music folder (#180) are among its files.
        let playlistInMusic = profile.playlistsInMusicFolder
            ? profile.playlist("Mix.\(profile.playlists!.format.fileExtension)") : nil
        #expect(CardScanner.files(in: profile.musicFolderName, from: whole).keys.sorted()
                == [profile.music("A/B/1.mp3"), reservedHere ? nil : ignore, playlistInMusic]
                    .compactMap { $0?.lowercased() }.sorted())
    }

    @Test("Finds unmanaged audio in the player's scope, except reserved items, the app folder, playlists and other content",
          arguments: SyncProfiles.all)
    func finds(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let reserved = try #require(profile.reservedItems.reservedRootNames.sorted().first)
        var paths = [profile.music("A/B/managed.mp3"), profile.music("Other/manual.flac"), "Old Rips/x.mp3", "notes.txt",
                     "\(reserved)/ep.mp3", "\(profile.appStateFolderName)/Trash/2026/Music/y.mp3",
                     profile.music("A/B/._managed.mp3")]
        paths += profile.contentFolderRules.map { "\($0.folderName)/Show/ep.mp3" }
        if let playlists = profile.playlists { paths.append(profile.playlist("Mix.\(playlists.format.fileExtension)")) }
        for path in paths { try putOnCard(card, path) }
        var manifest = SyncManifest()
        manifest.entries["M"] = makeEntry(profile.music("A/B/managed.mp3"), size: 100)
        let items = CardOnlyFinder.find(allCardFiles: CardScanner.scan(folder: "", on: card.fileSystem),
                                        manifest: manifest, profile: profile)
        let outside = profile.cardOnlyMusicScope == .wholeCard ? ["Old Rips/x.mp3"] : []
        #expect(items.map(\.path) == ([profile.music("Other/manual.flac")] + outside).sorted())
    }

    @Test("After an interrupted sync, songs it copied are adopted, not listed as card-only", arguments: SyncProfiles.all)
    func interruptedSyncNotCardOnly(profile: DeviceProfile) {
        // The killed sync copied the song but never saved the manifest.
        let track = makeTrack(id: "1", title: "Hello", artist: "Adele", album: "25")
        let path = CardLayout(profile: profile).preferredPath(for: track)
        let card = [CardFile(path: path, size: track.fileSize),
                    CardFile(path: profile.music("Other/manual.mp3"), size: 500)]
        let files = Dictionary(card.map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { a, _ in a })
        let plan = SyncPlanner.plan(selection: resolved([track]), allSelectedIDs: ["1"], manifest: SyncManifest(),
                                    cardFiles: files, layout: CardLayout(profile: profile))
        #expect(plan.adoptions.map(\.path) == [path])

        let items = CardOnlyFinder.find(allCardFiles: files, manifest: SyncManifest(),
                                        adoptedPaths: plan.adoptions.map(\.path), profile: profile)
        #expect(items.map(\.path) == [profile.music("Other/manual.mp3")])
    }

    @Test("Music copied by hand is adopted and moved into place, not copied again", arguments: SyncProfiles.all)
    func adoptsHandCopiedMusic(profile: DeviceProfile) {
        let hello = makeTrack(id: "1", title: "Hello", artist: "Adele", album: "25")
        let other = makeTrack(id: "2", title: "Skyfall", artist: "Adele", album: "Skyfall")
        let lost = makeTrack(id: "3", title: "Rumour", artist: "Adele", album: "21")
        let layout = CardLayout(profile: profile)
        var plan = SyncPlan()
        plan.copies = [hello, other, lost].map {
            CopyOperation(kind: .add, track: $0, destination: layout.preferredPath(for: $0), obsoletePath: nil, reason: nil)
        }
        func item(_ path: String, _ title: String, size: UInt64) -> CardOnlyItem {
            var item = CardOnlyItem(path: path, size: size, title: title, artist: "adele", album: nil)
            item.durationSeconds = 181
            item.isInLibrary = true
            return item
        }
        plan.cardOnly = [
            item(profile.music("Adele - Hello.mp3"), "HELLO", size: hello.fileSize),   // identical: adopt
            item(profile.music("Skyfall.mp3"), "Skyfall", size: 4_242),                // different encoding: keep
            item("Old Rips/Rumour.mp3", "Rumour", size: lost.fileSize),       // outside the music folder: keep
        ]

        let adopted = CardOnlyFinder.adoptIdenticalCopies(in: &plan, musicFolderName: profile.musicFolderName)
        #expect(adopted == 1)
        #expect(plan.adoptions.map(\.path) == [profile.music("Adele - Hello.mp3")])
        #expect(plan.moves.map(\.to) == [layout.preferredPath(for: hello)])
        #expect(plan.copies.map(\.track.id) == ["2", "3"])
        #expect(plan.cardOnly.map(\.path) == [profile.music("Skyfall.mp3"), "Old Rips/Rumour.mp3"])
    }

    @Test("Songs that left the library are removals like any other, never card-only (#322)", arguments: SyncProfiles.all)
    func goneFromLibrary(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.entries["gone"] = makeEntry(profile.music("A/B/01 Gone.mp3"))
        manifest.entries["desel"] = makeEntry(profile.music("A/B/02 Deselected.mp3"))
        let card = [CardFile(path: profile.music("A/B/01 Gone.mp3"), size: 1_000),
                    CardFile(path: profile.music("A/B/02 Deselected.mp3"), size: 1_000)]
        let files = Dictionary(card.map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { a, _ in a })
        let plan = SyncPlanner.plan(selection: resolved([]), allSelectedIDs: [], manifest: manifest, cardFiles: files,
                                    libraryIDs: ["desel"], layout: CardLayout(profile: profile))
        #expect(plan.removals.map(\.trackID) == ["gone", "desel"])
        #expect(plan.removals.map(\.reason) == [.notInLibrary, .notChosen])
        #expect(CardOnlyFinder.find(allCardFiles: files, manifest: manifest, profile: profile).isEmpty)
    }

    @Test("Library matches need title, artist, length within 2 s, and a LOCAL file")
    func libraryMatch() {
        let local = Track(id: "1", title: "Hello", artist: "Adele", albumArtist: nil, album: nil, genre: nil,
                          trackNumber: 1, discNumber: 1, discCount: 1, isCompilation: false, durationSeconds: 295,
                          fileSize: 1, fileURL: nil, fileKind: nil, modifiedDate: nil, availability: .available)
        let cloud = Track(id: "2", title: "Skyfall", artist: "Adele", albumArtist: nil, album: nil, genre: nil,
                          trackNumber: 1, discNumber: 1, discCount: 1, isCompilation: false, durationSeconds: 286,
                          fileSize: 1, fileURL: nil, fileKind: nil, modifiedDate: nil, availability: .cloudOnly)
        let snapshot = LibrarySnapshot(tracks: [local, cloud], playlists: [], mediaFolderURL: nil)
        var items = [
            CardOnlyItem(path: "a.mp3", size: 1, title: "hello", artist: "ADELE", durationSeconds: 296.5),
            CardOnlyItem(path: "b.mp3", size: 1, title: "Hello", artist: "Adele", durationSeconds: 200),
            CardOnlyItem(path: "c.mp3", size: 1, title: "Skyfall", artist: "Adele", durationSeconds: 286),
            CardOnlyItem(path: "d.mp3", size: 1),
        ]
        CardOnlyFinder.markLibraryMatches(&items, snapshot: snapshot)
        #expect(items.map(\.isInLibrary) == [true, false, false, false])
    }

    @Test("The card check counts the files it opens, readable or not (#176)")
    func cardCheckProgress() async {
        let seen = Mutex<[CardCheckProgress]>([])
        var filled = [CardOnlyItem(path: "Music/a.mp3", size: 1), CardOnlyItem(path: "Music/c.mp3", size: 1)]
        await AudioTagReader.fillTags(&filled, cardRoot: URL(filePath: "/nonexistent")) { progress in
            seen.withLock { $0.append(progress) }
        }
        #expect(seen.withLock { $0 } == [CardCheckProgress(done: 1, total: 2), CardCheckProgress(done: 2, total: 2)])

        // Nothing to open: no count at all, so the sheet keeps its spinner.
        let none = Mutex<[CardCheckProgress]>([])
        var nothing: [CardOnlyItem] = []
        await AudioTagReader.fillTags(&nothing, cardRoot: URL(filePath: "/nonexistent")) { progress in
            none.withLock { $0.append(progress) }
        }
        #expect(none.withLock { $0 }.isEmpty)
        let progress = CardCheckProgress(done: 400, total: 2600, drive: "iPod")
        #expect(progress.title == "Checking songs on the iPod…")
        #expect(progress.countLine == "400 of \(2600.formatted()) songs")
    }
}

@Suite("Applying card-only choices")
struct CardOnlyExecutorTests {

    @Test("Delete and leave each do exactly that", arguments: SyncProfiles.all)
    func actions(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        for name in ["delete", "leave"] { try putOnCard(card, profile.music("Mine/\(name).mp3")) }
        var manifest = SyncManifest()
        for i in 0..<20 {
            try putOnCard(card, profile.music("A/B/\(i).mp3"))
            manifest.entries["\(i)"] = makeEntry(profile.music("A/B/\(i).mp3"), size: 100)
        }

        var plan = SyncPlan()
        plan.cardOnly = ["delete", "leave"].map {
            CardOnlyItem(path: profile.music("Mine/\($0).mp3"), size: 100)
        }
        let options = SyncOptions(cardOnlyActions: [profile.music("Mine/delete.mp3"): .delete])
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: plan, manifest: manifest, options: options) { _ in }

        #expect(report.succeeded)
        #expect(report.cardOnlyRemoved == 1)
        func onCard(_ path: String) -> Bool { FileManager.default.fileExists(atPath: card.root.appending(path: path).path) }
        #expect(!onCard(profile.music("Mine/delete.mp3")))
        #expect(onCard(profile.music("Mine/leave.mp3")))
    }

    @Test("Files set to Delete are deleted, however much of the card they are (#322)", arguments: SyncProfiles.all)
    func deletesEverythingChosen(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        try putOnCard(card, profile.music("Mine/a.mp3"))
        var plan = SyncPlan()
        plan.cardOnly = [CardOnlyItem(path: profile.music("Mine/a.mp3"), size: 100)]
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: plan, manifest: SyncManifest(),
                                        options: SyncOptions(cardOnlyActions: [profile.music("Mine/a.mp3"): .delete])) { _ in }
        #expect(report.cardOnlyRemoved == 1)
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: profile.music("Mine/a.mp3")).path))
    }
}

@Suite("Card-only choices")
struct CardOnlyChoicesTests {

    let one = CardOnlyItem(path: "Music/A/X/1.mp3", size: 1, title: "One", artist: "A", album: "X")
    let two = CardOnlyItem(path: "Music/A/X/2.mp3", size: 1, title: "Two", artist: "A", album: "X")
    let untagged = CardOnlyItem(path: "Old/a.mp3", size: 1)
    var duplicate: CardOnlyItem {
        var item = CardOnlyItem(path: "dup.mp3", size: 1, title: "Dup")
        item.isInLibrary = true
        return item
    }
    var items: [CardOnlyItem] { [one, two, untagged, duplicate] }

    @Test("Items fall into the two groups")
    func groups() {
        #expect(items.map(CardOnlyGroup.init) == [.unmanaged, .unmanaged, .unmanaged, .inLibrary])
    }

    @Test("Everything is left by default")
    func defaults() {
        #expect(CardOnlyChoices().actions(for: items).isEmpty)
    }

    @Test("A group choice covers every file and hides per-file choices")
    func groupChoice() {
        var choices = CardOnlyChoices()
        choices.perFile[one.path] = .leave
        choices.setChoice(.all(.delete), for: .unmanaged, items: items)
        #expect(choices.actions(for: items) == [one.path: .delete, two.path: .delete, untagged.path: .delete])
    }

    @Test("Choose Individually starts on the previous choice and keeps earlier picks")
    func individually() {
        var choices = CardOnlyChoices()
        choices.perFile[one.path] = .leave
        choices.setChoice(.all(.delete), for: .unmanaged, items: items)
        choices.setChoice(.individually, for: .unmanaged, items: items)
        #expect(choices.actions(for: items) == [two.path: .delete, untagged.path: .delete])
    }

    @Test("Deleting only extra copies says the songs stay; with any other file it doesn't (#220)")
    func deleteWarning() {
        #expect(CardOnlyGroup.deleteWarning(for: [duplicate, duplicate]).contains("stay in your library"))
        #expect(CardOnlyGroup.deleteWarning(for: [duplicate]).contains("stays in your library"))
        for mixed in [[one], [untagged], [duplicate, one], [duplicate, untagged]] {
            #expect(CardOnlyGroup.deleteWarning(for: mixed)
                    == "\(mixed.count == 1 ? "This file isn't" : "These files aren't") in your Mac library selection and can't be recovered after deleting.")
        }
    }

    @Test("One extra copy reads as one (#273)")
    func oneExtraCopy() {
        #expect(CardOnlyGroup.inLibrary.summary(count: 1, on: "card")
                == "1 song on the card is an extra copy of a song in your library.")
        #expect(CardOnlyGroup.inLibrary.summary(count: 2, on: "card")
                == "2 songs on the card are extra copies of songs in your library.")
    }

    @Test("Albums group by folder and album tag, untagged by folder")
    func albums() {
        let albums = CardOnlyAlbum.group(items)
        #expect(albums.map(\.title) == ["X", "Old", "Unknown Album"])
        #expect(albums[0].items.count == 2 && albums[0].displayName == "A — X")
        #expect(albums[1].artist == nil)
    }
}
