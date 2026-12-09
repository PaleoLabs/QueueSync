//
//  BudgetMP3Tests.swift
//  QueueSyncCoreTests
//
//  The Budget MP3 players on their makers' own firmware (#77): the
//  AiMoonsa B27, AGPTEK M3 and Ruizu X02, on the "budget-mp3-actions"
//  family base. No USB identity (chosen by hand), the card only, music
//  (MP3, FLAC, WAV) only, no audio limits. Covers, playlists, audiobooks,
//  podcasts and photos stay off. The checker, round-trip and sync tests
//  already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Budget MP3 players")
struct BudgetMP3Tests {

    static let players: [PlayerDefinition] = [BuiltInPlayers.aimoonsaB27, BuiltInPlayers.agptekM3,
                                              BuiltInPlayers.ruizuX02]

    private static func profile(_ player: PlayerDefinition) throws -> DeviceProfile {
        try #require(player.profile(firmware: .budgetMP3Stock))
    }

    @Test("Listed after the HiBy R3 Pro II: B27, M3, X02")
    func listed() throws {
        let ids = BuiltInPlayers.all.map(\.id)
        let r3Pro = try #require(ids.firstIndex(of: .hibyR3ProII))
        #expect(Array(ids[(r3Pro + 1)...(r3Pro + 3)]) == [.aimoonsaB27, .agptekM3, .ruizuX02])
    }

    @Test("Has no USB identity, so it's only chosen by hand", arguments: players)
    func notRecognised(player: PlayerDefinition) {
        #expect(player.recognition.usbSignatures.isEmpty)
    }

    @Test("One drive, the card, FAT or exFAT; no layout demands", arguments: players)
    func drive(player: PlayerDefinition) throws {
        #expect(player.storage.effectiveDrives == [.defaultCard])
        let profile = try Self.profile(player)
        #expect(Set(profile.fileSystems) == [.fat, .exFAT])
        #expect(profile.partitionScheme == nil)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("Music only: MP3, FLAC and WAV in Music, with no sample rate or bit depth limit", arguments: players)
    func music(player: PlayerDefinition) throws {
        let profile = try Self.profile(player)
        #expect(profile.musicFolderName == "Music")
        #expect(Set(profile.playableFormats) == [.mp3, .flac, .wav])
        #expect(profile.audioLimits.isNone)
        #expect(profile.contentKinds == [.music])
        #expect(profile.albumCovers == nil && profile.playlists == nil)
    }

    @Test("Songs they can't play become MP3 256 kbps until another format is picked", arguments: players)
    func conversion(player: PlayerDefinition) throws {
        let profile = try Self.profile(player)
        #expect(AudioEncoders.firstChoice(playable: profile.playableFormats) == .mp3(256))
        #expect(AudioEncoders.shrinkFormat(playable: profile.playableFormats) == .mp3)
    }

    @Test("Says why audiobooks and podcasts are off, naming the player", arguments: players)
    func missingReasons(player: PlayerDefinition) throws {
        let firmware = try #require(player.firmware(.budgetMP3Stock))
        #expect(Set(firmware.instructions.missingKindReasons.keys) == ["audiobooks", "podcasts"])
        #expect(firmware.instructions.missingKindReasons["audiobooks"]?.contains("The \(player.identity.shortName) ") == true)
    }

    @Test("The connect steps say Charge & Transfer and name the player", arguments: players)
    func connectSteps(player: PlayerDefinition) {
        let steps = player.recognition.connectSteps.joined(separator: " ")
        #expect(steps.contains("Charge & Transfer"))
        #expect(steps.contains("your \(player.identity.shortName)"))
        #expect(!steps.contains("{shortName}"))
    }

    @Test("The library step: Update Playlist on the B27 and M3, Update Card Data on the X02", arguments: players)
    func libraryScan(player: PlayerDefinition) throws {
        let step = try #require(try Self.profile(player).libraryScanStep)
        let menu = player.id == .ruizuX02 ? "Music → Update Card Data" : "Music → Update Playlist"
        #expect(step.contains(menu) && step.contains("on the \(player.identity.shortName)"))
    }
}
