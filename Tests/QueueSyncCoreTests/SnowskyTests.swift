//
//  SnowskyTests.swift
//  QueueSyncCoreTests
//
//  The Snowsky players on their own firmware: the Echo Mini (#33). A
//  minimal definition like the Innioasis Y2's: no USB identity (chosen by
//  hand), the card only, music (MP3, AAC, WAV) only, covers embedded in
//  the songs. Playlists stay off: they read M3U, but how it must be
//  written isn't documented. The checker, round-trip and sync tests
//  already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Snowsky players")
struct SnowskyTests {

    @Test("Has no USB identity, so it's only chosen by hand")
    func notRecognised() {
        #expect(BuiltInPlayers.snowskyEchoMini.recognition.usbSignatures.isEmpty)
    }

    @Test("Listed in the catalog after the Innioasis Y2, so it can be chosen in the setup window")
    func listed() throws {
        #expect(PlayerCatalog.builtIn.definition(.snowskyEchoMini) != nil)
        let ids = BuiltInPlayers.all.map(\.id)
        let y2 = try #require(ids.firstIndex(of: .innioasisY2))
        #expect(ids[y2 + 1] == .snowskyEchoMini)
    }

    @Test("One drive, the card; no layout demands")
    func drive() throws {
        let definition = BuiltInPlayers.snowskyEchoMini
        #expect(definition.storage.effectiveDrives == [.defaultCard])
        let profile = try #require(definition.profile(firmware: .snowskyStock))
        #expect(profile.partitionScheme == nil)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("Music (MP3, AAC and WAV) only, with no cover files")
    func features() throws {
        let profile = try #require(BuiltInPlayers.snowskyEchoMini.profile(firmware: .snowskyStock))
        #expect(Set(profile.playableFormats) == [.mp3, .aac, .wav])
        #expect(profile.playlists == nil)
        #expect(profile.albumCovers == nil)
        #expect(profile.audiobooks == nil)
        #expect(profile.contentKinds == [.music])
    }

    @Test("Says why audiobooks and podcasts are off")
    func missingReasons() throws {
        let firmware = try #require(BuiltInPlayers.snowskyEchoMini.firmware(.snowskyStock))
        #expect(Set(firmware.instructions.missingKindReasons.keys) == ["audiobooks", "podcasts"])
    }

    @Test("The connect steps say to choose data transfer, not USB DAC")
    func connectSteps() {
        let steps = BuiltInPlayers.snowskyEchoMini.recognition.connectSteps.joined(separator: " ")
        #expect(steps.contains("data transfer"))
    }
}
