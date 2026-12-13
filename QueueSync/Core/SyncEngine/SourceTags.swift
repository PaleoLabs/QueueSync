//
//  SourceTags.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Tags a converted copy carries over from the song file itself (#197):
//  the ones the iTunes library framework doesn't hold. Work and movement,
//  ReplayGain, copyright, label, ISRC and MusicBrainz IDs. The library's
//  own tags (title, sort names, grouping…) come from `Track` instead.
//
//  HOW
//  `SourceTagReader.tags(in:)` reads the Mac file with QueueSync's own
//  parsers: the ID3v2 tag at the front of an MP3 (`ID3Cover.readTag`), a
//  FLAC's Vorbis comments (`FLACTags`), an MPEG-4 file's `ilst`
//  (`MP4Cover.readMoov`). Other files (WAV, AIFF) give nothing.
//  `SourceTagField` names each field in all three formats, as MusicBrainz
//  Picard writes them (the names Rockbox and most players read); the
//  writers (`ID3Tags`, `FLACComments`, `MP4Tags`) use the same table.
//  • Work in an MP3: `TXXX:WORK`, else `TIT1` when the tag also has
//    `GRP1` (Music, since iTunes 12.5.4, writes the work in `TIT1` and the
//    grouping in `GRP1`; older files keep the grouping in `TIT1`).
//  • Label: `LABEL`, else `ORGANIZATION` or `PUBLISHER` (FLAC); `TPUB`
//    (MP3); `----:LABEL` (MPEG-4).
//  • The MusicBrainz recording ID in an MP3 is the `UFID` frame owned by
//    `http://musicbrainz.org`.
//
//  SAFETY
//  Reads the source file only. Nothing here writes a file.
//

import Foundation

/// A text field read from the song file.
enum SourceTagField: CaseIterable, Sendable {
    case work, movementName
    case replayGainTrackGain, replayGainTrackPeak, replayGainAlbumGain, replayGainAlbumPeak
    case copyright, label, isrc
    case musicBrainzRecording, musicBrainzReleaseTrack, musicBrainzRelease, musicBrainzArtist
    case musicBrainzReleaseArtist, musicBrainzReleaseGroup, musicBrainzWork

    /// Where an ID3 tag keeps it.
    enum ID3Place: Equatable {
        /// A text frame.
        case frame(String)
        /// A `TXXX` frame with this description.
        case userText(String)
        /// The MusicBrainz `UFID` frame.
        case musicBrainzUFID
    }

    /// Where an MPEG-4 `ilst` keeps it.
    enum MP4Place: Equatable {
        /// An item atom (Latin-1 four-character code, `©` included).
        case atom(String)
        /// A `----` item in the `com.apple.iTunes` space with this name.
        case freeform(String)
    }

    /// The Vorbis comment name (FLAC).
    var vorbis: String {
        switch self {
        case .work: return "WORK"
        case .movementName: return "MOVEMENTNAME"
        case .replayGainTrackGain: return "REPLAYGAIN_TRACK_GAIN"
        case .replayGainTrackPeak: return "REPLAYGAIN_TRACK_PEAK"
        case .replayGainAlbumGain: return "REPLAYGAIN_ALBUM_GAIN"
        case .replayGainAlbumPeak: return "REPLAYGAIN_ALBUM_PEAK"
        case .copyright: return "COPYRIGHT"
        case .label: return "LABEL"
        case .isrc: return "ISRC"
        case .musicBrainzRecording: return "MUSICBRAINZ_TRACKID"
        case .musicBrainzReleaseTrack: return "MUSICBRAINZ_RELEASETRACKID"
        case .musicBrainzRelease: return "MUSICBRAINZ_ALBUMID"
        case .musicBrainzArtist: return "MUSICBRAINZ_ARTISTID"
        case .musicBrainzReleaseArtist: return "MUSICBRAINZ_ALBUMARTISTID"
        case .musicBrainzReleaseGroup: return "MUSICBRAINZ_RELEASEGROUPID"
        case .musicBrainzWork: return "MUSICBRAINZ_WORKID"
        }
    }

    /// Other Vorbis names read for it (never written).
    var vorbisAlternatives: [String] {
        self == .label ? ["ORGANIZATION", "PUBLISHER"] : []
    }

    /// The name MusicBrainz tools use in `TXXX` and `----` items.
    private var musicBrainzName: String? {
        switch self {
        case .musicBrainzRecording: return "MusicBrainz Track Id"
        case .musicBrainzReleaseTrack: return "MusicBrainz Release Track Id"
        case .musicBrainzRelease: return "MusicBrainz Album Id"
        case .musicBrainzArtist: return "MusicBrainz Artist Id"
        case .musicBrainzReleaseArtist: return "MusicBrainz Album Artist Id"
        case .musicBrainzReleaseGroup: return "MusicBrainz Release Group Id"
        case .musicBrainzWork: return "MusicBrainz Work Id"
        default: return nil
        }
    }

