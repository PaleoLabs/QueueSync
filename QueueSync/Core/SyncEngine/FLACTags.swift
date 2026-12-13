//
//  FLACTags.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  FLAC tags and covers (#129, #111 step 4). Adds a cover picture to the
//  card copy of a FLAC file for players that show only artwork stored
//  inside the file, and writes the tags (Vorbis comments) into the FLAC
//  files QueueSync's converter makes: AudioToolbox's FLAC encoder writes
//  none. Works on any FLAC file, not only QueueSync's own, ready for music
//  from a folder (#83). Also tells whether a FLAC already has a cover.
//
//  HOW
//  A FLAC file is "fLaC", metadata blocks, then audio frames. Each block
//  has a 4-byte header: a last-block flag and a type (0 STREAMINFO,
//  1 PADDING, 4 VORBIS_COMMENT, 6 PICTURE…), then a 24-bit length.
//  `pieces(…)` makes new metadata and returns the copy as pieces: "fLaC"
//  and the new blocks, then the audio frames byte for byte. Frames hold no
//  file offsets (a SEEKTABLE counts from the first frame), so the audio
//  moving is harmless.
//  • Every block is kept, in order, except PADDING.
//  • Tags given (QueueSync made the file): the VORBIS_COMMENT block is
//    replaced (or added after STREAMINFO), keeping its vendor string.
//  • A cover given and the file has no PICTURE block: a front-cover
//    PICTURE goes after the tags. A file with a picture of its own keeps
//    it, and gets no second one.
//  • Padding: if the new blocks fit in the old metadata's space the audio
//    stays where it was and the rest is padding; otherwise fresh padding.
//  • A STREAMINFO that says 0 samples gets the real count when it's given.
//
//  REFUSED (the song is copied as it is)
//  • Nothing to change (a cover of its own and no tags to write).
//  • A file that doesn't start "fLaC" (an ID3 tag in front included),
//    whose first block isn't STREAMINFO, with a block of type 127 or one
//    running past the end, or with metadata over 16 MB.
//  • A cover too big for one block (16 MB).
//
//  SAFETY
//  Reads the source file only. Nothing here writes a file.
//

import Foundation
import ImageIO

/// Vorbis comments for a FLAC file QueueSync made: field name and value,
/// in order. Names are upper case (`TITLE`, `ARTIST`…).
struct FLACComments: Sendable, Equatable {
    var fields: [(name: String, value: String)]

    static func == (a: FLACComments, b: FLACComments) -> Bool {
        a.fields.map(\.name) == b.fields.map(\.name) && a.fields.map(\.value) == b.fields.map(\.value)
    }

    /// The library's tags as Vorbis comments (the names most players read).
    init(_ tags: ConversionTags) {
        var fields: [(String, String)] = [("TITLE", tags.title)]
        func add(_ name: String, _ value: String?) {
            if let value, !value.isEmpty { fields.append((name, value)) }
        }
        add("ARTIST", tags.artist)
        add("ALBUMARTIST", tags.albumArtist)
        add("ALBUM", tags.album)
        if tags.trackNumber > 0 { add("TRACKNUMBER", String(tags.trackNumber)) }
        if tags.trackCount > 0 { add("TRACKTOTAL", String(tags.trackCount)) }
        if tags.discNumber > 0 { add("DISCNUMBER", String(tags.discNumber)) }
        if tags.discCount > 0 { add("DISCTOTAL", String(tags.discCount)) }
        add("DATE", tags.year.map { String($0) })
        add("GENRE", tags.genre)
        add("COMPOSER", tags.composer)
        if tags.isCompilation { add("COMPILATION", "1") }
        // Sort names, grouping, comments, BPM (#197).
        add("TITLESORT", tags.sortTitle)
        add("ARTISTSORT", tags.sortArtist)
        add("ALBUMSORT", tags.sortAlbum)
        add("ALBUMARTISTSORT", tags.sortAlbumArtist)
        add("COMPOSERSORT", tags.sortComposer)
        add("GROUPING", tags.grouping)
        add("COMMENT", tags.comments)
        add("BPM", tags.bpm.flatMap { $0 > 0 ? String($0) : nil })
        // From the song file (#197).
        for field in SourceTagField.allCases { add(field.vorbis, tags.file[field]) }
        add("MOVEMENT", tags.file.movementNumber.map { String($0) })
        add("MOVEMENTTOTAL", tags.file.movementCount.map { String($0) })
        add("LYRICS", tags.lyrics)
        self.fields = fields.map { (name: $0.0, value: $0.1) }
    }

    init(fields: [(name: String, value: String)]) { self.fields = fields }
}

/// Reading and writing FLAC tags and covers.
enum FLACTags {

    /// Extensions this writer handles.
    static let extensions: Set<String> = ["flac"]

    /// The largest metadata read into memory.
    static let maximumMetadataBytes = 16 * 1024 * 1024

