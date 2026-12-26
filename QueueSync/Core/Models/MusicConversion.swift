//
//  MusicConversion.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  The General tab's Conversion section (#14, #118), like the Options on
//  Finder's iPod page: "Convert songs the [player] can't play to [format]" and "Convert
//  higher bit rate songs to [AAC or MP3 at a bitrate]" (AAC by default, MP3
//  on a player that plays MP3 but not AAC; #130, #166). Both off by
//  default; songs are then copied as they are, as before conversion
//  existed.
//
//  HOW IT FITS
//      KnownDevice.musicConversion (saved at once, like covers)
//          ──▶ AudioOutputChooser (songs only) ──▶ .convert(ConversionTarget)
//          ──▶ CardFileSystem.convertFromMac
//  Audiobooks and podcast episodes are never converted.
//

import Foundation

/// What a song is converted to.
struct ConversionTarget: Codable, Hashable, Sendable {

    /// AAC, MP3, Apple Lossless, FLAC or WAV (`AudioEncoders.available`).
    var format: AudioFormat
    /// The AAC or MP3 bit rate in kbps; `nil` for lossless formats.
    var bitrate: Int?
    /// The player's sample rate and bit depth limits the copy is made
    /// within (#165); `nil` on a player with none. Set by
    /// `AudioOutputChooser`, never saved in the settings.
    var limits: AudioLimits? = nil

    /// The same target, made within `limits` (none: `nil`, so targets on
    /// most players compare as before).
    func limited(to limits: AudioLimits) -> ConversionTarget {
        var target = self
        target.limits = limits.isNone ? nil : limits
        return target
    }

    /// AAC at a bit rate.
    static func aac(_ kbps: Int) -> ConversionTarget { ConversionTarget(format: .aac, bitrate: kbps) }
    /// MP3 at a bit rate (#130).
    static func mp3(_ kbps: Int) -> ConversionTarget { ConversionTarget(format: .mp3, bitrate: kbps) }
    static let alac = ConversionTarget(format: .alac, bitrate: nil)
    static let flac = ConversionTarget(format: .flac, bitrate: nil)
    static let wav = ConversionTarget(format: .wav, bitrate: nil)

    /// The SF Symbol beside a song that's converted.
    static let symbolName = "arrow.triangle.2.circlepath"

    /// The extension a converted file gets on the card (no dot).
    var cardExtension: String {
        switch format {
        case .wav: return "wav"
        case .flac: return "flac"
        case .mp3: return "mp3"
        default: return "m4a"
        }
    }

    /// e.g. "AAC 256 kbps", "MP3 256 kbps", "Apple Lossless", "FLAC", "WAV".
    var displayName: String {
        switch format {
        case .aac: return "AAC \(bitrate ?? MusicConversion.defaultBitrate) kbps"
        case .mp3: return "MP3 \(bitrate ?? MusicConversion.defaultBitrate) kbps"
        case .alac: return "Apple Lossless"
        default: return format.displayName
        }
    }

    /// `true` if `track` is already in this lossless format: only its
    /// sample rate or bit depth changes, to fit the player's limits.
    func isResampling(_ track: Track) -> Bool {
        !format.isLossyTarget && track.fileURL?.pathExtension.lowercased() == cardExtension
    }

    /// What happens to `track`, e.g. "Converted to AAC 256 kbps", or
    /// "Resampled" when it stays in its own format.
    func label(for track: Track) -> String {
        isResampling(track) ? "Resampled" : "Converted to \(displayName)"
    }

    /// The same target with the bit rate only kept where it means something.
    var normalized: ConversionTarget {
        format.isLossyTarget
            ? ConversionTarget(format: format, bitrate: bitrate ?? MusicConversion.defaultBitrate, limits: limits)
            : ConversionTarget(format: format, bitrate: nil, limits: limits)
    }
}

extension AudioFormat {
    /// `true` for the formats QueueSync writes at a bit rate: AAC and MP3.
    var isLossyTarget: Bool { self == .aac || self == .mp3 }
}

/// The formats QueueSync can write.
enum AudioEncoders {

    /// What QueueSync makes, in menu order: AAC, Apple Lossless and WAV
    /// by the Mac's own encoders, FLAC by AudioToolbox's FLAC encoder with
    /// our own tags (`FLACTags`), MP3 by LAME with our own ID3 tag
    /// (`MP3Encoder`, `ID3Tags`; #130).
    static let available: [AudioFormat] = [.aac, .mp3, .alac, .flac, .wav]

