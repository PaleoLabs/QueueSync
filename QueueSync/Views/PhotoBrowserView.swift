//
//  PhotoBrowserView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The sidebar's Photos › Albums page: the Photos library's albums on the
//  left (All Photos, Favorites, Recently Added, Hidden, then the Media
//  Types and My Albums headings), the chosen album's photos on the right
//  (name, date, size, favourite), and where each album and photo stands
//  with the player: on it, partly, copied at the next sync, or not chosen. From the Mac-side record of the
//  card, so it works while the player is unplugged. The toolbar's search field
//  narrows both lists by album name and file name (`PhotoSearch`, #316); Photo Info (⌘I) shows the selected
//  photo with a small preview. Read-only; choosing albums happens on the
//  player's Photos tab.
//
//  HOW IT FITS
//  Shown by `RootView` when Albums is selected. The sidebar section shows
//  while any player syncs photos (#68). Built from the template of
//  `PodcastBrowserView`, on the same tables: `GroupTableView` on the left
//  (with section headings), `MediaTableView` on the right. The marks come
//  from `PhotoMarks`.
//

import AppKit
import SwiftUI

extension FocusedValues {
    /// `true` when the frontmost window shows the Albums browser (read by
    /// `SongInfoCommands` to offer Show Photo Info).
    @Entry var offersPhotoInfo: Bool?
}

/// Browses the Photos library's albums and photos against the player.
struct PhotoBrowserView: View {

    let devices: DeviceMonitor

    @Environment(AutoSyncController.self) private var autoSync

    /// The album shown on the right (`PhotoBrowserCache.allID` is All
    /// Photos); `nil` when none is selected.
    @State private var albumID: String? = PhotoBrowserCache.allID

    /// The selected photos.
    @State private var selection: Set<PhotoAsset.ID> = []

    /// Whether the photo inspector is open (remembered across launches).
    @AppStorage("showPhotoInfo") private var showPhotoInfo = false

    @State private var searchText = ""

    /// The marks and lookups, kept between clicks (see `PhotoBrowserCache`).
    @State private var cache = PhotoBrowserCache()
    @FocusState private var isSearchFocused: Bool

    private var model: PhotoLibraryModel { autoSync.photos }

