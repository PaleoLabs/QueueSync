//
//  PlaylistsInMusicTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Playlists inside the music folder (#180), as Sony's Android Walkmans
//  read them: paths from the music folder, the playlist scan, the guard,
//  the card-only list, the checker, and the definition's app note. The
//  Sony Walkman also runs every sync test as a built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Playlists inside the music folder (#180)")
struct PlaylistsInMusicTests {

    static let sony = BuiltInPlayers.sonyAndroid.profile(firmware: "stock")!

    @Test("A song below the playlist's folder is written from there")
    func pathsFromMusic() {
        #expect(PlaylistWriter.devicePath(for: "Music/A/B/01 X.mp3", style: .relative, playlistFolder: "Music")
                == "A/B/01 X.mp3")
        #expect(PlaylistWriter.devicePath(for: "Music/A/B/01 X.mp3", style: .relative, playlistFolder: "Playlists")
                == "../Music/A/B/01 X.mp3", "A separate playlist folder is unchanged")
    }

    @Test("Sony: .m3u8 with a BOM directly in Music, songs from there")
    func sonyRender() throws {
        let profile = Self.sony
        #expect(profile.playlistsInMusicFolder)
        #expect(!profile.importsPlaylists)
        let feature = try #require(profile.playlists)
        let playlist = makePlaylist("p", "Road Trip", ["a"])
        #expect(PlaylistWriter.preferredPath(for: playlist, feature: feature) == "Music/Road Trip.m3u8")
        let entry = SyncManifest.Entry(path: "Music/A/B/01 One.m4a", sourceSize: 1, sourceModified: nil, cardSize: 1,
                                       syncedAt: .now, title: "One", artist: "A", album: "B")
        let rendered = PlaylistWriter.render(playlist, entries: ["a": entry], tracks: [:], profile: profile)
        #expect(Array(rendered.data.prefix(3)) == [0xEF, 0xBB, 0xBF])
        let text = String(decoding: rendered.data.dropFirst(3), as: UTF8.self)
        #expect(text.contains("\nA/B/01 One.m4a\n"))
    }

    @Test("Only files directly in Music count as the playlist folder's")
    func scan() {
        let files: [String: CardFile] = [
            "music/mix.m3u8": CardFile(path: "Music/Mix.m3u8", size: 1),
            "music/a/b/01.mp3": CardFile(path: "Music/A/B/01.mp3", size: 1),
            "mix.m3u8": CardFile(path: "Mix.m3u8", size: 1),
        ]
        #expect(Array(CardScanner.playlistFolderFiles(for: Self.sony, from: files).keys) == ["music/mix.m3u8"])
    }

    @Test("A playlist QueueSync didn't write is counted, kept, and its name isn't taken")
    func handPlacedPlaylist() {
        let profile = Self.sony
        let folderFiles = ["music/road trip.m3u8": CardFile(path: "Music/Road Trip.m3u8", size: 1)]
        let plan = PlaylistWriter.plan(playlists: [makePlaylist("1", "Road Trip")], manifest: SyncManifest(),
                                       folderFiles: folderFiles, profile: profile)
        #expect(plan.otherPlaylistFiles == 1)
        #expect(plan.removals.isEmpty)
        #expect(plan.writes.map(\.path) == ["Music/Road Trip (2).m3u8"])
    }

    @Test("The guard lets playlists and songs into Music, and nothing outside it")
    func guardInMusic() throws {
        let card = try TestCard(profile: Self.sony); defer { card.cleanUp() }
        #expect(card.allows("Music/Road Trip.m3u8", .write))
        #expect(card.allows("Music/Road Trip.m3u8", .delete))
        #expect(card.allows("Music/A/B/01 X.m4a", .write))
        #expect(card.allows("Music/A/B", .createDirectory))
        #expect(!card.allows("Road Trip.m3u8", .write))
        #expect(!card.allows("Playlists/Road Trip.m3u8", .write))
        #expect(!card.allows("Music", .delete), "The music folder is never deleted whole")
    }

    @Test("Songs copied by hand into Music are still listed as only on the card")
    func cardOnly() {
        let profile = Self.sony
        let files = [CardFile(path: "Music/Other/manual.mp3", size: 500), CardFile(path: "Music/Mix.m3u8", size: 1)]
        let keyed = Dictionary(uniqueKeysWithValues: files.map { (CardLayout.caseKey($0.path), $0) })
        let items = CardOnlyFinder.find(allCardFiles: keyed, manifest: SyncManifest(), orphanedEntries: [],
                                        profile: profile)
        #expect(items.map(\.path) == ["Music/Other/manual.mp3"])
    }

    @Test("The checker accepts playlists in the music folder, in any case")
    func checker() {
        for name in ["Music", "music"] {
            var player = SamplePlayers.minimal
            player.baseFeatures.playlists?.folderName = name
            #expect(PlayerDefinitionChecker.problems(in: player).isEmpty, "\(name)")
        }
    }

    @Test("A feature's app note reaches the profile; none means none")
    func appNote() throws {
        #expect(Self.sony.featureNotes[.playlists]?.contains("untested") == true)
        #expect(Self.sony.featureNotes[.music] == nil)
        let q2 = BuiltInPlayers.shanlingQ2
        #expect(q2.profile(firmware: q2.firmwares[0].id)?.featureNotes.isEmpty == true)
    }

    @Test("An app note is saved only when there is one")
    func appNoteCoding() throws {
        let plain = FeatureFact(kind: .documented, note: "x")
        #expect(!String(decoding: try JSONEncoder().encode(plain), as: UTF8.self).contains("appNote"))
        let noted = FeatureFact(kind: .userReports, note: "x", appNote: "Untested.")
        #expect(try JSONDecoder().decode(FeatureFact.self, from: JSONEncoder().encode(noted)).appNote == "Untested.")
    }
}
