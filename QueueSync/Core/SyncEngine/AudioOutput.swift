//
//  AudioOutput.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The one place that decides what happens to an audio file on its way to
//  the card: copy it (and with which extension) or skip it because the
//  player can't play its format. Songs, audiobook parts and podcast
//  episodes all go through here. Today a file is copied as it is or
//  skipped; converting it to a format the player plays would be decided
//  here too.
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

import Foundation

/// What happens to one audio file.
enum AudioOutput: Hashable, Sendable {
    /// Copied as it is, with this extension on the card (no dot).
    case copy(cardExtension: String)
    /// Left out: the player can't play it.
    case skip(CantPlay)

    /// The card extension, or `nil` for a skipped file.
    var cardExtension: String? {
        if case .copy(let ext) = self { return ext }
        return nil
    }

    /// Why the file is left out, or `nil` if it's copied.
    var cantPlay: CantPlay? {
        if case .skip(let why) = self { return why }
        return nil
    }

    /// The output for one song on the player `profile` describes.
    static func choose(for track: Track, profile: DeviceProfile) -> AudioOutput {
        AudioOutputChooser(profile: profile).choose(for: track)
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
    let reader: AudioFormatReader

    init(playable: some Sequence<AudioFormat>, playerName: String, reader: AudioFormatReader = .shared) {
        self.playable = Set(playable)
        self.playerName = playerName
        self.reader = reader
    }

    init(profile: DeviceProfile, reader: AudioFormatReader = .shared) {
        self.init(playable: profile.playableFormats, playerName: profile.playerShortName, reader: reader)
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

    /// The output for a song. A song with no file keeps its (empty)
    /// extension; it's never copied anyway.
    func choose(for track: Track) -> AudioOutput {
        guard let url = track.fileURL else { return .copy(cardExtension: "") }
        return choose(for: url, modified: track.modifiedDate)
    }

    /// Why a song can't play, or `nil` if it can.
    func cantPlay(_ track: Track) -> CantPlay? {
        playsEverything ? nil : choose(for: track).cantPlay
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
