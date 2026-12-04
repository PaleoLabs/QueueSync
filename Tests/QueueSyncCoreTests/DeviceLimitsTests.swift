//
//  DeviceLimitsTests.swift
//  QueueSyncCoreTests
//
//  "Device limits in the profile" (#5): the limits and storage facts that
//  moved from the code into player definitions are the ones the sync
//  engine actually uses. Each test gives a player other numbers than the
//  Q2's and checks the result follows them. (The Q2's own numbers are
//  pinned in PlayerTests.swift.)
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Device limits in the profile")
struct DeviceLimitsTests {

    /// The Q2 with some storage facts changed, as Q2 Pod.
    private func q2Pod(_ change: (inout PlayerDefinition) -> Void) throws -> DeviceProfile {
        var player = BuiltInPlayers.shanlingQ2
        change(&player)
        return try #require(player.profile(firmware: .q2Pod))
    }

    @Test("Song paths keep to the player's name limit")
    func nameLimit() throws {
        let profile = try q2Pod { $0.storage.nameRules.maximumBytes = 40 }
        let long = String(repeating: "x", count: 90)
        let path = CardLayout(profile: profile).preferredPath(for: makeTrack(id: "T", title: long, artist: long,
                                                                             album: long))
        let names = path.split(separator: "/").dropFirst()
        #expect(names.count == 3)
        #expect(names.allSatisfy { $0.utf8.count <= 40 })
        let variant = CardLayout.variant(of: path, number: 12, maximumBytes: 40)
        #expect(variant.split(separator: "/").last.map { $0.utf8.count <= 40 && $0.hasSuffix(" (12)") } == true)
        #expect(CardLayout.isSameOrVariant(variant, of: path, maximumBytes: 40))
    }

    @Test("Card-only music is looked for in the music folder only, unless the player says the whole card")
    func cardOnlyScope() throws {
        let files = ["Music/A/B/manual.mp3", "Ringtones/ding.mp3", "loose.mp3"]
            .map { CardFile(path: $0, size: 1) }
        let byKey = Dictionary(uniqueKeysWithValues: files.map { (CardLayout.caseKey($0.path), $0) })
        func found(_ profile: DeviceProfile) -> [String] {
            CardOnlyFinder.find(allCardFiles: byKey, manifest: SyncManifest(), orphanedEntries: [],
                                profile: profile).map(\.path)
        }
        #expect(found(.q2Pod) == ["loose.mp3", "Music/A/B/manual.mp3", "Ringtones/ding.mp3"])
        let musicOnly = try q2Pod { $0.storage.cardOnlyMusicScope = .musicFolder }
        #expect(found(musicOnly) == ["Music/A/B/manual.mp3"])
    }