    var body: some View {
        Group {
            switch model.access.status {
            case .notAllowed:
                ContentUnavailableView {
                    Label("Photos from Your Photos Library", systemImage: "photo.on.rectangle")
                } description: {
                    Text("To list your albums, allow QueueSync to read your Photos library.")
                } actions: {
                    Button("Allow Access to Photos…") { Task { await model.allowAccess() } }
                        .buttonStyle(.borderedProminent)
                }
            case .denied:
                ContentUnavailableView {
                    Label("QueueSync Can't Read Your Photos", systemImage: "photo.on.rectangle")
                } description: {
                    Text("Turn on QueueSync in System Settings › Privacy & Security › Photos.")
                } actions: {
                    Button("Open System Settings…") { model.access.openPrivacySettings() }
                    Button("Check Again") { Task { await model.load() } }
                }
            case .allowed:
                content
            }
        }
        .browserTitle("Albums", subtitle: comparisonSubtitle, devices: devices)
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search Albums and Photos")
        .searchFocused($isSearchFocused)
        // Edit › Find (⌘F) puts the cursor in the search field.
        .onAppear { autoSync.navigation.filterAppeared(.photosBrowser) }
        .onDisappear { autoSync.navigation.filterDisappeared(.photosBrowser) }
        .onChange(of: autoSync.navigation.findRequests) {
            if autoSync.navigation.filterField == .photosBrowser { isSearchFocused = true }
        }
        // Read once; Refresh Photos reads again (a big library is slow).
        .task { if model.contents == nil { await model.load() } }
        .onChange(of: albumID) { selection = [] }
        // Enables View › Show Photo Info while this view is showing.
        .focusedSceneValue(\.offersPhotoInfo, true)
        .inspector(isPresented: $showPhotoInfo) {
            let data = data
            let photo = selection.count == 1 ? data?.assetsByID[selection.first ?? ""] : nil
            PhotoInspectorView(photo: photo, selectedCount: selection.count,
                               placement: photo.flatMap { data?.marks.placement(of: $0) },
                               albums: photo.map { albumTitles(of: $0) } ?? [],
                               player: devices.referenceProfile?.playerShortName)
                .inspectorColumnWidth(min: 220, ideal: 260, max: 300)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Toggle(isOn: $showPhotoInfo) {
                    Label("Photo Info", systemImage: "info.circle")
                }
                .labelStyle(.titleAndIcon)
                .help("Show or hide details of the selected photo (⌘I)")
            }
        }
    }

    /// The marks against the player compared with, and the lookups the list
    /// and table need. Worked out once per library read, card record or
    /// settings change, not on every click: the marks plan the whole
    /// library, which made each album click lag.
    private var data: PhotoBrowserCache.Values? {
        guard let library = model.contents else { return nil }
        let reference = devices.referenceContents
        let settings = reference?.device.effectivePhotos
        let key = PhotoBrowserCache.Key(libraryLoad: model.loadCount, device: reference?.device.volumeUUID,
                                        checkedAt: reference?.record.checkedAt,
                                        onPlayerCount: reference?.record.photoAssetIDs?.count, settings: settings)
        return cache.data(for: key) {
            PhotoBrowserCache.Values(library: library, record: reference?.record, selection: settings)
        }
    }

    /// The user albums a photo is in, for the info panel.
    private func albumTitles(of photo: PhotoAsset) -> [String] {
        (model.contents?.albums ?? []).filter { $0.kind == .user && $0.assetIDs.contains(photo.id) }
            .map { ($0.folderPath + [$0.title]).joined(separator: " › ") }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            PhotoReadProgressView(progress: model.readProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't Read Photos", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") { Task { await model.load() } }
            }
        case .loaded(let library) where library.isEmpty:
            ContentUnavailableView {
                Label("No Photos in Photos", systemImage: "photo.on.rectangle")
            } description: {
                Text("Your Photos library has no photos QueueSync can read. Videos aren't synced.")
            } actions: {
                Button("Check Again") { Task { await model.load() } }
            }
        case .loaded(let library):
            let data = data ?? PhotoBrowserCache.Values(library: library, record: nil, selection: nil)
            let found = cache.found(in: library, data: data, matching: searchText)
            if found.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                // Split as in the Music browser, so the table keeps its rounded
                // rows (#229).
                MediaBrowserSplit { onListWidth in
                    albumList(found, data: data, onNarrowestWidth: onListWidth)
                } table: {
                    photos(found, library: library, data: data)
                }
            }
        }
    }

    /// All Photos, the Photos library's own albums, then the user's, with
    /// the "On …" icon and photo count, like the other browsers' lists. Under
    /// a search, only the albums found, counting the photos found in them.
    private func albumList(_ found: PhotoBrowserCache.Found, data: PhotoBrowserCache.Values,
                           onNarrowestWidth: @escaping (CGFloat) -> Void) -> some View {
        let all = GroupRow(group: TrackGroup(id: PhotoBrowserCache.allID, title: "All Photos", subtitle: nil,
                                             trackIDs: found.allPhotos.map(\.id)),
                           marks: found.groupMarks[PhotoBrowserCache.allID], hasPlayer: data.marks.hasPlayer,
                           symbol: "photo.on.rectangle", symbolHelp: "Every photo except hidden ones")
        let albums = PhotoBrowserCache.listOrder(found.albums).map { album in
            GroupRow(group: TrackGroup(id: album.id, title: album.title,
                                       // Its Photos folder, if it's in one.
                                       subtitle: album.folderPath.isEmpty ? nil : album.folderPath.joined(separator: " › "),
                                       trackIDs: album.assetIDs),
                     marks: found.groupMarks[album.id], hasPlayer: data.marks.hasPlayer,
                     symbol: album.kind.symbolName, symbolHelp: album.kind.kindName)
        }
        var headings: [String: String] = [:]
        if let first = found.albums.first(where: { $0.kind == .mediaType }) { headings[first.id] = "Media Types" }
        if let first = found.albums.first(where: { $0.kind == .user }) { headings[first.id] = "My Albums" }
        return GroupTableView(rows: [all] + albums, title: "Album", selection: $albumID, headings: headings,
                              files: nil, countTitle: "Photos", player: devices.referenceProfile?.playerShortName,
                              columnName: devices.comparedDevice?.name,
                              offersColumnTip: data.marks.hasPlayer && !autoSync.isShowingSheet,
                              onNarrowestWidth: onNarrowestWidth)
    }

    /// The chosen album's photos, narrowed by the search field.
    @ViewBuilder
    private func photos(_ found: PhotoBrowserCache.Found, library: PhotoLibraryContents,
                        data: PhotoBrowserCache.Values) -> some View {
        let album = found.albums.first { $0.id == albumID }
        let isAll = albumID == PhotoBrowserCache.allID
        // The table sorts (oldest first, like Photos).
        let shown = isAll ? found.allPhotos : (album?.assetIDs ?? []).compactMap { data.assetsByID[$0] }
        if album == nil && !isAll {
            // None chosen, or the search left the chosen one out.
            ContentUnavailableView("Select an Album", systemImage: "photo.on.rectangle",
                                   description: Text("Choose one on the left to see its photos."))
        } else if shown.isEmpty {
            if isAll {
                // Only an empty album, or hidden photos, match the search.
                ContentUnavailableView.search(text: searchText)
            } else {
                ContentUnavailableView("No Photos", systemImage: "photo",
                                       description: Text("This album is empty."))
            }
        } else {
            VStack(spacing: 0) {
                // Oldest first, like Photos.
                MediaTableView(items: shown, columns: Self.columns(player: devices.referenceProfile?.playerShortName, columnName: devices.comparedDevice?.name), initialSort: ("date", true),
                               autosaveName: "PhotoTable",
                               placement: { data.marks.placement(of: $0) },
                               // Photos have no files to show in Finder.
                               files: nil,
                               onSelect: { selection = $0 },
                               onShowInfo: { showPhotoInfo = true },
                               // Double-click, like the song, book and episode tables.
                               onDoubleClick: { showPhotoInfo.toggle() })
                // The whole album counts, whatever the search shows of it.
                if let whole = library.albums.first(where: { $0.id == albumID }),
                   let profile = devices.referenceProfile, let most = profile.photos?.maximumPerAlbum,
                   whole.assetIDs.count > most {
                    Divider()
                    Label("The \(profile.playerShortName) shows only the first \(most) photos of an album. All are copied.",
                          systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
            }
        }
    }

    /// The photo table's columns: name (with a heart for favourites),
    /// date, size and the "On …" icon.
    private static func columns(player: String?, columnName: String?) -> [MediaColumn<PhotoAsset>] {
        let name = player ?? PlayerWording.anyPlayer
        return [
            MediaColumn(id: "name", title: "Name", width: 220, minWidth: 140,
                        compare: { SortKey.order($0.displayName, $1.displayName) }, canHide: false,
                        cell: { tableView, photo, _ in
                            TableCells.text(tableView, id: "name", photo.displayName,
                                            trailing: photo.isFavorite ? "heart.fill" : nil,
                                            trailingHelp: "A favorite in Photos", toolTip: photo.displayName)
                        }),
            MediaColumn(id: "date", title: "Date", width: 150, minWidth: 120, maxWidth: 180,
                        compare: { valueOrder($0.created, $1.created) },
                        cell: { tableView, photo, _ in
                            TableCells.text(tableView, id: "date", photo.created.formatted(date: .abbreviated, time: .shortened),
                                            secondary: true, monospacedDigits: true)
                        }),
            MediaColumn(id: "size", title: "Size", width: 100, minWidth: 80, maxWidth: 120, alignRight: true,
                        compare: { valueOrder($0.pixelCount, $1.pixelCount) },
                        cell: { tableView, photo, _ in
                            TableCells.text(tableView, id: "size", "\(photo.pixelWidth) × \(photo.pixelHeight)",
                                            secondary: true, monospacedDigits: true, alignment: .right)
                        }),
            // Last, at the right edge, in every browser.
            MediaColumn(id: PlayerWording.onPlayerColumnID, title: PlayerWording.onPlayerTitle(name: columnName ?? player), width: 48, minWidth: 48, maxWidth: 60, sortsByPlacement: true, canHide: false,
                        cell: { tableView, _, placement in
                            TableCells.icons(tableView, id: PlayerWording.onPlayerColumnID, [TableIcon.item(placement, cantSync: nil, player: name)],
                                             placeholder: placement == .notChosen,
                                             placeholderHelp: "Not chosen for your \(name). Choose its album on the \(name)'s Photos tab.")
                        }),
        ]
    }

    /// "As of Nov 22, 10:14" (the toolbar names the player, #103), or a hint.
    private var comparisonSubtitle: String {
        guard case .loaded = model.state else { return "" }
        guard let reference = devices.referenceContents, reference.record.photoAssetIDs != nil else {
            // The compared player not read yet: no marks, never another player\'s (#81).
            return devices.comparedDevice == nil ? "Connect your player to see which photos are on it" : "Plug it in to see what's on it"
        }
        let when = reference.record.checkedAt.formatted(date: .abbreviated, time: .shortened)
        return devices.connected?.device.volumeUUID == reference.device.volumeUUID
            ? ""
            : "As of \(when)"
    }
}

/// The Photo Info panel: a preview of the selected photo, where it stands
/// with the player, its date, size and albums. Read-only.
struct PhotoInspectorView: View {

    /// The selected photo, or `nil` for none or several.
    let photo: PhotoAsset?
    let selectedCount: Int
    let placement: TrackPlacement?
    /// The user albums it's in.
    let albums: [String]
    /// The short name of the player compared with, or `nil` for none.
    var player: String? = nil

    private var playerName: String { player ?? PlayerWording.anyPlayer }

    @State private var preview: NSImage?

    var body: some View {
        if let photo {
            details(photo)
                .task(id: photo.id) {
                    preview = nil
                    preview = await PhotoKitSource.thumbnail(for: photo.id, side: 240)
                }
        } else {
            ContentUnavailableView(selectedCount > 1 ? "\(selectedCount) Photos Selected" : "No Photo Selected",
                                   systemImage: "info.circle",
                                   description: Text("Select one photo to see its details."))
        }
    }

    private func details(_ photo: PhotoAsset) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Group {
                    if let preview {
                        Image(nsImage: preview).resizable().scaledToFit()
                    } else {
                        Rectangle().fill(.quaternary)
                            .aspectRatio(CGFloat(max(photo.pixelWidth, 1)) / CGFloat(max(photo.pixelHeight, 1)),
                                         contentMode: .fit)
                            .overlay { Image(systemName: "photo").foregroundStyle(.secondary) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: 240)
                .clipShape(.rect(cornerRadius: 6))

                Text(photo.displayName).font(.title3.bold())
                    .textSelection(.enabled)

                switch placement {
                case .onPlayer:      Label("On your \(playerName)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                case .nextSync:  Label("Copied at the next sync", systemImage: "arrow.down.circle").foregroundStyle(.secondary)
                case .notChosen: Label("Not chosen for your \(playerName)", systemImage: "minus.circle").foregroundStyle(.secondary)
                case .cantSync, nil: EmptyView()
                }

                Divider()
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 4) {
                    row("Taken", photo.created.formatted(date: .long, time: .shortened))
                    if let modified = photo.modified, modified > photo.created {
                        row("Edited", modified.formatted(date: .long, time: .shortened))
                    }
                    row("Size", "\(photo.pixelWidth) × \(photo.pixelHeight)")
                    row("Favorite", photo.isFavorite ? "Yes" : "No")
                    if photo.isHidden { row("Hidden", "Yes") }
                }
                .font(.callout)

                if !albums.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Albums").font(.headline)
                        ForEach(albums, id: \.self) { Text($0).font(.callout) }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
            Text(value).textSelection(.enabled)
        }
    }
}

extension PhotoAsset {
    /// Width × height, for sorting the Size column.
    var pixelCount: Int { pixelWidth * pixelHeight }
}

extension PhotoAlbumKind {
    /// The SF Symbol for an album of this kind, on the Photos tab and in
    /// the Albums browser.
    var symbolName: String {
        switch self {
        case .favorites: "heart"
        case .recentlyAdded: "clock"
        case .mediaType: "square.stack"
        case .hidden: "eye.slash"
        case .user: "rectangle.stack"
        }
    }

    /// The kind in words, shown when hovering over the album list's icon.
    var kindName: String {
        switch self {
        case .favorites: "Favorites"
        case .recentlyAdded: "Recently Added"
        case .mediaType: "Media Type"
        case .hidden: "Hidden"
        case .user: "Album"
        }
    }
}

/// The Albums browser's marks and lookups, kept until something they depend
/// on changes, like `MusicTabCache`. A class held in `@State`: updating it
/// doesn't redraw the view.
final class PhotoBrowserCache {

    /// Everything the data depends on.
    struct Key: Equatable {
        /// `PhotoLibraryModel.loadCount`, not the library (big to compare).
        var libraryLoad: Int
        /// The player compared with, when its record was taken and how many
        /// photos it records.
        var device: String?
        var checkedAt: Date?
        var onPlayerCount: Int?
        /// Its applied photo settings (what "next sync" means).
        var settings: PhotoSelection?
    }

    /// All Photos' ID in the album list.
    static let allID = "all"

    /// The album list's order, as in Photos' sidebar: Favorites, Recently
    /// Added and Hidden, then the media types, then the user's albums (the
    /// last two under headings).
    static func listOrder(_ albums: [PhotoAlbum]) -> [PhotoAlbum] {
        let kinds: [[PhotoAlbumKind]] = [[.favorites, .recentlyAdded, .hidden], [.mediaType], [.user]]
        return kinds.flatMap { kinds in albums.filter { kinds.contains($0.kind) } }
    }

    /// What the list, table and Photo Info read.
    struct Values {
        let marks: PhotoMarks
        /// Each album's "On …" marks, by album ID (`allID` for All Photos);
        /// empty without a player.
        let groupMarks: [String: GroupMarks]
        let assetsByID: [String: PhotoAsset]
        /// All Photos: every photo except hidden ones, like Photos.
        let allPhotos: [PhotoAsset]

        init(library: PhotoLibraryContents, record: CardContentsRecord?, selection: PhotoSelection?) {
            let marks = PhotoMarks(record: record, selection: selection, library: library)
            let assetsByID = library.assetsByID
            self.marks = marks
            self.assetsByID = assetsByID
            let allPhotos = library.assets.filter { !$0.isHidden }
            self.allPhotos = allPhotos
            groupMarks = PhotoBrowserCache.groupMarks(marks, albums: library.albums, allPhotos: allPhotos)
        }
    }

    /// The "On …" marks of All Photos and each album; empty without a player.
    private static func groupMarks(_ marks: PhotoMarks, albums: [PhotoAlbum],
                                   allPhotos: [PhotoAsset]) -> [String: GroupMarks] {
        guard marks.hasPlayer else { return [:] }
        var groupMarks: [String: GroupMarks] = [:]
        groupMarks[allID] = marks.groupMarks(of: allPhotos.map(\.id))
        for album in albums { groupMarks[album.id] = marks.groupMarks(of: album.assetIDs) }
        return groupMarks
    }

    /// What the search field leaves in the list and the table: everything
    /// while it's empty.
    struct Found {
        let albums: [PhotoAlbum]
        /// All Photos' photos, without hidden ones.
        let allPhotos: [PhotoAsset]
        /// The marks of what's found in each album.
        let groupMarks: [String: GroupMarks]
        /// `true` if the search finds nothing at all.
        var isEmpty: Bool { albums.isEmpty && allPhotos.isEmpty }
    }

    private var key: Key?
    private var stored: Values?
    private var lastFound: (text: String, found: Found)?

    /// The kept data if `key` matches, else `make()`'s (then kept).
    func data(for key: Key, _ make: () -> Values) -> Values {
        if key == self.key, let stored { return stored }
        let made = make()
        self.key = key
        stored = made
        lastFound = nil
        return made
    }

    /// What `text` finds in the library, kept until the text or the data
    /// changes, so a click doesn't search a big library again.
    ///
    /// - Parameters:
    ///   - library: The library `data` was made from.
    ///   - data: The marks and lookups, as `data(for:_:)` gave them.
    ///   - text: What was typed.
    func found(in library: PhotoLibraryContents, data: Values, matching text: String) -> Found {
        let text = text.trimmingCharacters(in: .whitespaces)
        if text.isEmpty {
            // Never empty for a library with photos.
            return Found(albums: library.albums, allPhotos: data.allPhotos, groupMarks: data.groupMarks)
        }
        if let lastFound, lastFound.text == text { return lastFound.found }
        let matches = PhotoSearch.filter(library, matching: text)
        let allPhotos = matches.assets.filter { !$0.isHidden }
        let found = Found(albums: matches.albums, allPhotos: allPhotos,
                          groupMarks: Self.groupMarks(data.marks, albums: matches.albums, allPhotos: allPhotos))
        lastFound = (text, found)
        return found
    }
}

/// "Reading Photos…" while the library is read: a spinner, or
/// during a first read the ring, the count and, quieter,
/// `PhotoReadProgress.onceNote` (#232). Used by the sidebar's Photos
/// browser, the player page's Photos tab and the sync sheet, so it looks
/// the same in all three.
struct PhotoReadProgressView: View {
    let progress: PhotoReadProgress?

    var body: some View {
        if let progress {
            ReadingProgressView(title: PhotoReadProgress.title, count: progress.countLine,
                                fraction: progress.fraction, note: PhotoReadProgress.onceNote)
        } else {
            ReadingProgressView(title: PhotoReadProgress.title)
        }
    }
}
