//
//  SongFileFactsTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  A sync compares each song file's own size and date, not Music's: Music's
//  can be old after artwork is added (#264), and its date moves with the
//  Mac's clock (#268). Real files in a temp folder; no real library.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Song file size and date")
struct SongFileFactsTests {

    static let day = Date(timeIntervalSince1970: 1_700_000_000)

    /// Writes a song file dated `modified`.
    static func write(_ bytes: Int, to url: URL, modified: Date, fill: UInt8 = 1) throws {
        try Data(repeating: fill, count: bytes).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
    }

    /// A song as Music describes it: its own idea of the size and date.
    static func musicTrack(_ id: String = "A", file: URL, size: UInt64, modified: Date, number: Int = 1,
                           art: Bool = false) -> Track {
        var track = makeCopyableTrack(id: id, title: "Song \(id)", number: number, size: size, modified: modified, fileURL: file)
        track.hasArtwork = art
        return track
    }

    /// The record and card after syncing `tracks`.
    static func synced(_ tracks: [Track], _ profile: DeviceProfile) -> (manifest: SyncManifest, card: [CardFile]) {
        var manifest = SyncManifest()
        var card: [CardFile] = []
        for track in tracks {
            let path = CardLayout(profile: profile).preferredPath(for: track)
            manifest.entries[track.id] = SyncExecutor.entry(for: track, path: path, cardSize: track.fileSize)
            card.append(CardFile(path: path, size: track.fileSize))
        }
        return (manifest, card)
    }

    static func plan(_ tracks: [Track], _ manifest: SyncManifest, _ card: [CardFile], _ profile: DeviceProfile,
                     covers: AlbumCoverFeature? = nil, embedded: EmbeddedCoverRules? = nil) -> SyncPlan {
        SyncPlanner.plan(selection: resolved(tracks), allSelectedIDs: Set(tracks.map(\.id)), manifest: manifest,
                         cardFiles: Dictionary(card.map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { a, _ in a }),
                         layout: CardLayout(profile: profile), albumCovers: covers, embeddedCovers: embedded)
    }

    // MARK: - Reading

