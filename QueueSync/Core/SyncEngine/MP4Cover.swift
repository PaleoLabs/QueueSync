//
//  MP4Cover.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Embedded covers (#111): adds a cover picture to the card copy of an
//  MPEG-4 song (`.m4a`, AAC or Apple Lossless) for players that show only
//  artwork stored inside the file. Also tells whether a file already has
//  a cover of its own.
//
//  HOW
//  An MPEG-4 file is a list of boxes ("atoms"). Tags live in
//  `moov › udta › meta › ilst`; a cover is an `ilst › covr › data` box.
//  `pieces(for:jpeg:)` makes a new `moov` with the cover added (and any
//  missing `udta`, `meta`, `ilst` around it) and returns the new file as
//  pieces: that new `moov`, and byte ranges of the original for every other
//  box. `CardFileSystem.copyFromMac` writes the pieces in one pass, so the
//  audio data is copied byte for byte and the library file is only read.
//
//  When `moov` comes before the audio (`mdat`), the audio moves by the
//  added bytes, so every chunk offset (`stco`, `co64`) past `moov` is
//  moved by the same amount.
//
//  REFUSED (the song is copied as it is, without a cover)
//  • A file that already has a `covr` (QueueSync never replaces artwork).
//  • Fragmented files (`moof`, `mvex`), a `moov` over 64 MB or with a
//    64-bit size, more than one `moov`, or anything that doesn't parse.
//  • A 32-bit chunk offset that would overflow.
//
//  SAFETY
//  Reads the source file only. Nothing here writes a file.
//

import Foundation

/// Reading and adding MPEG-4 covers.
enum MP4Cover {

    /// One part of the new file.
    enum Piece: Sendable, Equatable {
        /// New bytes (the rewritten `moov`).
        case bytes(Data)
        /// Bytes copied from the source file as they are.
        case source(offset: UInt64, length: UInt64)

        var length: UInt64 {
            switch self {
            case .bytes(let data): return UInt64(data.count)
            case .source(_, let length): return length
            }
        }
    }

    /// The largest `moov` read into memory.
    static let maximumMoovBytes: UInt64 = 64 * 1024 * 1024

    /// Extensions this writer handles.
    static let extensions: Set<String> = ["m4a", "m4b", "mp4"]

    /// `true` if the path names an MPEG-4 audio file.
    static func handles(_ path: String) -> Bool {
        extensions.contains((path as NSString).pathExtension.lowercased())
    }

    // MARK: - Reading

    /// Whether the file has a cover of its own (`moov › udta › meta ›
    /// ilst › covr`), or `nil` if it can't be read as MPEG-4.
    static func hasArtwork(_ url: URL) -> Bool? {
        guard let file = FileSource(url) else { return nil }
        return hasArtwork(in: file)
    }

    static func hasArtwork(in source: some ByteSource) -> Bool? {
        guard let moov = try? readMoov(source) else { return nil }
        let data = moov.data
        guard let udta = child("udta", in: data, from: 8, to: data.count),
              let meta = child("meta", in: data, from: udta.contentStart, to: udta.end) else { return false }
        let start = metaChildrenStart(data, meta)
        guard let ilst = child("ilst", in: data, from: start, to: meta.end) else { return false }
        return child("covr", in: data, from: ilst.contentStart, to: ilst.end) != nil
    }

    // MARK: - Adding

    /// The new file with `jpeg` added as its cover, or `nil` if a cover
    /// can't or shouldn't be added (see the file header).
    ///
    /// - Parameters:
    ///   - url: The Mac file. Read only.
    ///   - jpeg: The cover (baseline JPEG; PNG is also recognised).
    static func pieces(for url: URL, jpeg: Data) -> [Piece]? {
        guard let file = FileSource(url) else { return nil }
        return pieces(for: file, jpeg: jpeg)
    }

