//
//  PhotoMarksTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the Albums browser's marks (on Q2 / next sync / not chosen),
//  album counts, favorites, and the photo IDs in the Mac-side card record
//  they come from (#68). An older record loading is in
//  CardContentsStoreTests; when the section shows, in ComparedPlayerTests.
//
//  SAFETY
//  In-memory values and temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Photo marks")
struct PhotoMarksTests {

    func photo(_ id: String, favorite: Bool = false) -> PhotoAsset {
        PhotoAsset(id: id, created: Date(timeIntervalSince1970: 1_700_000_000), modified: nil,
                   isFavorite: favorite, isHidden: false, pixelWidth: 400, pixelHeight: 300,
                   originalFileName: "IMG_\(id).JPG", uniformTypeIdentifier: "public.jpeg")
    }

    /// A library with album "trip" (a, b) and "pets" (c), and a loose photo d.
    var library: PhotoLibraryContents {
        PhotoLibraryContents(
            assets: [photo("a", favorite: true), photo("b"), photo("c"), photo("d")],
            albums: [PhotoAlbum(id: "trip", title: "Trip", kind: .user, folderPath: [], assetIDs: ["a", "b"]),
                     PhotoAlbum(id: "pets", title: "Pets", kind: .user, folderPath: [], assetIDs: ["c"])])
    }

    /// A card record with these (asset, album) copies on it.
    func record(_ copies: [(String, String?)]) -> CardContentsRecord {
        var manifest = SyncManifest()
        manifest.photos = Dictionary(uniqueKeysWithValues: copies.map { asset, album in
            (PhotoPlanner.key(assetID: asset, albumID: album),
             PhotoRecord(path: "Photos/\(album ?? "")/\(asset).jpg", assetID: asset, albumID: album,
                         albumTitle: album, modified: nil, fullResolution: false, cardSize: 1, syncedAt: .now))
        })
        return CardContentsRecord(volumeUUID: "ABCD-1234", manifest: manifest)
    }

    @Test("The card record keeps each photo's id once, even when it's in two albums")
    func recordKeepsAssetIDs() {
        #expect(record([("a", "trip"), ("a", "pets"), ("d", nil)]).photoAssetIDs == ["a", "d"])
        // A manifest from before photos: known to have none.
        #expect(CardContentsRecord(volumeUUID: "ABCD", manifest: SyncManifest()).photoAssetIDs == [])
    }

    @Test("Without a Q2, nothing is marked")
    func noQ2() {
        let marks = PhotoMarks(record: nil, selection: nil, library: library)
        #expect(!marks.hasPlayer)
        #expect(marks.placement(of: photo("a")) == nil)
        #expect(marks.onPlayerCount(of: library.assets) == nil)
    }

    @Test("On Q2, next sync and not chosen follow the record and the Q2's settings")
    func placements() {
        let selection = PhotoSelection(isEnabled: true, includesAll: false, albumIDs: ["trip"])
        let marks = PhotoMarks(record: record([("a", "trip"), ("c", "pets")]), selection: selection,
                               library: library)
        #expect(marks.hasPlayer)
        #expect(marks.placement(of: photo("a")) == .onPlayer)
        // On the Q2 but no longer chosen: still on it until the next sync.
        #expect(marks.placement(of: photo("c")) == .onPlayer)
        #expect(marks.placement(of: photo("b")) == .nextSync)
        #expect(marks.placement(of: photo("d")) == .notChosen)
        #expect(marks.onPlayerCount(of: library.assets) == 2)
    }

    @Test("An album's marks count its photos on the Q2 and at the next sync")
    func albumMarks() {
        let selection = PhotoSelection(isEnabled: true, includesAll: false, albumIDs: ["trip"])
        let marks = PhotoMarks(record: record([("a", "trip")]), selection: selection, library: library)
        #expect(marks.groupMarks(of: ["a", "b"]) == GroupMarks(total: 2, syncable: 2, onPlayer: 1, nextSync: 1))
        #expect(marks.groupMarks(of: ["c"]) == GroupMarks(total: 1, syncable: 1, onPlayer: 0, nextSync: 0))
        #expect(PhotoMarks(record: nil, selection: nil, library: library).groupMarks(of: ["a"]) == nil)
    }

    @Test("All photos and albums brings loose photos too; Only favorites narrows it")
    func allAndFavorites() {
        let all = PhotoMarks(record: record([]), selection: PhotoSelection(isEnabled: true), library: library)
        #expect(library.assets.allSatisfy { all.placement(of: $0) == .nextSync })

        let favorites = PhotoMarks(record: record([]),
                                   selection: PhotoSelection(isEnabled: true, onlyFavorites: true),
                                   library: library)
        #expect(favorites.placement(of: photo("a")) == .nextSync)
        #expect(favorites.placement(of: photo("b")) == .notChosen)
    }

    @Test("With photos off, or a folder source, nothing is copied at the next sync")
    func offOrFolder() {
        let off = PhotoMarks(record: record([]), selection: PhotoSelection(isEnabled: false), library: library)
        #expect(off.placement(of: photo("a")) == .notChosen)
        let folder = PhotoMarks(record: record([]),
                                selection: PhotoSelection(isEnabled: true, source: .folder(bookmark: Data())),
                                library: library)
        #expect(folder.placement(of: photo("a")) == .notChosen)
    }
}
