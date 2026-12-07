//
//  ID3Cover.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Embedded covers (#111, step 3): adds a cover picture to the card copy
//  of an MP3 for players that show only artwork stored inside the file.
//  Also tells whether an MP3 already has a cover of its own. Only the ID3
//  tag at the front is touched: no MP3 encoding, so no LAME licence.
//
//  HOW
//  An ID3v2 tag sits at the front of the file: a 10-byte header, frames,
//  then padding (zeros). A cover is an `APIC` frame (`PIC` in v2.2).
//  `pieces(for:jpeg:)` makes a new tag and returns the copy as pieces: the
//  new tag, then the rest of the original byte for byte. MP3 audio holds
//  no file offsets, so the audio moving is harmless.
//  • No ID3v2 tag: a new v2.3 tag with just the cover (v2.3 is the version
//    every player reads; the Snowsky Echo shows covers only from v2.3).
//  • A v2.3 or v2.4 tag: the `APIC` frame goes after the last frame, in
//    the tag's own version. If the padding has room the tag keeps its
//    size; otherwise it grows and gets fresh padding. Other frames are
//    copied as they are.
//  • A v2.2 tag: rebuilt as v2.3 (decided 2026-12-07), each frame renamed
//    to its v2.3 name (`TT2` → `TIT2`); frame contents are the same in
//    both versions for every frame on the list. Empty frames are dropped.
//  • An ID3v1 tag at the end is copied with the audio, unchanged.
//
//  REFUSED (the song is copied as it is, without a cover)
//  • A file that already has a cover (QueueSync never replaces artwork).
//  • Any tag-level flag set: unsynchronisation, an extended header, a
//    v2.4 footer, v2.2 compression.
//  • A v2.2 frame with no v2.3 name on the list, so nothing is lost.
//  • A tag over 16 MB, or one that doesn't parse (a frame running past the
//    tag's end, a v2.4 size that isn't syncsafe, a bad frame name).
//
//  SAFETY
//  Reads the source file only. Nothing here writes a file.
//

import Foundation

/// Reading and adding MP3 (ID3v2) covers.
enum ID3Cover {

    /// Extensions this writer handles.
    static let extensions: Set<String> = ["mp3"]

    /// The largest tag read into memory.
    static let maximumTagBytes = 16 * 1024 * 1024

    /// Padding given to a tag that's made or grown, so a tag editor on
    /// the player's side can add a little without rewriting the file.
    static let padding = 1024

    /// `true` if the path names an MP3.
    static func handles(_ path: String) -> Bool {
        extensions.contains((path as NSString).pathExtension.lowercased())
    }

    // MARK: - Reading

    /// Whether the file has a cover of its own (`APIC`, or `PIC` in v2.2),
    /// or `nil` if its tag can't be read.
    static func hasArtwork(_ url: URL) -> Bool? {
        guard let file = FileSource(url) else { return nil }
        return hasArtwork(in: file)
    }

    static func hasArtwork(in source: some ByteSource) -> Bool? {
        do {
            return try readTag(source)?.hasCover ?? false
        } catch {
            return nil
        }
    }

    // MARK: - Adding

    /// The new file with `jpeg` added as its cover, or `nil` if a cover
    /// can't or shouldn't be added (see the file header).
    ///
    /// - Parameters:
    ///   - url: The Mac file. Read only.
    ///   - jpeg: The cover (baseline JPEG; PNG is also recognised).
    static func pieces(for url: URL, jpeg: Data) -> [CopyPiece]? {
        guard let file = FileSource(url) else { return nil }
        return pieces(for: file, jpeg: jpeg)
    }

