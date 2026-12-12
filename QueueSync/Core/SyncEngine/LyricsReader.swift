//
//  LyricsReader.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Reads the lyrics kept inside a song file: what Music's Get Info ›
//  Lyrics › Custom Lyrics saves (MPEG-4 `©lyr`, ID3 `USLT`), so a
//  converted copy keeps them (#196). The iTunes library framework has no
//  lyrics text (only a content rating), so the file itself is read.
//
//  SAFETY
//  Opens the Mac file read-only through AVFoundation. Nothing is written.
//

import AVFoundation
import Foundation

enum LyricsReader {

    /// The lyrics inside the file at `url`, trimmed, or `nil` if it has
    /// none (or can't be read).
    static func lyrics(in url: URL) async -> String? {
        let asset = AVURLAsset(url: url)
        if let text = try? await asset.load(.lyrics), let lyrics = cleaned(text) { return lyrics }
        // Some files carry lyrics AVFoundation doesn't surface as `lyrics`.
        guard let items = try? await asset.load(.metadata) else { return nil }
        for identifier in [AVMetadataIdentifier.iTunesMetadataLyrics, .id3MetadataUnsynchronizedLyric] {
            for item in AVMetadataItem.metadataItems(from: items, filteredByIdentifier: identifier) {
                if let text = try? await item.load(.stringValue), let lyrics = cleaned(text) { return lyrics }
            }
        }
        return nil
    }

    /// `text` with surrounding blank space removed and line endings made
    /// `\n`, or `nil` if nothing is left.
    static func cleaned(_ text: String) -> String? {
        let unified = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let trimmed = unified.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
