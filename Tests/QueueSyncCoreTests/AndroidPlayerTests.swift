//
//  AndroidPlayerTests.swift
//  QueueSyncCoreTests
//
//  The Android players, whose card syncs in a card reader (#69): FiiO's
//  (#131), HiBy's (#132), Sony's (#134), Shanling's (#133), iBasso's (#135),
//  Astell & Kern's (#136), Cayin's (#137), the Innioasis G3 (#138) and "Other Android player", on the "android-card-reader" family base, and the `cardReaderOnly` field's wording. The checker,
//  round-trip and sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Android players (card reader)")
struct AndroidPlayerTests {

    static let players: [PlayerDefinition] = [BuiltInPlayers.fiioAndroid, BuiltInPlayers.hibyAndroid, BuiltInPlayers.sonyAndroid,
                                              BuiltInPlayers.shanlingAndroid, BuiltInPlayers.ibassoAndroid,
                                              BuiltInPlayers.astellKernAndroid, BuiltInPlayers.cayinAndroid, BuiltInPlayers.innioasisG3,
                                              BuiltInPlayers.androidPlayer]

    private static func profile(_ player: PlayerDefinition) throws -> DeviceProfile {
        try #require(player.profile(firmware: .androidStock))
    }

    @Test("Card reader only: no USB identity, and the steps say so", arguments: players)
    func cardReaderOnly(player: PlayerDefinition) throws {
        #expect(player.recognition.cardReaderOnly)
        #expect(player.recognition.usbSignatures.isEmpty)
        let steps = player.recognition.connectSteps.joined(separator: " ")
        #expect(steps.contains("card reader") && !steps.contains("{") && !steps.contains("USB"))
        #expect(try Self.profile(player).cardReaderOnly)
    }

    @Test("Music, covers and (but not on a Walkman) imported playlists only, plus the G3's photos; Android's own folders are left alone", arguments: players)
    func content(player: PlayerDefinition) throws {
        let profile = try Self.profile(player)
        #expect(profile.contentKinds == (player.id == .innioasisG3 ? [.music, .photos] : [.music]))
        #expect(profile.albumCovers?.fileName == "cover.jpg")
        #expect(profile.importsPlaylists == (![.sonyAndroid, .astellKernAndroid, .cayinAndroid].contains(player.id)))
        #expect(profile.cardOnlyMusicScope == .musicFolder)
        for folder in ["Android", "LOST.DIR", "Ringtones", "DCIM"] {
            #expect(profile.reservedItems.isReserved(components: [folder, "x"]), "\(folder)")
        }
        #expect(!profile.reservedItems.isReserved(components: ["Music", "A", "B", "01 X.mp3"]))
    }