    static func pieces(for source: some ByteSource, jpeg: Data) -> [CopyPiece]? {
        let found: Tag?
        do { found = try readTag(source) } catch { return nil }
        guard let tag = found else {
            guard let new = makeTag(version: 3, frames: apicFrame(jpeg, version: 3), padding: padding) else {
                return nil
            }
            return [.bytes(new), .source(offset: 0, length: source.size)]
        }
        if tag.hasCover { return nil }

        let newTag: Data
        if tag.version == 2 {
            guard let frames = upgradedFrames(tag),
                  let made = makeTag(version: 3, frames: frames + apicFrame(jpeg, version: 3), padding: padding)
            else { return nil }
            newTag = made
        } else {
            let apic = apicFrame(jpeg, version: tag.version)
            let frames = tag.bytes[10..<tag.framesEnd]
            let room = tag.bytes.count - tag.framesEnd
            if apic.count <= room {
                // The cover fits in the padding: same size, same header.
                var same = Data(tag.bytes[0..<tag.framesEnd])
                same.append(apic)
                same.append(Data(count: room - apic.count))
                newTag = same
            } else {
                guard let grown = makeTag(version: tag.version, frames: Data(frames) + apic, padding: padding) else {
                    return nil
                }
                newTag = grown
            }
        }
        let rest = UInt64(tag.bytes.count)
        return [.bytes(newTag), .source(offset: rest, length: source.size - rest)]
    }

    // MARK: - Tags

    /// One frame of a tag (ranges into `Tag.bytes`).
    struct Frame {
        let id: String
        let body: Range<Int>
    }

    /// The tag at the front of a file.
    struct Tag {
        /// 2, 3 or 4.
        let version: UInt8
        /// The whole tag, header and padding included.
        let bytes: Data
        let frames: [Frame]
        /// Where the padding starts.
        let framesEnd: Int

        var hasCover: Bool { frames.contains { $0.id == "APIC" || $0.id == "PIC" } }
    }

    enum ParseError: Error { case unreadable, unsupported }

    /// The file's ID3v2 tag, `nil` if it has none.
    /// - Throws: `ParseError` for a tag that's refused (see the file header).
    static func readTag(_ source: some ByteSource) throws -> Tag? {
        guard let header = source.read(offset: 0, count: 10), header.count == 10 else { return nil }
        let h = [UInt8](header)
        guard h[0] == 0x49, h[1] == 0x44, h[2] == 0x33 else { return nil }        // "ID3"
        let version = h[3]
        guard (2...4).contains(version), h[4] != 0xFF else { throw ParseError.unsupported }
        guard h[5] == 0 else { throw ParseError.unsupported }                       // tag flags
        guard let size = syncsafe(h[6...9]) else { throw ParseError.unsupported }
        let total = 10 + size
        guard total <= maximumTagBytes, UInt64(total) <= source.size else { throw ParseError.unsupported }
        guard let data = source.read(offset: 0, count: total), data.count == total else {
            throw ParseError.unreadable
        }
        let bytes = [UInt8](data)

        let headerSize = version == 2 ? 6 : 10
        let idSize = version == 2 ? 3 : 4
        var frames: [Frame] = []
        var at = 10
        while at + headerSize <= total, bytes[at] != 0 {
            let idBytes = bytes[at..<at + idSize]
            guard idBytes.allSatisfy({ (0x41...0x5A).contains($0) || (0x30...0x39).contains($0) }) else {
                throw ParseError.unsupported
            }
            let id = String(decoding: idBytes, as: UTF8.self)
            let size: Int
            switch version {
            case 2:
                size = Int(bytes[at + 3]) << 16 | Int(bytes[at + 4]) << 8 | Int(bytes[at + 5])
            case 3:
                size = Int(bytes[at + 4]) << 24 | Int(bytes[at + 5]) << 16 | Int(bytes[at + 6]) << 8 | Int(bytes[at + 7])
            default:
                guard let safe = syncsafe(bytes[at + 4..<at + 8]) else { throw ParseError.unsupported }
                size = safe
            }
            let end = at + headerSize + size
            guard end <= total else { throw ParseError.unsupported }
            frames.append(Frame(id: id, body: at + headerSize..<end))
            at = end
        }
        return Tag(version: version, bytes: data, frames: frames, framesEnd: min(at, total))
    }

