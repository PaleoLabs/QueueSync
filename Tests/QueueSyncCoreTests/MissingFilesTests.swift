//
//  MissingFilesTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Many of the Mac's files missing, empty or not open to QueueSync (#284): everything on the card stays,
//  the missing ones are listed under Can't Sync, and the rest syncs. For
//  songs (with covers, playlists and converted copies) and audiobooks.
//
//  SAFETY
//  Temporary folders only, for the Mac and the card. Never a real library.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Many files missing on the Mac")
struct MissingFilesTests {

    private static let picture = makeImage(width: 64, height: 64)

    /// A Mac folder with real files, and a card.
    private struct Setup {
        let mac: URL
        let logs: URL
        let card: TestCard
        var profile: DeviceProfile { card.profile }

        init(_ profile: DeviceProfile) throws {
            mac = try makeTempFolder()
            logs = try makeTempFolder()
            card = try TestCard(profile: profile)
        }

        func file(_ name: String, bytes: Int) throws -> URL {
            let url = mac.appending(path: name)
            try Data(repeating: UInt8(bytes % 251), count: bytes).write(to: url)
            return url
        }

        func manifest() throws -> SyncManifest { try SyncManifest.load(from: card.fileSystem) }

        /// Every file on the card except QueueSync's own record.
        func cardFiles() throws -> [CardPath: Data] {
            var files: [CardPath: Data] = [:]
            let state = profile.appStateFolderName
            for path in try FileManager.default.subpathsOfDirectory(atPath: card.root.path)
            where path != state && !path.hasPrefix(state + "/") {
                let url = card.root.appending(path: path)
                if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                    files[path] = try Data(contentsOf: url)
                }
            }
            return files
        }

        func run(_ plan: SyncPlan, artwork: [PersistentID] = []) async throws -> SyncReport {
            var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
            executor.artwork = FakeArtwork(images: Dictionary(uniqueKeysWithValues: artwork.map { ($0, picture) }))
            return await executor.run(plan: plan, manifest: try manifest(),
                                      options: .removingWhatsNoLongerSynced) { _ in }
        }

