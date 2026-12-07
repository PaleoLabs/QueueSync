//
//  AudioFormat.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The audio formats a player can be said to play (docs/PLAYERS.md §5.1).
//  Apple Music, Apple Books and Podcasts only ever give five (`all`); FLAC
//  is the sixth, one QueueSync writes when converting (#129) but never
//  finds in an Apple library. A format is the audio inside a file, not its
//  extension: a `.m4a` file holds AAC or Apple Lossless.
//
//  HOW IT FITS
//      MusicFeature.playableFormats ──▶ DeviceProfile.playableFormats
//          ──▶ AudioOutput.choose(…) ──▶ copy or skip each file
//  Recognising audio files on the card is a separate, fixed list
//  (`AudioFiles.recognisedExtensions`).
//

import Foundation

/// One audio format. A struct, not an enum, so a definition naming a format
/// this version doesn't know still loads (it just matches no file).
struct AudioFormat: RawRepresentable, Codable, Hashable, Sendable, Comparable {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }

    static let mp3 = AudioFormat(rawValue: "mp3")
    static let aac = AudioFormat(rawValue: "aac")
    /// Apple Lossless.
    static let alac = AudioFormat(rawValue: "alac")
    static let wav = AudioFormat(rawValue: "wav")
    static let aiff = AudioFormat(rawValue: "aiff")
    /// Written by QueueSync's converter (#129); never in an Apple library.
    static let flac = AudioFormat(rawValue: "flac")

    /// The five formats Apple's apps give, in the order shown. What a
    /// player plays when its definition doesn't say: a player that plays
    /// all five never needs a file skipped or converted.
    static let all: [AudioFormat] = [.mp3, .aac, .alac, .wav, .aiff]

    /// Every format QueueSync knows, in the order shown: the five, with
    /// FLAC after Apple Lossless. The wizard's list.
    static let known: [AudioFormat] = [.mp3, .aac, .alac, .flac, .wav, .aiff]

    /// Short name for sentences, e.g. "ALAC".
    var displayName: String {
        switch self {
        case .mp3: return "MP3"
        case .aac: return "AAC"
        case .alac: return "ALAC"
        case .wav: return "WAV"
        case .aiff: return "AIFF"
        case .flac: return "FLAC"
        default: return rawValue.uppercased()
        }
    }

    /// Longer name for a tick box, e.g. "Apple Lossless (ALAC)".
    var longName: String {
        switch self {
        case .mp3: return "MP3"
        case .aac: return "AAC"
        case .alac: return "Apple Lossless (ALAC)"
        case .wav: return "WAV"
        case .aiff: return "AIFF"
        default: return displayName
        }
    }

    /// The formats a file with this extension may hold: one for most, AAC
    /// and Apple Lossless for the MPEG-4 types, none for an extension that
    /// isn't one QueueSync knows.
    static func candidates(forExtension ext: String) -> [AudioFormat] {
        switch ext.lowercased() {
        case "mp3": return [.mp3]
        case "aac", "adts": return [.aac]
        case "m4a", "m4b", "mp4": return [.aac, .alac]
        case "wav", "wave": return [.wav]
        case "aif", "aiff", "aifc": return [.aiff]
        case "flac": return [.flac]
        default: return []
        }
    }

    /// Orders formats as in `known`; unknown ones after, by name.
    static func < (a: AudioFormat, b: AudioFormat) -> Bool {
        let ia = known.firstIndex(of: a) ?? known.count, ib = known.firstIndex(of: b) ?? known.count
        return ia != ib ? ia < ib : a.rawValue < b.rawValue
    }
}

extension Sequence where Element == AudioFormat {
    /// e.g. "AAC or ALAC".
    var namesJoinedWithOr: String {
        let names = sorted().map(\.displayName)
        switch names.count {
        case 0: return ""
        case 1: return names[0]
        default: return names.dropLast().joined(separator: ", ") + " or " + names.last!
        }
    }
}
