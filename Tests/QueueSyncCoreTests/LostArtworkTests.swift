//
//  LostArtworkTests.swift
//  QueueSyncCoreTests
//
//  Artwork deleted in Music while Music still says the song has some
//  (#353): the cover goes, or another song's picture is used, but only if
//  Music gives no picture and the song's own file is known to have none.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// Music's library when it doesn't open.
struct ClosedLibrary: AlbumArtworkProviding {
    func artworkData(for trackID: PersistentID) -> Data? { nil }
    func artwork(for trackID: PersistentID) -> ArtworkAnswer { .unknown }
}

@Suite("Lost artwork")
struct LostArtworkTests {

    static let picture = makeImage(width: 64, height: 64)

    // MARK: - Folder covers

    /// Songs A and B in album "One" and C in "Two", all with artwork in
    /// Music, synced with covers. Then A's file and date change.
    private func makeSync(_ profile: DeviceProfile, file: Data? = nil) async throws -> InterruptibleSync {
        var sync = try InterruptibleSync(profile, albums: ["One", "One", "Two"])
        sync.tracks[1] = artTrack("B", album: "One", number: 2, fileURL: sync.tracks[1].fileURL!, size: sync.tracks[1].fileSize)
        #expect(await sync.run(try sync.plan(covers: true)).coversWritten == 2)
        try change(0, in: &sync, to: file ?? Data(repeating: 9, count: 2_000))
        return sync
    }

    /// The song's file gets other contents, as after an edit in Get Info.
    private func change(_ index: Int, in sync: inout InterruptibleSync, to data: Data) throws {
        let track = sync.tracks[index], url = try #require(track.fileURL)
        try data.write(to: url)
        sync.tracks[index] = makeCopyableTrack(id: track.id, title: track.title, album: track.displayAlbum,
                                               number: track.trackNumber, size: UInt64(data.count),
                                               modified: Date(timeIntervalSince1970: 1_800_000_000), fileURL: url)
        sync.tracks[index].hasArtwork = true
    }

    @Test("All artwork deleted, though Music says there is some: the cover goes, and the card is up to date",
          arguments: SyncProfiles.withAlbumCovers)
    func allGone(profile: DeviceProfile) async throws {
        var sync = try await makeSync(profile); defer { sync.cleanUp() }
        try change(1, in: &sync, to: Data(repeating: 8, count: 2_100))
        let music = FakeArtwork(images: ["C": Self.picture])
        let planned = try sync.plan(covers: true, music: music)
        #expect(planned.0.coverRemovals == [sync.cover("One")] && planned.0.coverWrites.isEmpty)
        let report = await sync.run(planned, artwork: music.images)
        #expect(report.succeeded && report.coversRemoved == 1)
        #expect(!sync.exists(sync.cover("One")) && sync.exists(sync.cover("Two")))
        #expect(try sync.plan(covers: true, music: music).0.isEmpty)
    }

    @Test("Only the first song's artwork deleted: the next song's picture is used, once")
    func firstGone() async throws {
        let sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        let music = FakeArtwork(images: ["B": Self.picture, "C": Self.picture])
        let planned = try sync.plan(covers: true, music: music)
        #expect(planned.0.coverWrites.map(\.trackID) == ["B"] && planned.0.coverRemovals.isEmpty)
        #expect(await sync.run(planned, artwork: music.images).succeeded)
        #expect(sync.exists(sync.cover("One")))
        #expect(try sync.plan(covers: true, music: music).0.isEmpty)
    }

    // MARK: - Verify Card (#386)

    /// What Verify Card finds on the card, and its plan to fix it.
    private func repair(_ sync: InterruptibleSync, music: (any AlbumArtworkProviding)?) throws
        -> (found: VerifyResult, repair: CardRepair, manifest: SyncManifest) {
        let manifest = try sync.record()
        var sources = VerifySources()
        sources.tracks = Dictionary(uniqueKeysWithValues: sync.tracks.map { ($0.id, $0) })
        let found = CardVerifier.verify(manifest: manifest, sources: sources, fileSystem: sync.card.fileSystem)
        return (found, CardRepair(problems: found.problems, manifest: manifest, sources: sources, profile: sync.profile,
                                  fileSizeLimit: nil, freeBytes: nil, sizeOnCard: sync.card.fileSystem.fileSize(at:),
                                  artwork: music), manifest)
    }

