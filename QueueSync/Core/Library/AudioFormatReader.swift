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

    /// Answers "can't tell" without opening anything, for a song whose file
    /// mustn't be opened (`Track.mayOpenFile`). It keeps nothing, so the file
    /// is read once it may be.
    static let closed = AudioFormatReader(opensFiles: false)

    /// `false` only for `closed`.
    let opensFiles: Bool

    private struct Key: Hashable {
        let url: URL
        let modified: Date?
    }

    private let lock = NSLock()
    private var cache: [Key: AudioFormat?] = [:]
    private var bitRates: [Key: Int?] = [:]
    private var artwork: [Key: Bool] = [:]
    private var artworkProofs: [Key: Bool] = [:]
    private var shapes: [Key: AudioShape?] = [:]
    /// How many files have been opened, for tests.
    private(set) var readCount = 0

    init(opensFiles: Bool = true) {
        self.opensFiles = opensFiles
    }

    /// The format inside an MPEG-4 file, AAC or Apple Lossless, or `nil` if
    /// the file can't be opened or holds something else.
    ///
    /// - Parameters:
    ///   - url: The file on the Mac.
    ///   - modified: Its modified date, if known; a new date reads it again.
    /// - Side effects: Opens the file once (header only) unless cached.
    func mpeg4Format(of url: URL, modified: Date?) -> AudioFormat? {
        guard opensFiles else { return nil }
        let key = Key(url: url, modified: modified)
        if let cached = lock.withLock({ cache[key] }) { return cached }
        let format = Self.read(url)
        lock.withLock {
            cache[key] = format
            readCount += 1
        }
        return format
    }

    /// A file's bit rate in kbps, read from its header, or `nil` if it
    /// can't be told. For "Convert higher bit rate songs" when the library
    /// doesn't say (#118).
    ///
    /// - Side effects: Opens the file once (header only) unless cached.
    func bitRate(of url: URL, modified: Date?) -> Int? {
        guard opensFiles else { return nil }
        let key = Key(url: url, modified: modified)
        if let cached = lock.withLock({ bitRates[key] }) { return cached }
        let kbps = Self.readBitRate(url)
        lock.withLock {
            bitRates[key] = kbps
            readCount += 1
        }
        return kbps
    }

    /// Whether the file has artwork of its own (embedded covers, #111):
    /// MPEG-4 files and MP3s are read with `EmbeddedCoverWriter` (`covr`,
    /// ID3 `APIC`), others (AIFF) with AudioToolbox. A file that can't be read counts as none.
    ///
    /// - Side effects: Opens the file once (header only) unless cached.
    func hasArtwork(_ url: URL, modified: Date?) -> Bool {
        guard opensFiles else { return false }
        let key = Key(url: url, modified: modified)
        if let cached = lock.withLock({ artwork[key] }) { return cached }
        let found = EmbeddedCoverWriter.handles(url.path)
            ? (EmbeddedCoverWriter.hasArtwork(url) ?? false) : Self.readArtwork(url)
        lock.withLock {
            artwork[key] = found
            readCount += 1
        }
        return found
    }

    /// Whether the file is known to have a picture or not (`FileArtwork`),
    /// or `nil` if that's uncertain, which is asked again the next time.
    ///
    /// - Side effects: Opens the file once (header only) unless cached.
    func artworkProof(_ url: URL, modified: Date?) -> Bool? {
        guard opensFiles else { return nil }
        let key = Key(url: url, modified: modified)
        if let cached = lock.withLock({ artworkProofs[key] }) { return cached }
        guard let found = FileArtwork.isIn(url) else { return nil }
        lock.withLock {
            artworkProofs[key] = found
            readCount += 1
        }
        return found
    }

    /// A file's sample rate and bit depth, read from its header, or `nil`
    /// if it can't be opened. For players with audio limits (#165).
    ///
    /// - Side effects: Opens the file once (header only) unless cached.
    func shape(of url: URL, modified: Date?) -> AudioShape? {
        guard opensFiles else { return nil }
        let key = Key(url: url, modified: modified)
        if let cached = lock.withLock({ shapes[key] }) { return cached }
        let shape = Self.readShape(url)
        lock.withLock {
            shapes[key] = shape
            readCount += 1
        }
        return shape
    }

    private static func readShape(_ url: URL) -> AudioShape? {
        var file: AudioFileID?
        guard AudioFileOpenURL(url as CFURL, .readPermission, 0, &file) == noErr, let file else { return nil }
        defer { AudioFileClose(file) }
        var description = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard AudioFileGetProperty(file, kAudioFilePropertyDataFormat, &size, &description) == noErr else { return nil }
        return AudioShape(sampleRate: description.mSampleRate, bitDepth: AudioShape.bitDepth(of: description))
    }

    private static func readArtwork(_ url: URL) -> Bool {
        var file: AudioFileID?
        guard AudioFileOpenURL(url as CFURL, .readPermission, 0, &file) == noErr, let file else { return false }
        defer { AudioFileClose(file) }
        var data: Unmanaged<CFData>?
        var size = UInt32(MemoryLayout<Unmanaged<CFData>?>.size)
        guard AudioFileGetProperty(file, kAudioFilePropertyAlbumArtwork, &size, &data) == noErr,
              let art = data?.takeRetainedValue() else { return false }
        return CFDataGetLength(art) > 0
    }

    private static func readBitRate(_ url: URL) -> Int? {
        var file: AudioFileID?
        guard AudioFileOpenURL(url as CFURL, .readPermission, 0, &file) == noErr, let file else { return nil }
        defer { AudioFileClose(file) }
        var bitsPerSecond: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioFileGetProperty(file, kAudioFilePropertyBitRate, &size, &bitsPerSecond) == noErr,
              bitsPerSecond > 0 else { return nil }
        return Int((Double(bitsPerSecond) / 1000).rounded())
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

/// A file's sample rate and bit depth (#165).
struct AudioShape: Hashable, Sendable {
    var sampleRate: Double
    /// Bits per sample of lossless audio (16, 20, 24 or 32); `nil` for
    /// lossy audio, which has none.
    var bitDepth: Int?

    /// The bit depth a format description tells. Apple Lossless and FLAC
    /// tell it in their flags (their bits per channel is 0); PCM in its
    /// bits per channel; lossy formats not at all.
    static func bitDepth(of description: AudioStreamBasicDescription) -> Int? {
        switch description.mFormatID {
        case kAudioFormatAppleLossless, kAudioFormatFLAC:
            switch description.mFormatFlags {
            case kAppleLosslessFormatFlag_20BitSourceData: return 20
            case kAppleLosslessFormatFlag_24BitSourceData: return 24
            case kAppleLosslessFormatFlag_32BitSourceData: return 32
            default: return 16
            }
        case kAudioFormatLinearPCM:
            return description.mBitsPerChannel > 0 ? Int(description.mBitsPerChannel) : nil
        default:
            return nil
        }
    }
}
