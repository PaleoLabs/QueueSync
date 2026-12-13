//
//  MP4Tags.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The tags `AVAssetWriter` can't write into an AAC or Apple Lossless copy
//  made from an MP3, FLAC, WAV or AIFF song (#197): AVFoundation has no
//  key for sort names, work and movement, or `----` items. They're built
//  here as `ilst` item boxes, and `MP4Cover.pieces(for:addingItems:)` adds
//  them to the finished file. A copy made from an MPEG-4 song keeps the
//  source's own items instead, so it needs none of these.
//
//  ITEMS
//  sonm soar soal soaa soco (sort names), ©grp grouping, ©cmt comments,
//  tmpo BPM, ©mvi ©mvc movement number and count, then `SourceTagField`'s
//  MPEG-4 places (©wrk, ©mvn, cprt, and `----:com.apple.iTunes:` items for
//  ReplayGain, LABEL, ISRC and MusicBrainz IDs). Text is UTF-8 (`data`
//  type 1); numbers are 16-bit big-endian (type 21). Empty values are left
//  out.
//
//  SAFETY
//  Makes bytes only. Nothing here reads or writes a file.
//

import Foundation

enum MP4Tags {

    /// The extra items for `tags`, or empty `Data` if there are none.
    static func items(_ tags: ConversionTags) -> Data {
        var out = Data()
        func text(_ code: String, _ value: String?) {
            guard let value = value?.nonEmpty else { return }
            out.append(item(code, textData(value)))
        }
        func number(_ code: String, _ value: Int?) {
            guard let value, value > 0 else { return }
            out.append(item(code, numberData(value)))
        }
        text("sonm", tags.sortTitle)
        text("soar", tags.sortArtist)
        text("soal", tags.sortAlbum)
        text("soaa", tags.sortAlbumArtist)
        text("soco", tags.sortComposer)
        text("©grp", tags.grouping)
        text("©cmt", tags.comments)
        number("tmpo", tags.bpm)
        for field in SourceTagField.allCases {
            guard let value = tags.file[field] else { continue }
            switch field.mp4 {
            case .atom(let code): text(code, value)
            case .freeform(let name): out.append(freeform(name, value))
            }
        }
        number("©mvi", tags.file.movementNumber)
        number("©mvc", tags.file.movementCount)
        return out
    }

    /// An item box: `code › data`.
    static func item(_ code: String, _ data: Data) -> Data {
        box(code, box("data", data))
    }

    /// A `----` item in the `com.apple.iTunes` space.
    static func freeform(_ name: String, _ value: String) -> Data {
        box("----", box("mean", Data(count: 4) + Data("com.apple.iTunes".utf8))
            + box("name", Data(count: 4) + Data(name.utf8))
            + box("data", textData(value)))
    }

    /// A `data` box's contents for UTF-8 text.
    static func textData(_ value: String) -> Data {
        Data([0, 0, 0, 1, 0, 0, 0, 0]) + Data(value.utf8)
    }

    /// A `data` box's contents for a 16-bit number.
    static func numberData(_ value: Int) -> Data {
        let n = UInt16(clamping: value)
        return Data([0, 0, 0, 21, 0, 0, 0, 0, UInt8(n >> 8), UInt8(n & 0xFF)])
    }

    /// A box whose type is four Latin-1 characters (`©` is one byte, 0xA9).
    static func box(_ type: String, _ content: Data) -> Data {
        let code = type.data(using: .isoLatin1) ?? Data(type.utf8)
        precondition(code.count == 4, "an MPEG-4 box type is four bytes")
        let size = UInt32(8 + content.count)
        return Data([UInt8(size >> 24), UInt8(size >> 16 & 0xFF), UInt8(size >> 8 & 0xFF), UInt8(size & 0xFF)])
            + code + content
    }

    /// A box's type at `at`, as Latin-1 (so `©wrk` reads as written).
    static func fourCC(_ data: Data, _ at: Int) -> String {
        let start = data.startIndex + at
        return String(data: data[start..<start + 4], encoding: .isoLatin1) ?? ""
    }
}
