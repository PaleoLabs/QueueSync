//
//  CardFormatTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Checks the card format advice (the player's partition scheme, one
//  volume filling the card): when it warns, and when it stays quiet.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Card format advice")
struct CardFormatTests {

    @Test("Disk Arbitration's media content maps to a scheme")
    func schemes() {
        #expect(PartitionScheme(mediaContent: "FDisk_partition_scheme", volumeIsWholeDisk: false) == .masterBootRecord)
        #expect(PartitionScheme(mediaContent: "GUID_partition_scheme", volumeIsWholeDisk: false) == .guid)
        #expect(PartitionScheme(mediaContent: "Apple_partition_scheme", volumeIsWholeDisk: false) == .apple)
        #expect(PartitionScheme(mediaContent: "Windows_NTFS", volumeIsWholeDisk: true) == PartitionScheme.none)
        #expect(PartitionScheme(mediaContent: nil, volumeIsWholeDisk: false) == nil)
        #expect(PartitionScheme(mediaContent: "", volumeIsWholeDisk: false) == nil)
    }

    @Test("A Master Boot Record card gets no advice, whatever its FAT format")
    func good() {
        #expect(CardFormatAdvice.check(scheme: .masterBootRecord, profile: .q2Pod) == nil)
    }

    @Test("An unknown scheme never warns")
    func unknownScheme() {
        #expect(CardFormatAdvice.check(scheme: nil, profile: .q2Pod) == nil)
    }

    @Test("A GUID scheme or no partition table warns")
    func warns() throws {
        let guid = try #require(CardFormatAdvice.check(scheme: .guid, profile: .q2Pod))
        #expect(guid.problem.contains("GUID Partition Map"))
        let bare = try #require(CardFormatAdvice.check(scheme: PartitionScheme.none, profile: .q2Pod))
        #expect(bare.problem.contains("no partition table"))
    }

    @Test("A Raspberry Pi card (small boot volume plus a Linux partition) warns")
    func raspberryPi() throws {
        let pi = CardPartitions(scheme: .masterBootRecord, volumeBytes: 534_773_760,
                                cardBytes: 124_950_000_000, volumeName: "bootfs",
                                otherPartitionBytes: [124_400_000_000])
        let advice = try #require(CardFormatAdvice.check(layout: pi, profile: .q2Pod))
        #expect(advice.problem.contains("Raspberry Pi"))
        #expect(advice.problem.contains("another partition"))
        #expect(advice.summary == "Most of this card can't be used")
    }

    @Test("Any other partition warns, however small, and doesn't name a Pi")
    func smallOtherPartition() throws {
        let card = CardPartitions(scheme: .masterBootRecord, volumeBytes: 125_900_000_000,
                                  cardBytes: 128_000_000_000, volumeName: "MUSIC",
                                  otherPartitionBytes: [2_000_000_000])
        let advice = try #require(CardFormatAdvice.check(layout: card, profile: .q2Pod))
        #expect(advice.problem.contains("another partition"))
        #expect(!advice.problem.contains("Raspberry Pi"))
        #expect(advice.summary == "Part of this card can't be used")
    }

    @Test("Two other partitions are counted")
    func twoOthers() throws {
        let card = CardPartitions(scheme: .masterBootRecord, volumeBytes: 40_000_000_000,
                                  cardBytes: 128_000_000_000, volumeName: "CAM",
                                  otherPartitionBytes: [40_000_000_000, 48_000_000_000])
        #expect(try #require(CardFormatAdvice.check(layout: card, profile: .q2Pod)).problem.contains("2 other partitions"))
    }

    @Test("A lone volume that doesn't fill the card warns about unused space")
    func unusedSpace() throws {
        let card = CardPartitions(scheme: .masterBootRecord, volumeBytes: 100_000_000_000,
                                  cardBytes: 128_000_000_000, volumeName: "Q2",
                                  otherPartitionBytes: [])
        #expect(try #require(CardFormatAdvice.check(layout: card, profile: .q2Pod)).problem.contains("doesn't fill the card"))
    }

    @Test("A volume filling an MBR card stays quiet, even a small card's alignment gap")
    func fullVolume() {
        let big = CardPartitions(scheme: .masterBootRecord, volumeBytes: 255_850_000_000,
                                 cardBytes: 255_860_000_000, volumeName: "Shanling-Q2", otherPartitionBytes: [])
        #expect(CardFormatAdvice.check(layout: big, profile: .q2Pod) == nil)
        let small = CardPartitions(scheme: .masterBootRecord, volumeBytes: 1_990_000_000,
                                   cardBytes: 2_006_000_000, volumeName: "Q2", otherPartitionBytes: [])
        #expect(CardFormatAdvice.check(layout: small, profile: .q2Pod) == nil)
    }

