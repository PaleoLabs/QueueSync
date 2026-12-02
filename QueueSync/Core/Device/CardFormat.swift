//
//  CardFormat.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Decides whether a card's layout suits its player: one volume filling
//  the card, on the partition scheme the player needs, if any
//  (`DeviceProfile.partitionScheme`). The file system isn't judged here:
//  the profile's `formatProblem(with:)` does that. A card on another
//  scheme, with any other partition (a card reused from a Raspberry Pi: a
//  small boot partition plus a Linux one), or that leaves part of the card
//  unused only gets a warning, with steps to erase it in Disk Utility;
//  QueueSync never formats a card itself. A player that starts from a
//  partition on its disk (an iPod) gets no layout advice at all.
//
//  HOW IT FITS
//  `DriveIdentityReader.cardLayout` (App) reads the scheme and sizes from
//  Disk Arbitration into a `CardPartitions` here. `DeviceMonitor` keeps it per
//  mounted card; the new-card sheet and the device page show
//  `CardFormatAdvice`.
//  Hard refusals (not FAT at all, not removable…) stay in
//  `VolumeEligibility`; this file never blocks anything.
//

import Foundation

/// How a card's disk is partitioned. Saved in player definitions by its
/// `rawValue` ("mbr", "gpt", "apple", "none", or what macOS reported).
enum PartitionScheme: Hashable, Sendable {
    /// Master Boot Record (Disk Utility: "Master Boot Record").
    case masterBootRecord
    /// GUID Partition Map (Disk Utility: "GUID Partition Map").
    case guid
    /// Apple Partition Map (old Macs).
    case apple
    /// No partition table: the file system fills the whole disk.
    case none
    /// Something else macOS reported.
    case other(String)

    /// Maps Disk Arbitration's media content of the WHOLE disk.
    ///
    /// - Parameters:
    ///   - mediaContent: `kDADiskDescriptionMediaContentKey` of the whole
    ///     disk, e.g. `"FDisk_partition_scheme"`.
    ///   - volumeIsWholeDisk: `true` if the volume is the whole disk itself
    ///     (no partition table).
    /// - Returns: The scheme, or `nil` if nothing useful was reported.
    init?(mediaContent: String?, volumeIsWholeDisk: Bool) {
        if volumeIsWholeDisk { self = .none; return }
        switch mediaContent {
        case "FDisk_partition_scheme": self = .masterBootRecord
        case "GUID_partition_scheme":  self = .guid
        case "Apple_partition_scheme": self = .apple
        case let other?:
            guard !other.isEmpty else { return nil }
            self = .other(other)
        case nil:
            return nil
        }
    }

    /// The saved form.
    var rawValue: String {
        switch self {
        case .masterBootRecord: return "mbr"
        case .guid:             return "gpt"
        case .apple:            return "apple"
        case .none:             return "none"
        case .other(let name):  return name
        }
    }

    /// Reads the saved form; anything unknown is `.other`.
    init(rawValue: String) {
        switch rawValue {
        case "mbr":   self = .masterBootRecord
        case "gpt":   self = .guid
        case "apple": self = .apple
        case "none":  self = .none
        default:      self = .other(rawValue)
        }
    }

    /// The name Disk Utility uses.
    var displayName: String {
        switch self {
        case .masterBootRecord: return "Master Boot Record"
        case .guid:             return "GUID Partition Map"
        case .apple:            return "Apple Partition Map"
        case .none:             return "None (no partition table)"
        case .other(let name):  return name
        }
    }
}

extension PartitionScheme: Codable {
    init(from decoder: Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}

/// What a card reader shows of a card: its partition scheme, how much of
/// the card the mounted volume takes up, and any other partitions.
struct CardPartitions: Equatable, Sendable {
    /// How the card is partitioned.
    let scheme: PartitionScheme
    /// The mounted volume's size in bytes, if known.
    let volumeBytes: Int64?
    /// The whole card's size in bytes, if known.
    let cardBytes: Int64?
    /// The volume's name, e.g. "bootfs" (hints at a Raspberry Pi card).
    let volumeName: String
    /// The sizes of the card's other partitions (any format, mounted or
    /// not), or `nil` if they couldn't be read.
    let otherPartitionBytes: [Int64]?

    /// The volume should cover at least this share of the card. A normal
    /// card loses only its alignment gap (1 to 16 MB: over 99%, even on a
    /// 2 GB card), so anything less leaves space the player can't use.
    static let fullVolumeShare = 0.97

    /// The share of the card the volume covers, if known.
    var volumeShare: Double? {
        guard let volumeBytes, let cardBytes, volumeBytes > 0, cardBytes > 0 else { return nil }
        return Double(volumeBytes) / Double(cardBytes)
    }

    /// `true` if the card has a partition besides the volume.
    var hasOtherPartitions: Bool { !(otherPartitionBytes ?? []).isEmpty }

    /// `true` if the volume leaves part of the card unused.
    var volumeLeavesSpaceUnused: Bool {
        guard let volumeShare else { return false }
        return volumeShare < Self.fullVolumeShare
    }

