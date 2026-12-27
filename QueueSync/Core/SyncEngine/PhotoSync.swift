//
//  PhotoSync.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Plans the photo part of a sync (issue #68): which photos to put on the
//  card and in which folder, which are already there, which to redo, and
//  which QueueSync copied earlier but are no longer wanted.
//
//  ON THE CARD (players with a `photos` block; folder from the block)
//      Photos/<YYYY-MM-DD> <name>.jpg              (in no album)
//      Photos/<Album>/<YYYY-MM-DD> <name>.jpg      (in an album)
//      e.g.  Photos/Iceland/2024-07-01 IMG_1234.jpg
//  The player's All Photos shows the loose photos, then every album
//  folder's; each album folder is also its own album. Albums inside
//  Photos folders are flattened to one level. Every photo is a JPEG
//  (HEIC and PNG originals too), named by the day it was taken in this
//  Mac's time zone and the original's name ("Photo" if unknown).
//
//  WHICH PHOTOS GO WHERE
//  • "All photos and albums": each user album as a folder, plus every
//    photo in no user album loose in `Photos/`, so All Photos shows the
//    whole library. Hidden photos and smart albums (Favorites, Recently
//    Added, media types, Hidden) don't come.
//  • "Selected albums": each ticked album as a folder (Hidden included if
//    ticked: it's the only way hidden photos sync). Photos from
//    "Automatically include photos from" go loose in `Photos/`, unless a
//    ticked album already brings them.
//  • "Only favorites" keeps only favourites, in every folder.
//  • A photo in two albums is copied twice (exFAT has no links), and shows
//    twice in All Photos.
//  • A player may show only so many photos per grid (All Photos, and each
//    album) and so many albums (`PhotoFeature.maximumPerAlbum`,
//    `maximumAlbums`). Everything is still copied; the plan warns.
//
//  SAFETY
//  • `Photos/` is a reserved folder; `PathGuard` lets QueueSync change only
//    `Photos/[<album>/]<.jpg/.jpeg/.png>` there, and only on a player
//    with a `photos` block.
//  • QueueSync records every photo it copies in the manifest
//    (`SyncManifest.photos`), one record per photo per folder, and only
//    ever replaces or removes files recorded there. Files someone else
//    put in `Photos/` are never overwritten (a new photo takes a free
//    name) or removed.
//  • A renamed album's folder is renamed on the card with its photos (#351).
//  • Removing photos is a removal like a song's: only when the user ticks
//    "remove" in the review sheet, never in an automatic sync.
//  • If the Photos library can't be read, the caller doesn't plan photos
//    at all. Only the Photos library source exists so far: a folder
//    source plans nothing and says so.
//
//  HOW IT FITS
//  `SyncCoordinator` scans `Photos/`, calls `PhotoPlanner.plan` and stores
//  the result in `SyncPlan.photos`; `SyncExecutor` renders and writes it.
//

import Foundation

// MARK: - Manifest record

/// One photo QueueSync put in one card folder.
struct PhotoRecord: Codable, Sendable, Hashable {
    /// Its file, e.g. `Photos/Iceland/2024-07-01 IMG_1234.jpg`.
    var path: CardPath
    /// The photo (`PhotoAsset.id`).
    var assetID: String
    /// The album whose folder it's in, and its title when copied; `nil`
    /// for a photo loose in `Photos/`.
    var albumID: String?
    var albumTitle: String?
    /// The photo's edit date when copied: a later one redoes the copy.
    var modified: Date?
    /// Copied at full resolution, before that option was dropped (#129):
    /// such a photo is redone as a screen-size copy. Always `false` now;
    /// kept so older manifests still load.
    var fullResolution: Bool
    /// The card file's size after writing.
    var cardSize: UInt64
    var syncedAt: Date
    /// Its SHA-256 and date, for Verify Card (#346).
    var stamp: CardStamp? = nil

    /// The manifest key: one asset can be in several folders.
    var key: String { PhotoPlanner.key(assetID: assetID, albumID: albumID) }

