//
//  DeletedFromCardTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Files deleted from the card by hand (in Finder, say) while QueueSync's
//  record stays: Ready to Sync, the log and Sync Complete say Add for what
//  isn't there anymore, for every kind of content, and Update for what
//  changed there (#396). What's copied is the same either way.
//
//  SAFETY
//  Only temp folders.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Deleted from the card: Add, not Update (#396)")
struct DeletedFromCardTests {

    // MARK: Songs

    /// Songs 1…3 of an album, recorded; `card` has the given ones.
    private func songs(_ profile: DeviceProfile, onCard: [Int], sizes: [Int: UInt64] = [:]) -> SyncPlan {
        var manifest = SyncManifest()
        let paths = (1...3).map { profile.music("Artist/Album/0\($0) S\($0).mp3") }
        for id in 1...3 { manifest.entries["\(id)"] = makeEntry(paths[id - 1]) }
        return plan(profile, (1...3).map { makeCopyableTrack(id: "\($0)", title: "S\($0)", number: $0) },
                    manifest: manifest, card: onCard.map { CardFile(path: paths[$0 - 1], size: sizes[$0] ?? 1_000) })
    }

    @Test("Every song deleted: all are added, and each says why", arguments: SyncProfiles.all)
    func allSongs(profile: DeviceProfile) {
        let result = songs(profile, onCard: [])
        let drive = PlayerWording.drive(profile)
        #expect(result.copies.count == 3 && result.copies.allSatisfy(\.isAdd))
        #expect(result.copies.allSatisfy { $0.reason == "Missing from the \(drive)" })
        // The record has them: nothing copied by hand is taken for one.
        #expect(result.copies.allSatisfy { $0.kind == .update })
        let text = result.summary(applyRemovals: true, on: drive)
        #expect(text.contains("add 3 songs") && !text.contains("update"))
    }

    @Test("One song deleted, one changed on the card: one added, one updated", arguments: SyncProfiles.all)
    func someSongs(profile: DeviceProfile) {
        let result = songs(profile, onCard: [1, 2], sizes: [2: 7])
        #expect(result.unchangedCount == 1)
        #expect(result.copies.filter(\.isAdd).map(\.track.id) == ["3"])
        #expect(result.copies.filter { !$0.isAdd }.map(\.track.id) == ["2"])
    }

    @Test("An empty file on the card is still there: an update", arguments: SyncProfiles.all)
    func emptySong(profile: DeviceProfile) {
        #expect(songs(profile, onCard: [1, 2, 3], sizes: [2: 0]).copies.map(\.isAdd) == [false])
    }

    @Test("Deleted, and its tags changed since: added at its new place, as missing", arguments: SyncProfiles.all)
    func retaggedSong(profile: DeviceProfile) {
        var manifest = SyncManifest()
        let old = profile.music("Old Name/Album/01 One.mp3")
        manifest.entries["1"] = makeEntry(old)
        let track = makeCopyableTrack(id: "1", title: "One", artist: "New Name", size: 2_000)
        let missing = plan(profile, [track], manifest: manifest)
        #expect(missing.copies.map(\.isAdd) == [true] && missing.copies.first?.obsoletePath == nil)
        #expect(missing.copies.first?.reason == "Missing from the \(PlayerWording.drive(profile))")
        let there = plan(profile, [track], manifest: manifest, card: [CardFile(path: old, size: 1_000)])
        #expect(there.copies.map(\.isAdd) == [false] && there.copies.first?.reason == "Tags changed")
    }

    // MARK: Audiobooks

    private func books(_ profile: DeviceProfile, onCard: [String], size: UInt64 = 10) throws -> AudiobookPlan {
        let folder = try #require(profile.audiobooks?.folderName)
        func part(_ name: String) -> AudiobookPart {
            AudiobookPart(fileURL: URL(filePath: "/tmp/\(name)"), trackNumber: 0, discNumber: 0,
                          durationSeconds: 1, fileSize: 10)
        }
        let book = Audiobook(id: "b", title: "Book", author: nil, durationSeconds: 2,
                             parts: [part("1.m4b"), part("2.m4b")], availability: .available)
        var manifest = SyncManifest()
        manifest.audiobooks = ["b": AudiobookRecord(folder: "\(folder)/Book", title: "Book", files: ["1", "2"].map {
            AudiobookFileRecord(path: "\(folder)/Book/\($0).m4b", sourceSize: 10, cardSize: 10, syncedAt: .now)
        })]
        var listing = CardFolderListing()
        for name in onCard {
            let path = "\(folder)/Book/\(name)"
            listing.files[CardLayout.caseKey(path)] = CardFile(path: path, size: size)
            listing.folders.insert(CardLayout.caseKey("\(folder)/Book"))
        }
        return AudiobookPlanner.plan(books: [book], selection: AudiobookSelection(isEnabled: true, includesAll: true),
                                     manifest: manifest, card: listing, folderName: folder,
                                     nameBytes: profile.nameRules.maximumBytes)
    }