    /// The AAC and MP3 bit rates offered, as Finder's AAC ones.
    static let aacBitrates = [128, 192, 256, 320]

    /// The smaller format "Convert higher bit rate songs" makes on a
    /// player that plays `playable` until the user picks one (#166): AAC,
    /// else MP3 on a player that plays MP3 but not AAC (#130); `nil` if it
    /// plays neither.
    static func shrinkFormat(playable: some Sequence<AudioFormat>) -> AudioFormat? {
        let played = Set(playable)
        if played.contains(.aac) { return .aac }
        return played.contains(.mp3) ? .mp3 : nil
    }

    /// The formats songs can be converted to for a player: what it plays
    /// that the Mac can write.
    static func targets(playable: some Sequence<AudioFormat>) -> [AudioFormat] {
        let played = Set(playable)
        return available.filter(played.contains)
    }

    /// What songs the player can't play become until the user picks a
    /// format: MP3 256 kbps on a player that plays MP3 but not AAC (#130,
    /// small files for small players, decided 2026-12-09); FLAC on a player
    /// that plays it but not Apple Lossless (lossless, with tags and a
    /// cover; #129); else the first target (AAC 256 kbps on a player that
    /// plays AAC). `nil` if there's none.
    static func firstChoice(playable: some Sequence<AudioFormat>) -> ConversionTarget? {
        let played = Set(playable)
        let formats = targets(playable: played)
        if played.contains(.mp3), !played.contains(.aac) { return .mp3(MusicConversion.defaultBitrate) }
        if formats.contains(.flac), !played.contains(.alac) { return .flac }
        return formats.first.map { ConversionTarget(format: $0, bitrate: nil).normalized }
    }
}

/// The General tab's conversion settings.
struct MusicConversion: Codable, Hashable, Sendable {

    static let defaultBitrate = 256

    /// "Convert songs the [player] can't play to …".
    var convertUnplayable = false
    /// What songs the player can't play become; `nil` until the user picks
    /// one, meaning the player's first choice (`AudioEncoders.firstChoice`).
    var target: ConversionTarget?
    /// "Convert higher bit rate songs to …".
    var shrinkHighBitRate = false
    /// The bit rate for "higher bit rate" songs, in kbps.
    var shrinkBitrate = defaultBitrate
    /// AAC or MP3 for "higher bit rate" songs (#166); `nil` until the user
    /// picks one, meaning the player's default (`AudioEncoders.shrinkFormat`).
    var shrinkFormat: AudioFormat?

    /// What "higher bit rate" songs become on a player that plays
    /// `playable`: the chosen format if the player plays it, else AAC, else
    /// MP3, at the chosen bit rate; `nil` if it plays neither.
    func shrinkTarget(playable: some Sequence<AudioFormat>) -> ConversionTarget? {
        let played = Set(playable)
        let format = shrinkFormat.flatMap { $0.isLossyTarget && played.contains($0) ? $0 : nil }
            ?? AudioEncoders.shrinkFormat(playable: played)
        return format.map { ConversionTarget(format: $0, bitrate: shrinkBitrate) }
    }

    /// What songs the player can't play become on a player that plays
    /// `playable`: the chosen target if the player still plays it, else
    /// the player's first choice; `nil` if the Mac writes nothing it plays.
    func unplayableTarget(playable: some Sequence<AudioFormat>) -> ConversionTarget? {
        let played = Set(playable)
        if let target, AudioEncoders.targets(playable: played).contains(target.format) { return target.normalized }
        return AudioEncoders.firstChoice(playable: played)
    }

    /// Both boxes off: every song is copied as it is.
    var isOff: Bool { !convertUnplayable && !shrinkHighBitRate }

    init(convertUnplayable: Bool = false, target: ConversionTarget? = nil,
         shrinkHighBitRate: Bool = false, shrinkBitrate: Int = defaultBitrate, shrinkFormat: AudioFormat? = nil) {
        self.convertUnplayable = convertUnplayable
        self.target = target
        self.shrinkHighBitRate = shrinkHighBitRate
        self.shrinkBitrate = shrinkBitrate
        self.shrinkFormat = shrinkFormat
    }

