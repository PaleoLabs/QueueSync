//
//  ID3Tags.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The ID3 tag at the front of the MP3 files QueueSync's converter makes
//  (#130): LAME writes the audio only. The library's tags and a cover, as
//  an ID3v2.3 tag, the version the most players read (budget players
//  included). Built on `ID3Cover`'s frame helpers.
//
//  FRAMES
//  TIT2 title, TPE1 artist, TPE2 album artist, TALB album, TCON genre,
//  TCOM composer, TYER year, TRCK track, TPOS disc ("1/2"), TCMP "1" for a
//  compilation, USLT the lyrics (#196), APIC the front cover. Empty values
//  are left out. Text is Latin-1 when it fits, else UTF-16 with a
//  byte-order mark (v2.3 has no UTF-8).
//
//  SAFETY
//  Makes bytes only. Nothing here reads or writes a file.
//

import Foundation

enum ID3Tags {

    /// A whole ID3v2.3 tag for `tags` and `picture`, with `ID3Cover`'s
    /// padding, or `nil` if it's too big (a cover over the tag limit).
    static func tag(_ tags: ConversionTags, picture: Data?) -> Data? {
        var frames = Data()
        func text(_ id: String, _ value: String?) {
            guard let value, !value.isEmpty else { return }
            let body = textBody(value)
            frames.append(ID3Cover.frameHeader(id, size: body.count, version: 3) + body)
        }
        text("TIT2", tags.title)
        text("TPE1", tags.artist)
        text("TPE2", tags.albumArtist)
        text("TALB", tags.album)
        text("TCON", tags.genre)
        text("TCOM", tags.composer)
        text("TYER", tags.year.map { String($0) })
        text("TRCK", tags.trackNumber > 0 ? String(tags.trackNumber) : nil)
        if tags.discNumber > 0 {
            text("TPOS", tags.discCount > 0 ? "\(tags.discNumber)/\(tags.discCount)" : String(tags.discNumber))
        }
        if tags.isCompilation { text("TCMP", "1") }
        if let lyrics = tags.lyrics, !lyrics.isEmpty {
            let body = lyricsBody(lyrics)
            frames.append(ID3Cover.frameHeader("USLT", size: body.count, version: 3) + body)
        }
        if let picture { frames.append(ID3Cover.apicFrame(picture, version: 3)) }
        return ID3Cover.makeTag(version: 3, frames: frames, padding: ID3Cover.padding)
    }

    /// A `USLT` (lyrics) frame's body: an encoding byte, the language
    /// (`XXX`, unknown), an empty description, then the text. Latin-1 when
    /// every character fits, else UTF-16 with byte-order marks.
    static func lyricsBody(_ lyrics: String) -> Data {
        let language = Data("XXX".utf8)
        if let latin1 = lyrics.data(using: .isoLatin1) { return Data([0x00]) + language + Data([0x00]) + latin1 }
        let bom = Data([0xFF, 0xFE])
        return Data([0x01]) + language + bom + Data([0x00, 0x00]) + bom
            + (lyrics.data(using: .utf16LittleEndian) ?? Data())
    }

    /// A text frame's body: an encoding byte, then the text. Latin-1 (0)
    /// when every character fits, else UTF-16 (1) little-endian with its
    /// byte-order mark.
    static func textBody(_ value: String) -> Data {
        if let latin1 = value.data(using: .isoLatin1) { return Data([0x00]) + latin1 }
        return Data([0x01, 0xFF, 0xFE]) + (value.data(using: .utf16LittleEndian) ?? Data())
    }
}