    /// Padding given when the metadata grows, so a tag editor on the
    /// player's side can add a little without rewriting the file.
    static let padding = 4096

    /// The vendor string of a comment block QueueSync adds.
    static let vendor = "QueueSync"

    /// `true` if the path names a FLAC file.
    static func handles(_ path: String) -> Bool {
        extensions.contains((path as NSString).pathExtension.lowercased())
    }

    // MARK: - Reading

    /// One metadata block: its type and contents (header not included).
    struct Block: Equatable {
        var type: UInt8
        var body: Data
    }

    /// A FLAC file's metadata and where its audio starts.
    struct Metadata: Equatable {
        var blocks: [Block]
        /// Offset of the first audio frame.
        var audioStart: UInt64

        var hasPicture: Bool { blocks.contains { $0.type == BlockType.picture } }
        var comments: Block? { blocks.first { $0.type == BlockType.vorbisComment } }
    }

    enum BlockType {
        static let streamInfo: UInt8 = 0
        static let padding: UInt8 = 1
        static let vorbisComment: UInt8 = 4
        static let picture: UInt8 = 6
        static let invalid: UInt8 = 127
    }

    struct Unreadable: Error {}

    /// Whether the file has a picture of its own, or `nil` if it can't be
    /// read as FLAC.
    static func hasArtwork(_ url: URL) -> Bool? {
        guard let file = FileSource(url) else { return nil }
        return hasArtwork(in: file)
    }

    static func hasArtwork(in source: some ByteSource) -> Bool? {
        (try? readMetadata(source))?.hasPicture
    }

    /// The file's metadata blocks.
    /// - Throws: `Unreadable` if it isn't FLAC this writer accepts.
    static func readMetadata(_ source: some ByteSource) throws -> Metadata {
        guard source.read(offset: 0, count: 4) == Data("fLaC".utf8) else { throw Unreadable() }
        var offset: UInt64 = 4
        var blocks: [Block] = []
        while true {
            guard let header = source.read(offset: offset, count: 4), header.count == 4 else { throw Unreadable() }
            let bytes = [UInt8](header)
            let isLast = bytes[0] & 0x80 != 0, type = bytes[0] & 0x7F
            let length = UInt64(bytes[1]) << 16 | UInt64(bytes[2]) << 8 | UInt64(bytes[3])
            guard type != BlockType.invalid, blocks.isEmpty == (type == BlockType.streamInfo),
                  offset + 4 + length <= source.size,
                  offset + 4 + length <= UInt64(maximumMetadataBytes) else { throw Unreadable() }
            guard let body = source.read(offset: offset + 4, count: Int(length)),
                  body.count == Int(length) else { throw Unreadable() }
            blocks.append(Block(type: type, body: body))
            offset += 4 + length
            if isLast { break }
        }
        guard blocks.first?.body.count == 34 else { throw Unreadable() }
        return Metadata(blocks: blocks, audioStart: offset)
    }

    // MARK: - Writing

    /// The new file with `cover` added (when it has none) and `comments`
    /// written, or `nil` if nothing should change (see the file header).
    static func pieces(for url: URL, cover: Data?, comments: FLACComments? = nil,
                       totalSamples: UInt64? = nil) -> [CopyPiece]? {
        guard let file = FileSource(url) else { return nil }
        return pieces(for: file, cover: cover, comments: comments, totalSamples: totalSamples)
    }

    static func pieces(for source: some ByteSource, cover: Data?, comments: FLACComments? = nil,
                       totalSamples: UInt64? = nil) -> [CopyPiece]? {
        guard var metadata = try? readMetadata(source) else { return nil }
        let addCover = cover != nil && !metadata.hasPicture
        let fixSamples = totalSamples.map { $0 > 0 && streamInfoSamples(metadata.blocks[0].body) == 0 } ?? false
        guard addCover || comments != nil || fixSamples else { return nil }
        let oldSpace = metadata.audioStart - 4

        if fixSamples, let totalSamples {
            metadata.blocks[0].body = settingSamples(metadata.blocks[0].body, totalSamples)
        }
        var blocks = metadata.blocks.filter { $0.type != BlockType.padding }
        if let comments {
            let vendor = metadata.comments.flatMap(vendorString) ?? Self.vendor
            let block = Block(type: BlockType.vorbisComment, body: commentBody(vendor: vendor, comments))
            if let index = blocks.firstIndex(where: { $0.type == BlockType.vorbisComment }) {
                // FLAC allows one comment block: this replaces the first,
                // and any others go.
                blocks[index] = block
                blocks = blocks.enumerated()
                    .filter { $0.offset == index || $0.element.type != BlockType.vorbisComment }.map(\.element)
            } else {
                blocks.insert(block, at: 1)
            }
        }
        if addCover, let cover {
            let picture = pictureBody(cover)
            let after = blocks.lastIndex { $0.type == BlockType.vorbisComment } ?? 0
            blocks.insert(Block(type: BlockType.picture, body: picture), at: after + 1)
        }
        guard blocks.allSatisfy({ $0.body.count < 1 << 24 }) else { return nil }

        // Padding: keep the audio where it was if the blocks fit.
        let used = blocks.reduce(UInt64(0)) { $0 + 4 + UInt64($1.body.count) }
        let paddingBytes = used + 4 <= oldSpace ? oldSpace - used - 4 : UInt64(padding)
        blocks.append(Block(type: BlockType.padding, body: Data(count: Int(paddingBytes))))

        var head = Data("fLaC".utf8)
        for (index, block) in blocks.enumerated() {
            let length = block.body.count
            head.append((index == blocks.count - 1 ? 0x80 : 0) | block.type)
            head.append(contentsOf: [UInt8(length >> 16 & 0xFF), UInt8(length >> 8 & 0xFF), UInt8(length & 0xFF)])
            head.append(block.body)
        }
        return [.bytes(head), .source(offset: metadata.audioStart, length: source.size - metadata.audioStart)]
    }