    @Test("A book deleted whole is added; with only a part missing, or changed there, it's updated",
          arguments: SyncProfiles.holding(.audiobooks))
    func audiobooks(profile: DeviceProfile) throws {
        let all = try books(profile, onCard: [])
        #expect(all.copies.count == 2 && all.booksToAdd == 1 && all.booksToUpdate == 0)
        // Someone else's file in the folder doesn't make it an update.
        #expect(try books(profile, onCard: ["notes.txt"]).booksToAdd == 1)

        let one = try books(profile, onCard: ["1.m4b"])
        #expect(one.copies.count == 1 && one.booksToAdd == 0 && one.booksToUpdate == 1)
        #expect(one.copies.allSatisfy { !$0.isAdd })

        let changed = try books(profile, onCard: ["1.m4b", "2.m4b"], size: 3)
        #expect(changed.copies.count == 2 && changed.booksToAdd == 0 && changed.booksToUpdate == 1)
    }

    // MARK: Podcasts and photos

    @Test("A deleted episode is added, one changed on the card updated", arguments: SyncProfiles.holding(.podcasts))
    func podcasts(profile: DeviceProfile) throws {
        let folder = try #require(profile.podcasts?.folderName)
        var manifest = SyncManifest()
        manifest.podcasts = [:]
        var episodes: [PodcastEpisode] = []
        for id in ["1", "2", "3"] {
            manifest.podcasts?[id] = PodcastEpisodeRecord(path: "\(folder)/Show/\(id).mp3", showID: "s", showTitle: "Show",
                                                          title: id, sourceSize: 10, cardSize: 10, syncedAt: .now)
            episodes.append(PodcastEpisode(id: id, showID: "s", showTitle: "Show", title: id, published: nil,
                                           fileURL: URL(filePath: "/tmp/\(id).mp3"), fileSize: 10, kind: .audio,
                                           playState: .unplayed, isProtected: false))
        }
        func planned(_ sizes: [String: UInt64]) -> PodcastPlan {
            var listing = CardFolderListing()
            for (id, size) in sizes {
                let path = "\(folder)/Show/\(id).mp3"
                listing.files[CardLayout.caseKey(path)] = CardFile(path: path, size: size)
            }
            return PodcastPlanner.plan(shows: [PodcastShow(id: "s", title: "Show", author: nil, episodes: episodes)],
                                       selection: PodcastSelection(isEnabled: true), manifest: manifest, card: listing,
                                       folderName: folder, nameBytes: profile.nameRules.maximumBytes)
        }
        let all = planned([:])
        #expect(all.episodesToAdd == 3 && all.episodesToUpdate == 0)
        let some = planned(["1": 10, "2": 4])
        #expect(some.unchangedEpisodes == 1 && some.episodesToAdd == 1 && some.episodesToUpdate == 1)
    }

    @Test("A deleted photo is added, one changed on the card updated", arguments: SyncProfiles.holding(.photos))
    func photos(profile: DeviceProfile) throws {
        let feature = try #require(profile.photos)
        var manifest = SyncManifest()
        manifest.photos = [:]
        var assets: [PhotoAsset] = []
        for id in ["1", "2", "3"] {
            let record = PhotoRecord(path: "\(feature.folderName)/Trip/\(id).jpg", assetID: id, albumID: "a", albumTitle: "Trip",
                                     modified: nil, fullResolution: false, cardSize: 10, syncedAt: .now)
            manifest.photos?[record.key] = record
            assets.append(PhotoAsset(id: id, created: .now, modified: nil, isFavorite: false, isHidden: false,
                                     pixelWidth: 40, pixelHeight: 30, originalFileName: "\(id).HEIC",
                                     uniformTypeIdentifier: "public.heic"))
        }
        let library = PhotoLibraryContents(assets: assets, albums: [
            PhotoAlbum(id: "a", title: "Trip", kind: .user, folderPath: [], assetIDs: ["1", "2", "3"])])
        func planned(_ sizes: [String: UInt64]) -> PhotoPlan {
            var listing = CardFolderListing()
            for (id, size) in sizes {
                let path = "\(feature.folderName)/Trip/\(id).jpg"
                listing.files[CardLayout.caseKey(path)] = CardFile(path: path, size: size)
                listing.folders.insert(CardLayout.caseKey("\(feature.folderName)/Trip"))
            }
            return PhotoPlanner.plan(library: library, selection: PhotoSelection(isEnabled: true), manifest: manifest,
                                     card: listing, photos: feature, nameBytes: profile.nameRules.maximumBytes)
        }
        let all = planned([:])
        #expect(all.photosToAdd == 3 && all.photosToUpdate == 0)
        let some = planned(["1": 10, "2": 4])
        #expect(some.unchangedPhotos == 1 && some.photosToAdd == 1 && some.photosToUpdate == 1)
    }