    /// The album's folder on the card (`Photos` for a loose photo).
    var folder: CardPath {
        guard let slash = path.lastIndex(of: "/") else { return path }
        return String(path[..<slash])
    }
}

// MARK: - Plan

/// Writing one photo to the card.
struct PhotoCopy: Sendable, Hashable, Identifiable {

    enum Kind: String, Sendable {
        /// Not in the record yet.
        case add
        /// In the record, but edited since, missing, changed on the card,
        /// or an old full-resolution copy.
        case update
    }

    let kind: Kind
    let assetID: String
    let albumID: String?
    let albumTitle: String?
    let destination: CardPath
    let modified: Date?
    /// A guess at the card file's size, for the capacity bar.
    let estimatedSize: UInt64
    /// For an update, the size of the card file it replaces (0 if missing).
    var replacedSize: UInt64 = 0
    /// `true` for an update whose older file isn't on the card.
    var isMissing = false

    /// `true` if it counts as Add (`CopyOperation.isAdd`, #396).
    var isAdd: Bool { kind == .add || isMissing }

    /// The manifest key for this photo in this folder.
    var key: String { PhotoPlanner.key(assetID: assetID, albumID: albumID) }
    var id: CardPath { destination }
}

/// Removing one photo QueueSync copied earlier.
struct PhotoRemoval: Sendable, Hashable, Identifiable {

    /// Why it's no longer wanted (worded in the review sheet).
    enum Reason: String, Sendable {
        /// "Sync photos" is off.
        case photosOff
        /// It's gone from the Photos library.
        case notInLibrary
        /// "Only favorites" is on and it isn't one.
        case notFavorite
        /// It's hidden now, and Hidden isn't what brought it.
        case hidden
        /// Its album is gone, or it was taken out of the album. A loose
        /// photo that's now in an album goes in that album's folder instead.
        case notInAlbum
        /// Its album isn't chosen any more.
        case albumNotChosen
        /// It came from "Automatically include photos from", and is now
        /// older than that, or that's off.
        case notRecent
    }

    let key: String
    let assetID: String
    let albumTitle: String?
    let path: CardPath
    let cardSize: UInt64
    let reason: Reason
    var id: CardPath { path }
}

/// A grid on the Q2 that holds more photos than Q2 Pod shows.
struct PhotoLimitWarning: Sendable, Hashable {
    /// The album's title, or `nil` for All Photos.
    let albumTitle: String?
    /// How many photos it will have.
    let count: Int
}

/// The photo part of a sync.
struct PhotoPlan: Sendable, Equatable {
    var copies: [PhotoCopy] = []
    /// Photos no longer wanted. All need the user's "remove" choice.
    var removals: [PhotoRemoval] = []
    /// Records whose file is gone from the card and that aren't wanted.
    var forgotten: [String] = []
    /// Folders that follow their album's new name (#351), renamed last.
    var folderRenames: [PhotoAlbumRename] = []
    /// Wanted photos already on the card as QueueSync wrote them.
    var unchangedPhotos = 0
    /// All Photos and albums with more than `PhotoPlanner.maximumPerGrid`.
    var overLimit: [PhotoLimitWarning] = []
    /// Album folders the card will have, if more than Q2 Pod lists.
    var tooManyAlbums: Int?
    /// `true` if Photos had no photos at all, so the ones on the card were
    /// left alone (#324). `SyncCoordinator` says so in `unreadSources`.
    var isLibraryEmpty = false
    /// Set when photos weren't planned at all, e.g. the Photos library
    /// couldn't be read. Shown in the review sheet; nothing changes.
    var note: String?

    var bytesToCopy: UInt64 { copies.reduce(0) { $0 + $1.estimatedSize } }

