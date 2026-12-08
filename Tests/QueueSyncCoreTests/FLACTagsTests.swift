//
//  FLACTagsTests.swift
//  QueueSyncCoreTests
//
//  FLACTags (#129, #111 step 4) on hand-made FLAC files: covers added only
//  when there's none, tags written, every other block kept, padding reused
//  so the audio stays put, audio bytes untouched, and files it refuses.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite struct FLACTagsTests {

    static let audio = Data((0..<500).map { UInt8($0 % 251) })
    static let jpeg = EmbeddedCoverTests.jpeg

    /// A STREAMINFO body saying `samples` samples (16-bit stereo, 44.1 kHz).
    static func streamInfo(samples: UInt64 = 44_100) -> Data {
        var b = [UInt8](repeating: 0, count: 34)
        b[0] = 0x10; b[2] = 0x10                          // block sizes 4096
        // 44100 Hz (20 bits), 2 channels (3 bits, minus 1), 16 bits (5 bits, minus 1), samples (36 bits).
        let packed = UInt64(44_100) << 44 | UInt64(1) << 41 | UInt64(15) << 36 | samples
        for i in 0..<8 { b[10 + i] = UInt8(packed >> (56 - 8 * UInt64(i)) & 0xFF) }
        for i in 18..<34 { b[i] = UInt8(i) }              // an MD5
        return Data(b)
    }

    static func block(_ type: UInt8, _ body: Data, last: Bool = false) -> Data {
        let n = body.count
        return Data([(last ? 0x80 : 0) | type, UInt8(n >> 16 & 0xFF), UInt8(n >> 8 & 0xFF), UInt8(n & 0xFF)]) + body
    }

    /// "fLaC", STREAMINFO, then `blocks` (type and body), then the audio.
    static func file(_ blocks: [(UInt8, Data)], samples: UInt64 = 44_100) -> Data {
        let all = [(UInt8(0), streamInfo(samples: samples))] + blocks
        var out = Data("fLaC".utf8)
        for (index, item) in all.enumerated() { out += block(item.0, item.1, last: index == all.count - 1) }
        return out + audio
    }

    static func comments(vendor: String, _ fields: [String]) -> Data {
        func le32(_ n: Int) -> Data { withUnsafeBytes(of: UInt32(n).littleEndian) { Data($0) } }
        var out = le32(vendor.utf8.count) + Data(vendor.utf8) + le32(fields.count)
        for field in fields { out += le32(field.utf8.count) + Data(field.utf8) }
        return out
    }

    static func rebuilt(_ file: Data, cover: Data? = jpeg, comments: FLACComments? = nil,
                        totalSamples: UInt64? = nil) throws -> Data {
        let pieces = try #require(FLACTags.pieces(for: file, cover: cover, comments: comments,
                                                  totalSamples: totalSamples))
        return EmbeddedCoverTests.assemble(pieces, from: file)
    }

    static let tags: FLACComments = {
        var t = ConversionTags(makeCopyableTrack(id: "1", title: "Tone"))
        t.artist = "Artist"; t.albumArtist = nil; t.album = "Album"; t.genre = nil; t.composer = nil
        t.trackNumber = 3; t.discNumber = 1; t.discCount = 2; t.year = 1999; t.isCompilation = false
        return FLACComments(t)
    }()

    // MARK: Covers

    @Test("A bare FLAC gets a front-cover picture, padding, and the same audio")
    func bare() throws {
        let original = Self.file([])
        let out = try Self.rebuilt(original)
        let metadata = try FLACTags.readMetadata(out)
        #expect(metadata.blocks.map(\.type) == [0, 6, 1])
        #expect(metadata.blocks[0].body == Self.streamInfo())
        #expect(metadata.blocks[2].body.count == FLACTags.padding)
        #expect(out.suffix(Self.audio.count) == Self.audio)
        #expect(out.count == Int(metadata.audioStart) + Self.audio.count)
        let picture = [UInt8](metadata.blocks[1].body)
        #expect(Array(picture[0..<4]) == [0, 0, 0, 3])
        #expect(String(bytes: picture[8..<18], encoding: .ascii) == "image/jpeg")
        #expect(Data(picture.suffix(Self.jpeg.count)) == Self.jpeg)
        #expect(FLACTags.hasArtwork(in: out) == true)
        #expect(FLACTags.hasArtwork(in: original) == false)
    }

    @Test("A FLAC with a picture of its own is left as it is")
    func ownPicture() {
        let original = Self.file([(6, Data(repeating: 9, count: 40))])
        #expect(FLACTags.hasArtwork(in: original) == true)
        #expect(FLACTags.pieces(for: original, cover: Self.jpeg) == nil)
    }

    @Test("Tags, seek table and application blocks are kept in order; the cover goes after the tags")
    func keepsBlocks() throws {
        let vorbis = Self.comments(vendor: "reference libFLAC 1.4.3", ["TITLE=Song", "ARTIST=Someone"])
        let seek = Data(repeating: 5, count: 18), app = Data("abcdXYZ".utf8)
        let original = Self.file([(3, seek), (4, vorbis), (2, app)])
        let metadata = try FLACTags.readMetadata(try Self.rebuilt(original))
        #expect(metadata.blocks.map(\.type) == [0, 3, 4, 6, 2, 1])
        #expect(metadata.blocks[1].body == seek && metadata.blocks[2].body == vorbis && metadata.blocks[4].body == app)
    }

    @Test("Padding with room: the cover takes its place and the audio stays where it was")
    func reusesPadding() throws {
        let original = Self.file([(4, Self.comments(vendor: "v", [])), (1, Data(count: 8192))])
        let before = try FLACTags.readMetadata(original)
        let out = try Self.rebuilt(original)
        let after = try FLACTags.readMetadata(out)
        #expect(after.audioStart == before.audioStart)
        #expect(out.count == original.count)
        #expect(after.blocks.map(\.type) == [0, 4, 6, 1])
    }

    @Test("Padding too small: fresh padding and the audio moves")
    func growsPadding() throws {
        let original = Self.file([(1, Data(count: 10))])
        let after = try FLACTags.readMetadata(try Self.rebuilt(original))
        #expect(after.blocks.last?.body.count == FLACTags.padding)
        #expect(after.blocks.filter { $0.type == 1 }.count == 1)
    }

    // MARK: Tags (FLAC files QueueSync made)

    @Test("Tags replace the encoder's empty comment block, keeping its vendor")
    func writesTags() throws {
        let original = Self.file([(4, Self.comments(vendor: "Apple FLAC", []))])
        let out = try Self.rebuilt(original, cover: nil, comments: Self.tags)
        let block = try #require(try FLACTags.readMetadata(out).comments)
        #expect(FLACTags.vendorString(block) == "Apple FLAC")
        #expect(FLACTags.commentFields(block) == ["TITLE=Tone", "ARTIST=Artist", "ALBUM=Album", "TRACKNUMBER=3",
                                                  "DISCNUMBER=1", "DISCTOTAL=2", "DATE=1999"])
        #expect(FLACTags.hasArtwork(in: out) == false)
    }

    @Test("Tags with no comment block: one is added after STREAMINFO, with QueueSync as vendor; extra ones go")
    func addsTags() throws {
        let plain = try FLACTags.readMetadata(try Self.rebuilt(Self.file([(3, Data(count: 18))]), comments: Self.tags))
        #expect(plain.blocks.map(\.type) == [0, 4, 6, 3, 1])
        #expect(plain.comments.flatMap(FLACTags.vendorString) == FLACTags.vendor)
        let two = Self.file([(4, Self.comments(vendor: "a", ["X=1"])), (4, Self.comments(vendor: "b", ["Y=2"]))])
        let fixed = try FLACTags.readMetadata(try Self.rebuilt(two, cover: nil, comments: Self.tags))
        #expect(fixed.blocks.map(\.type) == [0, 4, 1])
    }

    @Test("Non-ASCII tags are UTF-8")
    func unicode() throws {
        let tags = FLACComments(fields: [("TITLE", "Café ♫"), ("ARTIST", "Björk")])
        let out = try Self.rebuilt(Self.file([]), cover: nil, comments: tags)
        #expect(FLACTags.commentFields(try #require(try FLACTags.readMetadata(out).comments))
                == ["TITLE=Café ♫", "ARTIST=Björk"])
    }

    @Test("A sample count of 0 is filled in when known; a real one is kept")
    func totalSamples() throws {
        let zero = try FLACTags.readMetadata(try Self.rebuilt(Self.file([], samples: 0), cover: nil, totalSamples: 1234))
        #expect(FLACTags.streamInfoSamples(zero.blocks[0].body) == 1234)
        #expect(FLACTags.streamInfoMD5(zero.blocks[0].body) == FLACTags.streamInfoMD5(Self.streamInfo()))
        #expect(FLACTags.pieces(for: Self.file([]), cover: nil, totalSamples: 99) == nil)
    }

    // MARK: Refused

    @Test("Files it can't read safely are refused")
    func refused() {
        #expect(FLACTags.pieces(for: Data("ID3\u{3}".utf8) + Self.file([]), cover: Self.jpeg) == nil)
        #expect(FLACTags.pieces(for: Data("OggS".utf8) + Self.audio, cover: Self.jpeg) == nil)
        // First block isn't STREAMINFO.
        let noInfo = Data("fLaC".utf8) + Self.block(4, Self.comments(vendor: "v", []), last: true) + Self.audio
        #expect(FLACTags.pieces(for: noInfo, cover: Self.jpeg) == nil)
        // A block running past the end.
        var cut = Self.file([(1, Data(count: 100))])
        cut = cut.prefix(4 + 38 + 20)
        #expect(FLACTags.pieces(for: cut, cover: Self.jpeg) == nil)
        #expect(FLACTags.hasArtwork(in: cut) == nil)
        // Type 127.
        #expect(FLACTags.pieces(for: Self.file([(127, Data(count: 4))]), cover: Self.jpeg) == nil)
        // Nothing to change.
        #expect(FLACTags.pieces(for: Self.file([]), cover: nil) == nil)
    }

    @Test("The cover writer sends .flac here")
    func routed() {
        #expect(EmbeddedCoverWriter.handles("/Music/a/01 Song.FLAC"))
        #expect(!EmbeddedCoverWriter.handles("/Music/a/01 Song.wav"))
    }
}
