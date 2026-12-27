//
//  CardPresenceTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Recorded files that were deleted from the card by hand (#397): finding
//  them, and leaving them out of the capacity bar and the "On Player" marks.
//
//  SAFETY
//  Only temp folders.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Files deleted from the card: capacity bar and marks (#397)")
struct CardPresenceTests {

    /// Two albums of two songs, a book of two files, an episode and a
    /// photo, each 1,000 bytes, on a card in a temp folder.
    private struct Setup {
        let root: URL
        let state = ".queuesync"
        var manifest = SyncManifest()

        static let songs = ["1": "Music/A/One/01.mp3", "2": "Music/A/One/02.mp3",
                            "3": "Music/B/Two/01.mp3", "4": "Music/B/Two/02.mp3"]
        static let book = ["Audiobooks/Book/1.m4b", "Audiobooks/Book/2.m4b"]
        static let episode = "Podcasts/Show/e.mp3"
        static let photo = "Photos/Trip/p.jpg"

        init() throws {
            root = try makeTempFolder()
            for (id, path) in Self.songs { manifest.entries[id] = makeEntry(path) }
            manifest.audiobooks = ["b": AudiobookRecord(folder: "Audiobooks/Book", title: "Book", files: Self.book.map {
                AudiobookFileRecord(path: $0, sourceSize: 1_000, cardSize: 1_000, syncedAt: .now)
            })]
            manifest.podcasts = ["e": PodcastEpisodeRecord(path: Self.episode, showID: "s", showTitle: "Show", title: "e",
                                                           sourceSize: 1_000, cardSize: 1_000, syncedAt: .now)]
            let photo = PhotoRecord(path: Self.photo, assetID: "p", albumID: "a", albumTitle: "Trip", modified: nil,
                                    fullResolution: false, cardSize: 1_000, syncedAt: .now)
            manifest.photos = [photo.key: photo]
            manifest.updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
            for path in Array(Self.songs.values) + Self.book + [Self.episode, Self.photo, "\(state)/manifest.json"] {
                let url = root.appending(path: path)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data([1]).write(to: url)
            }
        }

        func delete(_ path: String) throws { try FileManager.default.removeItem(at: root.appending(path: path)) }

        func missing() async -> Set<String>? {
            await CardPresence.missingFiles(in: manifest, cardRoot: root, stateFolder: state)
        }

        /// The bar with everything in the record still chosen, 10,000 bytes
        /// of card and `free` left.
        func bar(missing: Set<String>, free: Int64) -> CapacityEstimate {
            func part(_ path: String) -> AudiobookPart {
                AudiobookPart(fileURL: URL(filePath: "/tmp/\((path as NSString).lastPathComponent)"), trackNumber: 0,
                              discNumber: 0, durationSeconds: 1, fileSize: 1_000)
            }
            let book = Audiobook(id: "b", title: "Book", author: nil, durationSeconds: 1, parts: Setup.book.map(part),
                                 availability: .available)
            let episode = PodcastEpisode(id: "e", showID: "s", showTitle: "Show", title: "e", published: nil,
                                         fileURL: URL(filePath: "/tmp/e.mp3"), fileSize: 1_000, kind: .audio,
                                         playState: .unplayed, isProtected: false)
            let asset = PhotoAsset(id: "p", created: .now, modified: nil, isFavorite: false, isHidden: false, pixelWidth: 4,
                                   pixelHeight: 3, originalFileName: "p.HEIC", uniformTypeIdentifier: "public.heic")
            return CapacityEstimate.compute(
                totalBytes: 10_000, freeBytes: free, manifest: manifest, missing: missing,
                selection: resolved(Setup.songs.keys.map { makeCopyableTrack(id: $0, title: $0) }), reserve: 0,
                audiobooks: ([book], AudiobookSelection(isEnabled: true, includesAll: true)),
                podcasts: ([PodcastShow(id: "s", title: "Show", author: nil, episodes: [episode])],
                           PodcastSelection(isEnabled: true)),
                photos: (PhotoLibraryContents(assets: [asset], albums: [
                    PhotoAlbum(id: "a", title: "Trip", kind: .user, folderPath: [], assetIDs: ["p"])]),
                         PhotoSelection(isEnabled: true), 1_000))
        }

        func cleanUp() { try? FileManager.default.removeItem(at: root) }
    }

    /// The bar's parts add up to the card.
    private func addsUp(_ bar: CapacityEstimate) -> Bool {
        bar.selectedMusicBytes + bar.deselectedShownBytes + bar.audiobookBytes + bar.podcastBytes + bar.photoBytes
            + bar.otherBytes + bar.toAddFittingBytes + bar.toFreeShownBytes + bar.freeShownBytes == bar.totalBytes
    }