    /// Deletes the cover, or changes a byte in it but not its date.
    private func spoil(_ path: CardPath, in sync: InterruptibleSync, missing: Bool) throws {
        let url = sync.url(path)
        guard !missing else { return try FileManager.default.removeItem(at: url) }
        let date = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date)
        var data = try Data(contentsOf: url)
        data[data.count / 2] ^= 0xFF
        try data.write(to: url)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }

    @Test("Verify Card fixes a cover with the next song's picture, as a sync does, and the next sync has nothing to do",
          arguments: [true, false])
    func repairedFromNextSong(missing: Bool) async throws {
        let sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        let music = AskedMusic(["B": Self.picture, "C": Self.picture])
        #expect(await sync.run(try sync.plan(covers: true, music: music), artwork: music.images).succeeded)
        let cover = sync.cover("One"), good = try Data(contentsOf: sync.url(cover))
        try spoil(cover, in: sync, missing: missing)

        // Going by Music's flag alone picks A, which has no picture anymore.
        #expect(try repair(sync, music: nil).repair.plan.coverWrites.map(\.trackID) == ["A"])
        let asked = AskedMusic(music.images)
        let (found, repair, manifest) = try repair(sync, music: asked)
        #expect(found.problems.map(\.path) == [cover])
        #expect(repair.plan.coverWrites.map(\.trackID) == ["B"] && repair.fixable == [.cover(cover)])
        #expect(asked.asked == ["A", "B"]) // Not C: its album's cover is fine.
        #expect(await sync.run((repair.plan, manifest), artwork: music.images).succeeded)
        #expect(try Data(contentsOf: sync.url(cover)) == good)
        #expect(try self.repair(sync, music: music).found.problems.isEmpty)
        #expect(try sync.plan(covers: true, music: music).0.isEmpty)
    }

    @Test("Verify Card says there's no artwork if every song lost it, and asks nothing if the covers are fine")
    func nothingToRepairWith() async throws {
        var sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        try change(1, in: &sync, to: Data(repeating: 8, count: 2_100))
        let fine = AskedMusic([:])
        #expect(try repair(sync, music: fine).found.problems.isEmpty && fine.asked.isEmpty)
        let cover = sync.cover("One")
        try spoil(cover, in: sync, missing: false)
        let none = try repair(sync, music: FakeArtwork(images: ["C": Self.picture])).repair
        #expect(none.plan.coverWrites.isEmpty && none.fixable.isEmpty && none.reasons == [.cover(cover): CardRepair.noArtwork])
        // Music can't answer: it goes by the flag, as before.
        #expect(try repair(sync, music: ClosedLibrary()).repair.plan.coverWrites.map(\.trackID) == ["A"])
    }

    @Test("The cover stays if the library doesn't open, at Ready to Sync or during the sync")
    func libraryClosed() async throws {
        var sync = try await makeSync(.q2Pod); defer { sync.cleanUp() }
        try change(1, in: &sync, to: Data(repeating: 8, count: 2_100))
        #expect(try sync.plan(covers: true, music: ClosedLibrary()).0.coverRemovals.isEmpty)
        let planned = try sync.plan(covers: true, music: FakeArtwork(images: ["C": Self.picture]))
        #expect(planned.0.coverRemovals == [sync.cover("One")])
        var executor = SyncExecutor(fileSystem: sync.card.fileSystem, deviceName: "Test", logsDirectory: sync.logs)
        executor.artwork = ClosedLibrary()
        let report = await executor.run(plan: planned.0, manifest: planned.1, options: SyncOptions()) { _ in }
        #expect(report.succeeded && report.coversRemoved == 0)
        #expect(sync.exists(sync.cover("One")))
    }

    @Test("The cover stays if a song's file has a picture, can't be understood or can't be read", arguments: [true, false])
    func fileNotProven(musicSaysYes: Bool) async throws {
        let covered = ID3CoverTests.file(version: 3, [ID3CoverTests.frame("APIC", ID3CoverTests.jpeg, version: 3)])
        let flagged = ID3CoverTests.file(version: 3, [], flags: 0x80)
        for file in [covered, flagged, nil] {
            var sync = try await makeSync(.q2Pod, file: file); defer { sync.cleanUp() }
            try change(1, in: &sync, to: Data(repeating: 8, count: 2_100))
            if file == nil { try FileManager.default.removeItem(at: sync.tracks[0].fileURL!) }
            if !musicSaysYes { for index in [0, 1] { sync.tracks[index].hasArtwork = false } }
            let plan = try sync.plan(covers: true, music: FakeArtwork(images: ["C": Self.picture])).0
            #expect(plan.coverRemovals.isEmpty)
        }
    }

    @Test("A cover already made from a song's picture: neither its file nor Music is asked")
    func nothingAsked() throws {
        let track = artTrack("A")
        let result = LostArtwork.correct([track], album: { _ in "One" }, coversOnCard: [AlbumCovers.sourceKey(for: track)],
                                         artwork: FakeArtwork(images: [:]),
                                         fileCheck: { _ in Issue.record("The file was read"); return false })
        #expect(result.tracks.first?.hasArtwork == true && result.uncertainAlbums.isEmpty)
    }

    // MARK: - Covers inside songs

    typealias Covers = EmbeddedCoverTests

    /// Songs A and B of one album on the card, with A's old picture inside.
    /// A has changed since, so its copy is made again anyway.
    private func embedded(aHasArt: Bool = true, bHasArt: Bool = true)
        -> (tracks: [Track], manifest: SyncManifest, card: [CardFile], oldKey: String) {
        let old = Covers.song("A"), key = Covers.key(old)
        let new = Covers.song("A", art: aHasArt, modified: Date(timeIntervalSince1970: 9_000))
        let other = Covers.song("B", art: bHasArt)
        var (manifest, card) = Covers.onCard(old, cover: key)
        let (second, secondCard) = Covers.onCard(other, cover: key)
        manifest.entries["B"] = second.entries["B"]
        return ([new, other], manifest, card + secondCard, key)
    }

    @Test("Inside songs: all artwork gone takes the covers out; only the first song's gone uses the next one's")
    func insideSongs() {
        let state = embedded()
        let gone = Covers.plan(state.tracks, manifest: state.manifest, card: state.card, music: FakeArtwork(images: [:]))
        #expect(gone.copies.count == 2 && gone.copies.allSatisfy { $0.cover == nil })
        let next = Covers.plan(state.tracks, manifest: state.manifest, card: state.card,
                               music: FakeArtwork(images: ["B": Self.picture]))
        #expect(next.copies.count == 2 && next.copies.allSatisfy { $0.cover?.addedKey == Covers.key(state.tracks[1]) })
    }

    @Test("Inside songs: if it isn't certain, a song that didn't change keeps its copy and cover")
    func insideSongsUncertain() {
        let state = embedded()
        let closed = Covers.plan(state.tracks, manifest: state.manifest, card: state.card, music: ClosedLibrary())
        #expect(closed.copies.map(\.track.id) == ["A"] && closed.copies.first?.cover?.addedKey == state.oldKey)
        let unreadable = Covers.plan(state.tracks, manifest: state.manifest, card: state.card,
                                     music: FakeArtwork(images: [:]), fileArtwork: { _ in nil })
        #expect(unreadable.copies.map(\.track.id) == ["A"])
        // Music says no for both, but B's own file can't be read.
        let no = embedded(aHasArt: false, bHasArt: false)
        let half = Covers.plan(no.tracks, manifest: no.manifest, card: no.card, music: FakeArtwork(images: [:]),
                               fileArtwork: { $0.id == "B" ? nil : false })
        #expect(half.copies.map(\.track.id) == ["A"])
    }
}