    @Test("Covers use the player's file name and leave its own artwork names alone")
    func coverNames() throws {
        let covers = AlbumCoverFeature(fileName: "folder.jpg", maximumPixels: 300,
                                       folderArtworkNames: ["folder.jpg", "albumart.jpg"])
        let write = AlbumCovers.write(in: "Music/A/B", source: .track("T"), sourceKey: "k", name: "A — B",
                                      ours: [:], cardFiles: [:], covers: covers)
        #expect(write?.path == "Music/A/B/folder.jpg")
        let theirs = [CardLayout.caseKey("Music/A/B/albumart.jpg"): CardFile(path: "Music/A/B/albumart.jpg", size: 1)]
        #expect(AlbumCovers.write(in: "Music/A/B", source: .track("T"), sourceKey: "k", name: "A — B",
                                  ours: [:], cardFiles: theirs, covers: covers) == nil)
        // A cover.jpg isn't this player's artwork, so it doesn't stop one.
        let other = [CardLayout.caseKey("Music/A/B/cover.jpg"): CardFile(path: "Music/A/B/cover.jpg", size: 1)]
        #expect(AlbumCovers.write(in: "Music/A/B", source: .track("T"), sourceKey: "k", name: "A — B",
                                  ours: [:], cardFiles: other, covers: covers) != nil)
    }

    @Test("A player without album covers gets none planned, and old ones are taken away")
    func noCovers() {
        var manifest = SyncManifest()
        manifest.albumCovers = ["Music/X/Y/cover.jpg": .init(sourceKey: "k", writtenAt: .now)]
        let plan = SyncPlanner.plan(selection: resolved([]),
                                    allSelectedIDs: [], manifest: manifest, cardFiles: [:],
                                    layout: CardLayout(profile: .q2Pod), albumCovers: nil)
        #expect(plan.coverWrites.isEmpty)
        #expect(plan.coverRemovals == ["Music/X/Y/cover.jpg"])
    }

    @Test("The free space kept is the player's")
    func reservedFreeSpace() {
        let plan = SyncPlan()
        let tight = SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false, availableBytes: 150_000_000,
                                      reservedFreeBytes: 200_000_000, includeRemovals: false, on: "card")
        #expect(!tight.canApply)
        let roomy = SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false, availableBytes: 150_000_000,
                                      reservedFreeBytes: 100_000_000, includeRemovals: false, on: "card")
        #expect(roomy.canApply)
    }

    @Test("Windows' folders are reserved on every player, without the definition listing them")
    func commonReservedItems() throws {
        let profile = try q2Pod {
            $0.firmwares[1].reservedItems = ReservedItemRules(reservedRootNames: [], reservedAnywhereNames: [],
                                                              reservedNameFragments: [],
                                                              appOwnedHiddenNames: [".q2sync"])
        }
        #expect(profile.reservedItems.isReserved(components: ["System Volume Information", "x"]))
        #expect(profile.reservedItems.isReserved(components: ["$RECYCLE.BIN"]))
        #expect(!profile.reservedItems.isReserved(components: ["Music", "System Volume Information"]))
    }

    @Test("Storage facts a definition leaves out take the cautious defaults")
    func storageDefaults() throws {
        let json = #"{"fileSystems": ["exfat"], "mountPath": "/sdcard", "cardOnlyMusicScope": "everywhere"}"#
        let storage = try JSONDecoder().decode(StorageFacts.self, from: Data(json.utf8))
        #expect(storage.nameRules == NameRules())
        #expect(storage.nameRules.maximumBytes == 100 && !storage.nameRules.caseSensitive)
        #expect(storage.reservedFreeBytes == 200_000_000)
        #expect(storage.partitionScheme == nil)
        // A scope this version doesn't know reads as the cautious one.
        #expect(storage.cardOnlyMusicScope == .musicFolder)
    }

    @Test("A photos block needs a screen size; its output size defaults to twice that")
    func photoBlockCoding() throws {
        let block = try JSONDecoder().decode(PhotoFeature.self, from: Data(
            #"{"folderName": "Pictures", "screenSize": {"width": 240, "height": 320}}"#.utf8))
        #expect(block.outputSize == PixelSize(width: 480, height: 640))
        #expect(block.maximumPerAlbum == nil && block.maximumAlbums == nil)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(PhotoFeature.self, from: Data(#"{"folderName": "Pictures"}"#.utf8))
        }
    }

    @Test("Limits in every block save and load unchanged")
    func blocksRoundTrip() throws {
        var features = Features(
            albumCovers: AlbumCoverFeature(fileName: "folder.jpg", maximumPixels: 500, folderArtworkNames: ["folder.jpg"]),
            audiobooks: AudiobookFeature(folderName: "Books", maximumFileBytes: 4_000_000_000, longFileWarningSeconds: 3600),
            podcasts: PodcastFeature(folderName: "Shows", allowsVideo: true),
            photos: PhotoFeature(folderName: "Pictures", screenSize: PixelSize(width: 240, height: 320),
                                 outputSize: PixelSize(width: 480, height: 640), maximumPerAlbum: 10, maximumAlbums: 5))
        features.music = MusicFeature(folderName: "Music")
        let loaded = try JSONDecoder().decode(Features.self, from: JSONEncoder().encode(features))
        #expect(loaded == features)

        var storage = StorageFacts(fileSystems: [.fat], mountPath: "/mnt/sd")
        storage.partitionScheme = .guid
        storage.nameRules = NameRules(maximumBytes: 64)
        storage.reservedFreeBytes = 50_000_000
        storage.cardOnlyMusicScope = .wholeCard
        #expect(try JSONDecoder().decode(StorageFacts.self, from: JSONEncoder().encode(storage)) == storage)
    }
}