    // MARK: Playlists

    @Test("A playlist whose file is gone is added; one with its file, or its old name's, is updated",
          arguments: SyncProfiles.withPlaylists)
    func playlists(profile: DeviceProfile) {
        var manifest = SyncManifest()
        manifest.playlistFiles = ["1": profile.playlistFile("Gone"), "2": profile.playlistFile("There"),
                                  "3": profile.playlistFile("Old Name")]
        let there = [profile.playlistFile("There"), profile.playlistFile("Old Name")]
        let result = PlaylistWriter.plan(
            playlists: [("1", "Gone"), ("2", "There"), ("3", "New Name")].map {
                Playlist(id: $0.0, name: $0.1, kind: .regular, parentID: nil, trackIDs: [])
            },
            manifest: manifest,
            folderFiles: Dictionary(uniqueKeysWithValues: there.map { (CardLayout.caseKey($0), CardFile(path: $0, size: 1)) }),
            profile: profile)
        #expect(Set(result.writes.filter(\.isNew).map(\.id)) == ["1"])
        #expect(result.writes.count == 3)
    }

    // MARK: The sync itself

    @Test("After the sync, the log and Sync Complete say added; the files are back and the next sync has nothing to do",
          arguments: SyncProfiles.all)
    func synced(profile: DeviceProfile) async throws {
        let mac = try makeTempFolder(), logs = try makeTempFolder()
        let card = try TestCard(profile: profile)
        defer { card.cleanUp(); for folder in [mac, logs] { try? FileManager.default.removeItem(at: folder) } }
        let tracks = try (1...3).map { id in
            let url = mac.appending(path: "\(id).mp3")
            try Data(repeating: UInt8(id), count: 100 + id).write(to: url)
            return makeCopyableTrack(id: "\(id)", title: "S\(id)", number: id, fileURL: url).withCurrentFileFacts()
        }
        func planned() throws -> SyncPlan {
            SyncPlanner.plan(selection: resolved(tracks), allSelectedIDs: ["1", "2", "3"],
                             manifest: try SyncManifest.load(from: card.fileSystem),
                             cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                             layout: CardLayout(profile: profile))
        }
        func run(_ plan: SyncPlan) async throws -> SyncReport {
            await SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
                .run(plan: plan, manifest: try SyncManifest.load(from: card.fileSystem),
                     options: .removingWhatsNoLongerSynced) { _ in }
        }
        #expect(try await run(planned()).added == 3)
        for file in try FileManager.default.contentsOfDirectory(at: logs, includingPropertiesForKeys: nil) {
            try FileManager.default.removeItem(at: file)
        }

        // Song 1 changed on the card, 2 and 3 deleted.
        try Data([1]).write(to: card.root.appending(path: profile.music("Artist/Album/01 S1.mp3")))
        for id in [2, 3] {
            try FileManager.default.removeItem(at: card.root.appending(path: profile.music("Artist/Album/0\(id) S\(id).mp3")))
        }
        let report = try await run(planned())
        #expect(report.succeeded && report.added == 2 && report.updated == 1)
        #expect(report.summary(profile: profile).hasPrefix("2 songs added, 1 updated"))
        let logFile = try #require(try FileManager.default.contentsOfDirectory(at: logs, includingPropertiesForKeys: nil).first)
        let log = try String(contentsOf: logFile, encoding: .utf8)
        #expect(log.contains("ADD  \(profile.music("Artist/Album/02 S2.mp3"))"))
        #expect(log.contains("UPDATE  \(profile.music("Artist/Album/01 S1.mp3"))"))
        #expect(try planned().isEmpty)
    }
}
