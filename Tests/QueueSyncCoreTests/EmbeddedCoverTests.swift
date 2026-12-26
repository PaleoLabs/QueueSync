//
//  EmbeddedCoverTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Embedded covers (#111, docs/PLAYERS.md §5.1.1): the MPEG-4 cover writer
//  (`MP4Cover`) on real and hand-made files, the planner's choices
//  (`EmbeddedCovers`), and a sync that adds a cover to a card copy.
//
//  SAFETY
//  Every file is in a temp folder; the "card" is a `TestCard`.
//

import AVFoundation
import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Embedded covers")
struct EmbeddedCoverTests {

    // MARK: - Test files

    /// A second of 16-bit stereo 44.1 kHz WAV (a quiet tone).
    static func wav() -> Data {
        let frames = 44_100
        var pcm = Data(capacity: frames * 4)
        for i in 0..<frames {
            let sample = Int16(sin(Double(i) * 2 * .pi * 440 / 44_100) * 3_000)
            let bytes = [UInt8(truncatingIfNeeded: sample), UInt8(truncatingIfNeeded: sample >> 8)]
            pcm.append(contentsOf: bytes + bytes)
        }
        func le32(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)] }
        var out = Data("RIFF".utf8) + le32(36 + pcm.count) + Data("WAVEfmt ".utf8)
        out += le32(16) + [1, 0, 2, 0] + le32(44_100) + le32(44_100 * 4) + [4, 0, 16, 0]
        out += Data("data".utf8) + le32(pcm.count)
        return out + pcm
    }

    /// A real AAC `.m4a` made by `AudioConverter`, without artwork.
    static func realM4A(in folder: URL) async throws -> URL {
        let source = folder.appending(path: "tone.wav")
        try wav().write(to: source)
        let m4a = folder.appending(path: "tone.m4a")
        try await AudioConverter.convert(source, to: m4a, target: .aac(128),
                                         tags: ConversionTags(makeCopyableTrack(id: "1", title: "Tone")))
        return m4a
    }

    static func box(_ type: String, _ content: Data) -> Data { MP4Cover.box(type, content) }

    /// A hand-made file: `ftyp`, then `moov` (one track whose `stco` points
    /// into `mdat`), then `mdat`; or `mdat` before `moov` with `moovFirst` off.
    /// `udta` is put in `moov` as given.
    static func handMade(moovFirst: Bool = true, udta: Data? = nil, audio: Data = Data(repeating: 0xAB, count: 64))
        -> (file: Data, audioOffset: UInt32) {
        let ftyp = box("ftyp", Data("M4A \0\0\0\0M4A mp42isom".utf8))
        func moov(offset: UInt32) -> Data {
            var stco = Data([0, 0, 0, 0, 0, 0, 0, 1])
            stco.append(contentsOf: [UInt8(offset >> 24), UInt8(offset >> 16 & 0xFF), UInt8(offset >> 8 & 0xFF), UInt8(offset & 0xFF)])
            let stbl = box("stbl", box("stco", stco))
            let trak = box("trak", box("mdia", box("minf", stbl)))
            return box("moov", box("mvhd", Data(count: 100)) + trak + (udta ?? Data()))
        }
        let mdat = box("mdat", audio)
        if moovFirst {
            let size = moov(offset: 0).count
            let offset = UInt32(ftyp.count + size + 8)
            return (ftyp + moov(offset: offset) + mdat, offset)
        }
        let offset = UInt32(ftyp.count + 8)
        return (ftyp + mdat + moov(offset: offset), offset)
    }

    /// Writes pieces of `source` to `Data`.
    static func assemble(_ pieces: [CopyPiece], from source: Data) -> Data {
        var out = Data()
        for piece in pieces {
            switch piece {
            case .bytes(let data): out.append(data)
            case .source(let offset, let length):
                out.append(source.read(offset: offset, count: Int(length))!)
            }
        }
        return out
    }

    /// The first `stco` entry in a file.
    static func firstChunkOffset(_ file: Data) throws -> UInt32 {
        let moov = try MP4Cover.readMoov(file).data
        let trak = try #require(MP4Cover.child("trak", in: moov, from: 8, to: moov.count))
        let mdia = try #require(MP4Cover.child("mdia", in: moov, from: trak.contentStart, to: trak.end))
        let minf = try #require(MP4Cover.child("minf", in: moov, from: mdia.contentStart, to: mdia.end))
        let stbl = try #require(MP4Cover.child("stbl", in: moov, from: minf.contentStart, to: minf.end))
        let stco = try #require(MP4Cover.child("stco", in: moov, from: stbl.contentStart, to: stbl.end))
        return MP4Cover.readUInt32(moov, stco.offset + 16)
    }

    static let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0]) + Data(repeating: 1, count: 100) + Data([0xFF, 0xD9])

    // MARK: - MP4Cover on hand-made files

    @Test("moov before the audio: the cover goes in and the chunk offsets move with the audio")
    func moovFirst() throws {
        let (file, offset) = Self.handMade()
        #expect(MP4Cover.hasArtwork(in: file) == false)
        let pieces = try #require(MP4Cover.pieces(for: file, jpeg: Self.jpeg))
        let out = Self.assemble(pieces, from: file)
        #expect(MP4Cover.hasArtwork(in: out) == true)
        let moved = try Self.firstChunkOffset(out)
        #expect(moved == offset + UInt32(out.count - file.count))
        // The audio is where the offset says, byte for byte.
        #expect(out.read(offset: UInt64(moved), count: 64) == Data(repeating: 0xAB, count: 64))
        #expect(out.suffix(64) == Data(repeating: 0xAB, count: 64))
    }

    @Test("moov after the audio: offsets stay, the audio is untouched")
    func moovLast() throws {
        let (file, offset) = Self.handMade(moovFirst: false)
        let out = Self.assemble(try #require(MP4Cover.pieces(for: file, jpeg: Self.jpeg)), from: file)
        #expect(MP4Cover.hasArtwork(in: out) == true)
        #expect(try Self.firstChunkOffset(out) == offset)
        #expect(out.prefix(Int(offset) + 64) == file.prefix(Int(offset) + 64))
    }

    @Test("An existing udta › meta › ilst keeps its tags and gains the cover")
    func existingIlst() throws {
        var hdlr = Data(count: 8); hdlr.append(contentsOf: Array("mdirappl".utf8)); hdlr.append(Data(count: 9))
        // The title box: its type is ©nam, with © as the single byte 0xA9.
        let data = Self.box("data", Data([0, 0, 0, 1, 0, 0, 0, 0]) + Data("Tone".utf8))
        var title = Self.box("xnam", data)
        title[4] = 0xA9
        let meta = Self.box("meta", Data(count: 4) + Self.box("hdlr", hdlr) + Self.box("ilst", title))
        let (file, _) = Self.handMade(udta: Self.box("udta", meta))
        let out = Self.assemble(try #require(MP4Cover.pieces(for: file, jpeg: Self.jpeg)), from: file)
        #expect(MP4Cover.hasArtwork(in: out) == true)
        #expect(out.range(of: Data("Tone".utf8)) != nil)
        #expect(out.range(of: Self.jpeg) != nil)
        // Every size still adds up: the file parses to its end.
        #expect((try? MP4Cover.readMoov(out)) != nil)
    }

    @Test("A file with a cover of its own is never changed")
    func ownCover() throws {
        let meta = MP4Cover.metaBox(Data([0xFF, 0xD8, 0xFF, 0xD9]))
        let (file, _) = Self.handMade(udta: Self.box("udta", meta))
        #expect(MP4Cover.hasArtwork(in: file) == true)
        #expect(MP4Cover.pieces(for: file, jpeg: Self.jpeg) == nil)
    }

    @Test("Fragmented and unreadable files are left as they are")
    func refused() {
        let ftyp = Self.box("ftyp", Data("M4A \0\0\0\0".utf8))
        let fragmented = ftyp + Self.box("moov", Self.box("mvex", Data(count: 8))) + Self.box("mdat", Data(count: 8))
        #expect(MP4Cover.pieces(for: fragmented, jpeg: Self.jpeg) == nil)
        #expect(MP4Cover.pieces(for: Data("not an mp4 file at all".utf8), jpeg: Self.jpeg) == nil)
        #expect(MP4Cover.hasArtwork(in: Data(count: 3)) == nil)
        let truncated = Self.handMade().file.dropLast(10)
        #expect(MP4Cover.pieces(for: Data(truncated), jpeg: Self.jpeg) == nil)
    }

    // MARK: - MP4Cover on a real file

    @Test("A real AAC file gets a cover AVFoundation reads, and still plays its full length")
    func realFile() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let m4a = try await Self.realM4A(in: folder)
        #expect(MP4Cover.hasArtwork(m4a) == false)
        #expect(AudioFormatReader().hasArtwork(m4a, modified: nil) == false)
        let cover = try #require(CoverImage.makeJPEG(from: makeImage(width: 400, height: 400), maxPixels: 300))
        let pieces = try #require(MP4Cover.pieces(for: m4a, jpeg: cover))
        let out = Self.assemble(pieces, from: try Data(contentsOf: m4a))
        let copy = folder.appending(path: "copy.m4a")
        try out.write(to: copy)

        #expect(MP4Cover.hasArtwork(copy) == true)
        let asset = AVURLAsset(url: copy)
        let art = AVMetadataItem.metadataItems(from: try await asset.load(.metadata),
                                               filteredByIdentifier: .commonIdentifierArtwork)
        #expect(try await art.first?.load(.dataValue) == cover)
        let before = try await AVURLAsset(url: m4a).load(.duration).seconds
        let after = try await asset.load(.duration).seconds
        #expect(abs(before - after) < 0.001)
        #expect(AudioFormatReader().mpeg4Format(of: copy, modified: nil) == .aac)
    }

    @Test("A conversion adds the cover only when the source has none")
    func conversionCover() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let wav = folder.appending(path: "tone.wav")
        try Self.wav().write(to: wav)
        let out = folder.appending(path: "out.m4a")
        try await AudioConverter.convert(wav, to: out, target: .aac(128),
                                         tags: ConversionTags(makeCopyableTrack(id: "1", title: "Tone")),
                                         cover: Self.jpeg)
        #expect(MP4Cover.hasArtwork(out) == true)
    }

    // MARK: - Planning

    static let profile = AudioFormatTests.profile(AudioFormat.all)
    static let rules = EmbeddedCoverRules(maximumPixels: 500, fileHasArtwork: { _ in false })

    static func song(_ id: String = "A", ext: String = "m4a", art: Bool = true, modified: Date = Date(timeIntervalSince1970: 1_000))
        -> Track {
        var track = makeCopyableTrack(id: id, title: "Song \(id)", modified: modified,
                                      fileURL: URL(filePath: "/tmp/none-\(id).\(ext)"))
        track.hasArtwork = art
        return track
    }

    static func plan(_ tracks: [Track], manifest: SyncManifest = SyncManifest(), card: [CardFile] = [],
                     rules: EmbeddedCoverRules? = rules, music: (any AlbumArtworkProviding)? = nil,
                     fileArtwork: LostArtwork.FileCheck = { _ in false }) -> SyncPlan {
        SyncPlanner.plan(selection: resolved(tracks), allSelectedIDs: Set(tracks.map(\.id)), manifest: manifest,
                         cardFiles: Dictionary(card.map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { a, _ in a }),
                         layout: CardLayout(profile: profile), embeddedCovers: rules,
                         artwork: music, fileArtwork: fileArtwork)
    }

    /// A manifest with `track` on the card at its preferred path.
    static func onCard(_ track: Track, cover: String? = nil, leftOut: Bool? = nil) -> (SyncManifest, [CardFile]) {
        let path = CardLayout(profile: profile).preferredPath(for: track)
        var entry = makeEntry(path, modified: track.modifiedDate)
        entry.embeddedCover = cover
        entry.coverLeftOut = leftOut
        var manifest = SyncManifest()
        manifest.entries[track.id] = entry
        return (manifest, [CardFile(path: path, size: entry.cardSize)])
    }

    static func key(_ track: Track) -> String { "\(AlbumCovers.sourceKey(for: track))@500" }

    @Test("Only an embedded-only player with covers on gets rules")
    func rulesMake() {
        var covers = AlbumCoverFeature(fileName: "cover.jpg", maximumPixels: 480, folderArtworkNames: [])
        #expect(EmbeddedCoverRules.make(covers, on: true) == nil)
        covers.style = .both
        #expect(EmbeddedCoverRules.make(covers, on: true) == nil)
        covers.style = .embedded
        #expect(EmbeddedCoverRules.make(covers, on: false) == nil)
        #expect(EmbeddedCoverRules.make(nil, on: true) == nil)
        #expect(EmbeddedCoverRules.make(covers, on: true)?.maximumPixels == 480)
    }

    @Test("A new M4A song without artwork gets the album's cover; its size counts")
    func newSong() {
        let song = Self.song()
        let plan = Self.plan([song])
        let copy = plan.copies.first
        #expect(copy?.cover == .add(EmbeddedCover(sourceTrackID: "A", key: Self.key(song), maximumPixels: 500)))
        #expect(copy?.bytes == song.fileSize + EmbeddedCovers.estimatedBytes(maximumPixels: 500))
        #expect(plan.artworkTrackIDs == ["A"])
    }

    @Test("The album's first song with artwork gives every song's cover")
    func albumSource() {
        let first = makeCopyableTrack(id: "A", title: "One", number: 1, fileURL: URL(filePath: "/tmp/a.m4a"))
        var second = makeCopyableTrack(id: "B", title: "Two", number: 2, fileURL: URL(filePath: "/tmp/b.m4a"))
        second.hasArtwork = true
        let plan = Self.plan([first, second])
        #expect(plan.copies.allSatisfy {
            if case .add(let cover) = $0.cover { return cover.sourceTrackID == "B" }
            return false
        })
        // No song with artwork: nothing to embed.
        let none = Self.plan([Self.song("C", art: false)])
        #expect(none.copies.first?.cover == nil)
    }

    @Test("Songs with artwork of their own are left as they are; MP3s get covers, WAVs don't")
    func leftOut() {
        let own = EmbeddedCoverRules(maximumPixels: 500, fileHasArtwork: { _ in true })
        #expect(Self.plan([Self.song()], rules: own).copies.first?.cover == .leaveOut)
        #expect(Self.plan([Self.song(ext: "mp3")]).copies.first?.cover?.addedKey != nil)
        #expect(Self.plan([Self.song(ext: "wav")]).copies.first?.cover == nil)
    }

    @Test("Turning covers on updates copies without one: New cover")
    func turnedOn() {
        let song = Self.song()
        let (manifest, card) = Self.onCard(song)
        let plan = Self.plan([song], manifest: manifest, card: card)
        #expect(plan.copies.first?.reason == EmbeddedCovers.added)
        #expect(plan.copies.first?.kind == .update)
        // Not adopted as is either, when new.
        let fresh = Self.plan([song], card: card)
        #expect(fresh.adoptions.isEmpty && fresh.copies.count == 1)
    }

    @Test("Turning covers off takes the added cover away: Cover removed")
    func turnedOff() {
        let song = Self.song()
        let (manifest, card) = Self.onCard(song, cover: Self.key(song))
        let plan = Self.plan([song], manifest: manifest, card: card, rules: nil)
        #expect(plan.copies.first?.reason == EmbeddedCovers.removed)
        #expect(plan.copies.first?.cover == nil)
    }

    @Test("An up-to-date cover needs nothing, and the file isn't read again")
    func upToDate() {
        let song = Self.song()
        let reads = Counter()
        let rules = EmbeddedCoverRules(maximumPixels: 500, fileHasArtwork: { _ in reads.add(); return false })
        let (manifest, card) = Self.onCard(song, cover: Self.key(song))
        let plan = Self.plan([song], manifest: manifest, card: card, rules: rules)
        #expect(plan.isEmpty && plan.unchangedCount == 1)
        let (leftOut, card2) = Self.onCard(song, leftOut: true)
        #expect(Self.plan([song], manifest: leftOut, card: card2, rules: rules).isEmpty)
        #expect(reads.value == 0)
    }

    @Test("New artwork in Apple Music, or a new size, updates the cover")
    func artworkChanged() {
        let song = Self.song()
        let (manifest, card) = Self.onCard(song, cover: "A@1@500")
        #expect(Self.plan([song], manifest: manifest, card: card).copies.first?.reason == EmbeddedCovers.added)
        let (sized, card2) = Self.onCard(song, cover: "\(AlbumCovers.sourceKey(for: song))@300")
        #expect(Self.plan([song], manifest: sized, card: card2).copies.first?.reason == EmbeddedCovers.added)
    }

    @Test("A song on the card found to have its own artwork is recorded, not copied")
    func recordsLeftOut() {
        let song = Self.song()
        let own = EmbeddedCoverRules(maximumPixels: 500, fileHasArtwork: { _ in true })
        let (manifest, card) = Self.onCard(song)
        let plan = Self.plan([song], manifest: manifest, card: card, rules: own)
        #expect(plan.copies.isEmpty && plan.coverLeftOut == ["A"])
    }

    // MARK: - Sync

    @Test("A sync adds the cover to the card copy and records it; the Mac file is unchanged")
    func syncAddsCover() async throws {
        let card = try TestCard(profile: Self.profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let m4a = try await Self.realM4A(in: mac)
        let original = try Data(contentsOf: m4a)
        var song = makeCopyableTrack(id: "A", title: "Tone", size: UInt64(original.count),
                                     modified: Date(timeIntervalSince1970: 5_000), fileURL: m4a)
        song.hasArtwork = true
        let layout = CardLayout(profile: Self.profile)
        let rules = EmbeddedCoverRules(maximumPixels: 300, fileHasArtwork: EmbeddedCovers.fileHasArtwork)

        var manifest = try SyncManifest.load(from: card.fileSystem)
        let plan = SyncPlanner.plan(selection: resolved([song]), allSelectedIDs: ["A"], manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: Self.profile.musicFolderName, on: card.fileSystem),
                                    layout: layout, embeddedCovers: rules)
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        executor.artwork = FakeArtwork(images: ["A": makeImage(width: 600, height: 600)])
        let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.succeeded && report.added == 1)

        let path = layout.preferredPath(for: song)
        let copy = card.root.appending(path: path)
        #expect(MP4Cover.hasArtwork(copy) == true)
        #expect(try Data(contentsOf: m4a) == original)
        manifest = try SyncManifest.load(from: card.fileSystem)
        #expect(manifest.entries["A"]?.embeddedCover == "\(AlbumCovers.sourceKey(for: song))@300")
        #expect(manifest.entries["A"]?.cardSize ?? 0 > UInt64(original.count))

        // A repeat sync has nothing to do.
        let again = SyncPlanner.plan(selection: resolved([song]), allSelectedIDs: ["A"], manifest: manifest,
                                     cardFiles: CardScanner.scan(folder: Self.profile.musicFolderName, on: card.fileSystem),
                                     layout: layout, embeddedCovers: rules)
        #expect(again.isEmpty)
    }

    /// Syncs one song again and again to the same card, each time with a
    /// picture that reads or not.
    struct RepeatedSync {
        let card: TestCard
        let logs: URL
        var song: Track

        /// One sync; returns how many songs it copied and the song's entry.
        func run(pictureReads: Bool) async throws -> (copies: Int, entry: SyncManifest.Entry) {
            let layout = CardLayout(profile: EmbeddedCoverTests.profile)
            let manifest = try SyncManifest.load(from: card.fileSystem)
            let plan = SyncPlanner.plan(
                selection: resolved([song]), allSelectedIDs: [song.id], manifest: manifest,
                cardFiles: CardScanner.scan(folder: EmbeddedCoverTests.profile.musicFolderName, on: card.fileSystem),
                layout: layout,
                embeddedCovers: EmbeddedCoverRules(maximumPixels: 300, fileHasArtwork: EmbeddedCovers.fileHasArtwork))
            var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
            executor.artwork = FakeArtwork(images: pictureReads ? [song.id: makeImage(width: 600, height: 600)] : [:])
            let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
            #expect(report.succeeded)
            let entry = try #require(try SyncManifest.load(from: card.fileSystem).entries[song.id])
            let copy = card.root.appending(path: entry.path)
            #expect(MP4Cover.hasArtwork(copy) == (entry.embeddedCover != nil))
            return (plan.copies.count, entry)
        }
    }

    @Test("A picture that can't be read is tried again at the next sync, and given up after three")
    func unreadablePicture() async throws {
        let card = try TestCard(profile: Self.profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let m4a = try await Self.realM4A(in: mac)
        var song = makeCopyableTrack(id: "A", title: "Tone", size: UInt64(try Data(contentsOf: m4a).count),
                                     modified: Date(timeIntervalSince1970: 5_000), fileURL: m4a)
        song.hasArtwork = true
        var sync = RepeatedSync(card: card, logs: logs, song: song)

        // Unreadable once, then readable: the cover arrives.
        var result = try await sync.run(pictureReads: false)
        #expect(result.copies == 1 && result.entry.coverPictureTries == 1 && result.entry.coverLeftOut == nil)
        result = try await sync.run(pictureReads: true)
        #expect(result.copies == 1 && result.entry.embeddedCover != nil && result.entry.coverPictureTries == nil)
        #expect(try await sync.run(pictureReads: true).copies == 0)

        // The Mac file changes, and its picture never reads: three syncs, then nothing to do.
        sync.song.modifiedDate = Date(timeIntervalSince1970: 6_000)
        #expect(try await sync.run(pictureReads: false).entry.coverPictureTries == 1)
        #expect(try await sync.run(pictureReads: false).entry.coverPictureTries == 2)
        result = try await sync.run(pictureReads: false)
        #expect(result.copies == 1 && result.entry.coverLeftOut == true && result.entry.coverPictureTries == nil)
        #expect(try await sync.run(pictureReads: false).copies == 0)

        // Changed again: a fresh start.
        sync.song.modifiedDate = Date(timeIntervalSince1970: 7_000)
        result = try await sync.run(pictureReads: false)
        #expect(result.entry.coverPictureTries == 1 && result.entry.coverLeftOut == nil)
    }

    @Test("A file that can't take a cover is left out straight away; tries of an older file don't count")
    func recordMissing() {
        let old = makeEntry("Music/a.m4a", modified: Date(timeIntervalSince1970: 1))
        var previous = old
        previous.coverPictureTries = 2
        var final = old
        EmbeddedCovers.recordMissing(on: &final, pictureUnreadable: false, previous: nil)
        #expect(final.coverLeftOut == true && final.coverPictureTries == nil)
        var third = old
        EmbeddedCovers.recordMissing(on: &third, pictureUnreadable: true, previous: previous)
        #expect(third.coverLeftOut == true)
        var changed = makeEntry("Music/a.m4a", modified: Date(timeIntervalSince1970: 2))
        EmbeddedCovers.recordMissing(on: &changed, pictureUnreadable: true, previous: previous)
        #expect(changed.coverLeftOut == nil && changed.coverPictureTries == 1)
    }
}

/// Counts calls from a `@Sendable` closure.
final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func add() { lock.withLock { count += 1 } }
    var value: Int { lock.withLock { count } }
}
