//
//  PodcastBrowserView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The sidebar's Podcasts › Episodes page: the shows on the left (All
//  Episodes first), the chosen show's downloaded episodes on the right
//  (title, date, played, length; the show too under All Episodes; size,
//  off until shown from the header menu, as Episode Info has it) and where
//  each stands with the player: on it, copied at the next sync, not chosen, or
//  why it can't sync. From the Mac-side record of the card, so it works
//  while the player is unplugged. The toolbar's search field narrows both
//  lists; Episode Info (⌘I) shows the selected episode's details.
//  Read-only; choosing shows happens on the player's Podcasts tab.
//
//  HOW IT FITS
//  Shown by `RootView` when Episodes is selected. The sidebar section
//  shows while any player syncs podcasts (#70). Built like the Music browser
//  (CODE_GUIDE, Views): `GroupTableView` on the left, `MediaTableView` on
//  the right, marks kept in `PodcastBrowserCache`.
//

import AppKit
import SwiftUI

extension FocusedValues {
    /// `true` when the frontmost window shows the Episodes browser (read by
    /// `SongInfoCommands` to offer Show Episode Info).
    @Entry var offersEpisodeInfo: Bool?
}

/// Browses the Podcasts app's downloaded episodes against the player.
struct PodcastBrowserView: View {

    let devices: DeviceMonitor

    @Environment(AutoSyncController.self) private var autoSync

    /// The show shown on the right (All Episodes to start with).
    @State private var groupID: String? = PodcastBrowserCache.allID

    /// The selected episodes.
    @State private var selection: Set<PodcastEpisode.ID> = []

    /// The marks and lookups, kept between clicks (see `PodcastBrowserCache`).
    @State private var cache = PodcastBrowserCache()

    /// Whether the episode inspector is open (remembered across launches).
    @AppStorage("showEpisodeInfo") private var showEpisodeInfo = false

    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool
    @State private var accessProblem: String?

    private var model: PodcastLibraryModel { autoSync.podcasts }

    /// The marks against the player compared with, and the lookups the lists
    /// need, worked out once per read, card record or settings change.
    private var data: PodcastBrowserCache.Values {
        let reference = devices.referenceContents
        let settings = reference?.device.effectivePodcasts
        let key = PodcastBrowserCache.Key(libraryLoad: model.loadCount, device: reference?.device.volumeUUID,
                                          checkedAt: reference?.record.checkedAt,
                                          onPlayerCount: reference?.record.podcastEpisodeIDs?.count, settings: settings,
                                          fileSizeLimit: devices.referenceFileSizeLimit)
        return cache.data(for: key) {
            PodcastBrowserCache.Values(shows: model.shows, record: reference?.record, selection: settings,
                                       fileSizeLimit: devices.referenceFileSizeLimit)
        }
    }