    // MARK: - Block contents

    /// STREAMINFO's total samples (36 bits).
    static func streamInfoSamples(_ body: Data) -> UInt64 {
        let b = [UInt8](body)
        guard b.count == 34 else { return 0 }
        return UInt64(b[13] & 0x0F) << 32 | UInt64(b[14]) << 24 | UInt64(b[15]) << 16 | UInt64(b[16]) << 8
            | UInt64(b[17])
    }

    /// STREAMINFO's MD5 of the decoded audio (all zeros if not known).
    static func streamInfoMD5(_ body: Data) -> Data {
        body.count == 34 ? Data(body.suffix(16)) : Data()
    }

    private static func settingSamples(_ body: Data, _ samples: UInt64) -> Data {
        var b = [UInt8](body)
        let s = min(samples, (1 << 36) - 1)
        b[13] = b[13] & 0xF0 | UInt8(s >> 32 & 0x0F)
        b[14] = UInt8(s >> 24 & 0xFF); b[15] = UInt8(s >> 16 & 0xFF)
        b[16] = UInt8(s >> 8 & 0xFF); b[17] = UInt8(s & 0xFF)
        return Data(b)
    }

    /// The vendor string of a VORBIS_COMMENT block.
    static func vendorString(_ block: Block) -> String? {
        let b = [UInt8](block.body)
        guard b.count >= 4 else { return nil }
        let length = Int(UInt32(b[0]) | UInt32(b[1]) << 8 | UInt32(b[2]) << 16 | UInt32(b[3]) << 24)
        guard 4 + length <= b.count else { return nil }
        return String(bytes: b[4..<(4 + length)], encoding: .utf8)
    }

    /// The fields of a VORBIS_COMMENT block, or `nil` if it doesn't parse.
    static func commentFields(_ block: Block) -> [String]? {
        let b = [UInt8](block.body)
        var i = 0
        func u32() -> Int? {
            guard i + 4 <= b.count else { return nil }
            defer { i += 4 }
            return Int(UInt32(b[i]) | UInt32(b[i + 1]) << 8 | UInt32(b[i + 2]) << 16 | UInt32(b[i + 3]) << 24)
        }
        guard let vendorLength = u32(), i + vendorLength <= b.count else { return nil }
        i += vendorLength
        guard let count = u32() else { return nil }
        var fields: [String] = []
        for _ in 0..<count {
            guard let length = u32(), i + length <= b.count,
                  let field = String(bytes: b[i..<(i + length)], encoding: .utf8) else { return nil }
            fields.append(field)
            i += length
        }
        return fields
    }

    private static func commentBody(vendor: String, _ comments: FLACComments) -> Data {
        var data = Data()
        func u32(_ n: Int) { data.append(contentsOf: withUnsafeBytes(of: UInt32(n).littleEndian, Array.init)) }
        func string(_ s: String) { let bytes = Data(s.utf8); u32(bytes.count); data.append(bytes) }
        string(vendor)
        u32(comments.fields.count)
        for field in comments.fields { string("\(field.name)=\(field.value)") }
        return data
    }

    /// A front-cover PICTURE block. Width and height come from ImageIO; 0
    /// (not known) if it can't read them.
    private static func pictureBody(_ image: Data) -> Data {
        let properties = CGImageSourceCreateWithData(image as CFData, nil)
            .flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) as? [CFString: Any] }
        let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
        let isPNG = image.starts(with: [0x89, 0x50, 0x4E, 0x47])
        var data = Data()
        func u32(_ n: Int) { data.append(contentsOf: withUnsafeBytes(of: UInt32(n).bigEndian, Array.init)) }
        let mime = Data((isPNG ? "image/png" : "image/jpeg").utf8)
        u32(3)                      // front cover
        u32(mime.count); data.append(mime)
        u32(0)                      // no description
        u32(width); u32(height)
        u32(24)                     // colour depth
        u32(0)                      // not indexed
        u32(image.count); data.append(image)
        return data
    }
}
