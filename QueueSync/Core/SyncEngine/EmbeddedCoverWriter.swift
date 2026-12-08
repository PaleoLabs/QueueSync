//
//  EmbeddedCoverWriter.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Embedded covers (#111): one place that picks the cover writer for a
//  song's file type, and the pieces both writers return.
//  • `.m4a`, `.m4b`, `.mp4` → `MP4Cover` (`covr` atom).
//  • `.mp3` → `ID3Cover` (ID3v2 `APIC` frame).
//  • `.flac` → `FLACTags` (`PICTURE` block; #129).
//  WAV and AIFF never get a cover.
//
//  HOW
//  A writer reads the library file and returns the card copy as a list of
//  `CopyPiece`s: new bytes (a rewritten `moov`, ID3 tag or FLAC metadata) and byte ranges
//  of the original. `CardFileSystem.copyFromMac` writes them in one pass,
//  so the audio is copied byte for byte.
//
//  SAFETY
//  Reads only. Nothing here writes a file.
//

import Foundation

/// One part of a card copy.
enum CopyPiece: Sendable, Equatable {
    /// New bytes (a rewritten `moov`, ID3 tag or FLAC metadata).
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

/// Picks the cover writer by file type.
enum EmbeddedCoverWriter {

    /// `true` if a cover can be put inside a file with this path's type.
    static func handles(_ path: String) -> Bool {
        MP4Cover.handles(path) || ID3Cover.handles(path) || FLACTags.handles(path)
    }

    /// Whether the file has a cover of its own, or `nil` if its type has no
    /// writer here or it can't be read.
    static func hasArtwork(_ url: URL) -> Bool? {
        if MP4Cover.handles(url.path) { return MP4Cover.hasArtwork(url) }
        if ID3Cover.handles(url.path) { return ID3Cover.hasArtwork(url) }
        if FLACTags.handles(url.path) { return FLACTags.hasArtwork(url) }
        return nil
    }

    /// The copy with `jpeg` inside, or `nil` if a cover can't or shouldn't
    /// be added (the song is then copied as it is).
    static func pieces(for url: URL, jpeg: Data) -> [CopyPiece]? {
        if MP4Cover.handles(url.path) { return MP4Cover.pieces(for: url, jpeg: jpeg) }
        if ID3Cover.handles(url.path) { return ID3Cover.pieces(for: url, jpeg: jpeg) }
        if FLACTags.handles(url.path) { return FLACTags.pieces(for: url, cover: jpeg) }
        return nil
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
