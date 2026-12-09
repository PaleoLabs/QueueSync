//
//  FLACFormatTests.swift
//  QueueSyncCoreTests
//
//  FLAC as a format a player plays and a conversion target (#129): where it
//  sits in the lists, the first choice on players without Apple Lossless,
//  and the four built-in players that play it.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite struct FLACFormatTests {

    @Test("FLAC is known and ordered after Apple Lossless, but isn't one of the five")
    func lists() {
        #expect(AudioFormat.known == [.mp3, .aac, .alac, .flac, .wav, .aiff])
        #expect(!AudioFormat.all.contains(.flac))
        #expect(AudioFormat.candidates(forExtension: "FLAC") == [.flac])
        #expect([AudioFormat.wav, .flac, .aac].sorted() == [.aac, .flac, .wav])
        #expect(AudioFormat.flac.displayName == "FLAC" && AudioFormat.flac.longName == "FLAC")
        #expect(AudioEncoders.available == [.aac, .mp3, .alac, .flac, .wav])
        #expect(AudioEncoders.targets(playable: [.mp3, .aac, .flac, .wav]) == [.aac, .mp3, .flac, .wav])
    }

    @Test("A FLAC conversion gets .flac on the card and a lossless size")
    func target() {
        #expect(ConversionTarget.flac.cardExtension == "flac")
        #expect(ConversionTarget.flac.displayName == "FLAC")
        #expect(ConversionTarget(format: .flac, bitrate: 256).normalized == .flac)
        let song = makeCopyableTrack(id: "1", title: "Song", fileURL: URL(filePath: "/tmp/a.m4a"))
        #expect(ConversionEstimate.bytes(song, .flac) == ConversionEstimate.bytes(song, .alac))
    }

    @Test("First choice: FLAC without Apple Lossless, else the first target")
    func firstChoice() {
        #expect(AudioEncoders.firstChoice(playable: [.mp3, .aac, .flac]) == .flac)
        #expect(AudioEncoders.firstChoice(playable: [.mp3, .aac, .alac, .flac]) == .aac(MusicConversion.defaultBitrate))
        #expect(AudioEncoders.firstChoice(playable: [.mp3, .aac]) == .aac(MusicConversion.defaultBitrate))
        #expect(AudioEncoders.firstChoice(playable: [.wav]) == .wav)
        #expect(AudioEncoders.firstChoice(playable: [.aiff]) == nil)
    }

    @Test("A target picked by the user wins while the player plays it")
    func pickedTarget() {
        let flacPlayer: [AudioFormat] = [.mp3, .aac, .flac]
        #expect(MusicConversion(convertUnplayable: true).unplayableTarget(playable: flacPlayer) == .flac)
        #expect(MusicConversion(convertUnplayable: true, target: .aac(192)).unplayableTarget(playable: flacPlayer) == .aac(192))
        #expect(MusicConversion(convertUnplayable: true, target: .alac).unplayableTarget(playable: flacPlayer) == .flac)
        #expect(MusicConversion(convertUnplayable: true, target: .flac).unplayableTarget(playable: [.mp3, .aac])
                == .aac(MusicConversion.defaultBitrate))
    }

    @Test("Apple Lossless songs become FLAC on a player that plays FLAC but not ALAC")
    func chooser() {
        let profile = AudioFormatTests.profile([.mp3, .aac, .flac])
        let chooser = AudioOutputChooser(profile: profile, conversion: MusicConversion(convertUnplayable: true),
                                         reader: AudioFormatReader())
        let song = makeCopyableTrack(id: "1", title: "Song", fileURL: URL(filePath: "/tmp/none.aiff"))
        #expect(chooser.choose(for: song) == .convert(.flac))
        #expect(chooser.choose(for: song).cardExtension == "flac")
    }

    @Test("Settings saved before FLAC still load; a missing target is the first choice")
    func oldSave() throws {
        let old = #"{"convertUnplayable":true,"shrinkHighBitRate":false,"shrinkBitrate":256}"#
        let loaded = try JSONDecoder().decode(MusicConversion.self, from: Data(old.utf8))
        #expect(loaded.target == nil && loaded.convertUnplayable)
        let picked = #"{"convertUnplayable":true,"target":{"format":"flac"}}"#
        #expect(try JSONDecoder().decode(MusicConversion.self, from: Data(picked.utf8)).target == .flac)
    }

    @Test("The Y1, Y2, Echo Mini and Echo play FLAC but not ALAC; the Disc plays both (FiiO's spec)")
    func builtIns() throws {
        let players = BuiltInPlayers.all
        for id in ["innioasis.y1", "innioasis.y2", "snowsky.echo-mini", "snowsky.echo"] {
            let player = try #require(players.first { $0.id.rawValue == id })
            #expect(player.baseFeatures.music?.playableFormats.contains(.flac) == true, "\(id)")
            #expect(player.baseFeatures.music?.playableFormats.contains(.alac) == false, "\(id)")
        }
        let disc = try #require(players.first { $0.id == "snowsky.disc" })
        #expect(disc.baseFeatures.music?.playableFormats.contains(.flac) == true)
        #expect(disc.baseFeatures.music?.playableFormats.contains(.alac) == true)
    }
}
