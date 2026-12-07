//
//  ShanlingMTouchTests.swift
//  QueueSyncCoreTests
//
//  The Shanling M0 Pro and M1 Plus on Shanling's own firmware (#36), from
//  research only: MTouch like the Q2, so playlists are imported from
//  `_explaylist_data`, but written with `A:\` paths as reviewers do. No USB
//  identity (they probably look like a Q2, so a Q2 stays a Q2), the card
//  only, covers inside the songs. The checker, round-trip and sync tests
//  already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Shanling M0 Pro and M1 Plus")
struct ShanlingMTouchTests {

    static let players: [PlayerDefinition] = [BuiltInPlayers.shanlingM0Pro, BuiltInPlayers.shanlingM1Plus]

    private static func profile(_ player: PlayerDefinition) throws -> DeviceProfile {
        try #require(player.profile(firmware: .mTouchStock))
    }

    @Test("Listed after the Snowsky Echo Nano: M0 Pro, then M1 Plus")
    func listed() throws {
        let ids = BuiltInPlayers.all.map(\.id)
        let nano = try #require(ids.firstIndex(of: .snowskyEchoNano))
        #expect(Array(ids[(nano + 1)...(nano + 2)]) == [.shanlingM0Pro, .shanlingM1Plus])
    }

    @Test("Has no USB identity, so a Q2's drive is still only a Q2", arguments: players)
    func notRecognised(player: PlayerDefinition) {
        #expect(player.recognition.usbSignatures.isEmpty)
        let q2 = DriveIdentity(usbVendorID: 0x0525, usbProductID: 0xa4a5, usbManufacturer: "ingenic",
                               diskVendor: "Linux", diskModel: "File-Stor Gadget", busProtocol: "USB")
        #expect(PlayerCatalog.builtIn.players(matching: q2).map(\.id) == [.shanlingQ2])
    }

    @Test("One drive, the card", arguments: players)
    func drive(player: PlayerDefinition) throws {
        #expect(player.storage.effectiveDrives == [.defaultCard])
        #expect(try Self.profile(player).partitionScheme == nil)
    }

    @Test("Playlists: .m3u in _explaylist_data, imported, with A:\\ paths", arguments: players)
    func playlists(player: PlayerDefinition) throws {
        let playlists = try #require(try Self.profile(player).playlists)
        #expect(playlists.folderName == "_explaylist_data")
        #expect(playlists.loading == .imported)
        #expect(playlists.format.fileExtension == "m3u")
        #expect(playlists.format.pathStyle == .windowsDrive(letter: "A"))
        #expect(!playlists.format.isVerifiedOnDevice)
        #expect(PlaylistWriter.devicePath(for: "Music/A/B/03 Song.flac", style: playlists.format.pathStyle,
                                          playlistFolder: playlists.folderName) == #"A:\Music\A\B\03 Song.flac"#)
    }

    @Test("Covers inside the songs, up to 1000 px, as on the Q2", arguments: players)
    func covers(player: PlayerDefinition) throws {
        let covers = try #require(try Self.profile(player).albumCovers)
        #expect(covers.style == .embedded && !covers.writesFolderImage)
        #expect(covers.maximumPixels == 1000)
    }

    @Test("The M0 Pro isn't listed as playing Apple Lossless, so FLAC is its first choice; the M1 Plus plays all five")
    func formats() throws {
        let m0 = try Self.profile(BuiltInPlayers.shanlingM0Pro)
        #expect(!m0.playableFormats.contains(.alac))
        #expect(AudioEncoders.firstChoice(playable: m0.playableFormats) == .flac)
        let m1 = try Self.profile(BuiltInPlayers.shanlingM1Plus)
        #expect(Set(AudioFormat.all).isSubset(of: Set(m1.playableFormats)))
    }

    @Test("Music, playlists and covers only; says why audiobooks, podcasts and photos are off", arguments: players)
    func kinds(player: PlayerDefinition) throws {
        #expect(try Self.profile(player).contentKinds == [.music])
        let firmware = try #require(player.firmware(.mTouchStock))
        #expect(Set(firmware.instructions.missingKindReasons.keys) == ["audiobooks", "podcasts", "photos"])
    }

    @Test("The connect steps say to set USB Mode to USB Storage", arguments: players)
    func connectSteps(player: PlayerDefinition) {
        #expect(player.recognition.connectSteps.joined(separator: " ").contains("USB Storage"))
    }
}
