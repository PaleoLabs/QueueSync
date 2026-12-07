//
//  ID3CoverTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Embedded covers for MP3 (#111 step 3, docs/PLAYERS.md §5.1.1): the
//  ID3v2 cover writer (`ID3Cover`) on hand-made tags of each version, read
//  back with AVFoundation, and a sync that adds a cover to an MP3 copy.
//
//  SAFETY
//  Every file is in a temp folder; the "card" is a `TestCard`.
//

import AVFoundation
import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Embedded covers: MP3")
struct ID3CoverTests {

    // MARK: - Test files

    /// Twenty silent MPEG-1 Layer III frames (128 kbps, 44.1 kHz), about
    /// half a second, with no tag.
    static let audio: Data = {
        var frame = Data([0xFF, 0xFB, 0x90, 0x00])
        frame.append(Data(count: 417 - 4))
        return Data((0..<20).flatMap { _ in frame })
    }()

    /// A 128-byte ID3v1 tag.
    static let id3v1: Data = Data("TAG".utf8) + Data("Tone".utf8) + Data(count: 121)

    /// A frame of `version` (2: 3-letter name, 24-bit size; 3: 32-bit; 4: syncsafe).
    static func frame(_ id: String, _ body: Data, version: UInt8) -> Data {
        if version == 2 {
            let n = body.count
            return Data(id.utf8) + [UInt8(n >> 16 & 0xFF), UInt8(n >> 8 & 0xFF), UInt8(n & 0xFF)] + body
        }
        return ID3Cover.frameHeader(id, size: body.count, version: version) + body
    }

    /// A Latin-1 text frame body.
    static func text(_ value: String) -> Data { Data([0]) + Data(value.utf8) }

    /// A tag of `frames` and `padding`, then `audio` (and an ID3v1 tag).
    static func file(version: UInt8, _ frames: [Data], padding: Int = 0, flags: UInt8 = 0, v1: Bool = false) -> Data {
        var tag = ID3Cover.makeTag(version: version, frames: frames.reduce(Data(), +), padding: padding)!
        tag[5] = flags
        return tag + audio + (v1 ? id3v1 : Data())
    }

