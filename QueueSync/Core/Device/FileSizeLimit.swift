//
//  FileSizeLimit.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  The biggest file a card's format can hold. FAT holds files up to 4 GiB
//  minus one byte; copying a bigger one took minutes and then failed, at
//  every sync (#278). Such songs, audiobooks and podcast episodes are
//  listed under Can't Sync instead, with the same words for every kind.
//
//  HOW IT FITS
//      VolumeInfo.formatDescription ──▶ FileSizeLimit
//          ──▶ AudioOutputChooser.fileSizeLimit (songs, SelectionResolver)
//          ──▶ SyncPlanner, AudiobookPlanner, PodcastPlanner
//          ──▶ the tabs, browsers and info panels, for the reason
//  The format is known only while the card is connected, so without a card
//  there's no limit and nothing is shown.
//
//  Items over it are among the SKIPPED ones, like a missing file: a good
//  copy already on the card stays. The only skipped items that could
//  otherwise be copied are these, which is how the reason is told apart.
//
//  Not to be confused with `AudiobookFeature.maximumFileBytes`, what the
//  PLAYER can play ("Too big to play"): that book is still copied.
//

import Foundation

/// The biggest file a drive's format can hold.
struct FileSizeLimit: Hashable, Sendable {

    /// The biggest file, in bytes.
    let maximumBytes: UInt64
    /// The format's name, e.g. "FAT32".
    let formatName: String
    /// The drive, as `PlayerWording.drive` says it.
    let drive: String

    /// FAT's limit: a file's size is a 32-bit number there.
    static func fat(on drive: String) -> FileSizeLimit {
        FileSizeLimit(maximumBytes: UInt64(UInt32.max), formatName: FileSystemKind.fat.displayName, drive: drive)
    }

    /// The limit of a volume's format, or `nil` if it has none that matters
    /// (exFAT) or the format isn't known.
    static func of(_ volume: VolumeInfo, drive: String) -> FileSizeLimit? {
        FileSystemKind.fat.matches(formatDescription: volume.formatDescription) ? .fat(on: drive) : nil
    }

    /// `true` if a file of this size can't go on the drive.
    func refuses(_ bytes: UInt64) -> Bool { bytes > maximumBytes }

    /// `true` if any of the book's files can't.
    func refuses(_ book: Audiobook) -> Bool { book.parts.contains { refuses($0.fileSize) } }

    /// `true` if the episode's file can't.
    func refuses(_ episode: PodcastEpisode) -> Bool { refuses(episode.fileSize) }

    // MARK: Words, the same for every kind

    /// For a narrow column, beside the audiobooks' "Too big to play".
    var shortReason: String { "Too big for this \(drive)" }

    /// e.g. "Too big for this card: FAT32 holds files under 4 GB".
    var reason: String { "\(shortReason): \(formatName) holds files under 4 GB" }

    /// The symbol beside it, as for "Too big to play".
    static let symbolName = "exclamationmark.triangle.fill"
}

/// Why an item that's among the skipped ones is there. One that could be
/// copied otherwise is too big for the drive's format.
extension FileSizeLimit? {

    /// The limit, if it's why this skipped song can't be synced.
    func whySkipped(_ track: Track) -> FileSizeLimit? { track.isCopyable ? self : nil }
    /// The same for a skipped audiobook.
    func whySkipped(_ book: Audiobook) -> FileSizeLimit? { book.availability == .available ? self : nil }
    /// The same for a skipped podcast episode.
    func whySkipped(_ episode: PodcastEpisode) -> FileSizeLimit? { episode.canSync ? self : nil }
}
