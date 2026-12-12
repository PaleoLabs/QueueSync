//
//  DebugPlayers.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Players that exist only in Debug builds, to try features no real
//  player the maintainer owns has. Compiled out of release builds (`#if DEBUG`),
//  and kept out of `BuiltInPlayers.all`, so they never reach the README's
//  capability table, the Help pages or the tests that loop over every
//  built-in player. The app adds them to its catalog in Debug builds
//  (`DeviceMonitor`).
//
//  TEST PLAYER (TWO DRIVES)
//  A copy of the Shanling Q2 with two drives, Built-in and Card
//  (docs/PLAYERS.md §7.1). It has the Q2's USB signature, so plugging in
//  a Q2 offers "Shanling Q2" or "Test Player (two drives)" as lookalikes;
//  choosing the test player shows the setup sheet's drive question. The
//  drives' recognition hints are volume names, so renaming the card
//  changes the answer: "BUILTIN" makes it the Built-in drive, "TESTCARD"
//  the Card, and any other name asks.
//
//  A card set up as the test player keeps its state in its own folder
//  (`.queuesync-test`), so the Q2 card's own QueueSync record is never
//  touched. A release build doesn't know the test player and leaves such
//  a card alone.
//

#if DEBUG

import Foundation

extension PlayerID {
    /// The DEBUG-only test player with two drives.
    static let debugTwoDrives: PlayerID = "debug.two-drives"
}

extension DriveID {
    /// The test player's built-in memory.
    static let debugBuiltIn: DriveID = "internal"
}

/// Players only Debug builds have.
enum DebugPlayers {

    /// Every Debug-only player, in the order the app lists them (after the
    /// built-in ones).
    static let all: [PlayerDefinition] = [twoDrives]

    /// The Q2 with a built-in drive and a card: see the file header.
    static let twoDrives: PlayerDefinition = {
        var player = BuiltInPlayers.shanlingQ2
        player.id = .debugTwoDrives
        player.identity = PlayerIdentity(fullName: "Test Player (two drives)", shortName: "Test Player",
                                         maker: "QueueSync", symbolName: "hammer")
        player.recognition.firmwareHint = nil
        player.storage.stateFolderName = ".queuesync-test"
        player.storage.drives = [
            DriveDefinition(id: .debugBuiltIn, role: .builtIn, name: "Built-in",
                            mountPath: "/mnt/internal",
                            recognition: DriveRecognition(volumeNames: ["BUILTIN"])),
            DriveDefinition(id: .card, role: .card, name: "Card",
                            mountPath: "/mnt/mmc",
                            recognition: DriveRecognition(volumeNames: ["TESTCARD"])),
        ]
        // Only the Q2's own firmware, without its firmware install.
        player.firmwares = player.firmwares.filter { $0.id == .q2Stock }.map { firmware in
            var firmware = firmware
            firmware.name = "Test firmware"
            firmware.extensions = []
            // The Q2's own sentences name the Q2; the test player's don't.
            firmware.instructions.coversNote = "On the test firmware, covers show after the Test Player updates its library."
            firmware.instructions.versionLocation = nil
            firmware.instructions.missingKindReasons = [:]
            let rules = firmware.reservedItems
            firmware.reservedItems = ReservedItemRules(
                reservedRootNames: rules.reservedRootNames,
                reservedAnywhereNames: rules.reservedAnywhereNames,
                reservedNameFragments: rules.reservedNameFragments,
                appOwnedHiddenNames: [player.storage.stateFolderName])
            return firmware
        }
        player.sources = []
        return player
    }()
}

#endif