    /// A JPEG-looking picture over 127 bytes, so v2.3 and v2.4 sizes differ.
    static let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0]) + Data(repeating: 7, count: 300) + Data([0xFF, 0xD9])

    static func covered(_ file: Data) throws -> Data {
        EmbeddedCoverTests.assemble(try #require(ID3Cover.pieces(for: file, jpeg: jpeg)), from: file)
    }

    static func ids(_ file: Data) throws -> [String] {
        try #require(try ID3Cover.readTag(file)).frames.map(\.id)
    }

    // MARK: - Hand-made tags

    @Test("No tag: a v2.3 tag with the cover goes in front; the audio follows byte for byte")
    func noTag() throws {
        let file = Self.audio + Self.id3v1
        #expect(ID3Cover.hasArtwork(in: file) == false)
        let out = try Self.covered(file)
        let tag = try #require(try ID3Cover.readTag(out))
        #expect(tag.version == 3 && tag.frames.map(\.id) == ["APIC"])
        #expect(out.suffix(file.count) == file)
        #expect(ID3Cover.hasArtwork(in: out) == true)
        #expect(out.range(of: Self.jpeg) != nil)
    }

    @Test("v2.3 with room in its padding: same size, frames kept, cover added")
    func paddingFits() throws {
        let file = Self.file(version: 3, [Self.frame("TIT2", Self.text("Tone"), version: 3)], padding: 1_000)
        let out = try Self.covered(file)
        #expect(out.count == file.count)
        #expect(try Self.ids(out) == ["TIT2", "APIC"])
        #expect(out.suffix(Self.audio.count) == Self.audio)
    }

    @Test("v2.3 without room: the tag grows with fresh padding")
    func tagGrows() throws {
        let file = Self.file(version: 3, [Self.frame("TIT2", Self.text("Tone"), version: 3)], padding: 10)
        let out = try Self.covered(file)
        let tag = try #require(try ID3Cover.readTag(out))
        #expect(tag.version == 3 && tag.frames.map(\.id) == ["TIT2", "APIC"])
        #expect(tag.bytes.count - tag.framesEnd == ID3Cover.padding)
        #expect(out.suffix(Self.audio.count) == Self.audio)
    }

    @Test("v2.4 stays v2.4, with a syncsafe size on the new frame")
    func version4() throws {
        let file = Self.file(version: 4, [Self.frame("TIT2", Self.text("Tone"), version: 4)])
        let out = try Self.covered(file)
        let tag = try #require(try ID3Cover.readTag(out))
        #expect(tag.version == 4 && tag.frames.map(\.id) == ["TIT2", "APIC"])
        let apic = try #require(tag.frames.last)
        #expect(apic.body.count == 1 + "image/jpeg".count + 3 + Self.jpeg.count)
    }

    @Test("v2.2 is rebuilt as v2.3: frames renamed, contents kept, empty frames dropped")
    func version2() throws {
        let file = Self.file(version: 2, [
            Self.frame("TT2", Self.text("Tone"), version: 2),
            Self.frame("TP1", Self.text("Artist"), version: 2),
            Self.frame("TCP", Self.text("1"), version: 2),
            Self.frame("TAL", Data(), version: 2),
            Self.frame("COM", Data([0]) + Data("eng".utf8) + Data([0]) + Data("Note".utf8), version: 2),
        ], padding: 50, v1: true)
        #expect(ID3Cover.hasArtwork(in: file) == false)
        let out = try Self.covered(file)
        let tag = try #require(try ID3Cover.readTag(out))
        #expect(tag.version == 3)
        #expect(tag.frames.map(\.id) == ["TIT2", "TPE1", "TCMP", "COMM", "APIC"])
        #expect(tag.bytes[tag.frames[0].body] == Self.text("Tone"))
        #expect(out.suffix(Self.audio.count + 128) == Self.audio + Self.id3v1)
    }

    @Test("v2.2 with a frame that has no v2.3 name, or with its own PIC, is left as it is")
    func version2Refused() {
        let unknown = Self.file(version: 2, [Self.frame("TT2", Self.text("Tone"), version: 2),
                                             Self.frame("CRM", Data(count: 4), version: 2)])
        #expect(ID3Cover.hasArtwork(in: unknown) == false)
        #expect(ID3Cover.pieces(for: unknown, jpeg: Self.jpeg) == nil)
        let pic = Self.file(version: 2, [Self.frame("PIC", Data([0]) + Data("JPG".utf8) + [3, 0] + Self.jpeg, version: 2)])
        #expect(ID3Cover.hasArtwork(in: pic) == true)
        #expect(ID3Cover.pieces(for: pic, jpeg: Self.jpeg) == nil)
    }

    @Test("A file with a cover of its own is never changed")
    func ownCover() {
        for version: UInt8 in [3, 4] {
            let file = Self.file(version: version, [ID3Cover.apicFrame(Self.jpeg, version: version)], padding: 100)
            #expect(ID3Cover.hasArtwork(in: file) == true)
            #expect(ID3Cover.pieces(for: file, jpeg: Self.jpeg) == nil)
        }
    }

    @Test("Tag flags, broken frames and truncated tags are left as they are")
    func refused() {
        let title = Self.frame("TIT2", Self.text("Tone"), version: 3)
        let unsync = Self.file(version: 3, [title], flags: 0x80)
        let extended = Self.file(version: 3, [title], flags: 0x40)
        let footer = Self.file(version: 4, [Self.frame("TIT2", Self.text("Tone"), version: 4)], flags: 0x10)
        var overrun = Self.file(version: 3, [title], padding: 20)
        overrun[17] = 0x7F                                       // the frame's size runs past the tag
        var notSyncsafe = Self.file(version: 4, [Self.frame("TIT2", Self.text("Tone"), version: 4)], padding: 20)
        notSyncsafe[16] = 0x80
        var badName = Self.file(version: 3, [title])
        badName[10] = 0x2A                                       // "*IT2"
        let truncated = Self.file(version: 3, [title], padding: 1_000).prefix(100)
        for file in [unsync, extended, footer, overrun, notSyncsafe, badName, Data(truncated)] {
            #expect(ID3Cover.pieces(for: file, jpeg: Self.jpeg) == nil)
            #expect(ID3Cover.hasArtwork(in: file) == nil)
        }
    }

    @Test("The type picks the writer")
    func writerChoice() {
        #expect(EmbeddedCoverWriter.handles("Music/A/01 Song.MP3"))
        #expect(EmbeddedCoverWriter.handles("Music/A/01 Song.m4a"))
        #expect(!EmbeddedCoverWriter.handles("Music/A/01 Song.wav"))
        #expect(EmbeddedCoverWriter.handles("Music/A/01 Song.flac"))
        #expect(!EmbeddedCoverWriter.handles("Music/A/01 Song.aiff"))
    }

    // MARK: - Read back

    @Test("AVFoundation reads the cover and the upgraded tags; the length is unchanged", arguments: [UInt8(0), 2, 3, 4])
    func readBack(version: UInt8) async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = version == 0 ? Self.audio
            : Self.file(version: version, [Self.frame(version == 2 ? "TT2" : "TIT2", Self.text("Tone"), version: version)],
                        padding: 64)
        let source = folder.appending(path: "tone.mp3")
        try file.write(to: source)
        let cover = try #require(CoverImage.makeJPEG(from: makeImage(width: 400, height: 400), maxPixels: 300))
        let pieces = try #require(ID3Cover.pieces(for: source, jpeg: cover))
        let copy = folder.appending(path: "copy.mp3")
        try EmbeddedCoverTests.assemble(pieces, from: file).write(to: copy)

        #expect(AudioFormatReader().hasArtwork(copy, modified: nil))
        let asset = AVURLAsset(url: copy)
        let metadata = try await asset.load(.metadata)
        let art = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierArtwork)
        #expect(try await art.first?.load(.dataValue) == cover)
        if version != 0 {
            let title = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierTitle)
            #expect(try await title.first?.load(.stringValue) == "Tone")
        }
        let before = try await AVURLAsset(url: source).load(.duration).seconds
        let after = try await asset.load(.duration).seconds
        #expect(abs(before - after) < 0.05)
    }

    // MARK: - Sync

    @Test("A sync adds the cover to an MP3 copy and records it; the Mac file is unchanged")
    func syncAddsCover() async throws {
        let profile = EmbeddedCoverTests.profile
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let mp3 = mac.appending(path: "tone.mp3")
        let original = Self.file(version: 2, [Self.frame("TT2", Self.text("Tone"), version: 2)])
        try original.write(to: mp3)
        var song = makeCopyableTrack(id: "A", title: "Tone", size: UInt64(original.count),
                                     modified: Date(timeIntervalSince1970: 5_000), fileURL: mp3)
        song.hasArtwork = true
        let layout = CardLayout(profile: profile)
        let rules = EmbeddedCoverRules(maximumPixels: 300, fileHasArtwork: EmbeddedCovers.fileHasArtwork)

        var manifest = try SyncManifest.load(from: card.fileSystem)
        let plan = SyncPlanner.plan(selection: resolved([song]), allSelectedIDs: ["A"], manifest: manifest,
                                    cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                    layout: layout, embeddedCovers: rules)
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        executor.artwork = FakeArtwork(images: ["A": makeImage(width: 600, height: 600)])
        let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        #expect(report.succeeded && report.added == 1)

        let copy = card.root.appending(path: layout.preferredPath(for: song))
        #expect(ID3Cover.hasArtwork(copy) == true)
        #expect(try ID3Cover.readTag(Data(contentsOf: copy))?.version == 3)
        #expect(try Data(contentsOf: mp3) == original)
        manifest = try SyncManifest.load(from: card.fileSystem)
        #expect(manifest.entries["A"]?.embeddedCover == "\(AlbumCovers.sourceKey(for: song))@300")

        let again = SyncPlanner.plan(selection: resolved([song]), allSelectedIDs: ["A"], manifest: manifest,
                                     cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
                                     layout: layout, embeddedCovers: rules)
        #expect(again.isEmpty)
    }
}
