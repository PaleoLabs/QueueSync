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

    // MARK: Erased through the player's cable (#408)

    /// The built-in players that show the Mac only the card's volume.
    private static let hidingPlayers = PlayerCatalog.builtIn.players.filter(\.storage.partitionTableHiddenOverUSB)

    /// A card erased through the cable, as the Mac sees it there.
    private func card(_ scheme: PartitionScheme) -> CardPartitions {
        CardPartitions(scheme: scheme, volumeBytes: 63_850_000_000, cardBytes: 63_860_000_000,
                       volumeName: "SPARE", otherPartitionBytes: [])
    }

    /// A player's profile on its first firmware.
    private func profile(_ player: PlayerDefinition) throws -> DeviceProfile {
        let firmware = try #require(player.firmwares.first)
        return try #require(player.profile(firmware: firmware.id))
    }

    @Test("Seven players hide the partition table over USB")
    func hidingPlayerList() {
        #expect(Set(Self.hidingPlayers.map(\.id.rawValue)) == [
            "shanling.q2", "hiby.r1", "hiby.r3ii-2025", "hiby.r3proii",
            "tempotec.variations-v1", "tempotec.v3-blaze", "hidizs.ap80-pro-max",
        ])
    }

    @Test("Through such a player's cable, any partition table warns, with the player's own name")
    func erasedThroughCable() throws {
        for player in Self.hidingPlayers {
            let name = player.identity.shortName
            for scheme in [PartitionScheme.masterBootRecord, .guid, .apple, .other("Weird")] {
                let advice = try #require(CardFormatAdvice.check(layout: card(scheme), profile: try profile(player),
                                                                 connection: .player(player.id), catalog: .builtIn))
                #expect(advice.problem == "This card was erased through the \(name)’s cable.")
                #expect(advice.consequence == "The \(name) can’t read it.")
                #expect(advice.summary == "This card was erased through the cable")
                #expect(advice.isConfirmed)
            }
        }
        let r1 = try #require(CardFormatAdvice.check(layout: card(.masterBootRecord), profile: try profile(BuiltInPlayers.hibyR1),
                                                     connection: .player(.hibyR1), catalog: .builtIn))
        #expect(r1.problem == "This card was erased through the R1’s cable.")
    }

    @Test("A good card over the cable, or an unread layout, gives no warning")
    func goodCardOverCable() throws {
        for player in Self.hidingPlayers {
            let connection = CardConnection.player(player.id)
            for firmware in player.firmwares {
                let profile = try #require(player.profile(firmware: firmware.id))
                #expect(CardFormatAdvice.check(layout: card(.none), profile: profile,
                                               connection: connection, catalog: .builtIn) == nil)
                #expect(CardFormatAdvice.check(layout: nil, profile: profile,
                                               connection: connection, catalog: .builtIn) == nil)
                // The General tab says the scheme can't be seen.
                #expect(connection.hidesPartitionTable(for: profile, catalog: .builtIn))
            }
        }
        // Not even about space: only a card reader shows the whole card.
        let small = CardPartitions(scheme: .none, volumeBytes: 500_000_000, cardBytes: 128_000_000_000,
                                   volumeName: "bootfs", otherPartitionBytes: nil)
        #expect(CardFormatAdvice.check(layout: small, profile: .q2Pod,
                                       connection: .player(.shanlingQ2), catalog: .builtIn) == nil)
    }

    @Test("In a card reader, or not recognized, the same card keeps the usual checks")
    func cardReaderUnchanged() throws {
        for player in Self.hidingPlayers {
            let profile = try self.profile(player)
            for connection in [CardConnection.otherDrive, .unknown] {
                #expect(!connection.hidesPartitionTable(for: profile, catalog: .builtIn))
                #expect(CardFormatAdvice.check(layout: card(.masterBootRecord), profile: profile,
                                               connection: connection, catalog: .builtIn) == nil)
                for scheme in [PartitionScheme.none, .guid] {
                    #expect(CardFormatAdvice.check(layout: card(scheme), profile: profile,
                                                   connection: connection, catalog: .builtIn)
                            == CardFormatAdvice.check(layout: card(scheme), profile: profile))
                }
            }
        }
    }

    @Test("Players that show the partition table keep the usual checks over their cable")
    func otherPlayersUnchanged() throws {
        for player in PlayerCatalog.builtIn.players where !player.storage.partitionTableHiddenOverUSB {
            let profile = try self.profile(player)
            for scheme in [PartitionScheme.none, .masterBootRecord, .guid] {
                #expect(CardFormatAdvice.check(layout: card(scheme), profile: profile,
                                               connection: .player(player.id), catalog: .builtIn)
                        == CardFormatAdvice.check(layout: card(scheme), profile: profile))
            }
        }
    }

    @Test("Another player chosen in setup than the one recognized")
    func otherPlayerChosen() throws {
        // One that shows its table, on the R1's cable: nothing is judged.
        let clip = try profile(try #require(PlayerCatalog.builtIn.definition("sandisk.clip-plus")))
        for scheme in [PartitionScheme.none, .masterBootRecord, .guid] {
            #expect(CardFormatAdvice.check(layout: card(scheme), profile: clip,
                                           connection: .player(.hibyR1), catalog: .builtIn) == nil)
        }
        // One that hides it too: the warning names the chosen player.
        let q2 = CardFormatAdvice.check(layout: card(.masterBootRecord), profile: .q2Pod,
                                        connection: .player(.hibyR1), catalog: .builtIn)
        #expect(q2?.problem == "This card was erased through the Q2’s cable.")
        // The Q2 chosen for a player that shows its table: the usual checks.
        #expect(CardFormatAdvice.check(layout: card(.masterBootRecord), profile: .q2Pod,
                                       connection: .player("sandisk.clip-plus"), catalog: .builtIn) == nil)
    }

    @Test("With lookalikes, the chosen player decides if it's one of them")
    func lookalikes() throws {
        let mixed = CardConnection.lookalikePlayers([.hibyR1, "sandisk.clip-plus"])
        let r1 = try profile(BuiltInPlayers.hibyR1)
        let clip = try profile(try #require(PlayerCatalog.builtIn.definition("sandisk.clip-plus")))
        #expect(CardFormatAdvice.check(layout: card(.masterBootRecord), profile: r1,
                                       connection: mixed, catalog: .builtIn) != nil)
        #expect(CardFormatAdvice.check(layout: card(.none), profile: r1, connection: mixed, catalog: .builtIn) == nil)
        #expect(CardFormatAdvice.check(layout: card(.masterBootRecord), profile: clip,
                                       connection: mixed, catalog: .builtIn) == nil)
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
