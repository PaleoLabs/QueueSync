//
//  LeftoverContentTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests finding audiobooks, podcasts and photos another firmware left on
//  a drive whose current firmware can't use them (#46), from the built-in
//  definitions: Q2 Pod → stock on the Shanling Q2, Sonix → stock on the
//  HiBy R1. And the sentences that say so.
//

import Foundation
import Testing
@testable import QueueSyncCore

private var q2Stock: DeviceProfile { BuiltInPlayers.shanlingQ2.profile(firmware: .q2Stock)! }
private var q2Pod: DeviceProfile { BuiltInPlayers.shanlingQ2.profile(firmware: .q2Pod)! }
private var r1Stock: DeviceProfile { BuiltInPlayers.hibyR1.profile(firmware: .r1Stock)! }

private func manifest(podcastFolder: String = "Podcasts") -> SyncManifest {
    var manifest = SyncManifest()
    manifest.audiobooks = [
        "b1": AudiobookRecord(folder: "Audiobooks/One", title: "One", files: [
            AudiobookFileRecord(path: "Audiobooks/One/1.m4b", sourceSize: 1_000, cardSize: 1_000, syncedAt: .now),
            AudiobookFileRecord(path: "Audiobooks/One/2.m4b", sourceSize: 500, cardSize: 500, syncedAt: .now),
        ]),
    ]
    manifest.podcasts = [
        "e1": PodcastEpisodeRecord(path: "\(podcastFolder)/Show/e1.mp3", showID: "s", showTitle: "Show", title: "E1",
                                   sourceSize: 300, cardSize: 300, syncedAt: .now),
    ]
    manifest.photos = [
        "p|a": PhotoRecord(path: "Photos/Trip/p.jpg", assetID: "p", albumID: "a", albumTitle: "Trip",
                           modified: nil, fullResolution: false, cardSize: 20, syncedAt: .now),
    ]
    return manifest
}

/// Every recorded file present, in folders that exist.
private func everything(podcastFolder: String = "Podcasts") -> (CardPath) -> Set<String>? {
    let all = ["audiobooks/one/1.m4b", "audiobooks/one/2.m4b", "\(podcastFolder.lowercased())/show/e1.mp3",
               "photos/trip/p.jpg"]
    return { folder in
        let mine = all.filter { $0.hasPrefix(folder.lowercased() + "/") }
        return mine.isEmpty ? nil : Set(mine)
    }
}

@Suite("Content left by another firmware")
struct LeftoverContentTests {

    @Test("The profile knows each other firmware's folder for a kind")
    func profileFolders() {
        #expect(q2Stock.kindFoldersOnOtherFirmwares[.audiobooks] == [FirmwareKindFolder(firmwareName: "Q2 Pod", folder: "Audiobooks")])
        #expect(q2Pod.kindFoldersOnOtherFirmwares[.audiobooks] == [])
        #expect(r1Stock.kindFoldersOnOtherFirmwares[.podcasts] == [FirmwareKindFolder(firmwareName: "Sonix", folder: "Podcast")])
    }

    @Test("Q2 on stock: Q2 Pod's audiobooks, podcasts and photos are found with their sizes")
    func q2StockFindsAll() {
        let found = LeftoverContentFinder.find(profile: q2Stock, manifest: manifest(), listFolder: everything())
        #expect(found == [
            LeftoverContent(kind: .audiobooks, firmwareName: "Q2 Pod", folder: "Audiobooks", bytes: 1_500),
            LeftoverContent(kind: .podcasts, firmwareName: "Q2 Pod", folder: "Podcasts", bytes: 300),
            LeftoverContent(kind: .photos, firmwareName: "Q2 Pod", folder: "Photos", bytes: 20),
        ])
    }

    @Test("R1 on stock: Sonix's books and episodes, in its own folder names")
    func r1StockFindsSonix() {
        let found = LeftoverContentFinder.find(profile: r1Stock, manifest: manifest(podcastFolder: "Podcast"),
                                               listFolder: everything(podcastFolder: "Podcast"))
        #expect(found == [
            LeftoverContent(kind: .audiobooks, firmwareName: "Sonix", folder: "Audiobooks", bytes: 1_500),
            LeftoverContent(kind: .podcasts, firmwareName: "Sonix", folder: "Podcast", bytes: 300),
        ])
        #expect(LeftoverContentFinder.tabMessage(found[1], current: r1Stock).contains("from Sonix in the Podcast folder"))
    }

    @Test("On a firmware that has every kind, nothing is left over, and no folder is listed")
    func q2PodFindsNothing() {
        var listed: [CardPath] = []
        let found = LeftoverContentFinder.find(profile: q2Pod, manifest: manifest()) { folder in
            listed.append(folder)
            return everything()(folder)
        }
        #expect(found.isEmpty)
        #expect(listed.isEmpty)
    }

    @Test("Files deleted from the drive no longer count")
    func deletedFilesDontCount() {
        let found = LeftoverContentFinder.find(profile: q2Stock, manifest: manifest()) { folder in
            folder == "Audiobooks" ? ["audiobooks/one/2.m4b"] : (folder == "Podcasts" ? [] : nil)
        }
        #expect(found == [LeftoverContent(kind: .audiobooks, firmwareName: "Q2 Pod", folder: "Audiobooks", bytes: 500)])
    }

    @Test("Files QueueSync didn't copy are never counted")
    func unrecordedFilesDontCount() {
        let found = LeftoverContentFinder.find(profile: q2Stock, manifest: SyncManifest()) { _ in
            ["audiobooks/mine.m4b", "podcasts/mine.mp3", "photos/mine.jpg"]
        }
        #expect(found.isEmpty)
    }

    @Test("The tab says how much, from where, and that the user decides")
    func tabMessage() {
        let leftover = LeftoverContent(kind: .audiobooks, firmwareName: "Q2 Pod", folder: "Audiobooks", bytes: 11_100_000_000)
        #expect(LeftoverContentFinder.tabMessage(leftover, current: q2Stock)
                == "The card still has 11.1 GB of audiobooks from Q2 Pod in the Audiobooks folder. Shanling (stock) can't use them. You can delete them in Finder, or keep them for switching back.")
    }

    @Test("Ready to Sync lists every kind in one sentence")
    func summary() {
        let found = LeftoverContentFinder.find(profile: q2Stock, manifest: manifest(), listFolder: everything())
        let sizes = found.map(\.sizeText)
        #expect(LeftoverContentFinder.summary(found, current: q2Stock)
                == "The card still has \(sizes[0]) of audiobooks, \(sizes[1]) of podcasts and \(sizes[2]) of photos from Q2 Pod. Shanling (stock) can't use them. You can delete them in Finder, or keep them for switching back.")
        #expect(LeftoverContentFinder.summary([], current: q2Stock) == nil)
    }

    @Test("Listing a real folder finds its files, not hidden ones, and nil for a missing folder")
    func listsRealFolder() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "leftover-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let book = root.appending(path: "Audiobooks/One")
        try FileManager.default.createDirectory(at: book, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: book.appending(path: "1.m4b"))
        try Data("x".utf8).write(to: book.appending(path: "._1.m4b"))
        #expect(LeftoverContentFinder.listFiles(in: "Audiobooks", cardRoot: root) == ["audiobooks/one/1.m4b"])
        #expect(LeftoverContentFinder.listFiles(in: "Podcasts", cardRoot: root) == nil)
    }
}