    var body: some View {
        Group {
            switch model.access.status {
            case .notAllowed:
                allowView(message: "To list the episodes the Podcasts app has downloaded, allow QueueSync to read its folder.")
            case .unavailable(let message):
                allowView(message: message)
            case .allowed:
                content
            }
        }
        .browserTitle("Episodes", subtitle: comparisonSubtitle, devices: devices)
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search Shows and Episodes")
        .searchFocused($isSearchFocused)
        // Edit › Find (⌘F) puts the cursor in the search field.
        .onAppear { autoSync.navigation.filterAppeared(.episodesBrowser) }
        .onDisappear { autoSync.navigation.filterDisappeared(.episodesBrowser) }
        .onChange(of: autoSync.navigation.findRequests) {
            if autoSync.navigation.filterField == .episodesBrowser { isSearchFocused = true }
        }
        .task { await model.load() }
        .onChange(of: groupID) { selection = [] }
        // For File › Show in Finder.
        .onChange(of: selection, initial: true) {
            let episodes = data.episodesByID
            autoSync.navigation.selectedFiles = selection.compactMap { episodes[$0]?.fileURL }
        }
        .onDisappear { autoSync.navigation.selectedFiles = [] }
        // Enables View › Show Episode Info while this view is showing.
        .focusedSceneValue(\.offersEpisodeInfo, true)
        .inspector(isPresented: $showEpisodeInfo) {
            let data = data
            let episode = selection.count == 1 ? selection.first.flatMap { data.episodesByID[$0] } : nil
            EpisodeInspectorView(episode: episode, selectedCount: selection.count,
                                 placement: episode.flatMap { data.marks.placement(of: $0) },
                                 tooBig: episode.flatMap { episode in
                                     data.marks.fileSizeLimit.flatMap { $0.refuses(episode) ? $0 : nil }
                                 },
                                 showArtworkURL: episode.flatMap { episode in
                                     model.shows.first { $0.id == episode.showID }?.artworkURL
                                 },
                                 player: devices.referenceProfile?.playerShortName)
                .inspectorColumnWidth(min: 220, ideal: 260, max: 300)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Toggle(isOn: $showEpisodeInfo) {
                    Label("Episode Info", systemImage: "info.circle")
                }
                .labelStyle(.titleAndIcon)
                .help("Show or hide details of the selected episode (⌘I)")
            }
        }
        .alert("Couldn't Allow Access", isPresented: Binding(get: { accessProblem != nil },
                                                             set: { if !$0 { accessProblem = nil } })) {
            Button("OK") { accessProblem = nil }
        } message: {
            Text(accessProblem ?? "")
        }
    }

    // MARK: - Access

    private func allowView(message: String) -> some View {
        ContentUnavailableView {
            Label("Podcasts from the Podcasts App", systemImage: "mic")
        } description: {
            Text(message)
        } actions: {
            Button("Allow Access to Podcasts…") {
                Task { accessProblem = await model.allowAccess() }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Episodes

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            PodcastReadProgressView(progress: model.readProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't Read Podcasts", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") { Task { await model.load() } }
            }
        case .loaded(let shows) where shows.isEmpty:
            ContentUnavailableView {
                Label("No Episodes in Podcasts", systemImage: "mic")
            } description: {
                Text("Only episodes downloaded in the Podcasts app appear here.")
            } actions: {
                Button("Check Again") { Task { await model.load() } }
            }
        case .loaded(let shows):
            let data = data
            let found = PodcastSearch.filter(shows, matching: searchText)
            if found.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                // Under a search, only the shows with episodes found, and
                // their counts of those episodes, so the list matches the table.
                let isSearching = !searchText.trimmingCharacters(in: .whitespaces).isEmpty
                let groups = isSearching ? PodcastBrowserCache.groups(for: found) : data.groups
                let counts = isSearching ? data.groupMarks(for: groups) : data.groupMarks
                // Split as in the Music browser, so the table keeps its
                // rounded rows where there's room (#229).
                MediaBrowserSplit { onListWidth in
                    showList(groups, counts: counts, data: data, onNarrowestWidth: onListWidth)
                } table: {
                    episodeTable(groups, data: data)
                }
            }
        }
    }

    /// All Episodes, then each show, with its "On …" icon and episode count.
    private func showList(_ groups: [TrackGroup], counts: [String: GroupMarks],
                          data: PodcastBrowserCache.Values,
                          onNarrowestWidth: @escaping (CGFloat) -> Void) -> some View {
        let rows = groups.map { GroupRow(group: $0, marks: counts[$0.id], hasPlayer: data.marks.hasPlayer) }
        return GroupTableView(rows: rows, title: "Show", selection: $groupID,
                              files: { $0.trackIDs.compactMap { data.episodesByID[$0]?.fileURL } },
                              countTitle: "Episodes", player: devices.referenceProfile?.playerShortName,
                              columnName: devices.comparedDevice?.name,
                              offersColumnTip: data.marks.hasPlayer && !autoSync.isShowingSheet,
                              onNarrowestWidth: onNarrowestWidth)
    }

    /// The chosen show's episodes (the table sorts them, newest first).
    @ViewBuilder
    private func episodeTable(_ groups: [TrackGroup], data: PodcastBrowserCache.Values) -> some View {
        if let group = groups.first(where: { $0.id == groupID }) {
            MediaTableView(items: group.trackIDs.compactMap { data.episodesByID[$0] },
                           columns: Self.columns(player: devices.referenceProfile?.playerShortName, columnName: devices.comparedDevice?.name,
                                                 limit: data.marks.fileSizeLimit),
                           hiddenColumns: group.id == PodcastBrowserCache.allID ? [] : ["show"],
                           initialSort: ("date", false), autosaveName: "EpisodeTable",
                           placement: { data.marks.placement(of: $0) },
                           files: { [$0.fileURL] },
                           onSelect: { selection = $0 },
                           onShowInfo: { showEpisodeInfo = true },
                           // Double-click, like the song, book and photo tables.
                           onDoubleClick: { showEpisodeInfo.toggle() })
        } else {
            ContentUnavailableView("Select a Show", systemImage: "mic",
                                   description: Text("Choose one on the left to see its episodes."))
        }
    }

    /// The episode table's columns. Show only appears under All Episodes.
    private static func columns(player: String?, columnName: String?, limit: FileSizeLimit?) -> [MediaColumn<PodcastEpisode>] {
        let name = player ?? PlayerWording.anyPlayer
        return [
            MediaColumn(id: "show", title: "Show", width: 140, minWidth: 90,
                        compare: { SortKey.order($0.showTitle, $1.showTitle) },
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "show", item.showTitle, secondary: true, toolTip: item.showTitle) }),
            MediaColumn(id: "title", title: "Title", width: 240, minWidth: 140,
                        compare: { SortKey.order($0.title, $1.title) }, canHide: false,
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "title", item.title, toolTip: item.title) }),
            MediaColumn(id: "date", title: "Date", width: 105, minWidth: 95, maxWidth: 125,
                        compare: { valueOrder($0.publishedSortKey, $1.publishedSortKey) },
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "date", item.published?.formatted(date: .abbreviated, time: .omitted) ?? "",
                                                secondary: true, monospacedDigits: true) }),
            MediaColumn(id: "played", title: "Played", width: 72, minWidth: 60, maxWidth: 100,
                        compare: { valueOrder($0.playStateSortKey, $1.playStateSortKey) },
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "played", item.playState.label, secondary: true) }),
            // Like the Books browser's (#110).
            MediaColumn(id: "length", title: "Length", width: 70, minWidth: 60, maxWidth: 90, alignRight: true,
                        compare: { valueOrder($0.durationSeconds, $1.durationSeconds) },
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "length", item.lengthText, secondary: true,
                                                monospacedDigits: true, alignment: .right) }),
            MediaColumn(id: "size", title: "Size", width: 75, minWidth: 60, maxWidth: 90, alignRight: true,
                        compare: { valueOrder($0.fileSize, $1.fileSize) }, hiddenByDefault: true,
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "size", Int64(item.fileSize).formatted(.byteCount(style: .file)),
                                                secondary: true, monospacedDigits: true, alignment: .right) }),
            // Last, at the right edge, in every browser.
            MediaColumn(id: PlayerWording.onPlayerColumnID, title: PlayerWording.onPlayerTitle(name: columnName ?? player), width: 48, minWidth: 48, maxWidth: 60, sortsByPlacement: true, canHide: false,
                        cell: { tableView, episode, placement in
                            TableCells.icons(tableView, id: PlayerWording.onPlayerColumnID, [TableIcon.episode(episode, placement: placement, player: name, limit: limit)],
                                             placeholder: placement == .notChosen,
                                             placeholderHelp: episode.playState == .played
                                                 ? "Not chosen for your \(name): the Automatically copy rule doesn't cover it and it isn't checked. Choose it on the \(name)'s Podcasts tab."
                                                 : "Not chosen for your \(name). Choose it on the \(name)'s Podcasts tab.")
                        }),
        ]
    }

    /// "As of Nov 22, 10:14" (the toolbar names the player, #103), or a hint.
    private var comparisonSubtitle: String {
        guard case .loaded = model.state else { return "" }
        guard let reference = devices.referenceContents, reference.record.podcastEpisodeIDs != nil else {
            // The compared player not read yet: no marks, never another player\'s (#81).
            return devices.comparedDevice == nil ? "Connect your player to see which episodes are on it" : "Plug it in to see what's on it"
        }
        let when = reference.record.checkedAt.formatted(date: .abbreviated, time: .shortened)
        return devices.connected?.device.volumeUUID == reference.device.volumeUUID
            ? ""
            : "As of \(when)"
    }
}

