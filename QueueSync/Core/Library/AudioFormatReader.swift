//
//  AudioFormatReader.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  Tells which of the five audio formats a file holds. The extension says
//  it for most files; an MPEG-4 file (`.m4a`, `.m4b`, `.mp4`) may hold AAC
//  or Apple Lossless, so for those the file's header is read with
//  AudioToolbox. Results are kept in memory by file and modified date, so
//  a file is read once while it doesn't change.
//
//  Music's own "kind" text isn't used: it's localised and may change.
//

import AudioToolbox
import Foundation

/// Reads files' audio formats. One shared reader keeps the cache for the
/// whole app; tests make their own.
final class AudioFormatReader: @unchecked Sendable {

    static let shared = AudioFormatReader()

    private struct Key: Hashable {
        let url: URL
        let modified: Date?
    }

    private let lock = NSLock()
    private var cache: [Key: AudioFormat?] = [:]
    /// How many files have been opened, for tests.
    private(set) var readCount = 0

    init() {}

    /// The format inside an MPEG-4 file, AAC or Apple Lossless, or `nil` if
    /// the file can't be opened or holds something else.
    ///
    /// - Parameters:
    ///   - url: The file on the Mac.
    ///   - modified: Its modified date, if known; a new date reads it again.
    /// - Side effects: Opens the file once (header only) unless cached.
    func mpeg4Format(of url: URL, modified: Date?) -> AudioFormat? {
        let key = Key(url: url, modified: modified)
        if let cached = lock.withLock({ cache[key] }) { return cached }
        let format = Self.read(url)
        lock.withLock {
            cache[key] = format
            readCount += 1
        }
        return format
    }

    /// Reads the data format from the file's header.
    private static func read(_ url: URL) -> AudioFormat? {
        var file: AudioFileID?
        guard AudioFileOpenURL(url as CFURL, .readPermission, 0, &file) == noErr, let file else { return nil }
        defer { AudioFileClose(file) }
        var description = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard AudioFileGetProperty(file, kAudioFilePropertyDataFormat, &size, &description) == noErr else { return nil }
        switch description.mFormatID {
        case kAudioFormatAppleLossless:
            return .alac
        case kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_HE_V2,
             kAudioFormatMPEG4AAC_LD, kAudioFormatMPEG4AAC_ELD, kAudioFormatMPEG4AAC_ELD_SBR,
             kAudioFormatMPEG4AAC_ELD_V2:
            return .aac
        default:
            return nil
        }
    }
}