    /// `true` if the volume is named like a Raspberry Pi (or other Linux
    /// computer's) boot partition.
    var looksLikeLinuxBootCard: Bool {
        ["bootfs", "boot"].contains(volumeName.lowercased())
    }
}

/// A suggestion to re-format the card, shown when it isn't one volume
/// filling the card, on the scheme its player needs.
struct CardFormatAdvice: Equatable, Sendable {

    /// What's wrong, e.g. "This card uses the GUID Partition Map scheme…".
    let problem: String

    /// A short label for a link, e.g. "This card isn't on Master Boot Record".
    let summary: String

    /// What happens if the card is used as it is.
    let consequence: String

    /// The Disk Utility steps, in order.
    let steps: [String]

    /// The Disk Utility steps that erase a card for `profile`'s player:
    /// its first file system (the others as alternatives) and, if it needs
    /// one, its partition scheme.
    static func diskUtilitySteps(for profile: DeviceProfile) -> [String] {
        let formats = profile.fileSystems.map { "“\($0.diskUtilityName)”" }
        let format = formats.isEmpty ? "" : "Choose Format \(formats[0])"
            + (formats.count > 1 ? " (or \(formats.dropFirst().joined(separator: " or ")))" : "")
        let scheme = profile.partitionScheme.map { " and Scheme “\($0.displayName)”" } ?? ""
        let erase = format.isEmpty ? "Click Erase, then click Erase." : "Click Erase. \(format)\(scheme), then click Erase."
        return [
            "Copy anything you want to keep off the card first: erasing deletes everything on it.",
            "Open Disk Utility and choose View → Show All Devices.",
            "Select the card itself (the device above its volume), not the volume.",
            erase,
            "Reconnect the card. QueueSync will ask about it as a new card, then sync your music back.",
        ]
    }

    /// Checks a card's partition scheme against the one its player needs.
    ///
    /// - Parameters:
    ///   - scheme: The card's partition scheme, or `nil` if unknown.
    ///   - profile: The card's player.
    /// - Returns: Advice, or `nil` if the scheme is right, the player takes
    ///   any, or the scheme couldn't be read (unknown never warns: a wrong
    ///   warning is worse).
    static func check(scheme: PartitionScheme?, profile: DeviceProfile) -> CardFormatAdvice? {
        guard let scheme, let needed = profile.partitionScheme, scheme != needed else { return nil }
        let player = profile.playerShortName
        let what = scheme == .none ? "has no partition table" : "uses the \(scheme.displayName) scheme"
        return CardFormatAdvice(
            problem: "This card \(what). The \(player) expects a \(needed.displayName) partition table.",
            summary: "This card isn't on \(needed.displayName)",
            consequence: "Syncing still works, but the \(player) may not read the card reliably, or at all.",
            steps: diskUtilitySteps(for: profile))
    }

    /// Checks a card's whole layout: first its scheme (erasing it fixes
    /// everything else too), then that the volume is the card's only
    /// partition (any other, of any format or size, is space the player
    /// can't use, or a second volume it may not read), then that it fills
    /// the card.
    ///
    /// - Parameters:
    ///   - layout: What the card reader shows, or `nil` if unknown.
    ///   - profile: The card's player.
    /// - Returns: Advice, or `nil` if the card looks right or is unknown,
    ///   or the player starts from a partition on the disk
    ///   (`keepsFirmwarePartition`, an iPod): erasing it would leave the
    ///   player unable to start.
    static func check(layout: CardPartitions?, profile: DeviceProfile) -> CardFormatAdvice? {
        guard let layout, !profile.keepsFirmwarePartition else { return nil }
        if let advice = check(scheme: layout.scheme, profile: profile) { return advice }
        guard layout.hasOtherPartitions || layout.volumeLeavesSpaceUnused else { return nil }

        let player = profile.playerShortName
        let style = ByteCountFormatStyle(style: .file)
        let origin = layout.looksLikeLinuxBootCard
            ? "This looks like a card from a Raspberry Pi or another Linux computer. "
            : ""
        let summary = (layout.volumeShare ?? 1) < 0.5 ? "Most of this card can't be used" : "Part of this card can't be used"
        let usable = layout.volumeBytes.map { volume in
            layout.cardBytes.map { " Only \(volume.formatted(style)) of the card's \($0.formatted(style)) can hold music." } ?? ""
        } ?? ""

        let problem: String
        if let others = layout.otherPartitionBytes, !others.isEmpty {
            let total = others.reduce(0, +).formatted(style)
            let what = others.count == 1 ? "another partition (\(total))" : "\(others.count) other partitions (\(total) in all)"
            problem = "\(origin)This card has \(what) that the \(player) can't use.\(usable)"
        } else {
            problem = "\(origin)This volume doesn't fill the card: the rest is unused, and the \(player) can't use it.\(usable)"
        }
        return CardFormatAdvice(
            problem: problem,
            summary: summary,
            consequence: "Syncing still works, but only into this volume, and the \(player) may not read the card reliably.",
            steps: diskUtilitySteps(for: profile))
    }
}
