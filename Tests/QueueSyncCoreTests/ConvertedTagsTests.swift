//
//  ConvertedTagsTests.swift
//  QueueSyncCoreTests
//
//  Converted songs keep their other tags (#197): the library's track
//  count, sort names, grouping, comments and BPM, and the song file's work
//  and movement, ReplayGain, copyright, label, ISRC and MusicBrainz IDs.
//  Read from MP3, FLAC and MPEG-4 files and written into MP3 (ID3), FLAC
//  (Vorbis comments) and MPEG-4 (`ilst` items) copies. The real encode is
//  in FLACConversionTests (outside the sandbox).
//

import AVFoundation
import Foundation
import Testing
@testable import QueueSyncCore

@Suite struct ConvertedTagsTests {

    /// The file fields every round trip below carries.
    static func fileTags() -> SourceTags {
        var file = SourceTags()
        file[.work] = "Symphony No. 9"
        file[.movementName] = "Ode an die Freude"
        file.movementNumber = 4
        file.movementCount = 4
        file[.replayGainTrackGain] = "-7.50 dB"
        file[.replayGainTrackPeak] = "0.988525"
        file[.replayGainAlbumGain] = "-8.10 dB"
        file[.replayGainAlbumPeak] = "1.000000"
        file[.copyright] = "℗ 1963 Label"
        file[.label] = "Deutsche Grammophon"
        file[.isrc] = "DEF056330000"
        file[.musicBrainzRecording] = "11111111-1111-1111-1111-111111111111"
        file[.musicBrainzReleaseTrack] = "22222222-2222-2222-2222-222222222222"
        file[.musicBrainzRelease] = "33333333-3333-3333-3333-333333333333"
        file[.musicBrainzArtist] = "44444444-4444-4444-4444-444444444444"
        file[.musicBrainzReleaseArtist] = "55555555-5555-5555-5555-555555555555"
        file[.musicBrainzReleaseGroup] = "66666666-6666-6666-6666-666666666666"
        file[.musicBrainzWork] = "77777777-7777-7777-7777-777777777777"
        return file
    }

    /// A track with every library field set, as `ITunesLibrarySource` makes it.
    static func track() -> Track {
        var track = makeCopyableTrack(id: "1", title: "Tone")
        track.trackCount = 12
        track.sortTitle = "Tone, The"
        track.sortArtist = "Beatles, The"
        track.sortAlbum = "White Album, The"
        track.sortAlbumArtist = "Beatles"
        track.sortComposer = "Lennon"
        track.grouping = "Side A"
        track.comments = "Remastered ✓"
        track.bpm = 120
        return track
    }

    static func tags() -> ConversionTags {
        var tags = ConversionTags(track())
        tags.trackNumber = 3
        tags.file = fileTags()
        return tags
    }

    @Test("The library's extra fields reach the conversion tags; a plain track has none")
    func fromTrack() {
        let tags = ConversionTags(Self.track())
        #expect(tags.trackCount == 12 && tags.sortTitle == "Tone, The" && tags.sortArtist == "Beatles, The")
        #expect(tags.sortAlbum == "White Album, The" && tags.sortAlbumArtist == "Beatles" && tags.sortComposer == "Lennon")
        #expect(tags.grouping == "Side A" && tags.comments == "Remastered ✓" && tags.bpm == 120)
        #expect(tags.file.isEmpty)
        let plain = ConversionTags(makeCopyableTrack(id: "2", title: "Plain"))
        #expect(plain.trackCount == 0 && plain.sortTitle == nil && plain.grouping == nil && plain.bpm == nil)
        #expect(MP4Tags.items(plain).isEmpty)
    }

    // MARK: MP3