@Suite("Pictures in song files")
struct FileArtworkTests {

    static let tag = tagOnly([])
    static let coveredTag = tagOnly([ID3CoverTests.frame("APIC", ID3CoverTests.jpeg, version: 3)])

    static func tagOnly(_ frames: [Data]) -> Data {
        ID3Cover.makeTag(version: 3, frames: (frames + [ID3CoverTests.frame("TIT2", ID3CoverTests.text("Tone"), version: 3)])
            .reduce(Data(), +), padding: 0)!
    }

    static func number(_ value: Int, big: Bool) -> Data {
        let bytes = withUnsafeBytes(of: UInt32(value).bigEndian) { Data($0) }
        return big ? bytes : Data(bytes.reversed())
    }

    /// A WAV or AIFF with an odd-sized chunk, audio, then `chunks`.
    static func file(_ type: String, _ chunks: [(String, Data)], endPadding: Bool = true) -> Data {
        let big = type != "wav"
        var body = Data((big ? "AIFF" : "WAVE").utf8)
        let all = [("note", Data([1, 2, 3])), (big ? "SSND" : "data", Data(repeating: 5, count: 400))] + chunks
        for (index, chunk) in all.enumerated() {
            body += Data(chunk.0.utf8) + number(chunk.1.count, big: big) + chunk.1
            if chunk.1.count % 2 == 1, endPadding || index < all.count - 1 { body.append(0) }
        }
        return Data((big ? "FORM" : "RIFF").utf8) + number(body.count, big: big) + body
    }