    static func pieces(for source: some ByteSource, jpeg: Data) -> [Piece]? {
        guard let moov = try? readMoov(source) else { return nil }
        var data = moov.data

        // Find where the cover goes, and the boxes whose sizes grow.
        var grows: [Box] = [Box(offset: 0, headerSize: 8, size: data.count)]
        let insertAt: Int
        let added: Data
        if let udta = child("udta", in: data, from: 8, to: data.count) {
            grows.append(udta)
            if let meta = child("meta", in: data, from: udta.contentStart, to: udta.end) {
                grows.append(meta)
                let start = metaChildrenStart(data, meta)
                if let ilst = child("ilst", in: data, from: start, to: meta.end) {
                    if child("covr", in: data, from: ilst.contentStart, to: ilst.end) != nil { return nil }
                    grows.append(ilst)
                    insertAt = ilst.end
                    added = covrBox(jpeg)
                } else {
                    insertAt = meta.end
                    added = box("ilst", covrBox(jpeg))
                }
            } else {
                insertAt = udta.end
                added = metaBox(jpeg)
            }
        } else {
            insertAt = data.count
            added = box("udta", metaBox(jpeg))
        }

        // Grow the parents (all 32-bit sizes: `child` refuses 64-bit ones
        // below `moov`, and `readMoov` refuses a 64-bit `moov`).
        for parent in grows {
            let size = UInt64(readUInt32(data, parent.offset)) + UInt64(added.count)
            guard size <= UInt64(UInt32.max) else { return nil }
            writeUInt32(&data, parent.offset, UInt32(size))
        }
        data.insert(contentsOf: added, at: insertAt)

        // Audio after `moov` moves by the added bytes.
        let moovEnd = moov.offset + UInt64(moov.data.count)
        guard shiftChunkOffsets(&data, from: 8, to: data.count, after: moovEnd, by: UInt64(added.count)) else {
            return nil
        }

        var out: [Piece] = []
        for top in moov.topLevel {
            if top.offset == moov.offset {
                out.append(.bytes(data))
            } else {
                out.append(.source(offset: top.offset, length: top.length))
            }
        }
        if let last = moov.topLevel.last, last.offset + last.length < source.size {
            out.append(.source(offset: last.offset + last.length, length: source.size - (last.offset + last.length)))
        }
        return out
    }

    // MARK: - Boxes

    /// A box inside the `moov` data.
    struct Box {
        let offset: Int
        let headerSize: Int
        let size: Int
        var contentStart: Int { offset + headerSize }
        var end: Int { offset + size }
    }

    /// A top-level box of the file.
    struct TopLevel: Equatable {
        let type: String
        let offset: UInt64
        let length: UInt64
    }

    struct Moov {
        let offset: UInt64
        let data: Data
        let topLevel: [TopLevel]
    }

    enum ParseError: Error { case unreadable, unsupported }

    /// Lists the top-level boxes and reads `moov`.
    static func readMoov(_ source: some ByteSource) throws -> Moov {
        var offset: UInt64 = 0
        var topLevel: [TopLevel] = []
        var moovAt: UInt64?
        var moovSize: UInt64 = 0
        while offset + 8 <= source.size {
            guard let header = source.read(offset: offset, count: 8), header.count == 8 else {
                throw ParseError.unreadable
            }
            let size32 = UInt64(readUInt32(header, 0))
            let type = fourCC(header, 4)
            var size = size32
            if size32 == 1 {
                guard let large = source.read(offset: offset + 8, count: 8), large.count == 8 else {
                    throw ParseError.unreadable
                }
                size = readUInt64(large, 0)
                if type == "moov" { throw ParseError.unsupported }
            } else if size32 == 0 {
                size = source.size - offset
            }
            guard size >= 8, offset + size <= source.size else { throw ParseError.unreadable }
            if type == "moof" { throw ParseError.unsupported }
            if type == "moov" {
                guard moovAt == nil else { throw ParseError.unsupported }
                moovAt = offset
                moovSize = size
            }
            topLevel.append(TopLevel(type: type, offset: offset, length: size))
            offset += size
        }
        guard topLevel.contains(where: { $0.type == "ftyp" }), let moovAt else { throw ParseError.unreadable }
        guard moovSize <= maximumMoovBytes else { throw ParseError.unsupported }
        guard let data = source.read(offset: moovAt, count: Int(moovSize)), data.count == Int(moovSize) else {
            throw ParseError.unreadable
        }
        if child("mvex", in: data, from: 8, to: data.count) != nil { throw ParseError.unsupported }
        return Moov(offset: moovAt, data: data, topLevel: topLevel)
    }

    /// The first child box of a type between two offsets, or `nil`. Stops
    /// at a box that doesn't fit or has a 64-bit size.
    static func child(_ type: String, in data: Data, from start: Int, to end: Int) -> Box? {
        var offset = start
        while offset + 8 <= end {
            let size = Int(readUInt32(data, offset))
            guard size >= 8, offset + size <= end else { return nil }
            if fourCC(data, offset + 4) == type { return Box(offset: offset, headerSize: 8, size: size) }
            offset += size
        }
        return nil
    }

    /// Where `meta`'s children start: iTunes' `meta` is a full box (4 bytes
    /// of version and flags first); QuickTime's isn't.
    static func metaChildrenStart(_ data: Data, _ meta: Box) -> Int {
        let start = meta.contentStart
        if start + 8 <= meta.end, fourCC(data, start + 4) == "hdlr" { return start }
        return start + 4
    }