    var id3: ID3Place {
        switch self {
        case .work: return .userText("WORK")
        case .movementName: return .frame("MVNM")
        case .replayGainTrackGain, .replayGainTrackPeak, .replayGainAlbumGain, .replayGainAlbumPeak:
            return .userText(vorbis)
        case .copyright: return .frame("TCOP")
        case .label: return .frame("TPUB")
        case .isrc: return .frame("TSRC")
        case .musicBrainzRecording: return .musicBrainzUFID
        default: return .userText(musicBrainzName ?? vorbis)
        }
    }

    var mp4: MP4Place {
        switch self {
        case .work: return .atom("©wrk")
        case .movementName: return .atom("©mvn")
        case .replayGainTrackGain, .replayGainTrackPeak, .replayGainAlbumGain, .replayGainAlbumPeak:
            return .freeform(vorbis.lowercased())
        case .copyright: return .atom("cprt")
        case .label: return .freeform("LABEL")
        case .isrc: return .freeform("ISRC")
        default: return .freeform(musicBrainzName ?? vorbis)
        }
    }
}

/// The fields read from a song file. Empty for a file with none.
struct SourceTags: Sendable, Equatable {
    var text: [SourceTagField: String] = [:]
    /// Movement number and count (classical), when set.
    var movementNumber: Int?
    var movementCount: Int?

    subscript(field: SourceTagField) -> String? {
        get { text[field] }
        set { text[field] = newValue?.nonEmpty }
    }

    var isEmpty: Bool { text.isEmpty && movementNumber == nil && movementCount == nil }
}

/// Reads `SourceTags` from a song file.
enum SourceTagReader {

    /// The fields in the file at `url`, or none if it can't be read.
    static func tags(in url: URL) -> SourceTags {
        guard let file = FileSource(url) else { return SourceTags() }
        return tags(in: file, extension: url.pathExtension)
    }

    static func tags(in source: some ByteSource, extension ext: String) -> SourceTags {
        switch ext.lowercased() {
        case "mp3": return id3(source)
        case "flac": return flac(source)
        case "m4a", "m4b", "mp4", "aac", "alac": return mp4(source)
        default: return SourceTags()
        }
    }

    // MARK: - FLAC

    static func flac(_ source: some ByteSource) -> SourceTags {
        guard let block = (try? FLACTags.readMetadata(source))?.comments,
              let fields = FLACTags.commentFields(block) else { return SourceTags() }
        var values: [String: String] = [:]
        for field in fields {
            guard let equals = field.firstIndex(of: "=") else { continue }
            let name = field[..<equals].uppercased()
            let value = String(field[field.index(after: equals)...]).trimmingCharacters(in: .whitespaces)
            if values[name] == nil, !value.isEmpty { values[name] = value }
        }
        var tags = SourceTags()
        for field in SourceTagField.allCases {
            tags[field] = ([field.vorbis] + field.vorbisAlternatives).lazy.compactMap { values[$0] }.first
        }
        let movement = numberPair(values["MOVEMENT"])
        tags.movementNumber = movement.number
        tags.movementCount = positive(values["MOVEMENTTOTAL"]) ?? movement.count
        return tags
    }

    // MARK: - MP3 (ID3v2)

    static func id3(_ source: some ByteSource) -> SourceTags {
        guard let tag = try? ID3Cover.readTag(source) else { return SourceTags() }
        let bytes = [UInt8](tag.bytes)
        var frames: [String: String] = [:]         // text frames, first wins
        var userText: [String: String] = [:]       // TXXX, by upper-case description
        var ufid: [String: String] = [:]           // UFID, by owner
        for frame in tag.frames {
            let id = tag.version == 2 ? ID3Cover.v22to23[frame.id] : frame.id
            guard let id, !frame.body.isEmpty else { continue }
            // Compressed, encrypted or otherwise flagged frames are skipped.
            if tag.version > 2, bytes[frame.body.lowerBound - 1] != 0 { continue }
            let body = bytes[frame.body]
            switch id {
            case "TXXX":
                let parts = id3Strings(body)
                if parts.count >= 2, let value = parts[1].nonEmpty, userText[parts[0].uppercased()] == nil {
                    userText[parts[0].uppercased()] = value
                }
            case "UFID":
                guard let end = body.firstIndex(of: 0) else { continue }
                let owner = String(decoding: body[body.startIndex..<end], as: UTF8.self)
                let value = String(decoding: body[(end + 1)...], as: UTF8.self)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\u{0}").union(.whitespaces))
                if !value.isEmpty, ufid[owner] == nil { ufid[owner] = value }
            default:
                guard id.hasPrefix("T") || id == "GRP1" || id == "MVNM" || id == "MVIN" else { continue }
                if frames[id] == nil, let value = id3Strings(body).first?.nonEmpty { frames[id] = value }
            }
        }
        var tags = SourceTags()
        for field in SourceTagField.allCases {
            switch field.id3 {
            case .frame(let id): tags[field] = frames[id]
            case .userText(let description): tags[field] = userText[description.uppercased()]
            case .musicBrainzUFID:
                tags[field] = ufid["http://musicbrainz.org"] ?? userText["MUSICBRAINZ TRACK ID"]
            }
        }
        if tags[.work] == nil, frames["GRP1"] != nil { tags[.work] = frames["TIT1"] }
        let movement = numberPair(frames["MVIN"])
        tags.movementNumber = movement.number
        tags.movementCount = movement.count
        return tags
    }

