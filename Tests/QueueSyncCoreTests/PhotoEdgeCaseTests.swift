//
//  PhotoEdgeCaseTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Edge cases for photos found while reviewing the planner after the
//  2026-11-28 end-to-end run: the "Automatically include photos from"
//  period at month ends, leap days and clock changes; photos on its
//  boundary; shrinking the period; the period with Only favorites and
//  hidden photos; old full-resolution copies (#129); album names
//  that clash on the card; the day in file names across time zones; and
//  edit dates surviving a save and load of the manifest.
//
//  SAFETY
//  Uses temporary folders only; never the real Photos library or a real
//  card.
//

import Foundation
import Testing
@testable import QueueSyncCore

// MARK: - Helpers

private func calendar(_ zone: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: zone) ?? .gmt
    return c
}

private let utc = calendar("UTC")

private func date(_ text: String) throws -> Date {
    try Date(text, strategy: .iso8601)
}

private func asset(_ id: String, created: Date, modified: Date? = nil, favorite: Bool = false,
                   hidden: Bool = false) -> PhotoAsset {
    PhotoAsset(id: id, created: created, modified: modified, isFavorite: favorite, isHidden: hidden,
               pixelWidth: 4_000, pixelHeight: 3_000, originalFileName: "IMG_\(id).HEIC",
               uniformTypeIdentifier: "public.heic")
}

private func album(_ id: String, _ title: String, _ assets: [String]) -> PhotoAlbum {
    PhotoAlbum(id: id, title: title, kind: .user, folderPath: [], assetIDs: assets)
}