extension TableIcon {
    /// An episode's "On …" icon; protected, video and empty episodes get
    /// an orange lock, film or blank page with the reason.
    static func episode(_ episode: PodcastEpisode, placement: TrackPlacement?, player: String, limit: FileSizeLimit?) -> TableIcon? {
        if let tooBig = limit.whySkipped(episode), tooBig.refuses(episode) { return .tooBig(tooBig) }
        let cantSync = TableIcon(symbol: episode.cantSyncSymbolName, color: .systemOrange,
                                 help: (episode.unsyncableReason ?? "Can't be synced.") + " Select it and open Episode Info for more.")
        return item(placement, cantSync: cantSync, player: player)
    }
}

extension PodcastEpisode {
    /// The icon for an episode that can't be synced, by why.
    var cantSyncSymbolName: String {
        if isProtected { return "lock.fill" }
        return isEmptyFile ? TrackAvailability.fileEmpty.symbolName : "film"
    }

    /// "1h 5m" or "42m", like a book's length; "" under a minute or unknown.
    var lengthText: String {
        guard durationSeconds >= 60 else { return "" }
        return Duration.seconds(durationSeconds)
            .formatted(.units(allowed: [.hours, .minutes], width: .narrow, maximumUnitCount: 2))
    }

    /// The date for sorting; undated episodes sort as oldest.
    var publishedSortKey: Date { published ?? .distantPast }

