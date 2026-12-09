//
//  SnowskyTests.swift
//  QueueSyncCoreTests
//
//  The Snowsky players on their own firmware: the Echo Mini (#33), the
//  Echo and the Disc (#37), and the Echo Nano (#79). Minimal definitions like the Innioasis Y2's:
//  no USB identity (chosen by hand), the card only, music (MP3, AAC, WAV)
//  only. The Echo Mini and Echo show the art inside the songs; the Disc
//  also gets a folder.jpg; the Echo Nano (a tiny OLED) gets no covers. Playlists stay off: they read M3U, but how it
//  must be written isn't documented. The checker, round-trip and sync
//  tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Snowsky players")
struct SnowskyTests {

    static let players: [PlayerDefinition] = [BuiltInPlayers.snowskyEchoMini, BuiltInPlayers.snowskyEcho,
                                              BuiltInPlayers.snowskyDisc, BuiltInPlayers.snowskyEchoNano]

    @Test("Has no USB identity, so it's only chosen by hand", arguments: players)
    func notRecognised(player: PlayerDefinition) {
        #expect(player.recognition.usbSignatures.isEmpty)
    }

    @Test("Listed in the catalog after the Innioasis Y2: Echo Mini, Echo, Disc, Echo Nano")
    func listed() throws {
        let ids = BuiltInPlayers.all.map(\.id)
        let y2 = try #require(ids.firstIndex(of: .innioasisY2))
        #expect(Array(ids[(y2 + 1)...(y2 + 4)]) == [.snowskyEchoMini, .snowskyEcho, .snowskyDisc, .snowskyEchoNano])
        for player in Self.players { #expect(PlayerCatalog.builtIn.definition(player.id) != nil) }
    }

    @Test("One drive, the card; no layout demands", arguments: players)
    func drive(player: PlayerDefinition) throws {
        #expect(player.storage.effectiveDrives == [.defaultCard])
        let profile = try #require(player.profile(firmware: .snowskyStock))
        #expect(profile.partitionScheme == nil)
        #expect(!profile.keepsFirmwarePartition)
    }

    @Test("Music only (MP3, AAC, FLAC and WAV; all five and FLAC on the Disc); no playlists", arguments: players)
    func features(player: PlayerDefinition) throws {
        let profile = try #require(player.profile(firmware: .snowskyStock))
        let expected: Set<AudioFormat> = player.id == .snowskyDisc ? Set(AudioFormat.known) : [.mp3, .aac, .flac, .wav]
        #expect(Set(profile.playableFormats) == expected)
        #expect(profile.playlists == nil)
        #expect(profile.audiobooks == nil)
        #expect(profile.contentKinds == [.music])
    }

    @Test("The Echo Mini (500 px) and Echo (600 px) get covers inside the songs; the Disc a 600 px folder.jpg")
    func covers() throws {
        for (player, pixels) in [(BuiltInPlayers.snowskyEchoMini, 500), (BuiltInPlayers.snowskyEcho, 600)] {
            let covers = try #require(player.profile(firmware: .snowskyStock)?.albumCovers, "\(player.id)")
            #expect(covers.style == .embedded && !covers.writesFolderImage, "\(player.id)")
            #expect(covers.maximumPixels == pixels, "\(player.id)")
        }
        let disc = try #require(BuiltInPlayers.snowskyDisc.profile(firmware: .snowskyStock))
        let covers = try #require(disc.albumCovers)
        #expect(covers.style == .folderImage && covers.fileName == "folder.jpg")
        #expect(covers.maximumPixels == 600)
    }

    @Test("The Echo Nano gets no covers: nothing says its tiny OLED shows them")
    func echoNanoNoCovers() throws {
        let profile = try #require(BuiltInPlayers.snowskyEchoNano.profile(firmware: .snowskyStock))
        #expect(profile.albumCovers == nil)
        let fact = try #require(BuiltInPlayers.snowskyEchoNano.firmware(.snowskyStock)?.featureFacts["albumCovers"])
        #expect(fact.kind == .guess)
    }

    @Test("Says why audiobooks and podcasts are off", arguments: players)
    func missingReasons(player: PlayerDefinition) throws {
        let firmware = try #require(player.firmware(.snowskyStock))
        #expect(Set(firmware.instructions.missingKindReasons.keys) == ["audiobooks", "podcasts"])
    }

    @Test("The connect steps say to choose data transfer, not USB DAC; on the Disc, Storage Mode (FiiO's FAQ)", arguments: players)
    func connectSteps(player: PlayerDefinition) {
        let steps = player.recognition.connectSteps.joined(separator: " ")
        if player.id == .snowskyDisc {
            #expect(steps.contains("Settings → Working Mode and choose Storage Mode"))
            #expect(steps.contains("leave Storage Mode"))
        } else {
            #expect(steps.contains("not USB DAC"))
        }
    }

    @Test("The Disc's Playlists folder (its M3U export) is left alone")
    func discReserved() throws {
        let profile = try #require(BuiltInPlayers.snowskyDisc.profile(firmware: .snowskyStock))
        #expect(profile.reservedItems.isReserved(relativePath: "Playlists"))
    }
}