private func write(_ card: TestCard, _ path: String, bytes: Int = 1) throws {
    let url = card.root.appending(path: path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(repeating: 1, count: bytes).write(to: url)
}

private func plan(_ library: PhotoLibraryContents, _ selection: PhotoSelection, card: TestCard,
                  manifest: SyncManifest = SyncManifest(), now: Date) -> PhotoPlan {
    PhotoPlanner.plan(library: library, selection: selection, manifest: manifest,
                      card: CardFolderListing.scan(folderName: card.profile.photos!.folderName, on: card.fileSystem,
                                                   includeLooseFiles: true),
                      photos: card.profile.photos!, nameBytes: card.profile.nameRules.maximumBytes, now: now, calendar: utc)
}

private func manifest(_ records: [PhotoRecord]) -> SyncManifest {
    var m = SyncManifest()
    m.photos = Dictionary(records.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
    return m
}

/// "Selected albums" with nothing ticked and a recent period.
private func recent(_ window: PhotoRecentWindow, favorites: Bool = false) -> PhotoSelection {
    PhotoSelection(isEnabled: true, includesAll: false, onlyFavorites: favorites, recentWindow: window)
}

// MARK: - The recent period

@Suite("Photos edge cases: the recent period")
struct PhotoRecentWindowEdgeTests {

    @Test("Counting back from a month end lands on the shorter month's last day", arguments: SyncProfiles.holding(.photos))
    func monthEnds(profile: DeviceProfile) throws {
        let now = try date("2026-03-31T12:00:00Z")
        #expect(PhotoRecentWindow.lastMonth.startDate(before: now, calendar: utc) == (try date("2026-02-28T12:00:00Z")))
        #expect(PhotoRecentWindow.last6Months.startDate(before: now, calendar: utc) == (try date("2025-09-30T12:00:00Z")))
        let may31 = try date("2026-05-31T12:00:00Z")
        #expect(PhotoRecentWindow.last3Months.startDate(before: may31, calendar: utc) == (try date("2026-02-28T12:00:00Z")))
    }

    @Test("A year back from a leap day is 28 February", arguments: SyncProfiles.holding(.photos))
    func leapDay(profile: DeviceProfile) throws {
        let now = try date("2028-02-29T08:00:00Z")
        #expect(PhotoRecentWindow.lastYear.startDate(before: now, calendar: utc) == (try date("2027-02-28T08:00:00Z")))
        #expect(PhotoRecentWindow.lastMonth.startDate(before: try date("2028-03-29T08:00:00Z"), calendar: utc)
                == (try date("2028-02-29T08:00:00Z")))
    }

    @Test("A week back across a clock change keeps the time of day", arguments: SyncProfiles.holding(.photos))
    func clockChange(profile: DeviceProfile) throws {
        // US clocks went forward on 8 March 2026: noon EDT back to noon EST
        // is 7 days less an hour.
        let newYork = calendar("America/New_York")
        let now = try date("2026-03-10T16:00:00Z") // 12:00 EDT
        let start = PhotoRecentWindow.lastWeek.startDate(before: now, calendar: newYork)
        #expect(start == (try date("2026-03-03T17:00:00Z"))) // 12:00 EST
        #expect(newYork.component(.hour, from: start) == 12)
    }

    @Test("A photo taken exactly at the start counts; a second earlier doesn't", arguments: SyncProfiles.holding(.photos))
    func boundary(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let now = try date("2026-11-28T12:00:00Z")
        let start = PhotoRecentWindow.lastWeek.startDate(before: now, calendar: utc)
        let lib = PhotoLibraryContents(assets: [asset("on", created: start),
                                                asset("before", created: start.addingTimeInterval(-1)),
                                                asset("today", created: now)])
        let p = plan(lib, recent(.lastWeek), card: card, now: now)
        #expect(Set(p.copies.map(\.assetID)) == ["on", "today"])
        #expect(p.copies.allSatisfy { $0.albumID == nil && !$0.destination.dropFirst(profile.path(.photos, "").count).contains("/") })
    }

    @Test("A photo taken after now (a camera clock set ahead) still counts as recent", arguments: SyncProfiles.holding(.photos))
    func future(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let now = try date("2026-11-28T12:00:00Z")
        let lib = PhotoLibraryContents(assets: [asset("ahead", created: now.addingTimeInterval(86_400 * 30))])
        #expect(plan(lib, recent(.lastWeek), card: card, now: now).copies.map(\.assetID) == ["ahead"])
    }

    @Test("Shrinking the period removes the photos now outside it, with the not-recent reason", arguments: SyncProfiles.holding(.photos))
    func shrinking(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let now = try date("2026-11-28T12:00:00Z")
        let lib = PhotoLibraryContents(assets: [asset("old", created: now.addingTimeInterval(-20 * 86_400)),
                                                asset("new", created: now.addingTimeInterval(-2 * 86_400))])
        let month = plan(lib, recent(.lastMonth), card: card, now: now)
        #expect(Set(month.copies.map(\.assetID)) == ["old", "new"])

        // As if that sync ran: both files on the card and in the manifest.
        var records: [PhotoRecord] = []
        for copy in month.copies {
            try write(card, copy.destination, bytes: 3)
            records.append(PhotoRecord(path: copy.destination, assetID: copy.assetID, albumID: nil, albumTitle: nil,
                                       modified: nil, fullResolution: false, cardSize: 3, syncedAt: now))
        }
        let week = plan(lib, recent(.lastWeek), card: card, manifest: manifest(records), now: now)
        #expect(week.copies.isEmpty && week.unchangedPhotos == 1)
        #expect(week.removals.map(\.reason) == [.notRecent])
        #expect(week.removals.first?.path.contains("IMG_old") == true)

        // The same photo ages out as time passes, with no setting changed.
        let later = plan(lib, recent(.lastMonth), card: card, manifest: manifest(records),
                         now: now.addingTimeInterval(15 * 86_400))
        #expect(later.removals.map(\.reason) == [.notRecent])

        // Back to "No photos" with nothing ticked: QueueSync chooses nothing,
        // and every recent photo goes.
        let none = PhotoSelection(isEnabled: true, includesAll: false)
        #expect(none.choosesNothing)
        #expect(plan(lib, none, card: card, manifest: manifest(records), now: now).removals.count == 2)
    }

    @Test("Only favorites and hidden photos apply to recent photos too", arguments: SyncProfiles.holding(.photos))
    func favoritesAndHidden(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let now = try date("2026-11-28T12:00:00Z")
        let day = now.addingTimeInterval(-86_400)
        let lib = PhotoLibraryContents(assets: [asset("plain", created: day), asset("fav", created: day, favorite: true),
                                                asset("hid", created: day, hidden: true),
                                                asset("hidfav", created: day, favorite: true, hidden: true)])
        #expect(Set(plan(lib, recent(.lastWeek), card: card, now: now).copies.map(\.assetID)) == ["plain", "fav"])
        #expect(plan(lib, recent(.lastWeek, favorites: true), card: card, now: now).copies.map(\.assetID) == ["fav"])
    }

    @Test("Under All photos the period is ignored, so old photos still come", arguments: SyncProfiles.holding(.photos))
    func ignoredUnderAll(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let now = try date("2026-11-28T12:00:00Z")
        let lib = PhotoLibraryContents(assets: [asset("old", created: try date("2001-01-01T00:00:00Z"))])
        let all = PhotoSelection(isEnabled: true, includesAll: true, recentWindow: .lastWeek)
        #expect(plan(lib, all, card: card, now: now).copies.map(\.assetID) == ["old"])
    }

    @Test("A recent photo in a ticked album is copied once, into the album, not loose as well", arguments: SyncProfiles.holding(.photos))
    func recentInTickedAlbum(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let now = try date("2026-11-28T12:00:00Z")
        let lib = PhotoLibraryContents(assets: [asset("1", created: now)], albums: [album("a", "Trip", ["1"])])
        var s = recent(.lastWeek)
        s.albumIDs = ["a"]
        let p = plan(lib, s, card: card, now: now)
        #expect(p.copies.map(\.destination) == [profile.path(.photos, "Trip/2026-11-28 IMG_1.jpg")])
    }
}

// MARK: - Old full-resolution copies

@Suite("Photos edge cases: copies from the dropped full-resolution option")
struct PhotoOldFullResolutionEdgeTests {

    private let now = Date(timeIntervalSince1970: 1_795_000_000)

    private func onCard(_ card: TestCard, fullResolution: Bool) throws -> SyncManifest {
        try write(card, card.profile.path(.photos, "Trip/a.jpg"), bytes: 7)
        return manifest([PhotoRecord(path: card.profile.path(.photos, "Trip/a.jpg"), assetID: "a", albumID: "t", albumTitle: "Trip",
                                     modified: nil, fullResolution: fullResolution, cardSize: 7, syncedAt: now)])
    }

    private var library: PhotoLibraryContents {
        PhotoLibraryContents(assets: [asset("a", created: now)], albums: [album("t", "Trip", ["a"])])
    }

    @Test("A photo copied at full resolution is redone as a screen-size copy, in place (#129)", arguments: SyncProfiles.holding(.photos))
    func redone(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let m = try onCard(card, fullResolution: true)
        let p = plan(library, PhotoSelection(isEnabled: true), card: card, manifest: m, now: now)
        #expect(p.copies.map(\.kind) == [.update] && p.copies.map(\.destination) == [profile.path(.photos, "Trip/a.jpg")])
        #expect(p.copies.allSatisfy { $0.replacedSize == 7 && $0.estimatedSize == PhotoPlanner.estimatedCopyBytes(for: profile.photos!) })
        #expect(p.removals.isEmpty)
    }

    @Test("A screen-size copy stays as it is", arguments: SyncProfiles.holding(.photos))
    func unchanged(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let m = try onCard(card, fullResolution: false)
        let p = plan(library, PhotoSelection(isEnabled: true), card: card, manifest: m, now: now)
        #expect(p.copies.isEmpty && p.unchangedPhotos == 1)
    }
}

// MARK: - Names on the card

@Suite("Photos edge cases: names on the card")
struct PhotoNamingEdgeTests {

    private let now = Date(timeIntervalSince1970: 1_795_000_000)

    @Test("Albums whose names differ only in case or accent form get separate folders", arguments: SyncProfiles.holding(.photos))
    func albumClashes(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let lib = PhotoLibraryContents(
            assets: [asset("1", created: now)],
            albums: [album("a", "Trip", ["1"]), album("b", "trip", ["1"]),
                     album("c", "Caf\u{E9}", ["1"]), album("d", "Cafe\u{301}", ["1"])])
        let folders = plan(lib, PhotoSelection(isEnabled: true), card: card, now: now).copies
            .map { String($0.destination.split(separator: "/")[1]) }
        #expect(folders.count == 4)
        #expect(Set(folders.map { CardLayout.caseKey($0) }).count == 4)
    }

    @Test("Album names the card can't hold are made safe", arguments: SyncProfiles.holding(.photos))
    func unsafeAlbumNames(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let lib = PhotoLibraryContents(
            assets: [asset("1", created: now)],
            albums: [album("a", "AC/DC: Live?", ["1"]), album("b", "...", ["1"]), album("c", "CON", ["1"]),
                     album("d", ".hidden", ["1"]), album("e", String(repeating: "x", count: 300), ["1"])])
        let folders = plan(lib, PhotoSelection(isEnabled: true), card: card, now: now).copies
            .map { String($0.destination.split(separator: "/")[1]) }
        #expect(folders.count == 5)
        for folder in folders {
            #expect(!folder.isEmpty && !folder.hasPrefix(".") && !folder.contains(":") && !folder.contains("?"))
            #expect(folder.utf8.count <= profile.nameRules.maximumBytes)
            #expect(folder.lowercased() != "con")
        }
    }

    @Test("The day in a file name is the day where the Mac is")
    func dayInTimeZone() throws {
        let late = try date("2024-07-01T23:30:00Z")
        let a = asset("1", created: late)
        #expect(PhotoPlanner.fileName(for: a, nameBytes: TestQ2.nameBytes, calendar: calendar("America/New_York")).hasPrefix("2024-07-01 "))
        #expect(PhotoPlanner.fileName(for: a, nameBytes: TestQ2.nameBytes, calendar: calendar("Asia/Tokyo")).hasPrefix("2024-07-02 "))
    }
}

// MARK: - Edit dates in the manifest

@Suite("Photos edge cases: edit dates in the manifest")
struct PhotoManifestDateTests {

    /// Saves the manifest to the card and reads it back, as the next sync does.
    private func roundTrip(_ m: SyncManifest, on card: TestCard) throws -> SyncManifest {
        var copy = m
        try copy.save(to: card.fileSystem)
        return try SyncManifest.load(from: card.fileSystem)
    }

    @Test("A photo edited at a whole second isn't copied again after the manifest is saved", arguments: SyncProfiles.holding(.photos))
    func wholeSeconds(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let edited = Date(timeIntervalSince1970: 1_795_000_000)
        try write(card, profile.path(.photos, "a.jpg"), bytes: 4)
        let saved = try roundTrip(manifest([PhotoRecord(path: profile.path(.photos, "a.jpg"), assetID: "a", albumID: nil,
                                                        albumTitle: nil, modified: edited, fullResolution: false,
                                                        cardSize: 4, syncedAt: edited)]), on: card)
        let lib = PhotoLibraryContents(assets: [asset("a", created: edited, modified: edited)])
        let p = plan(lib, recent(.lastWeek), card: card, manifest: saved, now: edited)
        #expect(p.copies.isEmpty && p.unchangedPhotos == 1)
    }

    @Test("A photo edited part-way through a second isn't copied again after the manifest is saved", arguments: SyncProfiles.holding(.photos))
    func fractionalSeconds(profile: DeviceProfile) throws {
        // "Photos: every photo is copied again on every sync" (#100): the
        // manifest saves dates as ISO 8601 without fractions, so the planner
        // compares edit dates to the whole second.
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let edited = Date(timeIntervalSince1970: 1_795_000_000.437)
        try write(card, profile.path(.photos, "a.jpg"), bytes: 4)
        let saved = try roundTrip(manifest([PhotoRecord(path: profile.path(.photos, "a.jpg"), assetID: "a", albumID: nil,
                                                        albumTitle: nil, modified: edited, fullResolution: false,
                                                        cardSize: 4, syncedAt: edited)]), on: card)
        let lib = PhotoLibraryContents(assets: [asset("a", created: edited, modified: edited)])
        let p = plan(lib, recent(.lastWeek), card: card, manifest: saved, now: edited)
        #expect(p.copies.isEmpty && p.unchangedPhotos == 1)
    }
}

// MARK: - Nothing chosen

@Suite("Photos: nothing chosen, or nothing chosen can be synced (#311, #330)")
struct PhotoNothingChosenTests {

    /// The tab's decision, worked out as `DevicePhotosView` does.
    private func nothing(_ selection: PhotoSelection, in library: PhotoLibraryContents, now: Date) -> NothingToSync? {
        let onCard = PhotoRecord(path: "Photos/x.jpg", assetID: "x", albumID: nil, albumTitle: nil, modified: nil,
                                 fullResolution: false, cardSize: 1, syncedAt: now)
        let wanted = PhotoPlanner.wantedKeys(library: library, selection: selection, now: now, calendar: utc)
        // With none of QueueSync's photos on the card there's nothing to warn about.
        #expect(selection.nothingToSync(in: library, wanted: wanted, records: [:]) == nil)
        return selection.nothingToSync(in: library, wanted: wanted, records: ["x|": onCard])
    }

    @Test("Each setting: albums, the recent period, Only favorites, All, off, and an empty library")
    func everySetting() throws {
        let now = try date("2026-12-25T12:00:00Z")
        let library = PhotoLibraryContents(assets: [asset("old", created: try date("2020-01-01T12:00:00Z"))],
                                           albums: [album("trip", "Trip", ["old"]), album("empty", "Empty", [])])
        func selected(_ ids: Set<String> = [], favorites: Bool = false,
                      recent: PhotoRecentWindow? = nil) -> PhotoSelection {
            PhotoSelection(isEnabled: true, includesAll: false, albumIDs: ids, onlyFavorites: favorites,
                           recentWindow: recent)
        }
        #expect(nothing(selected(), in: library, now: now) == .notChosen)
        #expect(nothing(selected(["gone"]), in: library, now: now) == .notChosen)
        #expect(nothing(selected(["trip"]), in: library, now: now) == nil)
        #expect(nothing(selected(["empty"]), in: library, now: now) == .cantSync)
        // The recent period picks photos though no album is ticked, or fits none.
        #expect(nothing(selected(recent: .lastWeek), in: library, now: now) == .notChosen)
        #expect(nothing(selected(recent: .lastWeek), in: library, now: try date("2020-01-03T12:00:00Z")) == nil)
        #expect(nothing(selected(["trip"], favorites: true), in: library, now: now) == .cantSync)
        #expect(nothing(PhotoSelection(isEnabled: true), in: library, now: now) == nil)
        #expect(nothing(PhotoSelection(isEnabled: true, onlyFavorites: true), in: library, now: now) == .cantSync)
        #expect(nothing(PhotoSelection(includesAll: false), in: library, now: now) == nil) // off
        // An empty library: a sync leaves the card's photos alone (#324).
        #expect(nothing(PhotoSelection(isEnabled: true), in: PhotoLibraryContents(), now: now) == nil)
        #expect(nothing(selected(), in: PhotoLibraryContents(), now: now) == nil)
        // A source that isn't available yet: a sync leaves photos alone.
        #expect(nothing(PhotoSelection(isEnabled: true, source: .folder(bookmark: Data()), includesAll: false),
                        in: library, now: now) == nil)
    }
}
