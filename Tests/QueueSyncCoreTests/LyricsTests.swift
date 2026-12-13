//
//  LyricsTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Converted copies keep the lyrics inside the song file (#196): reading
//  them from the Mac file, and writing them into MP3 and FLAC tags. (The
//  MPEG-4 writer is covered by the conversion tests run outside the
//  sandbox.)
//

import AVFoundation
import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Lyrics")
struct LyricsTests {

    /// An AAC file with `lyrics` inside, made from the test fixture.
    static func m4a(with lyrics: String, in folder: URL) async throws -> URL {
        let source = try #require(Bundle.module.url(forResource: "aac", withExtension: "m4a"))
        let url = folder.appending(path: "song.m4a")
        let export = try #require(AVAssetExportSession(asset: AVURLAsset(url: source),
                                                       presetName: AVAssetExportPresetPassthrough))
        let item = AVMutableMetadataItem()
        item.identifier = .iTunesMetadataLyrics
        item.value = lyrics as NSString
        export.metadata = [item]
        try await export.export(to: url, as: .m4a)
        return url
    }

    @Test("Lyrics are read from a song file; a file without any gives none")
    func reads() async throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let url = try await Self.m4a(with: "First line\r\nSecond line\n", in: folder)
        #expect(await LyricsReader.lyrics(in: url) == "First line\nSecond line")
        let plain = try #require(Bundle.module.url(forResource: "aac", withExtension: "m4a"))
        #expect(await LyricsReader.lyrics(in: plain) == nil)
    }

    @Test("Lyrics text is tidied, and blank lyrics count as none")
    func cleaned() {
        #expect(LyricsReader.cleaned("  \r\nOne\r\nTwo\rThree\n\n") == "One\nTwo\nThree")
        #expect(LyricsReader.cleaned(" \n ") == nil)
    }

    @Test("Converted MP3 and FLAC copies carry the lyrics")
    func conversionTags() throws {
        var tags = ConversionTags(makeCopyableTrack(id: "1", title: "Tone"))
        tags.lyrics = "Line one\nLine two"
        let tag = try #require(ID3Tags.tag(tags, picture: nil))
        #expect(tag.range(of: Data("USLT".utf8)) != nil)
        #expect(ID3Tags.languageTextBody("Hi") == Data([0x00]) + Data("XXX".utf8) + Data([0x00]) + Data("Hi".utf8))
        #expect(ID3Tags.languageTextBody("Hé ✓").starts(with: [0x01] + Array("XXX".utf8) + [0xFF, 0xFE, 0x00, 0x00, 0xFF, 0xFE]))
        #expect(FLACComments(tags).fields.contains { $0.name == "LYRICS" && $0.value == "Line one\nLine two" })
        tags.lyrics = nil
        #expect(ID3Tags.tag(tags, picture: nil)?.range(of: Data("USLT".utf8)) == nil)
        #expect(!FLACComments(tags).fields.contains { $0.name == "LYRICS" })
    }
}