        func cleanUp() {
            card.cleanUp()
            for folder in [mac, logs] { try? FileManager.default.removeItem(at: folder) }
        }
    }

    /// Plans all music, as `SyncCoordinator.buildPlan` does.
    private func planMusic(_ library: LibrarySnapshot, _ setup: Setup) throws -> SyncPlan {
        let profile = setup.profile
        let chosen = SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: library)
        return SyncPlanner.plan(
            selection: chosen, allSelectedIDs: Set((chosen.tracksToSync + chosen.skippedTracks).map(\.id)),
            manifest: try setup.manifest(),
            cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: setup.card.fileSystem),
            playlistFolderFiles: CardScanner.playlistFolderFiles(
                for: profile, from: CardScanner.scan(folder: "", on: setup.card.fileSystem)),
            libraryIDs: Set(library.tracks.map(\.id)), layout: CardLayout(profile: profile),
            albumCovers: AlbumCovers.folderImageRules(profile.albumCovers, on: true))
    }

    @Test("Half the songs' files missing, empty or not open to QueueSync: songs, covers and playlists stay, and a new song is added",
          arguments: SyncProfiles.all)
    func songs(profile: DeviceProfile) async throws {
        let setup = try Setup(profile); defer { setup.cleanUp() }
        // Four albums of five songs. Album 4 loses every file, albums 1 and
        // 2 lose the song their cover comes from, and more.
        var tracks: [Track] = []
        for id in 1...20 {
            let url = try setup.file("\(id).mp3", bytes: 500 + id)
            tracks.append(artTrack("S\(id)", album: "Album \((id - 1) / 5 + 1)", number: (id - 1) % 5 + 1,
                                   fileURL: url).withCurrentFileFacts())
        }
        let ids = tracks.map(\.id)
        let list = Playlist(id: "P", name: "Mix", kind: .regular, parentID: nil, trackIDs: ids)
        let first = try planMusic(LibrarySnapshot(tracks: tracks, playlists: [list], mediaFolderURL: setup.mac), setup)
        #expect(try await setup.run(first, artwork: ids).succeeded)
        let before = try setup.cardFiles()
        let covers = profile.albumCovers?.writesFolderImage == true ? 4 : 0
        #expect(before.count == 20 + covers + (profile.playlists == nil ? 0 : 1))

        let missing: Set = ["S1", "S2"], noAccess: Set = ["S6", "S7", "S8"], empty: Set = ["S16", "S17", "S18", "S19", "S20"]
        for index in tracks.indices {
            if missing.contains(tracks[index].id) { tracks[index].availability = .fileMissing }
            if noAccess.contains(tracks[index].id) { tracks[index].availability = .noAccess }
            if empty.contains(tracks[index].id) {
                try Data().write(to: try #require(tracks[index].fileURL))
                tracks[index] = tracks[index].withCurrentFileFacts()
            }
        }
        let new = artTrack("NEW", album: "Album 5", fileURL: try setup.file("new.mp3", bytes: 900)).withCurrentFileFacts()
        let library = LibrarySnapshot(tracks: tracks + [new], playlists: [list], mediaFolderURL: setup.mac)
        #expect(LibraryHealthCheck.evaluate(library).isHealthy)
        let second = try planMusic(library, setup)
        #expect(Set(second.skipped.map(\.id)) == missing.union(noAccess).union(empty))
        #expect(second.removals.isEmpty && second.coverRemovals.isEmpty && second.playlistPlan.removals.isEmpty)
        #expect(EmptiedFolderCovers.find(plan: second, manifest: try setup.manifest()) { _ in true }.isEmpty)
        #expect(second.copies.map(\.track.id) == ["NEW"])

        #expect(try await setup.run(second, artwork: ids + ["NEW"]).succeeded)
        let after = try setup.cardFiles()
        #expect(Set(before.keys).isSubset(of: after.keys))
        for (path, data) in before where !path.hasSuffix(".jpg") { #expect(after[path] == data, "\(path)") }
        #expect(after.count == before.count + (covers > 0 ? 2 : 1))
        #expect(try setup.manifest().entries.count == 21)
    }

    @Test("Converted copies of missing songs stay as they are", arguments: SyncProfiles.all,
          [TrackAvailability.fileMissing, .noAccess])
    func converted(profile: DeviceProfile, why: TrackAvailability) throws {
        var manifest = SyncManifest()
        let path = profile.music("Artist/Album/01 One.mp3")
        manifest.entries["1"] = makeEntry(path)
        manifest.entries["1"]?.outputFormat = .mp3
        manifest.entries["1"]?.outputBitrate = 256
        let track = makeCopyableTrack(id: "1", title: "One", availability: why)
        #expect(plan(profile, [], skipped: [track], manifest: manifest, card: [CardFile(path: path, size: 1_000)]).isEmpty)
    }

    @Test("A cover file stays when its picture's song is missing: untouched, or with another song's picture",
          arguments: SyncProfiles.withAlbumCovers, [TrackAvailability.fileMissing, .noAccess])
    func coverFile(profile: DeviceProfile, why: TrackAvailability) throws {
        let covers = try #require(profile.albumCovers)
        let layout = CardLayout(profile: profile)
        var one = artTrack("1", number: 1)
        let cover = profile.music("Artist/Album/\(covers.fileName)")
        var manifest = SyncManifest()
        manifest.albumCovers = [cover: .init(sourceKey: AlbumCovers.sourceKey(for: one), writtenAt: .now)]
        var card = [CardLayout.caseKey(cover): CardFile(path: cover, size: 10)]
        for track in [one, artTrack("2", number: 2)] {
            let path = layout.preferredPath(for: track)
            manifest.entries[track.id] = makeEntry(path)
            card[CardLayout.caseKey(path)] = CardFile(path: path, size: 1_000)
        }
        one.availability = why
        for otherHasArtwork in [true, false] {
            let plan = SyncPlanner.plan(
                selection: resolved([artTrack("2", number: 2, art: otherHasArtwork)], skipped: [one]),
                allSelectedIDs: ["1", "2"], manifest: manifest, cardFiles: card, layout: layout, albumCovers: covers)
            #expect(plan.copies.isEmpty && plan.removals.isEmpty && plan.coverRemovals.isEmpty)
            #expect(EmptiedFolderCovers.find(plan: plan, manifest: manifest) { _ in true }.isEmpty)
            #expect(plan.coverWrites.map(\.path) == (otherHasArtwork ? [cover] : []))
            #expect(plan.coverWrites.allSatisfy { $0.isUpdate })
        }
    }

    // MARK: Covers inside songs (#326)

    /// A player that shows only covers inside the songs, with an album of
    /// songs 1 and 2 on it, both with song 1's picture added inside.
    private struct InsideCovers {
        let profile = SyncProfiles.all.first { $0.albumCovers != nil && $0.albumCovers?.writesFolderImage == false }!
        let one = artTrack("1", number: 1)
        var manifest = SyncManifest()
        var card: [String: CardFile] = [:]

        init() {
            for track in [one, artTrack("2", number: 2)] {
                let path = CardLayout(profile: profile).preferredPath(for: track)
                manifest.entries[track.id] = makeEntry(path)
                manifest.entries[track.id]?.embeddedCover = "\(AlbumCovers.sourceKey(for: one))@300"
                card[CardLayout.caseKey(path)] = CardFile(path: path, size: 1_000)
            }
        }

        /// Song 1, with its file missing, empty or only in iCloud.
        func gone(_ why: TrackAvailability) -> Track {
            var track = one
            track.availability = why
            return track
        }

        func plan(_ songs: [Track], skipped: [Track] = [], covers: Bool = true) -> SyncPlan {
            SyncPlanner.plan(
                selection: resolved(songs, skipped: skipped), allSelectedIDs: Set((songs + skipped).map(\.id)),
                manifest: manifest, cardFiles: card, libraryIDs: Set((songs + skipped).map(\.id)),
                layout: CardLayout(profile: profile),
                embeddedCovers: covers ? EmbeddedCoverRules(maximumPixels: 300, fileHasArtwork: { _ in false }) : nil,
                fileArtwork: { _ in false })
        }
    }

    @Test("A cover inside a song stays while its picture's song is missing, empty, not open to QueueSync or only in iCloud (#331), whether or not another has artwork",
          arguments: [TrackAvailability.fileMissing, .fileEmpty, .noAccess, .cloudOnly], [true, false])
    func coverInsideSong(why: TrackAvailability, otherHasArtwork: Bool) {
        let setup = InsideCovers()
        let two = artTrack("2", number: 2, art: otherHasArtwork)
        #expect(setup.plan([setup.one, two]).isEmpty)
        #expect(setup.plan([two], skipped: [setup.gone(why)]).isEmpty)
        // The file is back.
        #expect(setup.plan([setup.one, two]).isEmpty)
        // Too big for the card (#278): the same.
        #expect(setup.plan([two], skipped: [setup.one]).isEmpty)
    }

    @Test("A song added to the album meanwhile is copied alone; once the file is back, only that one gets the album's picture")
    func songAddedMeanwhile() throws {
        var setup = InsideCovers()
        let two = artTrack("2", number: 2), three = artTrack("3", number: 3, art: false)
        let added = setup.plan([two, three], skipped: [setup.gone(.fileMissing)])
        #expect(added.copies.map(\.track.id) == ["3"])
        let key = try #require(added.copies.first?.cover?.addedKey)
        #expect(key.hasPrefix("2@"), "The picture there is now")

        // No other song has artwork: it goes without a cover.
        let plain = artTrack("2", number: 2, art: false)
        #expect(setup.plan([plain, three], skipped: [setup.gone(.fileMissing)]).copies.map(\.cover) == [nil])

        let path = try #require(added.copies.first?.destination)
        setup.manifest.entries["3"] = makeEntry(path)
        setup.manifest.entries["3"]?.embeddedCover = key
        setup.card[CardLayout.caseKey(path)] = CardFile(path: path, size: 1_000)
        #expect(setup.plan([two, three], skipped: [setup.gone(.fileMissing)]).isEmpty)
        let back = setup.plan([setup.one, two, three])
        #expect(back.copies.map(\.track.id) == ["3"] && back.copies.map(\.reason) == [EmbeddedCovers.added])
    }

    @Test("Real changes still count: covers off, a new picture, and the picture's song deleted from Music")
    func coverInsideSongChanges() {
        let setup = InsideCovers()
        let plain = artTrack("2", number: 2, art: false), art = artTrack("2", number: 2)
        #expect(setup.plan([plain], skipped: [setup.gone(.fileMissing)], covers: false).copies.map(\.reason)
                == [EmbeddedCovers.removed])
        var edited = setup.one
        edited.modifiedDate = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(setup.plan([edited, plain]).copies.map(\.reason).contains(EmbeddedCovers.added))
        #expect(setup.plan([plain]).copies.map(\.reason) == [EmbeddedCovers.removed])
        #expect(setup.plan([art]).copies.map(\.reason) == [EmbeddedCovers.added])
    }

    @Test("Half the audiobooks' files missing or empty: every book stays, and a new one is added",
          arguments: SyncProfiles.holding(.audiobooks))
    func audiobooks(profile: DeviceProfile) async throws {
        let setup = try Setup(profile); defer { setup.cleanUp() }
        func book(_ id: Int, _ availability: TrackAvailability = .available) throws -> Audiobook {
            Audiobook(id: "b\(id)", title: "Book \(id)", author: nil, durationSeconds: 60,
                      parts: [AudiobookPart(fileURL: try setup.file("b\(id).m4b", bytes: 300 + id), trackNumber: 0,
                                            discNumber: 0, durationSeconds: 60, fileSize: UInt64(300 + id))],
                      availability: availability)
        }
        func planned(_ books: [Audiobook]) throws -> SyncPlan {
            var plan = SyncPlan()
            let folderName = try #require(profile.audiobooks?.folderName)
            plan.audiobooks = AudiobookPlanner.plan(
                books: books, selection: AudiobookSelection(isEnabled: true, includesAll: true),
                manifest: try setup.manifest(),
                card: CardFolderListing.scan(folderName: folderName, on: setup.card.fileSystem),
                folderName: folderName, nameBytes: profile.nameRules.maximumBytes)
            return plan
        }
        #expect(try await setup.run(planned((1...6).map { try book($0) })).succeeded)
        let before = try setup.cardFiles()
        #expect(before.count == 6)

        let kinds: [TrackAvailability] = [.fileMissing, .fileEmpty, .cloudOnly]
        let second = try planned((1...7).map { try book($0, $0 <= 3 ? kinds[$0 - 1] : .available) })
        #expect(second.audiobooks.skipped.map(\.id) == ["b1", "b2", "b3"])
        #expect(second.audiobooks.removals.isEmpty && second.audiobooks.forgotten.isEmpty)
        #expect(second.audiobooks.booksToAdd == 1 && second.audiobooks.booksToUpdate == 0)
        #expect(try await setup.run(second).succeeded)
        let after = try setup.cardFiles()
        #expect(after.count == 7)
        for (path, data) in before { #expect(after[path] == data, "\(path)") }
    }
}
