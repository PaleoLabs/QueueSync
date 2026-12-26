//
//  CoverChangesTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for album covers that change nothing (#291: another song, the same
//  picture) and covers of albums that lost their artwork in Music (#340).
//
//  SAFETY
//  Temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Covers when an album changes in Music")
struct CoverChangesTests {

    /// Two songs in album "One", and one in "Two", synced with covers.
    private func makeSync(_ profile: DeviceProfile) async throws -> InterruptibleSync {
        var sync = try InterruptibleSync(profile, albums: ["One", "One", "Two"])
        sync.tracks[1] = artTrack("B", album: "One", number: 2, fileURL: sync.tracks[1].fileURL!, size: sync.tracks[1].fileSize)
        #expect(await sync.run(try sync.plan(covers: true)).coversWritten == 2)
        #expect(try sync.plan(covers: true).0.isEmpty)
        return sync
    }

    private func withoutArt(_ track: Track) -> Track {
        var track = track
        track.hasArtwork = false
        return track
    }

    // MARK: The same picture (#291)

    @Test("The first song deleted, the same picture: the file isn't written or counted, and it's asked once only",
          arguments: SyncProfiles.withAlbumCovers)
    func samePicture(profile: DeviceProfile) async throws {
        var sync = try await makeSync(profile); defer { sync.cleanUp() }
        let cover = sync.cover("One")
        let before = try #require(sync.record().albumCovers?[cover])
        let old = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: sync.url(cover).path)
        sync.tracks.removeFirst()
        // Ready to Sync still lists it once.
        let planned = try sync.plan(covers: true)
        #expect(planned.0.coverWrites.map(\.path) == [cover])
        let report = await sync.run(planned)
        #expect(report.succeeded && report.coversWritten == 0 && report.coversUpdated == 0 && report.albumCoversChanged == 0)
        #expect(sync.card.fileSystem.modifiedDate(at: cover) == old)
        let after = try #require(sync.record().albumCovers?[cover])
        #expect(after.sourceKey != before.sourceKey && after.writtenAt == before.writtenAt)
        #expect(try sync.plan(covers: true).0.coverWrites.isEmpty)
    }

    @Test("Another picture is written and counted", arguments: SyncProfiles.withAlbumCovers)
    func otherPicture(profile: DeviceProfile) async throws {
        var sync = try await makeSync(profile); defer { sync.cleanUp() }
        let old = try Data(contentsOf: sync.url(sync.cover("One")))
        sync.tracks.removeFirst()
        sync.pictureSize = 48
        let report = await sync.run(try sync.plan(covers: true))
        #expect(report.coversWritten == 1 && report.coversUpdated == 1 && report.albumCoversChanged == 1)
        #expect(try Data(contentsOf: sync.url(sync.cover("One"))) != old)
    }

    // MARK: No artwork anymore (#340)

    @Test("An album that lost all its artwork loses its cover, once", arguments: SyncProfiles.withAlbumCovers)
    func lostArtwork(profile: DeviceProfile) async throws {
        var sync = try await makeSync(profile); defer { sync.cleanUp() }
        sync.tracks[0] = withoutArt(sync.tracks[0])
        sync.tracks[1] = withoutArt(sync.tracks[1])
        let planned = try sync.plan(covers: true)
        #expect(planned.0.coverRemovals == [sync.cover("One")])
        #expect(planned.0.coversWithoutArtwork == [sync.cover("One"): ["A", "B"]])
        #expect(planned.0.artworkTrackIDs.isSuperset(of: ["A", "B"]))
        #expect(planned.0.coverWrites.isEmpty && planned.0.copies.isEmpty)
        let picture = makeImage(width: 64, height: 64)
        let report = await sync.run(planned, artwork: ["C": picture])
        #expect(report.succeeded && report.coversRemoved == 1 && report.albumCoversChanged == 1)
        #expect(!sync.exists(sync.cover("One")) && sync.exists(sync.cover("Two")))
        #expect(sync.exists(profile.music("Artist/One/01 Song A.mp3")))
        #expect(try sync.record().albumCovers?.keys.sorted() == [sync.cover("Two")])
        #expect(try sync.plan(covers: true).0.isEmpty)
    }

    @Test("It stays while one song has artwork, or Music's answer isn't known")
    func notCertain() async throws {
        var sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        let (a, b) = (withoutArt(sync.tracks[0]), withoutArt(sync.tracks[1]))
        var unknown = b
        unknown.hasArtwork = nil
        sync.tracks[0] = a
        sync.tracks[1] = unknown
        #expect(try sync.plan(covers: true).0.coverRemovals.isEmpty)
        // The other song can't be copied right now.
        sync.tracks.remove(at: 1)
        for why in [TrackAvailability.fileMissing, .fileEmpty, .noAccess, .cloudOnly] {
            var gone = b
            gone.availability = why
            sync.skipped = [gone]
            #expect(try sync.plan(covers: true).0.coverRemovals.isEmpty, "\(why)")
        }
        // Too big for the card: Music knows, one way or the other.
        sync.skipped = [b]
        #expect(try sync.plan(covers: true).0.coverRemovals == [sync.cover("One")])
        var withArt = b
        withArt.hasArtwork = true
        sync.skipped = [withArt]
        #expect(try sync.plan(covers: true).0.coverRemovals.isEmpty)
    }

    @Test("It stays if Music has artwork when asked again: the library read had gone wrong")
    func askedAgain() async throws {
        var sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        sync.tracks = sync.tracks.map(withoutArt)
        let planned = try sync.plan(covers: true)
        #expect(planned.0.coverRemovals.count == 2)
        let report = await sync.run(planned)
        #expect(report.succeeded && report.coversRemoved == 0)
        #expect(sync.exists(sync.cover("One")) && sync.exists(sync.cover("Two")))
        #expect(try sync.record().albumCovers?.count == 2)
    }

    @Test("A picture the user put in its place stays, before or after the preview", arguments: [false, true])
    func usersPicture(afterPreview: Bool) async throws {
        var sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        sync.tracks = sync.tracks.map(withoutArt)
        let theirs = sync.url(sync.cover("One"))
        func replace() throws {
            try Data("mine".utf8).write(to: theirs)
            try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-86_400)], ofItemAtPath: theirs.path)
        }
        if !afterPreview { try replace() }
        let planned = try sync.plan(covers: true)
        #expect(planned.0.coverRemovals == (afterPreview ? [sync.cover("One"), sync.cover("Two")] : [sync.cover("Two")]))
        if afterPreview { try replace() }
        let report = await sync.run(planned, artwork: [:])
        #expect(report.succeeded && report.coversRemoved == 1)
        #expect(try Data(contentsOf: theirs) == Data("mine".utf8))
        #expect(!sync.exists(sync.cover("Two")))
    }

    // MARK: The user's picture in place of QueueSync's cover (#350)

    /// Puts another picture at `path`, with its own date, as a copy in Finder
    /// has: exactly a day ago, which a time zone rule could take for the same.
    private func putOwnPicture(at path: CardPath, in sync: InterruptibleSync) throws {
        try Data("mine".utf8).write(to: sync.url(path))
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-86_400)],
                                              ofItemAtPath: sync.url(path).path)
    }

    @Test("Covers turned off: the user's picture stays, before or after the preview",
          arguments: SyncProfiles.withAlbumCovers, [false, true])
    func ownPictureTurnedOff(profile: DeviceProfile, afterPreview: Bool) async throws {
        let sync = try await makeSync(profile); defer { sync.cleanUp() }
        let theirs = sync.cover("One")
        if !afterPreview { try putOwnPicture(at: theirs, in: sync) }
        let planned = try sync.plan()
        #expect(planned.0.coverRemovals == (afterPreview ? [theirs, sync.cover("Two")] : [sync.cover("Two")]))
        if afterPreview { try putOwnPicture(at: theirs, in: sync) }
        let report = await sync.run(planned)
        #expect(report.succeeded && report.coversRemoved == 1)
        #expect(try Data(contentsOf: sync.url(theirs)) == Data("mine".utf8))
        #expect(!sync.exists(sync.cover("Two")))
        #expect(try sync.plan().0.isEmpty)
    }

    @Test("The album leaves the card: the user's picture stays, and isn't in the record anymore",
          arguments: SyncProfiles.withAlbumCovers, [false, true])
    func ownPictureFolderEmptied(profile: DeviceProfile, afterPreview: Bool) async throws {
        var sync = try await makeSync(profile); defer { sync.cleanUp() }
        let theirs = sync.cover("One")
        sync.tracks.removeFirst(2)
        if !afterPreview { try putOwnPicture(at: theirs, in: sync) }
        let planned = try sync.plan(covers: true)
        if afterPreview { try putOwnPicture(at: theirs, in: sync) }
        let report = await sync.run(planned, removing: true)
        #expect(report.succeeded && report.coversRemoved == 0 && report.removed == 2)
        #expect(try Data(contentsOf: sync.url(theirs)) == Data("mine".utf8))
        #expect(try sync.record().albumCovers?.keys.sorted() == [sync.cover("Two")])
        #expect(try sync.plan(covers: true).0.isEmpty)
    }

    @Test("Another picture for the album in Music: the user's stays", arguments: SyncProfiles.withAlbumCovers, [false, true])
    func ownPictureNotReplaced(profile: DeviceProfile, afterPreview: Bool) async throws {
        var sync = try await makeSync(profile); defer { sync.cleanUp() }
        let theirs = sync.cover("One")
        sync.tracks.removeFirst()
        sync.pictureSize = 48
        if !afterPreview { try putOwnPicture(at: theirs, in: sync) }
        let planned = try sync.plan(covers: true)
        #expect(planned.0.coverWrites.map(\.path) == (afterPreview ? [theirs] : []))
        if afterPreview { try putOwnPicture(at: theirs, in: sync) }
        let report = await sync.run(planned, removing: true)
        #expect(report.coversWritten == 0 && report.errors.count == (afterPreview ? 1 : 0))
        #expect(try Data(contentsOf: sync.url(theirs)) == Data("mine".utf8))
        #expect(try sync.plan(covers: true).0.isEmpty)
        // Deleted later: QueueSync's cover comes back, as for any missing one.
        try FileManager.default.removeItem(at: sync.url(theirs))
        #expect(await sync.run(try sync.plan(covers: true)).coversWritten == 1)
    }

    @Test("A cover damaged on the card, with its own date, is still QueueSync's")
    func damagedIsOurs() async throws {
        let sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        let url = sync.url(sync.cover("One"))
        let date = try #require(sync.card.fileSystem.modifiedDate(at: sync.cover("One")))
        try Data("damaged".utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        #expect(await sync.run(try sync.plan()).coversRemoved == 2)
    }

    @Test("The same picture with another date is still QueueSync's")
    func sameBytesAreOurs() async throws {
        let sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        let url = sync.url(sync.cover("One"))
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: url.path)
        #expect(await sync.run(try sync.plan()).coversRemoved == 2)
    }

    @Test("A cover written after the record was last saved, in a sync that was cut off, is QueueSync's")
    func cutOffIsOurs() async throws {
        let sync = try InterruptibleSync(.q2Pod); defer { sync.cleanUp() }
        let cover = sync.cover("One")
        try await sync.interrupt(try sync.plan(covers: true)) { sync.exists(cover) }
        let entry = try #require(sync.record().albumCovers?[cover])
        #expect(entry.isUpcoming == true && entry.stamp == nil)
        func setDate(_ seconds: TimeInterval) throws {
            try FileManager.default.setAttributes([.modificationDate: entry.writtenAt.addingTimeInterval(seconds)],
                                                  ofItemAtPath: sync.url(cover).path)
        }
        try setDate(30)
        #expect(try sync.plan().0.coverRemovals.contains(cover))
        for seconds in [-60.0, 600.0] {
            try setDate(seconds)
            #expect(try !sync.plan().0.coverRemovals.contains(cover), "\(seconds)")
        }
        try setDate(30)
        #expect(await sync.run(try sync.plan(covers: true)).succeeded)
        #expect(try sync.record().albumCovers?[sync.cover("Two")]?.isUpcoming == nil)
    }

    @Test("Ready to Sync doesn't list the user's picture in a folder that's emptied, nor one for a book or show")
    func ownPicturePreview() async throws {
        let profile = DeviceProfile.q2Pod
        var sync = try await makeSync(profile); defer { sync.cleanUp() }
        try putOwnPicture(at: sync.cover("One"), in: sync)
        sync.tracks = []
        let (plan, manifest) = try sync.plan(covers: true)
        #expect(EmptiedFolderCovers.find(plan: plan, manifest: manifest, isOnCard: { _ in true },
                                         coverWasReplaced: sync.card.fileSystem.coverWasReplaced(at:entry:)) == [sync.cover("Two")])

        // A show with new artwork: the shared per-folder rule.
        let path = profile.path(.podcasts, "Show/\(profile.albumCovers!.fileName)")
        let entry = SyncManifest.CoverEntry(sourceKey: "old", writtenAt: .now)
        for replaced in [false, true] {
            let write = AlbumCovers.write(in: profile.path(.podcasts, "Show"), source: .imageFile(URL(filePath: "/tmp/a.png")),
                                          sourceKey: "new", name: "Show", ours: [CardLayout.caseKey(path): entry],
                                          cardFiles: [CardLayout.caseKey(path): CardFile(path: path, size: 10)],
                                          covers: profile.albumCovers!, coverWasReplaced: { _, _ in replaced })
            #expect((write == nil) == replaced)
        }
    }

    @Test("Covers QueueSync never wrote aren't looked at")
    func notInRecord() async throws {
        var sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        var manifest = try sync.record()
        manifest.albumCovers = [:]
        try manifest.save(to: sync.card.fileSystem)
        sync.tracks = sync.tracks.map(withoutArt)
        #expect(try sync.plan(covers: true).0.isEmpty)
        #expect(sync.exists(sync.cover("One")))
    }

    @Test("A cover's own date: FAT's 2 seconds and daylight saving are allowed, anything else isn't QueueSync's")
    func dates() {
        let entry = SyncManifest.CoverEntry(sourceKey: "A@0", writtenAt: Date(timeIntervalSince1970: 1_700_000_000))
        func isOurs(_ offset: TimeInterval) -> Bool {
            AlbumCovers.isAsWritten(entry, fileDate: entry.writtenAt.addingTimeInterval(offset))
        }
        for offset in [0.0, -1.93, 0.9, -3_601.5, 3_599.0] { #expect(isOurs(offset), "\(offset)") }
        for offset in [-60.0, 60.0, 1_800.0, -7_200.0, 86_400.0, -31_536_000.0] { #expect(!isOurs(offset), "\(offset)") }
    }
}
