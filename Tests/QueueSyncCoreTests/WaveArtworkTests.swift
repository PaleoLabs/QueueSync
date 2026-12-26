//
//  WaveArtworkTests.swift
//  QueueSyncCoreTests
//
//  Artwork of a WAV song replaced or deleted in Music (#366): its file and
//  date stay the same, so Music is asked for the picture at every sync.
//  Only for WAVs, and a cover never goes on an uncertain answer.
//

import Foundation
import os
import Testing
@testable import QueueSyncCore

/// Music with these pictures, noting which songs it's asked about.
final class AskedMusic: AlbumArtworkProviding {
    let images: [PersistentID: Data]
    private let ids = OSAllocatedUnfairLock<Set<PersistentID>>(initialState: [])
    var asked: Set<PersistentID> { ids.withLock { $0 } }

    init(_ images: [PersistentID: Data]) { self.images = images }

    func artworkData(for trackID: PersistentID) -> Data? {
        ids.withLock { _ = $0.insert(trackID) }
        return images[trackID]
    }
}

@Suite("Artwork of WAV songs")
struct WaveArtworkTests {

    static let red = makeImage(width: 64, height: 64)
    static let blue = makeImage(width: 32, height: 32)

    // MARK: - Folder covers

    /// Songs A (a WAV) and, unless `alone`, B (an MP3) in album "One", synced
    /// with A's red picture as the cover.
    private func makeSync(_ profile: DeviceProfile = .q2Pod, alone: Bool = true, wave: Data? = nil) async throws
        -> InterruptibleSync {
        var sync = try InterruptibleSync(profile, albums: alone ? ["One"] : ["One", "One"])
        let data = wave ?? FileArtworkTests.file("wav", []), url = sync.mac.appending(path: "A.wav")
        try data.write(to: url)
        sync.tracks[0] = artTrack("A", album: "One", fileURL: url, size: UInt64(data.count))
        if !alone {
            sync.tracks[1] = artTrack("B", album: "One", number: 2, fileURL: sync.tracks[1].fileURL!, size: sync.tracks[1].fileSize)
        }
        let first = await sync.run(try sync.plan(covers: true, music: FakeArtwork(images: ["A": Self.red])),
                                   artwork: ["A": Self.red])
        #expect(first.succeeded && first.coversWritten == 1)
        return sync
    }

    private func coverData(_ sync: InterruptibleSync) throws -> Data { try Data(contentsOf: sync.url(sync.cover("One"))) }

    @Test("Unchanged artwork plans nothing; replaced artwork is an update, once", arguments: SyncProfiles.withAlbumCovers)
    func replaced(profile: DeviceProfile) async throws {
        let sync = try await makeSync(profile); defer { sync.cleanUp() }
        #expect(try sync.plan(covers: true, music: FakeArtwork(images: ["A": Self.red])).0.isEmpty)
        let before = try coverData(sync)
        let music = FakeArtwork(images: ["A": Self.blue])
        let planned = try sync.plan(covers: true, music: music)
        #expect(planned.0.coverWrites.map(\.isUpdate) == [true] && planned.0.copies.isEmpty)
        let report = await sync.run(planned, artwork: music.images)
        #expect(report.succeeded && report.coversUpdated == 1)
        #expect(try coverData(sync) != before)
        #expect(try sync.plan(covers: true, music: music).0.isEmpty)
    }

    @Test("Deleted artwork: the cover goes, and the card is up to date", arguments: SyncProfiles.withAlbumCovers)
    func deleted(profile: DeviceProfile) async throws {
        let sync = try await makeSync(profile); defer { sync.cleanUp() }
        let planned = try sync.plan(covers: true, music: FakeArtwork(images: [:]))
        #expect(planned.0.coverRemovals == [sync.cover("One")] && planned.0.coverWrites.isEmpty)
        #expect(await sync.run(planned, artwork: [:]).coversRemoved == 1)
        #expect(!sync.exists(sync.cover("One")))
        #expect(try sync.plan(covers: true, music: FakeArtwork(images: [:])).0.isEmpty)
    }

    @Test("Deleted artwork: another song's picture takes over, once")
    func takenOver() async throws {
        let sync = try await makeSync(alone: false); defer { sync.cleanUp() }
        let music = FakeArtwork(images: ["B": Self.blue])
        let planned = try sync.plan(covers: true, music: music)
        #expect(planned.0.coverWrites.map(\.trackID) == ["B"] && planned.0.coverRemovals.isEmpty)
        #expect(await sync.run(planned, artwork: music.images).coversUpdated == 1)
        #expect(try sync.plan(covers: true, music: music).0.isEmpty)
    }

    @Test("The cover stays, and nothing is planned, if Music can't answer or isn't there")
    func unknown() async throws {
        let sync = try await makeSync(alone: false); defer { sync.cleanUp() }
        #expect(try sync.plan(covers: true, music: ClosedLibrary()).0.isEmpty)
        #expect(try sync.plan(covers: true, music: nil).0.isEmpty)
    }