    /// A text-carrying frame body as its strings: the encoding byte, then
    /// text split at its terminators. `TXXX` gives description and value.
    static func id3Strings(_ body: ArraySlice<UInt8>) -> [String] {
        guard let encoding = body.first else { return [] }
        let data = Data(body.dropFirst())
        let text: String?
        switch encoding {
        case 0: text = String(data: data, encoding: .isoLatin1)
        case 1: text = String(data: data.count % 2 == 0 ? data : data.dropLast(), encoding: .utf16)
        case 2: text = String(data: data.count % 2 == 0 ? data : data.dropLast(), encoding: .utf16BigEndian)
        case 3: text = String(data: data, encoding: .utf8)
        default: text = nil
        }
        guard let text else { return [] }
        var parts = text.replacingOccurrences(of: "\u{FEFF}", with: "").components(separatedBy: "\u{0}")
        while parts.count > 1, parts.last?.isEmpty == true { parts.removeLast() }
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    // MARK: - MPEG-4

    static func mp4(_ source: some ByteSource) -> SourceTags {
        guard let moov = try? MP4Cover.readMoov(source) else { return SourceTags() }
        let data = moov.data
        guard let udta = MP4Cover.child("udta", in: data, from: 8, to: data.count),
              let meta = MP4Cover.child("meta", in: data, from: udta.contentStart, to: udta.end),
              let ilst = MP4Cover.child("ilst", in: data, from: MP4Cover.metaChildrenStart(data, meta), to: meta.end)
        else { return SourceTags() }

        var atoms: [String: Data] = [:]       // payload of the first `data`
        var freeform: [String: Data] = [:]    // by upper-case name, iTunes space only
        var offset = ilst.contentStart
        while offset + 8 <= ilst.end {
            let size = Int(MP4Cover.readUInt32(data, offset))
            guard size >= 8, offset + size <= ilst.end else { break }
            let type = MP4Tags.fourCC(data, offset + 4)
            let end = offset + size
            if type == "----" {
                let mean = MP4Cover.child("mean", in: data, from: offset + 8, to: end).map { fullBoxString(data, $0) }
                let name = MP4Cover.child("name", in: data, from: offset + 8, to: end).map { fullBoxString(data, $0) }
                if mean == "com.apple.iTunes", let name, let payload = dataPayload(data, from: offset + 8, to: end),
                   freeform[name.uppercased()] == nil {
                    freeform[name.uppercased()] = payload
                }
            } else if atoms[type] == nil, let payload = dataPayload(data, from: offset + 8, to: end) {
                atoms[type] = payload
            }
            offset = end
        }
        var tags = SourceTags()
        for field in SourceTagField.allCases {
            let payload: Data?
            switch field.mp4 {
            case .atom(let code): payload = atoms[code]
            case .freeform(let name): payload = freeform[name.uppercased()]
            }
            tags[field] = payload.flatMap { String(data: $0, encoding: .utf8) }?
                .trimmingCharacters(in: CharacterSet(charactersIn: "\u{0}").union(.whitespacesAndNewlines))
        }
        tags.movementNumber = atoms["©mvi"].flatMap(bigEndianInteger)
        tags.movementCount = atoms["©mvc"].flatMap(bigEndianInteger)
        return tags
    }

    /// The payload of the first `data` box between two offsets (after its
    /// type and locale).
    private static func dataPayload(_ data: Data, from start: Int, to end: Int) -> Data? {
        guard let box = MP4Cover.child("data", in: data, from: start, to: end), box.size >= 16 else { return nil }
        return data.subdata(in: data.startIndex + box.offset + 16..<data.startIndex + box.end)
    }

    /// A `mean` or `name` box's string (after its version and flags).
    private static func fullBoxString(_ data: Data, _ box: MP4Cover.Box) -> String {
        guard box.size >= 12 else { return "" }
        return String(decoding: data.subdata(in: data.startIndex + box.offset + 12..<data.startIndex + box.end),
                      as: UTF8.self)
    }

    /// A positive big-endian integer of 1 to 8 bytes, or `nil`.
    private static func bigEndianInteger(_ data: Data) -> Int? {
        guard (1...8).contains(data.count) else { return nil }
        let value = data.reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        return value > 0 && value <= UInt64(Int16.max) ? Int(value) : nil
    }

    // MARK: - Numbers

    /// "3" or "3/12" as number and count.
    static func numberPair(_ text: String?) -> (number: Int?, count: Int?) {
        guard let text else { return (nil, nil) }
        let parts = text.split(separator: "/", maxSplits: 1).map(String.init)
        return (positive(parts.first), parts.count > 1 ? positive(parts[1]) : nil)
    }

    private static func positive(_ text: String?) -> Int? {
        guard let text, let value = Int(text.trimmingCharacters(in: .whitespaces)), value > 0 else { return nil }
        return value
    }
}