    @Test("FiiO: all formats; playlists at the top of the card with the paths FiiO's FAQ gives")
    func fiio() throws {
        let profile = try Self.profile(BuiltInPlayers.fiioAndroid)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .alac, .flac, .wav, .aiff]))
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName.isEmpty && playlists.format.fileExtension == "m3u")
        #expect(PlaylistWriter.devicePath(for: "Music/A/B/01 X.mp3", style: playlists.format.pathStyle,
                                          playlistFolder: playlists.folderName)
                == "/storage/external_sd/Music/A/B/01 X.mp3")
    }

    @Test("HiBy: all formats; relative playlists at the top of the card, above Music")
    func hiby() throws {
        let profile = try Self.profile(BuiltInPlayers.hibyAndroid)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .alac, .flac, .wav, .aiff]))
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName.isEmpty)
        #expect(PlaylistWriter.devicePath(for: "Music/A/B/01 X.mp3", style: playlists.format.pathStyle,
                                          playlistFolder: playlists.folderName) == "Music/A/B/01 X.mp3")
        #expect(profile.libraryScanStep.contains("500KB"))
    }

    @Test("A HiBy Android model's name finds it, apart from the HiBy OS players", arguments: ["r6 iii", "M300", "rs8", "m500 miku"])
    func hibyAliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.hibyAndroid])
    }

    @Test("Sony: all formats, covers inside the songs, playlists inside Music (#180)")
    func sony() throws {
        let profile = try Self.profile(BuiltInPlayers.sonyAndroid)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .alac, .flac, .wav, .aiff]))
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.playlists?.folderName == "Music")
        #expect(profile.playlists?.format.fileExtension == "m3u8")
        #expect(profile.playlists?.loading == .direct)
        #expect(profile.libraryScanStep.contains("Update database"))
    }

    @Test("A Walkman's model name finds it", arguments: ["NW-A306", "zx707", "wm1am2"])
    func sonyAliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.sonyAndroid])
    }

    @Test("Shanling: no Apple Lossless, covers inside the songs, relative playlists at the top of the card")
    func shanling() throws {
        let profile = try Self.profile(BuiltInPlayers.shanlingAndroid)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .flac, .wav, .aiff]))
        #expect(profile.albumCovers?.style == .embedded)
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName.isEmpty && playlists.format.pathStyle == .relative)
        #expect(profile.libraryScanStep.contains("Library Update"))
    }

    @Test("A Shanling Android model's name finds it, apart from the MTouch players", arguments: ["m3 ultra", "M8T", "m9 plus"])
    func shanlingAliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.shanlingAndroid])
    }

    @Test("iBasso: all formats, covers inside the songs; playlist lines start at Music, as Mango Player's own do")
    func ibasso() throws {
        let profile = try Self.profile(BuiltInPlayers.ibassoAndroid)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .alac, .flac, .wav, .aiff]))
        #expect(profile.albumCovers?.style == .embedded)
        let playlists = try #require(profile.playlists)
        #expect(playlists.folderName.isEmpty && playlists.format.fileExtension == "m3u")
        #expect(PlaylistWriter.devicePath(for: "Music/A/B/01 X.mp3", style: playlists.format.pathStyle,
                                          playlistFolder: playlists.folderName) == "Music/A/B/01 X.mp3")
        #expect(profile.libraryScanStep.contains("Media Scan"))
    }

    @Test("An iBasso model's name finds it", arguments: ["dx180", "DX260 MK2", "dx340", "ibasso"])
    func ibassoAliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.ibassoAndroid])
    }

    @Test("Astell & Kern: all formats, covers inside the songs, no playlists")
    func astellKern() throws {
        let profile = try Self.profile(BuiltInPlayers.astellKernAndroid)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .alac, .flac, .wav, .aiff]))
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.playlists == nil)
        #expect(profile.libraryScanStep.contains("Initialize Media Scan"))
    }

    @Test("An Astell & Kern model's name finds it", arguments: ["sp3000t", "KANN ultra", "sr35", "pd20", "astell&kern", "astell"])
    func astellKernAliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.astellKernAndroid])
    }

    @Test("Cayin: all formats, covers inside the songs, no playlists")
    func cayin() throws {
        let profile = try Self.profile(BuiltInPlayers.cayinAndroid)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .alac, .flac, .wav, .aiff]))
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.playlists == nil)
        #expect(profile.libraryScanStep.contains("Music scanning"))
    }

    @Test("A Cayin model's name finds it", arguments: ["n6iii", "N3Ultra", "n30le", "N8ii", "cayin"])
    func cayinAliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.cayinAndroid])
    }

    @Test("Innioasis G3: Android's formats, covers inside the songs, imported playlists")
    func innioasisG3() throws {
        let profile = try Self.profile(BuiltInPlayers.innioasisG3)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .flac, .wav]))
        #expect(profile.albumCovers?.style == .embedded)
        #expect(profile.importsPlaylists)
        #expect(profile.libraryScanStep.contains("Scan all"))
    }

    @Test("Innioasis G3: photos in Android's reserved Pictures folder, sized for 480 × 800 (#187)")
    func innioasisG3Photos() throws {
        let profile = try Self.profile(BuiltInPlayers.innioasisG3)
        let photos = try #require(profile.photos)
        #expect(photos.folderName == "Pictures")
        #expect(photos.screenSize == PixelSize(width: 480, height: 800))
        #expect(photos.outputSize == PixelSize(width: 960, height: 1600))
        // Still reserved, so the owner's own pictures are safe; the path
        // guard lets QueueSync in only for photo files, one album deep.
        #expect(profile.reservedItems.isReserved(components: ["Pictures", "x"]))
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        #expect(card.allows("Pictures/loose.jpg"))
        #expect(card.allows("Pictures/Album/a.jpg"))
        #expect(!card.allows("Pictures/Album/a.mp3"))
        #expect(!card.allows("Pictures/Album/Deeper/a.jpg"))
        #expect(!card.allows("DCIM/Camera/a.jpg"))
    }

    @Test("The G3's name finds it", arguments: ["g3", "Innioasis G3"])
    func innioasisG3Aliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found == [.innioasisG3])
    }

    @Test("Other Android player: the formats Android plays, relative playlists, listed under Other")
    func other() throws {
        let profile = try Self.profile(BuiltInPlayers.androidPlayer)
        #expect(Set(profile.playableFormats) == Set([.mp3, .aac, .flac, .wav]))
        #expect(profile.playlists?.format.pathStyle == .relative)
        #expect(profile.playlists?.folderName == "Playlists")
        #expect(BuiltInPlayers.androidPlayer.recognition.isFallback)
    }

    @Test("A model's name finds FiiO in the chooser", arguments: ["jm21", "M27", "m11 plus", "m25", "M33 R2R", "dt11"])
    func aliases(query: String) {
        let found = PlayerCatalog.builtIn.chooserSections(setUp: [], query: query).flatMap(\.players).map(\.id)
        #expect(found.contains(.fiioAndroid))
    }

    @Test("A drive that couldn't be identified is worded as a card in a reader")
    func wording() throws {
        let profile = try Self.profile(BuiltInPlayers.fiioAndroid)
        #expect(CardConnection.unknown.worded(for: profile) == .otherDrive)
        #expect(CardConnection.unknown.worded(for: .stock) == .unknown)
        #expect(profile.postSyncSteps(connection: .unknown, includePlaylists: false, includeCovers: false)[0]
                == "Eject the card and put it back in your FiiO.")
    }

    @Test("cardReaderOnly is saved only when set")
    func saved() throws {
        func json(_ player: PlayerDefinition) throws -> String {
            String(decoding: try JSONEncoder().encode(player.recognition), as: UTF8.self)
        }
        #expect(try json(BuiltInPlayers.fiioAndroid).contains("cardReaderOnly"))
        #expect(try !json(BuiltInPlayers.hibyR1).contains("cardReaderOnly"))
    }

    @Test("The checker refuses a card-reader-only player with a USB signature")
    func checker() {
        var player = BuiltInPlayers.hibyR1
        player.recognition.cardReaderOnly = true
        #expect(PlayerDefinitionChecker.problems(in: player).contains(.cardReaderOnlyWithSignature))
    }
}
