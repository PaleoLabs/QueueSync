//
//  AudioOutput.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The one place that decides what happens to an audio file on its way to
//  the card: copy it (and with which extension), convert it, or skip it
//  because the player can't play its format. Songs, audiobook parts and
//  podcast episodes all go through here; only songs are converted (#14,
//  #118), and only when the General tab's Conversion section says so.
//
//  HOW IT FITS
//      DeviceProfile.playableFormats ──▶ AudioOutputChooser
//          ──▶ SelectionResolver (songs), AudiobookPlanner, PodcastPlanner
//          ──▶ CardLayout.preferredPath (the card extension)
//
//  RULE
//  A player that plays all five formats gets every file as it is, without
//  looking at it, exactly as before formats existed. Otherwise the format
//  comes from the extension; an MPEG-4 file is opened only when the player
//  plays one of AAC and Apple Lossless but not the other.
//
//  CONVERSION (songs only)
//  - "Convert songs the player can't play": a song that would be skipped
//    becomes the chosen target (format the player plays and the Mac
//    writes). An unknown format is still skipped.
//  - "Convert higher bit rate songs": a lossless song (ALAC, WAV, AIFF)
//    always, and a lossy one whose bit rate is above the chosen one,
//    becomes AAC at that bit rate. Only on a player that plays AAC.
//  - Both on: an unplayable song the second rule covers becomes AAC at
//    the shrink bit rate (the smaller file wins).
//

import Foundation

/// What happens to one audio file.
enum AudioOutput: Hashable, Sendable {
    /// Copied as it is, with this extension on the card (no dot).
    case copy(cardExtension: String)
    /// Converted to a format the player plays, or a smaller AAC (songs only).
    case convert(ConversionTarget)
    /// Left out: the player can't play it.
    case skip(CantPlay)

    /// The card extension, or `nil` for a skipped file.
    var cardExtension: String? {
        switch self {
        case .copy(let ext): return ext
        case .convert(let target): return target.cardExtension
        case .skip: return nil
        }
    }

    /// What the song is converted to, or `nil` if it's copied as it is or skipped.
    var conversion: ConversionTarget? {
        if case .convert(let target) = self { return target }
        return nil
    }

    /// Why the file is left out, or `nil` if it's copied.
    var cantPlay: CantPlay? {
        if case .skip(let why) = self { return why }
        return nil
    }

    /// The output for one song on the player `profile` describes.
    static func choose(for track: Track, profile: DeviceProfile,
                       conversion: MusicConversion? = nil) -> AudioOutput {
        AudioOutputChooser(profile: profile, conversion: conversion).choose(for: track)
    }
}

/// Why a file is left out: the player doesn't play its format.
struct CantPlay: Hashable, Sendable {
    /// The file's format, or the formats it may be (an MPEG-4 file not
    /// opened because the player plays neither); empty if it couldn't be
    /// told.
    let formats: [AudioFormat]
    /// The player's short name, for sentences.
    let playerName: String

    /// e.g. "Can't play on Walkman: ALAC".
    var reason: String {
        formats.isEmpty
            ? "Can't tell its audio format, so it isn't copied to the \(playerName)"
            : "Can't play on \(playerName): \(formats.namesJoinedWithOr)"
    }

    /// The SF Symbol shown beside an item the player can't play.
    static let symbolName = "speaker.slash"

    /// e.g. "ALAC", or "Unknown format", for grouping.
    var formatName: String { formats.isEmpty ? "Unknown format" : formats.namesJoinedWithOr }
}

/// A song, audiobook or episode left out because the player can't play it.
struct Unplayable<Item: Hashable & Sendable>: Hashable, Sendable {
    let item: Item
    let why: CantPlay
}

extension Unplayable: Identifiable where Item: Identifiable {
    var id: Item.ID { item.id }
}

/// Picks each file's output for one player.
struct AudioOutputChooser: Sendable {

    /// Formats the player plays.
    let playable: Set<AudioFormat>
    /// The player's short name, for `CantPlay`.
    let playerName: String
    /// The General tab's conversion settings; `nil` or both off copies songs as
    /// they are. Never applies to books or episodes.
    let conversion: MusicConversion?
    let reader: AudioFormatReader

    init(playable: some Sequence<AudioFormat>, playerName: String, conversion: MusicConversion? = nil,
         reader: AudioFormatReader = .shared) {
        self.playable = Set(playable)
        self.playerName = playerName
        self.conversion = conversion?.isOff == false ? conversion : nil
        self.reader = reader
    }

    init(profile: DeviceProfile, conversion: MusicConversion? = nil, reader: AudioFormatReader = .shared) {
        self.init(playable: profile.playableFormats, playerName: profile.playerShortName,
                  conversion: conversion, reader: reader)
    }