    @Test("The cover stays if Music gives no picture but the file has one, or can't be understood or read")
    func fileNotProven() async throws {
        let covered = FileArtworkTests.file("wav", [("id3 ", FileArtworkTests.coveredTag)])
        for wave in [covered, Data(repeating: 1, count: 500), nil] {
            let sync = try await makeSync(wave: wave); defer { sync.cleanUp() }
            if wave == nil { try FileManager.default.removeItem(at: sync.tracks[0].fileURL!) }
            #expect(try sync.plan(covers: true, music: FakeArtwork(images: [:])).0.isEmpty)
        }
    }

    @Test("The user's own picture in the cover's place stays", arguments: [true, false])
    func ownPicture(replaced: Bool) async throws {
        let sync = try await makeSync(); defer { sync.cleanUp() }
        let url = sync.url(sync.cover("One")), own = makeImage(width: 20, height: 20)
        try own.write(to: url)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_500_000_000)], ofItemAtPath: url.path)
        #expect(try sync.plan(covers: true, music: FakeArtwork(images: replaced ? ["A": Self.blue] : [:])).0.isEmpty)
        #expect(try coverData(sync) == own)
    }

    @Test("A record without a fingerprint: the cover is planned once more, but the same picture isn't written again")
    func oldRecord() async throws {
        let sync = try await makeSync(); defer { sync.cleanUp() }
        var manifest = try sync.record()
        let key = AlbumCovers.sourceKey(for: sync.tracks[0])
        manifest.albumCovers?[sync.cover("One")]?.sourceKey = key
        try manifest.save(to: sync.card.fileSystem)
        #expect(try sync.plan(covers: true, music: ClosedLibrary()).0.isEmpty)
        let music = FakeArtwork(images: ["A": Self.red])
        let planned = try sync.plan(covers: true, music: music)
        #expect(planned.0.coverWrites.map(\.isUpdate) == [true])
        #expect(await sync.run(planned, artwork: music.images).coversWritten == 0)
        #expect(try sync.record().albumCovers?[sync.cover("One")]?.sourceKey == "\(key)#\(AlbumCovers.fingerprint(of: Self.red))")
        #expect(try sync.plan(covers: true, music: music).0.isEmpty)
    }

    @Test("Verify Card writes a missing or damaged cover again under the same key, so the next sync has nothing to do")
    func repaired() async throws {
        let sync = try await makeSync(); defer { sync.cleanUp() }
        let path = sync.cover("One"), key = try sync.record().albumCovers?[path]?.sourceKey
        try FileManager.default.removeItem(at: sync.url(path))
        let manifest = try sync.record()
        var sources = VerifySources()
        sources.tracks = ["A": sync.tracks[0]]
        let result = CardVerifier.verify(manifest: manifest, sources: sources, fileSystem: sync.card.fileSystem)
        let repair = CardRepair(problems: result.problems, manifest: manifest, sources: sources, profile: sync.profile,
                                fileSizeLimit: nil, freeBytes: nil, sizeOnCard: { _ in nil },
                                artwork: FakeArtwork(images: ["A": Self.red]))
        #expect(repair.plan.coverWrites.map(\.sourceKey) == [key])
        #expect(await sync.run((repair.plan, manifest), artwork: ["A": Self.red]).succeeded)
        #expect(try sync.plan(covers: true, music: FakeArtwork(images: ["A": Self.red])).0.isEmpty)
    }

    // MARK: - Which songs are asked

    @Test("Only a WAV that a cover may come from is asked about, and its fingerprint is kept out of other songs' keys")
    func onlyWaves() {
        let types = ["mp3", "m4a", "aiff", "flac", "m4p"]
        let others = types.enumerated().map {
            artTrack($1, album: $1, fileURL: URL(filePath: "/tmp/none.\($1)"))
        }
        // In "mp3", a WAV after the song whose picture is the cover.
        let later = artTrack("later", album: "mp3", number: 2, fileURL: URL(filePath: "/tmp/later.wav"))
        let wave = artTrack("wave", album: "wave", fileURL: URL(filePath: "/tmp/none.WAV"))
        let music = AskedMusic(["wave": Self.red, "later": Self.red])
        let result = LostArtwork.correct(others + [later, wave], album: { $0.displayAlbum },
                                         coversOnCard: Set((others + [wave]).map { AlbumCovers.sourceKey(for: $0) }),
                                         artwork: music, fileCheck: { _ in Issue.record("A file was read"); return nil })
        #expect(music.asked == ["wave"] && result.uncertainAlbums.isEmpty)
        #expect(result.tracks.dropLast() == (others + [later])[...])
        #expect(result.tracks.last?.artworkFingerprint == AlbumCovers.fingerprint(of: Self.red))
    }

    // MARK: - Covers inside songs

    typealias Covers = EmbeddedCoverTests

    /// Song A, a WAV that's first in its album, and B, an M4A with A's red
    /// picture inside its copy.
    private func embedded(fingerprint: Bool = true) -> (tracks: [Track], manifest: SyncManifest, card: [CardFile], key: String) {
        let wave = Covers.song("A", ext: "wav"), song = Covers.song("B")
        let key = AlbumCovers.sourceKey(for: wave) + (fingerprint ? "#\(AlbumCovers.fingerprint(of: Self.red))" : "") + "@500"
        var (manifest, card) = Covers.onCard(wave)
        let (second, secondCard) = Covers.onCard(song, cover: key)
        manifest.entries["B"] = second.entries["B"]
        return ([wave, song], manifest, card + secondCard, key)
    }

    private func plan(_ state: (tracks: [Track], manifest: SyncManifest, card: [CardFile], key: String),
                      _ music: (any AlbumArtworkProviding)?, file: Bool? = false) -> SyncPlan {
        Covers.plan(state.tracks, manifest: state.manifest, card: state.card, music: music, fileArtwork: { _ in file })
    }

    @Test("Inside songs: unchanged plans nothing, replaced is a new cover, deleted takes it out or uses the next song's")
    func insideSongs() {
        let state = embedded()
        #expect(plan(state, FakeArtwork(images: ["A": Self.red])).isEmpty)
        let replaced = plan(state, FakeArtwork(images: ["A": Self.blue]))
        #expect(replaced.copies.map(\.track.id) == ["B"] && replaced.copies.first?.reason == EmbeddedCovers.added)
        #expect(replaced.copies.first?.cover == .add(EmbeddedCover(
            sourceTrackID: "A", key: "\(AlbumCovers.sourceKey(for: state.tracks[0]))#\(AlbumCovers.fingerprint(of: Self.blue))@500",
            maximumPixels: 500)))
        let next = plan(state, FakeArtwork(images: ["B": Self.blue]))
        #expect(next.copies.map { $0.cover?.addedKey } == [Covers.key(state.tracks[1])])
        let gone = plan(state, FakeArtwork(images: [:]))
        #expect(gone.copies.map(\.reason) == [EmbeddedCovers.removed])
    }

    @Test("Inside songs: the cover stays if Music can't answer or isn't there, or the WAV may have a picture")
    func insideSongsUncertain() {
        for fingerprint in [true, false] {
            let state = embedded(fingerprint: fingerprint)
            #expect(plan(state, ClosedLibrary()).isEmpty)
            #expect(plan(state, nil).isEmpty)
            for file in [true, nil] { #expect(plan(state, FakeArtwork(images: [:]), file: file).isEmpty) }
        }
    }

    @Test("Inside songs: a record without a fingerprint copies the song once more")
    func insideSongsOldRecord() {
        var state = embedded(fingerprint: false)
        let music = FakeArtwork(images: ["A": Self.red])
        let copies = plan(state, music).copies
        #expect(copies.map(\.track.id) == ["B"] && copies.first?.reason == EmbeddedCovers.added)
        state.manifest.entries["B"]?.embeddedCover = copies.first?.cover?.addedKey
        #expect(plan(state, music).isEmpty)
    }

    @Test("Inside songs: a cover from a WAV can be made again from its record")
    func recordedKey() {
        let state = embedded()
        #expect(EmbeddedCovers.recorded(on: state.manifest.entries["B"]!)
                == .add(EmbeddedCover(sourceTrackID: "A", key: state.key, maximumPixels: 500)))
    }

    @Test("A WAV converted on the way: a sync puts the replaced picture inside its copy, then takes it out")
    func convertedCopy() async throws {
        let card = try TestCard(profile: Covers.profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let url = mac.appending(path: "tone.wav"), data = Covers.wav()
        try data.write(to: url)
        var song = makeCopyableTrack(id: "A", title: "Tone", size: UInt64(data.count),
                                     modified: Date(timeIntervalSince1970: 5_000), fileURL: url)
        song.hasArtwork = true
        song.sampleRate = 44_100
        let conversion = MusicConversion(shrinkHighBitRate: true, shrinkBitrate: 128, shrinkFormat: .aac)
        let layout = CardLayout(profile: Covers.profile, conversion: conversion)
        func plan(_ images: [PersistentID: Data]) throws -> (SyncPlan, SyncManifest) {
            let manifest = try SyncManifest.load(from: card.fileSystem)
            return (SyncPlanner.plan(selection: resolved([song]), allSelectedIDs: ["A"], manifest: manifest,
                                     cardFiles: CardScanner.scan(folder: Covers.profile.musicFolderName, on: card.fileSystem),
                                     layout: layout, embeddedCovers: Covers.rules, artwork: FakeArtwork(images: images)), manifest)
        }
        func sync(_ images: [PersistentID: Data]) async throws -> Bool? {
            var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
            executor.artwork = FakeArtwork(images: images)
            let planned = try plan(images)
            #expect(planned.0.copies.count == 1)
            #expect(await executor.run(plan: planned.0, manifest: planned.1, options: SyncOptions()) { _ in }.succeeded)
            #expect(try plan(images).0.isEmpty)
            let path = try #require(try SyncManifest.load(from: card.fileSystem).entries["A"]?.path)
            return MP4Cover.hasArtwork(card.root.appending(path: path))
        }
        #expect(try await sync(["A": Self.red]) == true)
        #expect(try await sync(["A": Self.blue]) == true)
        #expect(try await sync([:]) == false)
    }
}