    @Test("MP3: the ID3 tag holds track count, sort names, grouping, comments, BPM and the file's fields")
    func id3Writes() throws {
        let tag = try #require(ID3Tags.tag(Self.tags(), picture: nil))
        let parsed = try #require(try ID3Cover.readTag(tag))
        let ids = parsed.frames.map(\.id)
        for id in ["TSOT", "TSOP", "TSOA", "TSO2", "TSOC", "TIT1", "GRP1", "COMM", "TBPM",
                   "MVNM", "MVIN", "TCOP", "TPUB", "TSRC", "UFID"] {
            #expect(ids.contains(id), "missing \(id)")
        }
        #expect(ids.filter { $0 == "TXXX" }.count == 11)   // WORK, 4 ReplayGain, 6 MusicBrainz (not the UFID one)
        let bytes = [UInt8](parsed.bytes)
        let text = { (id: String) -> String? in
            parsed.frames.first { $0.id == id }.flatMap { SourceTagReader.id3Strings(bytes[$0.body]).first }
        }
        #expect(text("TRCK") == "3/12")
        #expect(text("TIT1") == "Side A" && text("GRP1") == "Side A")
        #expect(text("TBPM") == "120" && text("MVIN") == "4/4")
        let comm = try #require(parsed.frames.first { $0.id == "COMM" })
        #expect(Data(parsed.bytes[comm.body]).starts(with: [0x01] + Array("XXX".utf8)))   // UTF-16 for ✓
    }

    @Test("MP3: the file's fields read back from the tag QueueSync writes")
    func id3RoundTrip() throws {
        let tag = try #require(ID3Tags.tag(Self.tags(), picture: nil))
        let read = SourceTagReader.tags(in: tag + Data(count: 64), extension: "mp3")
        #expect(read == Self.fileTags())
    }

