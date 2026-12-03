//
//  OldTagCheck.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  Finds MP3s whose tags are ID3v2.2, the version iTunes 7 and earlier
//  wrote. Music reads them fine, but some players (the Shanling Q2 on stock
//  firmware, for one) show these songs under "Unknown Artist" (#56).
//  QueueSync copies song files unchanged, so the fix is in Music:
//  File → Convert → Convert ID3 Tags… → v2.3.
//
//  HOW IT FITS
//  `LibraryModel` runs `oldTagTrackIDs(in:)` in the background after each
//  library read. The sidebar footer counts the songs and Song Info flags
//  one. Reading Music's library itself never opens song files; this check
//  reads only the first 10 bytes of each MP3, and never writes.
//

import Foundation

/// Spots MP3s tagged with ID3v2.2.
enum OldTagCheck {

    /// What the user should do, shown in the footer's tooltip and Song Info.
    /// Player-neutral: the footer shows it with no player chosen.
    static let fixText = "Some players can't read these old MP3 tags (ID3v2.2) and list the songs under Unknown Artist. "
        + "To fix them, select the songs in Music and choose File → Convert → Convert ID3 Tags…, then v2.3. "
        + "The next sync copies them again."

    /// The ID3v2 major version at the start of a file: 2, 3 or 4, or `nil`
    /// when the file has no ID3v2 tag or can't be read.
    ///
    /// - Parameter url: The song file.
    /// - Side effects: Reads the first 10 bytes of the file. Never writes.
    static func id3MajorVersion(of url: URL) -> Int? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let header = try? handle.read(upToCount: 10) else { return nil }
        return id3MajorVersion(header: header)
    }

    /// The ID3v2 major version in a header's first bytes (see above).
    ///
    /// - Parameter header: The file's first bytes ("ID3", major, minor, flags, size).
    static func id3MajorVersion(header: Data) -> Int? {
        let bytes = [UInt8](header.prefix(10))
        guard bytes.count == 10, bytes[0] == 0x49, bytes[1] == 0x44, bytes[2] == 0x33 else { return nil }
        let major = Int(bytes[3])
        return (2...4).contains(major) ? major : nil
    }

    /// The songs, sorted by artist, album, disc, track number and title, as
    /// the footer's popover lists them (#59).
    ///
    /// - Parameters:
    ///   - ids: `oldTagTrackIDs(in:)`'s result.
    ///   - tracks: The library's songs.
    static func sortedTracks(_ ids: Set<PersistentID>, in tracks: [Track]) -> [Track] {
        tracks.filter { ids.contains($0.id) }.sorted { a, b in
            let artist = a.displayArtist.localizedStandardCompare(b.displayArtist)
            if artist != .orderedSame { return artist == .orderedAscending }
            let album = a.displayAlbum.localizedStandardCompare(b.displayAlbum)
            if album != .orderedSame { return album == .orderedAscending }
            if a.discNumber != b.discNumber { return a.discNumber < b.discNumber }
            if a.trackNumber != b.trackNumber { return a.trackNumber < b.trackNumber }
            return a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }

    /// The songs as text for **Copy List**: one "Artist – Album – Title"
    /// line each, in the order given.
    static func listText(_ tracks: [Track]) -> String {
        tracks.map { "\($0.displayArtist) – \($0.displayAlbum) – \($0.title)" }.joined(separator: "\n")
    }

    /// Said under the fix steps: QueueSync only reads Music's library.
    static let cantSelectText = "QueueSync can't select these songs in Music. "
        + "Copy the list to find them there, or select all your MP3s: converting newer tags does no harm."

    /// The songs whose files carry ID3v2.2 tags.
    ///
    /// Only songs that can sync and whose file ends in `.mp3` are read;
    /// other formats don't use ID3.
    ///
    /// - Parameter tracks: The library's songs.
    /// - Returns: Their IDs.
    /// - Side effects: Reads the first 10 bytes of each MP3. Never writes.
    static func oldTagTrackIDs(in tracks: [Track]) -> Set<PersistentID> {
        var ids = Set<PersistentID>()
        for track in tracks where track.isCopyable {
            guard let url = track.fileURL, url.pathExtension.lowercased() == "mp3" else { continue }
            if id3MajorVersion(of: url) == 2 { ids.insert(track.id) }
        }
        return ids
    }
}