    /// v2.2 frame names and their v2.3 names. Only frames whose contents
    /// are laid out the same in both versions are listed; a v2.2 tag with
    /// any other frame is left as it is. `PIC` is absent on purpose: a file
    /// with one already has a cover.
    static let v22to23: [String: String] = [
        // Text
        "TT1": "TIT1", "TT2": "TIT2", "TT3": "TIT3",
        "TP1": "TPE1", "TP2": "TPE2", "TP3": "TPE3", "TP4": "TPE4",
        "TCM": "TCOM", "TXT": "TEXT", "TLA": "TLAN", "TCO": "TCON",
        "TAL": "TALB", "TPA": "TPOS", "TRK": "TRCK", "TRC": "TSRC",
        "TYE": "TYER", "TDA": "TDAT", "TIM": "TIME", "TRD": "TRDA",
        "TMT": "TMED", "TFT": "TFLT", "TBP": "TBPM", "TCR": "TCOP",
        "TPB": "TPUB", "TEN": "TENC", "TSS": "TSSE", "TOF": "TOFN",
        "TLE": "TLEN", "TSI": "TSIZ", "TDY": "TDLY", "TKE": "TKEY",
        "TOT": "TOAL", "TOA": "TOPE", "TOL": "TOLY", "TOR": "TORY",
        "TXX": "TXXX",
        // iTunes' own: compilation and sort names
        "TCP": "TCMP", "TST": "TSOT", "TSA": "TSOA", "TSP": "TSOP",
        "TS2": "TSO2", "TSC": "TSOC",
        // Links
        "WAF": "WOAF", "WAR": "WOAR", "WAS": "WOAS", "WCM": "WCOM",
        "WCP": "WCOP", "WPB": "WPUB", "WXX": "WXXX",
        // Others
        "COM": "COMM", "ULT": "USLT", "IPL": "IPLS", "MCI": "MCDI",
        "CNT": "PCNT", "POP": "POPM", "GEO": "GEOB",
    ]

    /// A v2.2 tag's frames as v2.3 frames, or `nil` if one has no v2.3
    /// name on the list.
    static func upgradedFrames(_ tag: Tag) -> Data? {
        var out = Data()
        for frame in tag.frames where !frame.body.isEmpty {
            guard let id = v22to23[frame.id] else { return nil }
            out.append(frameHeader(id, size: frame.body.count, version: 3))
            out.append(tag.bytes[frame.body])
        }
        return out
    }

    /// A front-cover `APIC` frame for v2.3 or v2.4: Latin-1, the picture's
    /// MIME type, picture type 3 (front cover), no description.
    static func apicFrame(_ image: Data, version: UInt8) -> Data {
        let isPNG = image.starts(with: [0x89, 0x50, 0x4E, 0x47])
        var body = Data([0x00])
        body.append(Data((isPNG ? "image/png" : "image/jpeg").utf8))
        body.append(contentsOf: [0x00, 0x03, 0x00])
        body.append(image)
        return frameHeader("APIC", size: body.count, version: version) + body
    }

    static func frameHeader(_ id: String, size: Int, version: UInt8) -> Data {
        var header = Data(id.utf8)
        if version == 4 {
            header.append(syncsafeBytes(size))
        } else {
            header.append(contentsOf: [UInt8(size >> 24 & 0xFF), UInt8(size >> 16 & 0xFF),
                                       UInt8(size >> 8 & 0xFF), UInt8(size & 0xFF)])
        }
        header.append(contentsOf: [0, 0])
        return header
    }

    /// A tag of `frames` and `padding` zeros, or `nil` if it's too big.
    static func makeTag(version: UInt8, frames: Data, padding: Int) -> Data? {
        let size = frames.count + padding
        guard size <= 0x0FFF_FFFF, 10 + size <= maximumTagBytes else { return nil }
        var tag = Data([0x49, 0x44, 0x33, version, 0, 0])
        tag.append(syncsafeBytes(size))
        tag.append(frames)
        tag.append(Data(count: padding))
        return tag
    }

    /// A 28-bit number stored 7 bits a byte, or `nil` if a byte has its top bit set.
    static func syncsafe(_ bytes: some Collection<UInt8>) -> Int? {
        var value = 0
        for byte in bytes {
            guard byte < 0x80 else { return nil }
            value = value << 7 | Int(byte)
        }
        return value
    }

    static func syncsafeBytes(_ value: Int) -> Data {
        Data([UInt8(value >> 21 & 0x7F), UInt8(value >> 14 & 0x7F), UInt8(value >> 7 & 0x7F), UInt8(value & 0x7F)])
    }
}