    private enum CodingKeys: String, CodingKey {
        case convertUnplayable, target, shrinkHighBitRate, shrinkBitrate, shrinkFormat
    }

    /// Every key optional, so settings saved by another version still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        convertUnplayable = try c.decodeIfPresent(Bool.self, forKey: .convertUnplayable) ?? false
        target = try c.decodeIfPresent(ConversionTarget.self, forKey: .target)
        shrinkHighBitRate = try c.decodeIfPresent(Bool.self, forKey: .shrinkHighBitRate) ?? false
        shrinkBitrate = try c.decodeIfPresent(Int.self, forKey: .shrinkBitrate) ?? Self.defaultBitrate
        shrinkFormat = try? c.decodeIfPresent(AudioFormat.self, forKey: .shrinkFormat)
    }
}

/// How big a converted song will be, before it's made.
enum ConversionEstimate {

    /// Seconds of audio converted per second on an M1 (~2 s for a 3-minute
    /// song at 256 kbps, from the spike on #14). Kept low: a slower Mac or
    /// a lossless output only makes the guess safer.
    static let speedFactor = 90.0

    /// Auto-sync asks first when converting would take longer than this.
    static let autoSyncLimit: Double = 10 * 60

    /// The rough time to convert some songs, in seconds.
    static func seconds(_ copies: [CopyOperation]) -> Double {
        copies.filter { $0.conversion != nil }.reduce(0) { $0 + $1.track.durationSeconds } / speedFactor
    }

    /// Converting shorter than this isn't worth a mention in the Ready to
    /// Sync summary (#144).
    static let mentionLimit: Double = 60

    /// The rough time in words, rounded to minutes: "about 1 minute",
    /// "about 20 minutes", "about 1 hour 5 minutes".
    static func wording(seconds: Double) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        let hours = minutes / 60, rest = minutes % 60
        guard hours > 0 else { return "about \(pluralized(minutes, "minute"))" }
        return rest == 0 ? "about \(pluralized(hours, "hour"))"
            : "about \(pluralized(hours, "hour")) \(pluralized(rest, "minute"))"
    }

    /// Container overhead on top of the audio (tags, index, artwork aside).
    private static let overhead: UInt64 = 64 * 1024

    /// The estimated size of `track` converted to `target`.
    ///
    /// AAC and MP3 are exact enough (constant bit rate × length). Apple Lossless and
    /// FLAC are guessed at 60% of 16-bit stereo at the source's rate. WAV is
    /// stereo at the source's rate and bit depth (mono songs come out at
    /// half). The real size is recorded in the manifest once the song is made.
    ///
    /// - Side effects: For WAV, may open the song file once to read its bit
    ///   depth from the header (`AudioFormatReader`, cached).
    static func bytes(_ track: Track, _ target: ConversionTarget,
                      reader: AudioFormatReader = .shared) -> UInt64 {
        let seconds = max(0, track.durationSeconds)
        let rate = target.limits?.sampleRate(fitting: Double(track.sampleRate ?? 44_100))
            ?? Double(track.sampleRate ?? 44_100)
        let pcm16 = UInt64(seconds * rate * 2 * 2)
        switch target.format {
        case .aac, .mp3:
            let kbps = Double(target.bitrate ?? MusicConversion.defaultBitrate)
            return UInt64(seconds * kbps * 1000 / 8) + overhead
        case .alac, .flac:
            return UInt64(Double(pcm16) * 0.6) + overhead
        default:
            return pcm16 * UInt64(wavBitDepth(track, limits: target.limits ?? .none, reader: reader)) / 16 + 44
        }
    }

    /// The bit depth `track` gets as a WAV (#262), as `AudioConverter` makes
    /// it. The file is only opened when it could be deeper than 16 bits and
    /// the player plays that.
    private static func wavBitDepth(_ track: Track, limits: AudioLimits, reader: AudioFormatReader) -> Int {
        guard limits.bitDepth(fitting: 24) > 16, track.mayOpenFile, let url = track.fileURL,
              AudioFormat.candidates(forExtension: url.pathExtension).contains(where: { !$0.isLossyTarget })
        else { return 16 }
        let shape = reader.shape(of: url, modified: track.modifiedDate)
        return limits.bitDepth(fitting: AudioConverter.losslessBitDepth(shape?.bitDepth))
    }
}