    /// Moves every `stco`/`co64` offset at or past `after` by `delta`.
    /// `false` if a 32-bit offset would overflow.
    static func shiftChunkOffsets(_ data: inout Data, from start: Int, to end: Int,
                                  after: UInt64, by delta: UInt64) -> Bool {
        let containers: Set<String> = ["trak", "mdia", "minf", "stbl"]
        var offset = start
        while offset + 8 <= end {
            let size = Int(readUInt32(data, offset))
            guard size >= 8, offset + size <= end else { return true }
            let type = fourCC(data, offset + 4)
            if containers.contains(type) {
                guard shiftChunkOffsets(&data, from: offset + 8, to: offset + size, after: after, by: delta) else {
                    return false
                }
            } else if type == "stco" || type == "co64" {
                let wide = type == "co64"
                let count = Int(readUInt32(data, offset + 12))
                let width = wide ? 8 : 4
                guard offset + 16 + count * width <= offset + size else { return true }
                for index in 0..<count {
                    let at = offset + 16 + index * width
                    let value = wide ? readUInt64(data, at) : UInt64(readUInt32(data, at))
                    guard value >= after else { continue }
                    let moved = value + delta
                    if wide {
                        writeUInt64(&data, at, moved)
                    } else {
                        guard moved <= UInt64(UInt32.max) else { return false }
                        writeUInt32(&data, at, UInt32(moved))
                    }
                }
            }
            offset += size
        }
        return true
    }

    /// `covr › data` holding the picture.
    static func covrBox(_ image: Data) -> Data {
        let isPNG = image.starts(with: [0x89, 0x50, 0x4E, 0x47])
        var payload = Data([0, 0, 0, isPNG ? 14 : 13, 0, 0, 0, 0])
        payload.append(image)
        return box("covr", box("data", payload))
    }

    /// An iTunes `meta` (full box) with its handler and an `ilst` holding the cover.
    static func metaBox(_ image: Data) -> Data {
        var hdlr = Data(count: 8) // version, flags, pre-defined
        hdlr.append(contentsOf: Array("mdirappl".utf8))
        hdlr.append(Data(count: 9)) // reserved, empty name
        var content = Data(count: 4) // version and flags
        content.append(box("hdlr", hdlr))
        content.append(box("ilst", covrBox(image)))
        return box("meta", content)
    }

    static func box(_ type: String, _ content: Data) -> Data {
        var out = Data()
        let size = UInt32(8 + content.count)
        out.append(contentsOf: [UInt8(size >> 24), UInt8(size >> 16 & 0xFF), UInt8(size >> 8 & 0xFF), UInt8(size & 0xFF)])
        out.append(contentsOf: Array(type.utf8))
        out.append(content)
        return out
    }

    // MARK: - Bytes

    static func fourCC(_ data: Data, _ at: Int) -> String {
        let start = data.startIndex + at
        return String(decoding: data[start..<start + 4], as: UTF8.self)
    }

    static func readUInt32(_ data: Data, _ at: Int) -> UInt32 {
        let s = data.startIndex + at
        return UInt32(data[s]) << 24 | UInt32(data[s + 1]) << 16 | UInt32(data[s + 2]) << 8 | UInt32(data[s + 3])
    }

    static func readUInt64(_ data: Data, _ at: Int) -> UInt64 {
        UInt64(readUInt32(data, at)) << 32 | UInt64(readUInt32(data, at + 4))
    }

    static func writeUInt32(_ data: inout Data, _ at: Int, _ value: UInt32) {
        let s = data.startIndex + at
        data[s] = UInt8(value >> 24); data[s + 1] = UInt8(value >> 16 & 0xFF)
        data[s + 2] = UInt8(value >> 8 & 0xFF); data[s + 3] = UInt8(value & 0xFF)
    }

    static func writeUInt64(_ data: inout Data, _ at: Int, _ value: UInt64) {
        writeUInt32(&data, at, UInt32(value >> 32))
        writeUInt32(&data, at + 4, UInt32(value & 0xFFFF_FFFF))
    }
}

// MARK: - Byte sources

/// Something to read bytes from: a file, or `Data` in tests.
protocol ByteSource {
    var size: UInt64 { get }
    func read(offset: UInt64, count: Int) -> Data?
}

extension Data: ByteSource {
    var size: UInt64 { UInt64(count) }
    func read(offset: UInt64, count: Int) -> Data? {
        guard offset <= UInt64(self.count) else { return nil }
        let start = startIndex + Int(offset)
        return Data(self[start..<Swift.min(start + count, endIndex)])
    }
}

/// A file opened read-only.
final class FileSource: ByteSource {
    private let handle: FileHandle
    let size: UInt64

    init?(_ url: URL) {
        guard let handle = try? FileHandle(forReadingFrom: url),
              let end = try? handle.seekToEnd() else { return nil }
        self.handle = handle
        self.size = end
    }

    deinit { try? handle.close() }

    func read(offset: UInt64, count: Int) -> Data? {
        do {
            try handle.seek(toOffset: offset)
            return try handle.read(upToCount: count) ?? Data()
        } catch {
            return nil
        }
    }
}