    /// A player that plays every format: nothing is skipped or opened.
    static let everything = AudioOutputChooser(playable: AudioFormat.all, playerName: "player")

    /// `true` if the player plays all five formats, so no file is skipped.
    var playsEverything: Bool { AudioFormat.all.allSatisfy(playable.contains) }

    /// The output for one file on the Mac.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - modified: Its modified date, if known (for the reader's cache).
    /// - Side effects: May open an MPEG-4 file to read its header.
    func choose(for url: URL, modified: Date?) -> AudioOutput {
        let ext = url.pathExtension
        guard !playsEverything else { return .copy(cardExtension: ext) }
        var formats = AudioFormat.candidates(forExtension: ext)
        if formats.count > 1 {
            let played = formats.filter(playable.contains)
            if played.count == formats.count { return .copy(cardExtension: ext) }
            if played.isEmpty { return .skip(CantPlay(formats: formats, playerName: playerName)) }
            formats = reader.mpeg4Format(of: url, modified: modified).map { [$0] } ?? []
        }
        guard let format = formats.first else { return .skip(CantPlay(formats: [], playerName: playerName)) }
        return playable.contains(format)
            ? .copy(cardExtension: ext)
            : .skip(CantPlay(formats: [format], playerName: playerName))
    }

    /// The output for a song, with the conversion boxes applied. A song
    /// with no file keeps its (empty) extension; it's never copied anyway.
    func choose(for track: Track) -> AudioOutput {
        guard let url = track.fileURL else { return .copy(cardExtension: "") }
        let plain = choose(for: url, modified: track.modifiedDate)
        guard let conversion else { return plain }
        let shrink = shrinkTarget(for: track, url: url, conversion: conversion)
        switch plain {
        case .skip(let why):
            guard conversion.convertUnplayable, !why.formats.isEmpty else { return plain }
            if let shrink { return .convert(shrink) }
            return unplayableTarget(conversion).map { .convert($0) } ?? plain
        default:
            return shrink.map { .convert($0) } ?? plain
        }
    }

    /// Why a song can't play, or `nil` if it can (or is converted).
    func cantPlay(_ track: Track) -> CantPlay? {
        playsEverything ? nil : choose(for: track).cantPlay
    }

    /// What songs the player can't play become: the chosen target, or the
    /// first format it plays that the Mac writes if the player changed
    /// since it was chosen; `nil` if there's none.
    private func unplayableTarget(_ conversion: MusicConversion) -> ConversionTarget? {
        let targets = AudioEncoders.targets(playable: playable)
        if targets.contains(conversion.target.format) { return conversion.target.normalized }
        return targets.first.map { ConversionTarget(format: $0, bitrate: nil).normalized }
    }

    /// The smaller AAC a song becomes under "Convert higher bit rate
    /// songs", or `nil` if that box is off, the player doesn't play AAC, or
    /// the song is already at or below the bit rate.
    private func shrinkTarget(for track: Track, url: URL, conversion: MusicConversion) -> ConversionTarget? {
        guard conversion.shrinkHighBitRate, playable.contains(.aac) else { return nil }
        let target = ConversionTarget.aac(conversion.shrinkBitrate)
        // The library's bit rate settles it without opening the file (a
        // lossless song's is far above any AAC rate), so the Music tab can
        // ask for every song on each redraw.
        if let kbps = track.bitRate { return kbps > conversion.shrinkBitrate ? target : nil }
        guard let format = sourceFormat(url, modified: track.modifiedDate) else { return nil }
        if [.alac, .wav, .aiff].contains(format) { return target }
        guard let kbps = reader.bitRate(of: url, modified: track.modifiedDate) else { return nil }
        return kbps > conversion.shrinkBitrate ? target : nil
    }

    /// The format inside a file, opening an MPEG-4 file if needed.
    private func sourceFormat(_ url: URL, modified: Date?) -> AudioFormat? {
        let formats = AudioFormat.candidates(forExtension: url.pathExtension)
        return formats.count > 1 ? reader.mpeg4Format(of: url, modified: modified) : formats.first
    }

    /// Why a book can't play (its first part the player can't play), or
    /// `nil` if every part can.
    func cantPlay(_ book: Audiobook) -> CantPlay? {
        guard !playsEverything else { return nil }
        return book.parts.lazy.compactMap { choose(for: $0.fileURL, modified: nil).cantPlay }.first
    }

    /// Why an episode can't play, or `nil` if it can.
    func cantPlay(_ episode: PodcastEpisode) -> CantPlay? {
        playsEverything ? nil : choose(for: episode.fileURL, modified: nil).cantPlay
    }
}
