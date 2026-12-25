//
//  SearchFieldTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the search fields: what the Photos browser and the Music and
//  Photos tabs find (#315, #316), and which field Edit › Find focuses (#318).
//  Also where an export's save window starts (#307).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Search fields")
struct SearchFieldTests {

    func photo(_ id: String, _ name: String?, hidden: Bool = false) -> PhotoAsset {
        PhotoAsset(id: id, created: Date(timeIntervalSince1970: 1_700_000_000), modified: nil,
                   isFavorite: false, isHidden: hidden, pixelWidth: 4, pixelHeight: 3,
                   originalFileName: name, uniformTypeIdentifier: "public.jpeg")
    }

    var library: PhotoLibraryContents {
        PhotoLibraryContents(
            assets: [photo("a", "Harbor 1.jpg"), photo("b", "IMG_2.jpg"), photo("c", "IMG_3.jpg"),
                     photo("d", "Café.jpg"), photo("e", "Harbor 9.jpg")],
            albums: [PhotoAlbum(id: "nights", title: "Harbor Nights", kind: .user, folderPath: ["Été"], assetIDs: ["a", "b"]),
                     PhotoAlbum(id: "trip", title: "Trip", kind: .user, folderPath: [], assetIDs: ["c", "e"]),
                     PhotoAlbum(id: "pets", title: "Pets", kind: .user, folderPath: [], assetIDs: ["c", "d"])])
    }

    @Test("Photos browser: an album found by name keeps all its photos, others only the matching ones (#316)")
    func photoBrowser() {
        let found = PhotoSearch.filter(library, matching: "harbor")
        #expect(found.albums.map(\.id) == ["nights", "trip"])
        #expect(found.albums.map(\.assetIDs) == [["a", "b"], ["e"]])
        // All Photos: what the albums show, and any other match.
        #expect(found.assets.map(\.id) == ["a", "b", "e"])

        #expect(PhotoSearch.filter(library, matching: " ") == library)
        let none = PhotoSearch.filter(library, matching: "sunset")
        #expect(none.albums.isEmpty && none.assets.isEmpty)
    }

    @Test("Photos browser: accents don't matter, typed or not (#315)")
    func photoAccents() {
        #expect(PhotoSearch.filter(library, matching: "cafe").assets.map(\.id) == ["d"])
        #expect(PhotoSearch.filter(library, matching: "hárbor").albums.map(\.id) == ["nights", "trip"])
    }

    @Test("Photos tab: albums by name or folder, without accents (#315)")
    func photosTab() {
        #expect(PhotoSearch.albums(library.albums, matching: "hárbor").map(\.id) == ["nights"])
        #expect(PhotoSearch.albums(library.albums, matching: "ete").map(\.id) == ["nights"])
        #expect(PhotoSearch.albums(library.albums, matching: "  ").count == 3)
        #expect(PhotoSearch.albums(library.albums, matching: "IMG").isEmpty)
    }

    @Test("Music tab: titles and subtitles, without accents (#315)")
    func musicTab() {
        let groups = [TrackGroup(id: "1", title: "Lemonade", subtitle: "Beyoncé", trackIDs: []),
                      TrackGroup(id: "2", title: "Café Music", subtitle: nil, trackIDs: []),
                      TrackGroup(id: "3", title: "Help!", subtitle: "The Beatles", trackIDs: [])]
        #expect(groups.matching("beyonce").map(\.id) == ["1"])
        #expect(groups.matching("CAFE").map(\.id) == ["2"])
        #expect(groups.matching("hélp").map(\.id) == ["3"])
        #expect(groups.matching(" ").count == 3)
    }

    @Test("Find reaches the new browser's field, which appears before the old one goes (#318)")
    func findAfterSwitching() {
        let browsers: [FilterField] = [.musicBrowser, .booksBrowser, .episodesBrowser, .photosBrowser]
        for old in browsers {
            for new in browsers where new != old {
                var fields = FilterFields()
                fields.appeared(old)
                fields.appeared(new)
                fields.disappeared(old)
                #expect(fields.front == new)
            }
        }
    }

    @Test("Find: the sync preview's field comes first; with none on screen there's nothing to find")
    func findOrder() {
        var fields = FilterFields()
        #expect(fields.front == nil)
        fields.appeared(.musicTab)
        fields.appeared(.syncPreview)
        #expect(fields.front == .syncPreview)
        fields.disappeared(.syncPreview)
        #expect(fields.front == .musicTab)
    }

    @Test("An export starts in Documents, then in the folder last used, unless it's gone (#307)")
    func exportFolder() throws {
        let name = "ExportFolderTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let home = FileManager.default.temporaryDirectory.appending(path: name, directoryHint: .isDirectory)
        let last = home.appending(path: "My Lists", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: last, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        func start() -> String { ExportFolder.start(defaults: defaults, home: home).standardizedFileURL.path }

        #expect(start() == home.appending(path: "Documents").standardizedFileURL.path)
        ExportFolder.remember(for: last.appending(path: "songs.csv"), defaults: defaults)
        #expect(start() == last.standardizedFileURL.path)
        try FileManager.default.removeItem(at: last)
        #expect(start() == home.appending(path: "Documents").standardizedFileURL.path)
    }
}