    @Test("WAV and AIFF: a picture in the ID3 chunk is found under both names; without one, the answer is no",
          arguments: ["wav", "aiff"], ["id3 ", "ID3 "])
    func chunkNames(type: String, name: String) {
        #expect(FileArtwork.isIn(Self.file(type, [(name, Self.coveredTag)]), fileExtension: type) == true)
        #expect(FileArtwork.isIn(Self.file(type, [(name, Self.tag)]), fileExtension: type) == false)
        #expect(FileArtwork.isIn(Self.file(type, []), fileExtension: type.uppercased()) == false)
    }

    @Test("WAV and AIFF: odd-sized chunks, with and without the last zero byte", arguments: ["wav", "aiff"])
    func oddSizes(type: String) {
        for extra in 0...1 {
            for endPadding in [true, false] {
                let more = ID3CoverTests.frame("TALB", Data(repeating: 65, count: 10 + extra), version: 3)
                let plain = Self.file(type, [("id3 ", Self.tagOnly([more]))], endPadding: endPadding)
                #expect(FileArtwork.isIn(plain, fileExtension: type) == false)
                let covered = Self.file(type, [("id3 ", Self.coveredTag + Data(count: extra))], endPadding: endPadding)
                #expect(FileArtwork.isIn(covered, fileExtension: type) == true)
            }
        }
    }

    @Test("WAV and AIFF: a file cut off anywhere is uncertain", arguments: ["wav", "aiff"])
    func cutOff(type: String) {
        let whole = Self.file(type, [("id3 ", Self.tag)])
        for length in 0..<whole.count - 1 {
            #expect(FileArtwork.isIn(whole.prefix(length), fileExtension: type) == nil, "\(length) bytes")
        }
    }

    @Test("WAV and AIFF: a tag that isn't understood, bytes left over or another kind of file are uncertain",
          arguments: ["wav", "aiff"])
    func notUnderstood(type: String) {
        var flagged = Self.coveredTag
        flagged[5] = 0x80
        for tag in [flagged, Data("nonsense, no tag".utf8), Data()] {
            #expect(FileArtwork.isIn(Self.file(type, [("id3 ", tag)]), fileExtension: type) == nil)
        }
        #expect(FileArtwork.isIn(Self.file(type, []) + Data(count: 40), fileExtension: type) == nil)
        #expect(FileArtwork.isIn(Self.file(type, []), fileExtension: type == "wav" ? "aiff" : "wav") == nil)
        #expect(FileArtwork.isIn(Data(repeating: 1, count: 500), fileExtension: type) == nil)
    }

    @Test("Other types: MP3 and MPEG-4 answer both ways; damaged, missing or unknown files are uncertain")
    func otherTypes() throws {
        #expect(FileArtwork.isIn(ID3CoverTests.audio, fileExtension: "mp3") == false)
        #expect(FileArtwork.isIn(Self.coveredTag + ID3CoverTests.audio, fileExtension: "mp3") == true)
        #expect(FileArtwork.isIn(Data(), fileExtension: "mp3") == nil)
        #expect(FileArtwork.isIn(ID3CoverTests.audio, fileExtension: "xyz") == nil)
        #expect(FileArtwork.isIn(URL(filePath: "/tmp/none-353.mp3")) == nil)
        let m4a = try #require(Bundle.module.url(forResource: "aac", withExtension: "m4a", subdirectory: "Fixtures")
                               ?? Bundle.module.url(forResource: "aac", withExtension: "m4a"))
        let data = try Data(contentsOf: m4a)
        #expect(FileArtwork.isIn(m4a) == false)
        let covered = Covers.assemble(try #require(MP4Cover.pieces(for: data, jpeg: ID3CoverTests.jpeg)), from: data)
        #expect(FileArtwork.isIn(covered, fileExtension: "m4p") == true)
        // A box in the picture's list that doesn't add up.
        let list = try #require(covered.range(of: Data("covr".utf8)))
        var damaged = covered
        damaged.replaceSubrange(list.lowerBound - 4..<list.lowerBound, with: Data([0x7F, 0xFF, 0xFF, 0xFF]))
        #expect(FileArtwork.isIn(damaged, fileExtension: "m4a") == nil)
    }

    typealias Covers = EmbeddedCoverTests
}