    @Test("A non-MBR scheme is reported first, even with other partitions")
    func schemeFirst() throws {
        let guid = CardPartitions(scheme: .guid, volumeBytes: 255_650_000_000, cardBytes: 255_860_000_000,
                                  volumeName: "Q2", otherPartitionBytes: [209_715_200])
        #expect(try #require(CardFormatAdvice.check(layout: guid, profile: .q2Pod)).summary == "This card isn't on Master Boot Record")
    }

    @Test("Unknown sizes and partitions, or no layout, never warn about space")
    func unknown() {
        #expect(CardFormatAdvice.check(layout: nil, profile: .q2Pod) == nil)
        let card = CardPartitions(scheme: .masterBootRecord, volumeBytes: nil, cardBytes: 128_000_000_000,
                                  volumeName: "boot", otherPartitionBytes: nil)
        #expect(CardFormatAdvice.check(layout: card, profile: .q2Pod) == nil)
    }

    @Test("The advice names the player's own scheme and never says to erase (#152)")
    func followsPlayer() throws {
        let advice = try #require(CardFormatAdvice.check(scheme: .guid, profile: .q2Pod))
        #expect(advice.problem == "This card uses the GUID Partition Map scheme. The Q2 expects a Master Boot Record partition table.")
        for text in [advice.problem, advice.summary, advice.consequence] {
            #expect(!text.lowercased().contains("erase"))
            #expect(!text.contains("Disk Utility"))
        }
    }

    @Test("An unchecked scheme is a grey note; a checked one, or unusable space, a warning (#152)")
    func confirmedOnlyWhenChecked() throws {
        let unchecked = try #require(CardFormatAdvice.check(scheme: .guid, profile: .q2Pod))
        #expect(!unchecked.isConfirmed)
        #expect(unchecked.consequence.contains("hasn't been checked on a real Q2"))

        var player = BuiltInPlayers.shanlingQ2
        player.storage.partitionSchemeVerifiedOnDevice = true
        let profile = try #require(player.profile(firmware: .q2Pod))
        let checked = try #require(CardFormatAdvice.check(scheme: .guid, profile: profile))
        #expect(checked.isConfirmed)

        let pi = CardPartitions(scheme: .masterBootRecord, volumeBytes: 500_000_000, cardBytes: 128_000_000_000,
                                volumeName: "bootfs", otherPartitionBytes: [127_000_000_000])
        let space = try #require(CardFormatAdvice.check(layout: pi, profile: .q2Pod))
        #expect(space.isConfirmed)
    }

    @Test("A drive with its own scheme isn't covered by the player's device check")
    func driveSchemeUnchecked() {
        var storage = BuiltInPlayers.shanlingQ2.storage
        storage.partitionSchemeVerifiedOnDevice = true
        var drive = storage.drive(nil)
        drive.partitionScheme = .guid
        #expect(!storage.facts(for: drive).partitionSchemeVerifiedOnDevice)
        drive.partitionScheme = nil
        #expect(storage.facts(for: drive).partitionSchemeVerifiedOnDevice)
    }

    @Test("The How to Fix This link goes to the player's page, or the guide's general section")
    func helpAnchor() {
        #expect(DeviceProfile.q2Pod.cardFormatHelpAnchor == "guide/players/shanling-q2.md#card-format")
        #expect(UserGuide.cardFormatAnchor(helpPage: nil) == "card-format")
    }

    @Test("A player that takes any scheme gets no scheme advice, but still hears about unused space")
    func anyScheme() throws {
        var player = BuiltInPlayers.shanlingQ2
        player.storage.partitionScheme = nil
        player.storage.fileSystems = [.exFAT]
        let profile = try #require(player.profile(firmware: .q2Pod))
        #expect(CardFormatAdvice.check(scheme: .guid, profile: profile) == nil)
        let card = CardPartitions(scheme: .guid, volumeBytes: 100_000_000_000, cardBytes: 128_000_000_000,
                                  volumeName: "X", otherPartitionBytes: [])
        let advice = try #require(CardFormatAdvice.check(layout: card, profile: profile))
        #expect(advice.problem.contains("doesn't fill the card"))
    }

    @Test("Partition schemes save as short names and read back, unknown ones kept")
    func schemeCoding() throws {
        for scheme in [PartitionScheme.masterBootRecord, .guid, .apple, .none, .other("Weird")] {
            let data = try JSONEncoder().encode(scheme)
            #expect(try JSONDecoder().decode(PartitionScheme.self, from: data) == scheme)
        }
        #expect(String(decoding: try JSONEncoder().encode(PartitionScheme.masterBootRecord), as: UTF8.self) == "\"mbr\"")
    }
}