    @Test("The file's own size and date replace Music's, each time they're read")
    func reads() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        try Self.write(500, to: url, modified: Self.day)
        let music = Self.musicTrack(file: url, size: 1, modified: Self.day.addingTimeInterval(3600))
        #expect(music.withCurrentFileFacts().fileSize == 500)
        #expect(music.withCurrentFileFacts().modifiedDate == Self.day)
        // The same URL again after the file changed: nothing is remembered.
        try Self.write(900, to: url, modified: Self.day.addingTimeInterval(10))
        #expect(music.withCurrentFileFacts().fileSize == 900)
        #expect(music.withCurrentFileFacts().modifiedDate == Self.day.addingTimeInterval(10))
    }

    @Test("A song with no file here keeps Music's size and date")
    func noFile() {
        let missing = Self.musicTrack(file: URL(filePath: "/tmp/queuesync-no-such-song.mp3"), size: 42, modified: Self.day)
        #expect(missing.withCurrentFileFacts() == missing)
        #expect(SongFileFacts(of: URL(filePath: "/tmp/queuesync-no-such-song.mp3")) == nil)
    }

    // MARK: - The Mac's clock (#268)

    @Test("Music's dates moving with the clock or time zone copies nothing again",
          arguments: [3_600, -3_600, 10_800, -39_600, 19_800] as [TimeInterval])
    func clockChange(shift: TimeInterval) throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        try Self.write(500, to: url, modified: Self.day)
        let before = Self.musicTrack(file: url, size: 500, modified: Self.day)
        let after = Self.musicTrack(file: url, size: 500, modified: Self.day.addingTimeInterval(shift))

        let (manifest, card) = Self.synced([before.withCurrentFileFacts()], .q2Pod)
        #expect(Self.plan([after.withCurrentFileFacts()], manifest, card, .q2Pod).copies.isEmpty)
        #expect(!CardVerifier.changedOnMac(track: after.withCurrentFileFacts(), entry: manifest.entries["A"]!))
        // Covers are compared by the same date.
        #expect(AlbumCovers.sourceKey(for: after.withCurrentFileFacts())
                == AlbumCovers.sourceKey(for: before.withCurrentFileFacts()))
        // With Music's own dates, the song would look changed.
        #expect(Self.plan([after], manifest, card, .q2Pod).copies.count == 1)
    }

    // MARK: - Edits Music doesn't report (#264)

    @Test("A song changed in its file is copied again, though Music reports the old size and date",
          arguments: [(700, 60), (500, 60), (700, 0)] as [(Int, TimeInterval)])
    func editedFile(size: Int, later: TimeInterval) throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "a.mp3")
        try Self.write(500, to: url, modified: Self.day)
        let music = Self.musicTrack(file: url, size: 500, modified: Self.day)
        let (manifest, card) = Self.synced([music.withCurrentFileFacts()], .q2Pod)

        try Self.write(size, to: url, modified: Self.day.addingTimeInterval(later), fill: 2)
        let result = Self.plan([music.withCurrentFileFacts()], manifest, card, .q2Pod)
        #expect(result.copies.map(\.kind) == [.update])
        // Once it's copied, there's nothing left to do.
        let (updated, newCard) = Self.synced([music.withCurrentFileFacts()], .q2Pod)
        #expect(Self.plan([music.withCurrentFileFacts()], updated, newCard, .q2Pod).copies.isEmpty)
    }

    // MARK: - A cover added, then replaced, after the first sync

    /// Two songs of one album, synced without artwork; then a picture is
    /// saved in both files while Music keeps the old size and date.
    static func albumGivenArtwork(in folder: URL, _ profile: DeviceProfile) throws
        -> (after: [Track], manifest: SyncManifest, card: [CardFile]) {
        let ids = ["A", "B"]
        func track(_ index: Int, art: Bool) -> Track {
            musicTrack(ids[index], file: folder.appending(path: "\(ids[index]).mp3"), size: 500, modified: day,
                       number: index + 1, art: art)
        }
        for id in ids { try write(500, to: folder.appending(path: "\(id).mp3"), modified: day) }
        let (manifest, card) = synced([0, 1].map { track($0, art: false).withCurrentFileFacts() }, profile)
        for id in ids { try write(800, to: folder.appending(path: "\(id).mp3"), modified: day.addingTimeInterval(60)) }
        return ([0, 1].map { track($0, art: true).withCurrentFileFacts() }, manifest, card)
    }

    @Test("A cover file is added, and replaced when the picture changes", arguments: SyncProfiles.withAlbumCovers)
    func coverFile(profile: DeviceProfile) throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let covers = try #require(profile.albumCovers)
        var (tracks, manifest, card) = try Self.albumGivenArtwork(in: folder, profile)
        let added = Self.plan(tracks, manifest, card, profile, covers: covers)
        #expect(added.coverWrites.count == 1 && added.copies.count == 2)

        // Synced. Then another picture of the same size.
        (manifest, card) = Self.synced(tracks, profile)
        let cover = try #require(added.coverWrites.first)
        manifest.albumCovers = [cover.path: .init(sourceKey: cover.sourceKey, writtenAt: .now)]
        card.append(CardFile(path: cover.path, size: 10))
        #expect(Self.plan(tracks, manifest, card, profile, covers: covers).isEmpty)
        for track in tracks {
            try Self.write(800, to: track.fileURL!, modified: Self.day.addingTimeInterval(120), fill: 3)
        }
        let replaced = Self.plan(tracks.map { $0.withCurrentFileFacts() }, manifest, card, profile, covers: covers)
        #expect(replaced.coverWrites.map(\.isUpdate) == [true] && replaced.copies.count == 2)
    }

    @Test("A player that reads covers only inside songs gets the songs again")
    func coverInsideSongs() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let profile = EmbeddedCoverTests.profile
        let (tracks, manifest, card) = try Self.albumGivenArtwork(in: folder, profile)
        // Music saved the picture in the files, so they have their own.
        let rules = EmbeddedCoverRules(maximumPixels: 500, fileHasArtwork: { _ in true })
        #expect(Self.plan(tracks, manifest, card, profile, embedded: rules).copies.count == 2)
    }
}