    /// Unplayed, in progress, played: for sorting the Played column.
    var playStateSortKey: Int {
        switch playState {
        case .unplayed:   return 0
        case .inProgress: return 1
        case .played:     return 2
        }
    }
}

extension PodcastPlayState {
    /// "Played", "In progress", or "" when unplayed (the usual case).
    var label: String {
        switch self {
        case .played:     return "Played"
        case .inProgress: return "In progress"
        case .unplayed:   return ""
        }
    }
}

/// The Episodes browser's show list and lookups, kept until the Podcasts
/// app is re-read or the player's record or settings change, like
/// `PhotoBrowserCache`. A class held in `@State`: updating it doesn't
/// redraw the view.
final class PodcastBrowserCache {

    /// The All Episodes row's ID.
    static let allID = "all"

    /// Everything the data depends on.
    struct Key: Equatable {
        /// `PodcastLibraryModel.loadCount`, not the shows (big to compare).
        var libraryLoad: Int
        /// The player compared with, when its record was taken and how many
        /// episodes it records.
        var device: String?
        var checkedAt: Date?
        var onPlayerCount: Int?
        /// Its applied podcast settings (what "next sync" means).
        var settings: PodcastSelection?
        /// What the connected card's format can hold (#278).
        var fileSizeLimit: FileSizeLimit?
    }

    /// What the lists and Episode Info read.
    struct Values {
        let marks: PodcastMarks
        let episodesByID: [String: PodcastEpisode]
        /// All Episodes, then the shows.
        let groups: [TrackGroup]
        /// Each row's counts, by group ID.
        let groupMarks: [String: GroupMarks]

        init(shows: [PodcastShow], record: CardContentsRecord?, selection: PodcastSelection?,
             fileSizeLimit: FileSizeLimit?) {
            let marks = PodcastMarks(record: record, selection: selection, shows: shows, fileSizeLimit: fileSizeLimit)
            let episodes = shows.flatMap(\.episodes)
            self.marks = marks
            episodesByID = Dictionary(episodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            groups = PodcastBrowserCache.groups(for: shows)
            var counts: [String: GroupMarks] = [:]
            counts[PodcastBrowserCache.allID] = Self.marks(of: episodes, marks)
            for show in shows { counts["show:" + show.id] = Self.marks(of: show.episodes, marks) }
            groupMarks = counts
        }

        /// The rows' counts, of the episodes each row lists: under a
        /// search, only the episodes found, so the list matches the table.
        func groupMarks(for groups: [TrackGroup]) -> [String: GroupMarks] {
            var counts: [String: GroupMarks] = [:]
            for group in groups {
                counts[group.id] = Self.marks(of: group.trackIDs.compactMap { episodesByID[$0] }, marks)
            }
            return counts
        }

        private static func marks(of episodes: [PodcastEpisode], _ marks: PodcastMarks) -> GroupMarks {
            var counts = GroupMarks()
            for episode in episodes {
                counts.total += 1
                if marks.canSync(episode) { counts.syncable += 1 }
                switch marks.placement(of: episode) {
                case .onPlayer: counts.onPlayer += 1
                case .nextSync: counts.nextSync += 1
                default: break
                }
            }
            return counts
        }
    }

    /// All Episodes, then each show by title, as list rows. The rows' IDs
    /// are the episode IDs.
    static func groups(for shows: [PodcastShow]) -> [TrackGroup] {
        let all = TrackGroup(id: allID, title: "All Episodes", subtitle: nil,
                             trackIDs: shows.flatMap(\.episodes).map(\.id))
        let byShow = shows.sorted { SortKey.compare($0.title, $1.title) }
            .map { TrackGroup(id: "show:" + $0.id, title: $0.title, subtitle: nil, trackIDs: $0.episodes.map(\.id)) }
        return [all] + byShow
    }

    private var key: Key?
    private var stored: Values?

    /// The kept data if `key` matches, else `make()`'s (then kept).
    func data(for key: Key, _ make: () -> Values) -> Values {
        if key == self.key, let stored { return stored }
        let made = make()
        self.key = key
        stored = made
        return made
    }
}
