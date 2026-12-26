//
//  FileArtwork.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Whether a song's own file has a picture inside, as proof (#353): a cover
//  on the card only goes when the file is known to have none. So there are
//  three answers: yes, no, and `nil` for anything uncertain (a file that
//  can't be read, a type not listed here, a tag that can't be understood).
//  `EmbeddedCoverWriter.hasArtwork` can't be the proof: it says "no" for
//  some files that are damaged, and doesn't know WAV and AIFF.
//
//  HOW
//  • MP3 → the ID3 tag at the front (`ID3Cover`).
//  • MPEG-4 → every `covr`; each box on the way must add up.
//  • FLAC → the `PICTURE` block (`FLACTags`).
//  • WAV and AIFF → the ID3 tag in a chunk named `id3 ` or `ID3 `. macOS
//    doesn't say whether these files have a picture. Their chunks must add
//    up to the size in the header and the file's end, or the answer is `nil`:
//    a file that was cut off may have lost its tag.
//    Music writes artwork into an AIFF, but not into a WAV: it keeps that
//    only in its library. So for a WAV with artwork in Music the answer is
//    "no" all the same, and only Music's own answer keeps its cover
//    (`LostArtwork`).
//
//  SAFETY
//  Reads only. Nothing here writes a file.
//

import Foundation

/// Reading whether a song's file has a picture, three ways.
enum FileArtwork {

    /// MPEG-4 types, with the copy-protected songs `MP4Cover` leaves alone:
    /// only their audio is protected, not their tags.
    static let mpeg4Extensions: Set<String> = MP4Cover.extensions.union(["m4p"])
    static let waveExtensions: Set<String> = ["wav", "wave"]
    static let aiffExtensions: Set<String> = ["aif", "aiff", "aifc"]

    /// `true` for a WAV: Music keeps its artwork only in its own library.
    static func isWave(_ track: Track) -> Bool {
        waveExtensions.contains(track.fileURL?.pathExtension.lowercased() ?? "")
    }

    /// `true` or `false` if it's certain, else `nil`. Cached by file and date.
    @Sendable static func isInFile(of track: Track) -> Bool? {
        guard track.mayOpenFile, let url = track.fileURL else { return nil }
        return AudioFormatReader.shared.artworkProof(url, modified: track.modifiedDate)
    }

    static func isIn(_ url: URL) -> Bool? {
        guard let file = FileSource(url) else { return nil }
        return isIn(file, fileExtension: url.pathExtension)
    }

    static func isIn(_ source: some ByteSource, fileExtension: String) -> Bool? {
        // Too short for any song, or not readable at all.
        guard let start = source.read(offset: 0, count: 12), start.count == 12 else { return nil }
        let type = fileExtension.lowercased()
        if ID3Cover.extensions.contains(type) { return ID3Cover.hasArtwork(in: source) }
        if FLACTags.handles("song.\(type)") { return FLACTags.hasArtwork(in: source) }
        if mpeg4Extensions.contains(type) { return isInMPEG4(source) }
        if waveExtensions.contains(type) {
            return isInChunks(source, start: start, form: "RIFF", types: ["WAVE"], isBigEndian: false)
        }
        if aiffExtensions.contains(type) {
            return isInChunks(source, start: start, form: "FORM", types: ["AIFF", "AIFC"], isBigEndian: true)
        }
        return nil
    }

    // MARK: - MPEG-4

    /// `moov › udta › meta › ilst › covr`, as `MP4Cover.hasArtwork`, but
    /// `nil` if a box on the way doesn't add up.
    private static func isInMPEG4(_ source: some ByteSource) -> Bool? {
        guard let data = try? MP4Cover.readMoov(source).data else { return nil }
        /// The children of `type` in each of `ranges`.
        func contents(of type: String, in ranges: [Range<Int>]) -> [MP4Cover.Box]? {
            var found: [MP4Cover.Box] = []
            for range in ranges {
                var offset = range.lowerBound
                while offset + 8 <= range.upperBound {
                    let size = Int(MP4Cover.readUInt32(data, offset))
                    // A list may end in a 32-bit zero (QuickTime's `udta`).
                    if size == 0, range.upperBound - offset < 12 { break }
                    guard size >= 8, offset + size <= range.upperBound else { return nil }
                    if MP4Cover.fourCC(data, offset + 4) == type {
                        found.append(MP4Cover.Box(offset: offset, headerSize: 8, size: size))
                    }
                    offset += size
                }
            }
            return found
        }
        guard let udta = contents(of: "udta", in: [8..<data.count]),
              let meta = contents(of: "meta", in: udta.map { $0.contentStart..<$0.end }) else { return nil }
        var lists: [Range<Int>] = []
        for box in meta {
            let start = MP4Cover.metaChildrenStart(data, box)
            guard start <= box.end else { return nil }
            lists.append(start..<box.end)
        }
        guard let ilst = contents(of: "ilst", in: lists),
              let covers = contents(of: "covr", in: ilst.map { $0.contentStart..<$0.end }) else { return nil }
        return !covers.isEmpty
    }

    // MARK: - WAV and AIFF

    /// Looks in the ID3 chunks of a chunked file: a 12-byte header (`form`,
    /// size, type), then chunks (name, size, contents, and a zero byte after
    /// an odd size).
    private static func isInChunks(_ source: some ByteSource, start: Data, form: String, types: Set<String>,
                                   isBigEndian: Bool) -> Bool? {
        func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }
        func number(_ data: Data) -> UInt64 {
            (isBigEndian ? Array(data) : data.reversed()).reduce(0) { $0 << 8 | UInt64($1) }
        }
        // A WAV over 4 GB (`RF64`) isn't read.
        guard text(start.prefix(4)) == form, types.contains(text(start.suffix(4))) else { return nil }
        let end = 8 + number(start.dropFirst(4).prefix(4))
        // One byte more or less: the last chunk's zero byte, left out or not counted.
        guard end >= 12, end <= source.size + 1, source.size <= end + 1 else { return nil }

        var isCertain = true
        var offset: UInt64 = 12
        while offset + 8 <= source.size {
            guard let header = source.read(offset: offset, count: 8), header.count == 8,
                  header.prefix(4).allSatisfy({ (0x20...0x7E).contains($0) }) else { return nil }
            let size = number(header.suffix(4)), contents = offset + 8
            guard contents + size <= source.size else { return nil }
            if text(header.prefix(4)).lowercased() == "id3 " {
                let part = PartSource(base: source, start: contents, size: size)
                if let tag = try? ID3Cover.readTag(part) {
                    if tag.hasCover { return true }
                } else {
                    isCertain = false   // No tag in it, or one that isn't understood.
                }
            }
            offset = contents + size
            if size % 2 == 1, offset < source.size {
                guard source.read(offset: offset, count: 1) == Data([0]) else { return nil }
                offset += 1
            }
        }
        // Bytes left over that are no chunk.
        guard offset + 1 >= source.size else { return nil }
        return isCertain ? false : nil
    }

    /// Part of a file, read as if it were all of it.
    private struct PartSource<Base: ByteSource>: ByteSource {
        let base: Base
        let start: UInt64
        let size: UInt64

        func read(offset: UInt64, count: Int) -> Data? {
            guard offset <= size else { return nil }
            return base.read(offset: start + offset, count: Int(Swift.min(UInt64(count), size - offset)))
        }
    }
}