    /// What the player won't show, one line each, e.g. "“Holiday” has 812
    /// photos: the Q2 shows only the first 500. All are copied." Empty if
    /// nothing is over the player's limits.
    func limitLines(profile: DeviceProfile) -> [String] {
        let player = profile.playerShortName
        var lines: [String] = []
        if let most = profile.photos?.maximumPerAlbum {
            lines = overLimit.map { warning in
                let place = warning.albumTitle.map { "“\($0)”" } ?? "All Photos"
                return "\(place) has \(warning.count.formatted()) photos: the \(player) shows only the first \(most). All are copied."
            }
        }
        if let albums = tooManyAlbums, let most = profile.photos?.maximumAlbums {
            lines.append("\(albums.formatted()) albums: the \(player) lists only the first \(most).")
        }
        return lines
    }
    /// Space freed by the files updates replace.
    var bytesFreedByUpdates: UInt64 { copies.reduce(0) { $0 + $1.replacedSize } }
    var bytesFreedByRemovals: UInt64 { removals.reduce(0) { $0 + $1.cardSize } }
    var photosToAdd: Int { copies.filter(\.isAdd).count }
    var photosToUpdate: Int { copies.filter { !$0.isAdd }.count }

    var isEmpty: Bool { copies.isEmpty && removals.isEmpty && forgotten.isEmpty && folderRenames.isEmpty }
}

/// Builds the photo plan. Pure: changes nothing.
enum PhotoPlanner {

    /// A screen-size copy measured at 750 × 580 is about this big; other
    /// output sizes scale it by area (`estimatedCopyBytes(for:)`).
    private static let measuredCopyBytes: UInt64 = 120_000
    private static let measuredCopyArea = 750.0 * 580.0

    /// Estimated size of one copy fitted to `photos.outputSize`.
    static func estimatedCopyBytes(for photos: PhotoFeature) -> UInt64 {
        let area = Double(max(photos.outputSize.width, 1)) * Double(max(photos.outputSize.height, 1))
        return UInt64((Double(measuredCopyBytes) * area / measuredCopyArea).rounded())
    }

    /// What the wanted photos take on the card after the next sync: the
    /// real size of each one already there, `copyBytes` for each one still
    /// to copy, or redo as an old full-resolution copy (#107).
    ///
    /// - Parameters:
    ///   - wanted: The manifest keys of the photos wanted (`wantedKeys`).
    ///   - records: The manifest's photo records.
    ///   - copyBytes: The estimated size of one copy (`estimatedCopyBytes`).
    /// - Returns: The bytes, and how many of the photos are estimated.
    static func cardBytes(of wanted: some Sequence<String>, records: [String: PhotoRecord],
                          copyBytes: UInt64) -> (bytes: UInt64, estimated: Int) {
        var bytes: UInt64 = 0
        var estimated = 0
        for key in wanted {
            if let record = records[key], !record.fullResolution {
                bytes += record.cardSize
            } else {
                bytes += copyBytes
                estimated += 1
            }
        }
        return (bytes, estimated)
    }

    /// Space the next sync frees by redoing the wanted photos' old
    /// full-resolution copies at screen size (#126).
    static func bytesFreedByResizing(_ wanted: some Sequence<String>, records: [String: PhotoRecord],
                                     copyBytes: UInt64) -> UInt64 {
        wanted.reduce(0) { sum, key in
            guard let record = records[key], record.fullResolution, record.cardSize > copyBytes else { return sum }
            return sum + record.cardSize - copyBytes
        }
    }

    /// The manifest key for a photo in a folder.
    static func key(assetID: String, albumID: String?) -> String {
        "\(assetID)|\(albumID ?? "")"
    }

    /// One photo wanted in one folder.
    private struct Placement {
        let asset: PhotoAsset
        let album: PhotoAlbum?
        var key: String { PhotoPlanner.key(assetID: asset.id, albumID: album?.id) }
    }