    @Test("Nothing missing: the bar and the marks as before")
    func nothingMissing() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        #expect(await setup.missing() == [])
        let bar = setup.bar(missing: [], free: 2_000)
        #expect(bar.selectedMusicBytes == 4_000 && bar.audiobookBytes == 2_000 && bar.podcastBytes == 1_000 && bar.photoBytes == 1_000)
        #expect(bar.toAddBytes == 0 && addsUp(bar))
        #expect(setup.manifest.leavingOut([]) == setup.manifest)
    }

    @Test("Every synced folder deleted: nothing is on the card, all of it is to add")
    func allMissing() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        for folder in ["Music", "Audiobooks", "Podcasts", "Photos"] { try setup.delete(folder) }
        let missing = try #require(await setup.missing())
        #expect(missing.count == 8)
        let bar = setup.bar(missing: missing, free: 10_000)
        #expect(bar.selectedMusicBytes == 0 && bar.audiobookBytes == 0 && bar.podcastBytes == 0 && bar.photoBytes == 0)
        #expect(bar.toAddBytes == 8_000 && bar.otherBytes == 0 && addsUp(bar))
        // What it was: more on the card than it holds.
        #expect(!addsUp(setup.bar(missing: [], free: 10_000)))

        let marks = CardContentsRecord(volumeUUID: "A", manifest: setup.manifest.leavingOut(missing))
        #expect(marks.trackIDs.isEmpty && marks.audiobookIDs == [] && marks.podcastEpisodeIDs == [] && marks.photoAssetIDs == [])
        #expect(marks.lastSynced == setup.manifest.updatedAt)
    }

    @Test("One album deleted: only its songs are missing")
    func oneAlbum() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        try setup.delete("Music/B/Two")
        let missing = try #require(await setup.missing())
        let bar = setup.bar(missing: missing, free: 4_000)
        #expect(bar.selectedMusicBytes == 2_000 && bar.toAddBytes == 2_000 && bar.audiobookBytes == 2_000 && addsUp(bar))
        #expect(CardContentsRecord(volumeUUID: "A", manifest: setup.manifest.leavingOut(missing)).trackIDs == ["1", "2"])
    }

    @Test("Deleted and no longer chosen: neither on the card nor to add")
    func notChosen() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        try setup.delete("Music/B/Two")
        let missing = try #require(await setup.missing())
        let bar = CapacityEstimate.compute(totalBytes: 10_000, freeBytes: 4_000, manifest: setup.manifest, missing: missing,
                                           selection: resolved([makeCopyableTrack(id: "1", title: "1")]), reserve: 0)
        #expect(bar.selectedMusicBytes == 1_000 && bar.deselectedMusicBytes == 1_000 && bar.toAddBytes == 0)
    }

    @Test("Part of a book, the episode and the photo: each kind counts what's left")
    func eachKind() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        for path in [Setup.book[1], Setup.episode, Setup.photo] { try setup.delete(path) }
        let missing = try #require(await setup.missing())
        #expect(missing == Set([Setup.book[1], Setup.episode, Setup.photo].map(CardLayout.caseKey)))
        let bar = setup.bar(missing: missing, free: 5_000)
        #expect(bar.selectedMusicBytes == 4_000 && bar.audiobookBytes == 1_000 && bar.podcastBytes == 0 && bar.photoBytes == 0)
        #expect(bar.toAddBytes == 3_000 && addsUp(bar))
        let marks = CardContentsRecord(volumeUUID: "A", manifest: setup.manifest.leavingOut(missing))
        #expect(marks.audiobookIDs == ["b"], "Partly there, as Ready to Sync says Update")
        #expect(marks.podcastEpisodeIDs == [] && marks.photoAssetIDs == [])
    }

    @Test("A folder that can't be read is unknown: its files count as there")
    func unreadable() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        try setup.delete("Music/B/Two/02.mp3")
        let locked = [setup.root.appending(path: "Music/A"), setup.root.appending(path: "Podcasts/Show")]
        for folder in locked { try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder.path) }
        let missing = await setup.missing()
        for folder in locked { try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
        #expect(missing == [CardLayout.caseKey("Music/B/Two/02.mp3")])
    }

    @Test("A card that's gone, or a listing that's stopped, gives no answer")
    func noAnswer() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        var folders = 0
        let stopped = await CardPresence.missingFiles(in: setup.manifest, cardRoot: setup.root, stateFolder: setup.state) {
            folders += 1
            return folders < 3
        }
        #expect(stopped == nil && folders == 3)
        try FileManager.default.removeItem(at: setup.root)
        #expect(await setup.missing() == nil)
    }

    @Test("Capitals and accents written another way on the card are the same file")
    func spelling() async throws {
        var setup = try Setup(); defer { setup.cleanUp() }
        let decomposed = "Beyonce\u{301}.mp3"
        try Data([1]).write(to: setup.root.appending(path: "Music/A/One/\(decomposed)"))
        setup.manifest.entries["5"] = makeEntry("Music/A/One/BEYONC\u{C9}.mp3")
        #expect(await setup.missing() == [])
    }

    @Test("The Mac-side note of the same record stays until the card is listed; one of another sync doesn't")
    func note() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let whole = CardContentsRecord(volumeUUID: "A", manifest: setup.manifest)
        let part = CardContentsRecord(volumeUUID: "A", manifest: setup.manifest.leavingOut([CardLayout.caseKey(Setup.episode)]))
        #expect(part.isPart(of: whole) && whole.isPart(of: whole) && !whole.isPart(of: part))
        var synced = setup.manifest
        synced.updatedAt = .now
        #expect(!part.isPart(of: CardContentsRecord(volumeUUID: "A", manifest: synced)))
    }
}