    @Test("MP3: TIT1 is the work only beside a GRP1 grouping; UTF-16 TXXX and v2.2 frames read")
    func id3Reading() throws {
        func frame(_ id: String, _ body: Data) -> Data { ID3Cover.frameHeader(id, size: body.count, version: 3) + body }
        let old = try #require(ID3Cover.makeTag(version: 3, frames: frame("TIT1", ID3Tags.textBody("Side B")), padding: 0))
        #expect(SourceTagReader.tags(in: old, extension: "mp3")[.work] == nil)
        let modern = try #require(ID3Cover.makeTag(
            version: 3,
            frames: frame("TIT1", ID3Tags.textBody("Requiem")) + frame("GRP1", ID3Tags.textBody("Side B"))
                + frame("TXXX", ID3Tags.userTextBody("replaygain_track_gain", "−3 dB"))
                + frame("UFID", Data("http://musicbrainz.org".utf8) + [0] + Data("abc".utf8)),
            padding: 16))
        let read = SourceTagReader.tags(in: modern, extension: "mp3")
        #expect(read[.work] == "Requiem")
        #expect(read[.replayGainTrackGain] == "−3 dB")       // UTF-16, description in any case
        #expect(read[.musicBrainzRecording] == "abc")
        // v2.2: TCR (copyright) is TCOP.
        let v22body = Data([0]) + Data("1999 X".utf8)
        var v22 = Data("ID3".utf8) + [2, 0, 0] + ID3Cover.syncsafeBytes(6 + v22body.count)
        v22 += Data("TCR".utf8) + [0, 0, UInt8(v22body.count)] + v22body
        #expect(SourceTagReader.tags(in: v22, extension: "mp3")[.copyright] == "1999 X")
        #expect(SourceTagReader.tags(in: Data("no tag here".utf8), extension: "mp3").isEmpty)
    }

    // MARK: FLAC

    @Test("FLAC: the comments carry the new fields, and read back from the file")
    func flacRoundTrip() throws {
        let comments = FLACComments(Self.tags())
        let names = comments.fields.map(\.name)
        for name in ["TRACKTOTAL", "TITLESORT", "ARTISTSORT", "ALBUMSORT", "ALBUMARTISTSORT", "COMPOSERSORT",
                     "GROUPING", "COMMENT", "BPM", "WORK", "MOVEMENTNAME", "MOVEMENT", "MOVEMENTTOTAL",
                     "REPLAYGAIN_TRACK_GAIN", "COPYRIGHT", "LABEL", "ISRC", "MUSICBRAINZ_TRACKID",
                     "MUSICBRAINZ_WORKID"] {
            #expect(names.contains(name), "missing \(name)")
        }
        let file = try FLACTagsTests.rebuilt(FLACTagsTests.file([]), cover: nil, comments: comments)
        #expect(SourceTagReader.tags(in: file, extension: "flac") == Self.fileTags())
    }

    @Test("FLAC: names in any case, the label under ORGANIZATION, a movement as 2/5")
    func flacReading() {
        let block = FLACTagsTests.comments(vendor: "x", ["work=Mass", "Organization=Decca", "MOVEMENT=2/5", "ISRC="])
        let read = SourceTagReader.tags(in: FLACTagsTests.file([(4, block)]), extension: "flac")
        #expect(read[.work] == "Mass" && read[.label] == "Decca")
        #expect(read.movementNumber == 2 && read.movementCount == 5)
        #expect(read[.isrc] == nil)
    }

    // MARK: MPEG-4

    static func fixture() throws -> Data {
        try Data(contentsOf: try #require(Bundle.module.url(forResource: "aac", withExtension: "m4a")))
    }

    @Test("MPEG-4: the items go into a real file, read back, and AVFoundation still reads it")
    func mp4RoundTrip() async throws {
        let original = try Self.fixture()
        let items = MP4Tags.items(Self.tags())
        let out = EmbeddedCoverTests.assemble(try #require(MP4Cover.pieces(for: original, addingItems: items)),
                                              from: original)
        #expect(SourceTagReader.tags(in: out, extension: "m4a") == Self.fileTags())

        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "tagged.m4a")
        try out.write(to: url)
        let asset = AVURLAsset(url: url)
        // AVFoundation's own constants for grouping and comments don't name
        // the `©grp` and `©cmt` atoms Music writes, so match what it reports.
        var read: [String: String] = [:]
        for item in try await asset.load(.metadata) {
            if let id = item.identifier?.rawValue { read[id] = try await item.load(.stringValue) }
        }
        #expect(read["itsk/sonm"] == "Tone, The" && read["itsk/soaa"] == "Beatles")
        #expect(read["itsk/%A9grp"] == "Side A" && read["itsk/%A9cmt"] == "Remastered ✓")
        #expect(read["itsk/tmpo"] == "120" && read["itsk/%A9mvi"] == "4")
        #expect(read["itlk/com.apple.iTunes.replaygain_track_gain"] == "-7.50 dB")
        #expect(read["itlk/com.apple.iTunes.MusicBrainz%20Work%20Id"] == "77777777-7777-7777-7777-777777777777")
        let before = try await AVURLAsset(url: Bundle.module.url(forResource: "aac", withExtension: "m4a")!)
            .load(.duration).seconds
        #expect(abs(try await asset.load(.duration).seconds - before) < 0.001)
    }

    @Test("MPEG-4: © item types are one byte; numbers are 16-bit; a cover is still refused twice")
    func mp4Items() throws {
        let items = MP4Tags.items(Self.tags())
        #expect(items.range(of: Data([0xA9]) + Data("wrk".utf8)) != nil)
        #expect(items.range(of: Data("©wrk".utf8)) == nil)
        #expect(MP4Tags.numberData(120).suffix(2) == Data([0, 120]))
        let original = try Self.fixture()
        let covered = EmbeddedCoverTests.assemble(try #require(MP4Cover.pieces(for: original, jpeg: EmbeddedCoverTests.jpeg)),
                                                  from: original)
        #expect(MP4Cover.pieces(for: covered, jpeg: EmbeddedCoverTests.jpeg) == nil)
        #expect(MP4Cover.pieces(for: covered, addingItems: items) != nil)
    }

    @Test("Files QueueSync doesn't read tags from give none")
    func otherFiles() {
        #expect(SourceTagReader.tags(in: Data(count: 100), extension: "wav").isEmpty)
        #expect(SourceTagReader.tags(in: Data("junk".utf8), extension: "flac").isEmpty)
        #expect(SourceTagReader.tags(in: Data("junk".utf8), extension: "m4a").isEmpty)
    }
}