    /// - Parameters:
    ///   - library: Every photo and album in the Photos library.
    ///   - selection: The Q2's Photos settings.
    ///   - manifest: The card's manifest.
    ///   - card: What's in `Photos/` now, loose files included.
    ///   - photos: The profile's photos block: folder, copy size, limits.
    ///   - nameBytes: The player's longest name (`NameRules.maximumBytes`).
    ///   - now: When the sync starts, for "Automatically include photos from".
    ///   - calendar: For that period and the date in file names (its time zone).
    static func plan(library: PhotoLibraryContents, selection: PhotoSelection, manifest: SyncManifest,
                     card: CardFolderListing, photos: PhotoFeature, nameBytes: Int,
                     now: Date = .now, calendar: Calendar = .current) -> PhotoPlan {
        var plan = PhotoPlan()
        let folderName = photos.folderName
        let copyBytes = estimatedCopyBytes(for: photos)
        guard selection.source == .photosLibrary else {
            plan.note = "Syncing photos from a folder isn't available yet, so photos were left as they are."
            return plan
        }
        let records = manifest.photos ?? [:]
        // Few people delete every photo, and a failed read also looks like
        // an empty library: leave the card's photos alone (#324). With
        // photos off the library isn't read, and an empty one stands in for
        // it: the photos go. None on the card: nothing to leave alone.
        if selection.isEnabled, library.isEmpty, !records.isEmpty {
            plan.isLibraryEmpty = true
            return plan
        }
        let placements = selection.isEnabled ? wanted(library: library, selection: selection,
                                                      now: now, calendar: calendar) : []
        let wantedKeys = Set(placements.map(\.key))

        // Paths spoken for: QueueSync's own photos and everything else on the
        // card. Which album owns each recorded folder.
        var usedPaths = Set(records.values.map { CardLayout.caseKey($0.path) }).union(card.files.keys)
        var folderByAlbum: [String: CardPath] = [:]
        var albumByFolder: [String: String] = [:]
        for (_, record) in records.sorted(by: { $0.key < $1.key }) {
            guard let albumID = record.albumID else { continue }
            folderByAlbum[albumID] = folderByAlbum[albumID] ?? record.folder
            albumByFolder[CardLayout.caseKey(record.folder)] = albumByFolder[CardLayout.caseKey(record.folder)] ?? albumID
        }

        // New names for the folders of albums that stay, before a new album
        // can get one. A folder two albums share keeps its name.
        var folders = PhotoAlbumFolders(card: card, folderName: folderName,
                                        taken: card.folders.union(albumByFolder.keys).union(card.files.keys), nameBytes: nameBytes)
        let inAlbums = records.values.filter { $0.albumID != nil }
        let albumsInFolder = Dictionary(grouping: inAlbums, by: { CardLayout.caseKey($0.folder) })
            .mapValues { Set($0.map(\.albumID)).count }
        let recordedTitles = Dictionary(grouping: inAlbums, by: \.albumID)
            .mapValues { Array(Set($0.compactMap(\.albumTitle))) }
        let titles = Dictionary(placements.compactMap(\.album).map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        for (albumID, title) in titles.sorted(by: { $0.key < $1.key }) {
            guard let folder = folderByAlbum[albumID], albumsInFolder[CardLayout.caseKey(folder)] == 1,
                  let rename = folders.rename(albumID: albumID, title: title, folder: folder,
                                              recordedTitles: recordedTitles[albumID] ?? []) else { continue }
            plan.folderRenames.append(rename)
            albumByFolder[CardLayout.caseKey(rename.folder.to)] = albumID
        }

        var perFolder: [String: (title: String?, count: Int)] = [:]
        for placement in placements {
            let folder = placement.album.map {
                albumFolder(for: $0, folderName: folderName, nameBytes: nameBytes,
                            folderByAlbum: &folderByAlbum, albumByFolder: &albumByFolder)
            } ?? folderName
            if let album = placement.album {
                perFolder[CardLayout.caseKey(folder), default: (album.title, 0)].count += 1
            }
            if let record = records[placement.key] {
                let onCard = card.files[CardLayout.caseKey(record.path)]
                // Whole seconds: the manifest saves dates without fractions,
                // while Photos' own edit dates have them.
                let edited = wholeSeconds(placement.asset.modified) > wholeSeconds(record.modified)
                if let onCard, onCard.size == record.cardSize, !edited,
                   !record.fullResolution {
                    plan.unchangedPhotos += 1
                } else {
                    var update = copy(placement, kind: .update, to: record.path, estimatedSize: copyBytes)
                    update.replacedSize = onCard?.size ?? 0
                    update.isMissing = onCard == nil
                    plan.copies.append(update)
                }
                continue
            }
            let preferred = "\(folder)/\(fileName(for: placement.asset, nameBytes: nameBytes, calendar: calendar))"
            var path = preferred
            var number = 2
            while usedPaths.contains(CardLayout.caseKey(path)) {
                path = CardLayout.variant(of: preferred, number: number, maximumBytes: nameBytes)
                number += 1
            }
            usedPaths.insert(CardLayout.caseKey(path))
            plan.copies.append(copy(placement, kind: .add, to: path, estimatedSize: copyBytes))
        }

        // The player's limits: warn, but copy everything.
        if let maximumPerAlbum = photos.maximumPerAlbum {
            if placements.count > maximumPerAlbum {
                plan.overLimit.append(PhotoLimitWarning(albumTitle: nil, count: placements.count))
            }
            for (_, folder) in perFolder.sorted(by: { SortKey.compare($0.key, $1.key) })
            where folder.count > maximumPerAlbum {
                plan.overLimit.append(PhotoLimitWarning(albumTitle: folder.title, count: folder.count))
            }
        }
        let albumFolders = Set(card.folders).union(perFolder.keys).count
        if let maximumAlbums = photos.maximumAlbums, albumFolders > maximumAlbums { plan.tooManyAlbums = albumFolders }

        // Photos QueueSync copied that are no longer wanted.
        let assets = library.assetsByID
        let albums = Dictionary(library.albums.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (key, record) in records where !wantedKeys.contains(key) {
            guard let onCard = card.files[CardLayout.caseKey(record.path)] else {
                plan.forgotten.append(key)
                continue
            }
            let reason = removalReason(record, asset: assets[record.assetID], albums: albums, selection: selection)
            plan.removals.append(PhotoRemoval(key: key, assetID: record.assetID, albumTitle: record.albumTitle,
                                              path: record.path, cardSize: onCard.size, reason: reason))
        }
        plan.copies.sort { SortKey.compare($0.destination, $1.destination) }
        plan.removals.sort { SortKey.compare($0.path, $1.path) }
        plan.forgotten.sort()
        plan.folderRenames.sort { SortKey.compare($0.folder.from, $1.folder.from) }
        return plan
    }

    /// The photo's card file name: `YYYY-MM-DD <original name>.jpg`, sanitised.
    static func fileName(for asset: PhotoAsset, nameBytes: Int, calendar: Calendar = .current) -> String {
        let d = calendar.dateComponents([.year, .month, .day], from: asset.created)
        let date = String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
        let original = asset.originalFileName.map { ($0 as NSString).deletingPathExtension } ?? ""
        let name = original.trimmingCharacters(in: .whitespaces).isEmpty ? "Photo" : original
        return FilenameSanitizer.sanitizeFileName(base: "\(date) \(name)", fileExtension: "jpg", fallback: "Photo",
                                                  maximumBytes: nameBytes)
    }


    /// The manifest keys of every photo the settings want, with the photo:
    /// for the capacity bar, which has no card listing. Empty if photos
    /// are off; `nil` for a source that isn't available yet.
    static func wantedKeys(library: PhotoLibraryContents, selection: PhotoSelection,
                           now: Date = .now, calendar: Calendar = .current) -> [String: PhotoAsset]? {
        guard selection.source == .photosLibrary else { return nil }
        guard selection.isEnabled else { return [:] }
        let placements = wanted(library: library, selection: selection, now: now, calendar: calendar)
        return Dictionary(placements.map { ($0.key, $0.asset) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: - Choosing

    /// Every photo the settings want, with its folder: albums in the
    /// library's order, then loose photos; photos oldest first in each.
    private static func wanted(library: PhotoLibraryContents, selection: PhotoSelection,
                               now: Date, calendar: Calendar) -> [Placement] {
        let assets = library.assetsByID
        func keeps(_ asset: PhotoAsset, in album: PhotoAlbum?) -> Bool {
            if selection.onlyFavorites && !asset.isFavorite { return false }
            return !asset.isHidden || album?.kind == .hidden
        }
        func ordered(_ list: [PhotoAsset]) -> [PhotoAsset] {
            list.sorted { ($0.created, $0.id) < ($1.created, $1.id) }
        }

        let chosenAlbums = library.albums.filter(selection.isTicked)
        var placements: [Placement] = []
        var inChosenAlbum = Set<String>()
        for album in chosenAlbums {
            var seen = Set<String>()
            let photos = album.assetIDs.compactMap { assets[$0] }.filter { seen.insert($0.id).inserted }
            for asset in ordered(photos) where keeps(asset, in: album) {
                placements.append(Placement(asset: asset, album: album))
                inChosenAlbum.insert(asset.id)
            }
        }

        let loose: [PhotoAsset]
        if selection.includesAll {
            // Photos in no user album, so All Photos shows every photo.
            let inUserAlbum = Set(library.albums.filter { $0.kind.isIncludedByAll }.flatMap(\.assetIDs))
            loose = library.assets.filter { !inUserAlbum.contains($0.id) }
        } else if let window = selection.effectiveRecentWindow {
            let start = window.startDate(before: now, calendar: calendar)
            loose = library.assets.filter { $0.created >= start && !inChosenAlbum.contains($0.id) }
        } else {
            loose = []
        }
        placements += ordered(loose).filter { keeps($0, in: nil) }.map { Placement(asset: $0, album: nil) }
        return placements
    }

    /// A date cut to whole seconds, the precision the manifest keeps.
    private static func wholeSeconds(_ date: Date?) -> TimeInterval {
        (date ?? .distantPast).timeIntervalSinceReferenceDate.rounded(.down)
    }

    /// Why a recorded photo is no longer wanted.
    private static func removalReason(_ record: PhotoRecord, asset: PhotoAsset?, albums: [String: PhotoAlbum],
                                      selection: PhotoSelection) -> PhotoRemoval.Reason {
        guard selection.isEnabled else { return .photosOff }
        guard let asset else { return .notInLibrary }
        if selection.onlyFavorites && !asset.isFavorite { return .notFavorite }
        if let albumID = record.albumID {
            guard let album = albums[albumID], album.assetIDs.contains(asset.id) else { return .notInAlbum }
            if !selection.isTicked(album) { return .albumNotChosen }
            return asset.isHidden ? .hidden : .albumNotChosen
        }
        if asset.isHidden { return .hidden }
        // A loose photo under "All" that's wanted no more is now in an album.
        return selection.includesAll ? .notInAlbum : .notRecent
    }

    // MARK: - Naming

    /// The album's folder: the one its recorded photos are in, else
    /// `Photos/<album title>` — shared with the user's own folder of that
    /// name, but not with another album QueueSync manages ("Title (2)" then).
    private static func albumFolder(for album: PhotoAlbum, folderName: String, nameBytes: Int,
                                    folderByAlbum: inout [String: CardPath],
                                    albumByFolder: inout [String: String]) -> CardPath {
        if let folder = folderByAlbum[album.id] { return folder }
        let preferred = "\(folderName)/" + FilenameSanitizer.sanitizeComponent(album.title, fallback: "Album",
                                                                               maximumBytes: nameBytes)
        let otherAlbums = Set(albumByFolder.filter { $0.value != album.id }.keys)
        let folder = AudiobookPlanner.freeFolder(preferred, taken: otherAlbums, nameBytes: nameBytes)
        folderByAlbum[album.id] = folder
        albumByFolder[CardLayout.caseKey(folder)] = album.id
        return folder
    }

    private static func copy(_ placement: Placement, kind: PhotoCopy.Kind, to path: CardPath,
                             estimatedSize: UInt64) -> PhotoCopy {
        PhotoCopy(kind: kind, assetID: placement.asset.id, albumID: placement.album?.id,
                  albumTitle: placement.album?.title, destination: path, modified: placement.asset.modified,
                  estimatedSize: estimatedSize)
    }
}
