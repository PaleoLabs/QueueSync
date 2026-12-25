//
//  AudiobookBrowserView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The sidebar's Audiobooks › Books page: authors on the left (All Books
//  first, Unknown Author last), the chosen author's books on the right
//  (title, length; the author too under All Books; size, off until shown
//  from the header menu, as Book Info has it) and where each
//  stands with the player: on it, copied at the next sync, not chosen, or why
//  it can't sync. From the Mac-side record of the card, so it works while
//  the player is unplugged. The toolbar's search field narrows both lists;
//  Book Info (⌘I) shows the selected book's details. Read-only; choosing
//  books happens on the player's Audiobooks tab.
//
//  HOW IT FITS
//  Shown by `RootView` when Books is selected. The sidebar section shows
//  while any player syncs audiobooks (#70). Built like the Music browser
//  (CODE_GUIDE, Views): `GroupTableView` on the left, `MediaTableView` on
//  the right, marks kept in `AudiobookBrowserCache`.
//

import AppKit
import SwiftUI

extension FocusedValues {
    /// `true` when the frontmost window shows the Books browser (read by
    /// `SongInfoCommands` to offer Show Book Info).
    @Entry var offersBookInfo: Bool?
}

/// Browses the audiobooks in Apple Books against the player.
struct AudiobookBrowserView: View {

    let devices: DeviceMonitor

    @Environment(AutoSyncController.self) private var autoSync

    /// The author shown on the right (All Books to start with).
    @State private var groupID: String? = AudiobookBrowserCache.allID

    /// The selected books.
    @State private var selection: Set<Audiobook.ID> = []

    /// The marks and lookups, kept between clicks (see `AudiobookBrowserCache`).
    @State private var cache = AudiobookBrowserCache()

    /// Whether the book inspector is open (remembered across launches).
    @AppStorage("showBookInfo") private var showBookInfo = false

    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool
    @State private var accessProblem: String?

    private var model: AudiobookLibraryModel { autoSync.audiobooks }

    /// The marks against the player compared with, and the lookups the lists
    /// need, worked out once per read, card record or settings change.
    private var data: AudiobookBrowserCache.Values {
        let reference = devices.referenceContents
        let settings = reference?.device.effectiveAudiobooks
        let key = AudiobookBrowserCache.Key(libraryLoad: model.loadCount, device: reference?.device.volumeUUID,
                                            checkedAt: reference?.record.checkedAt,
                                            onPlayerCount: reference?.record.audiobookIDs?.count, settings: settings,
                                            fileSizeLimit: devices.referenceFileSizeLimit)
        return cache.data(for: key) {
            AudiobookBrowserCache.Values(books: model.books, record: reference?.record, selection: settings,
                                         fileSizeLimit: devices.referenceFileSizeLimit)
        }
    }

    var body: some View {
        Group {
            switch model.access.status {
            case .notAllowed:
                allowView(message: "To list your audiobooks, allow QueueSync to read Apple Books' folder.")
            case .unavailable(let message):
                allowView(message: message)
            case .allowed:
                content
            }
        }
        .browserTitle("Books", subtitle: comparisonSubtitle, devices: devices)
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search Authors and Books")
        .searchFocused($isSearchFocused)
        // Edit › Find (⌘F) puts the cursor in the search field.
        .onAppear { autoSync.navigation.filterAppeared(.booksBrowser) }
        .onDisappear { autoSync.navigation.filterDisappeared(.booksBrowser) }
        .onChange(of: autoSync.navigation.findRequests) {
            if autoSync.navigation.filterField == .booksBrowser { isSearchFocused = true }
        }
        .task { await model.load() }
        .onChange(of: groupID) { selection = [] }
        // For File › Show in Finder: each book's first part, as in its menu.
        .onChange(of: selection, initial: true) {
            let books = data.booksByID
            autoSync.navigation.selectedFiles = selection.compactMap { books[$0]?.parts.first?.fileURL }
        }
        .onDisappear { autoSync.navigation.selectedFiles = [] }
        // Enables View › Show Book Info while this view is showing.
        .focusedSceneValue(\.offersBookInfo, true)
        .inspector(isPresented: $showBookInfo) {
            let data = data
            let book = selection.count == 1 ? selection.first.flatMap { data.booksByID[$0] } : nil
            BookInspectorView(book: book, selectedCount: selection.count,
                              placement: book.flatMap { data.marks.placement(of: $0) },
                              profile: devices.referenceProfile,
                              tooBig: book.flatMap { book in data.marks.fileSizeLimit.flatMap { $0.refuses(book) ? $0 : nil } })
                .inspectorColumnWidth(min: 220, ideal: 260, max: 300)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Toggle(isOn: $showBookInfo) {
                    Label("Book Info", systemImage: "info.circle")
                }
                .labelStyle(.titleAndIcon)
                .help("Show or hide details of the selected book (⌘I)")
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
            Label("Audiobooks from Apple Books", systemImage: "book.closed")
        } description: {
            Text(message)
        } actions: {
            Button("Allow Access to Apple Books…") {
                Task { accessProblem = await model.allowAccess() }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Books

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            AudiobookReadProgressView(progress: model.readProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't Read Apple Books", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") { Task { await model.load() } }
            }
        case .loaded(let books) where books.isEmpty:
            ContentUnavailableView {
                Label("No Audiobooks in Apple Books", systemImage: "book.closed")
            } description: {
                Text("Only DRM-free audiobooks downloaded to this Mac appear, such as .m4b files added with File › Add to Library.")
            } actions: {
                Button("Check Again") { Task { await model.load() } }
            }
        case .loaded(let books):
            let data = data
            let found = AudiobookSearch.filter(books, matching: searchText)
            if found.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                // Under a search, only the authors of the books found, and
                // their counts of those books, so the list matches the table (#118).
                let isSearching = !searchText.trimmingCharacters(in: .whitespaces).isEmpty
                let groups = isSearching ? AudiobookBrowserCache.groups(for: found) : data.groups
                let counts = isSearching ? data.groupMarks(for: groups) : data.groupMarks
                // Split as in the Music browser, so the table keeps its
                // rounded rows (#229).
                MediaBrowserSplit { onListWidth in
                    authorList(groups, counts: counts, data: data, onNarrowestWidth: onListWidth)
                } table: {
                    bookTable(groups, data: data)
                }
            }
        }
    }

    /// All Books, then each author, with the "On …" icon and book count.
    private func authorList(_ groups: [TrackGroup], counts: [String: GroupMarks],
                            data: AudiobookBrowserCache.Values,
                            onNarrowestWidth: @escaping (CGFloat) -> Void) -> some View {
        let rows = groups.map { GroupRow(group: $0, marks: counts[$0.id], hasPlayer: data.marks.hasPlayer) }
        return GroupTableView(rows: rows, title: "Author", selection: $groupID,
                              files: { $0.trackIDs.compactMap { data.booksByID[$0]?.parts.first?.fileURL } },
                              countTitle: "Books", player: devices.referenceProfile?.playerShortName,
                              columnName: devices.comparedDevice?.name,
                              offersColumnTip: data.marks.hasPlayer && !autoSync.isShowingSheet,
                              onNarrowestWidth: onNarrowestWidth)
    }

    /// The chosen author's books (the table sorts them, by title).
    @ViewBuilder
    private func bookTable(_ groups: [TrackGroup], data: AudiobookBrowserCache.Values) -> some View {
        if let group = groups.first(where: { $0.id == groupID }) {
            MediaTableView(items: group.trackIDs.compactMap { data.booksByID[$0] },
                           columns: Self.columns(player: devices.referenceProfile?.playerShortName, columnName: devices.comparedDevice?.name,
                                                 limit: data.marks.fileSizeLimit),
                           hiddenColumns: group.id == AudiobookBrowserCache.allID ? [] : ["author"],
                           initialSort: ("title", true), autosaveName: "BookTable",
                           placement: { data.marks.placement(of: $0) },
                           // Each book's first part.
                           files: { $0.parts.first.map { [$0.fileURL] } ?? [] },
                           onSelect: { selection = $0 },
                           onShowInfo: { showBookInfo = true },
                           // Double-click, like the song, episode and photo tables.
                           onDoubleClick: { showBookInfo.toggle() })
        } else {
            ContentUnavailableView("Select an Author", systemImage: "book.closed",
                                   description: Text("Choose one on the left to see their books."))
        }
    }

    /// The book table's columns. Author only appears under All Books.
    private static func columns(player: String?, columnName: String?, limit: FileSizeLimit?) -> [MediaColumn<Audiobook>] {
        let name = player ?? PlayerWording.anyPlayer
        return [
            MediaColumn(id: "title", title: "Title", width: 260, minWidth: 160,
                        compare: { SortKey.order($0.title, $1.title) }, canHide: false,
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "title", item.title, toolTip: item.title) }),
            MediaColumn(id: "author", title: "Author", width: 160, minWidth: 100,
                        compare: Audiobook.authorOrder,
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "author", item.displayAuthor, secondary: true, toolTip: item.displayAuthor) }),
            MediaColumn(id: "length", title: "Length", width: 70, minWidth: 60, maxWidth: 90, alignRight: true,
                        compare: { valueOrder($0.durationSeconds, $1.durationSeconds) },
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "length", item.lengthText, secondary: true,
                                                monospacedDigits: true, alignment: .right) }),
            MediaColumn(id: "size", title: "Size", width: 75, minWidth: 60, maxWidth: 90, alignRight: true,
                        compare: { valueOrder($0.totalSize, $1.totalSize) }, hiddenByDefault: true,
                        cell: { tableView, item, _ in TableCells.text(tableView, id: "size", Int64(item.totalSize).formatted(.byteCount(style: .file)),
                                                secondary: true, monospacedDigits: true, alignment: .right) }),
            // Last, at the right edge, in every browser.
            MediaColumn(id: PlayerWording.onPlayerColumnID, title: PlayerWording.onPlayerTitle(name: columnName ?? player), width: 48, minWidth: 48, maxWidth: 60, sortsByPlacement: true, canHide: false,
                        cell: { tableView, book, placement in
                            TableCells.icons(tableView, id: PlayerWording.onPlayerColumnID, [TableIcon.book(book, placement: placement, player: name, limit: limit)],
                                             placeholder: placement == .notChosen,
                                             placeholderHelp: "Not chosen for your \(name). Choose it on the \(name)'s Audiobooks tab.")
                        }),
        ]
    }

    /// "As of Nov 22, 10:14" (the toolbar names the player, #103), or a hint.
    private var comparisonSubtitle: String {
        guard case .loaded = model.state else { return "" }
        guard let reference = devices.referenceContents, reference.record.audiobookIDs != nil else {
            // The compared player not read yet: no marks, never another player\'s (#81).
            return devices.comparedDevice == nil ? "Connect your player to see which books are on it" : "Plug it in to see what's on it"
        }
        let when = reference.record.checkedAt.formatted(date: .abbreviated, time: .shortened)
        return devices.connected?.device.volumeUUID == reference.device.volumeUUID
            ? ""
            : "As of \(when)"
    }
}

extension TableIcon {
    /// A book's "On …" icon; a book that can't sync (protected, say) gets
    /// its orange lock or other symbol with the reason.
    static func book(_ book: Audiobook, placement: TrackPlacement?, player: String, limit: FileSizeLimit?) -> TableIcon? {
        if let tooBig = limit.whySkipped(book), tooBig.refuses(book) { return .tooBig(tooBig) }
        let cantSync = TableIcon(symbol: book.availability.symbolName, color: .systemOrange,
                                 help: book.availability.audiobookExplanation + " Select it and open Book Info for more.")
        return item(placement, cantSync: cantSync, player: player)
    }
}

extension Audiobook {
    /// "11h 3m", or "" under a minute.
    var lengthText: String {
        guard durationSeconds >= 60 else { return "" }
        return Duration.seconds(durationSeconds)
            .formatted(.units(allowed: [.hours, .minutes], width: .narrow, maximumUnitCount: 2))
    }
}

/// The Books browser's author list and lookups, kept until Apple Books is
/// re-read or the player's record or settings change, like `PhotoBrowserCache`.
/// A class held in `@State`: updating it doesn't redraw the view.
final class AudiobookBrowserCache {

    /// The All Books row's ID.
    static let allID = "all"

    /// Everything the data depends on.
    struct Key: Equatable {
        /// `AudiobookLibraryModel.loadCount`, not the books.
        var libraryLoad: Int
        /// The player compared with, when its record was taken and how many
        /// books it records.
        var device: String?
        var checkedAt: Date?
        var onPlayerCount: Int?
        /// Its applied audiobook settings (what "next sync" means).
        var settings: AudiobookSelection?
        /// What the connected card's format can hold (#278).
        var fileSizeLimit: FileSizeLimit?
    }

    /// What the lists and Book Info read.
    struct Values {
        let marks: AudiobookMarks
        let booksByID: [String: Audiobook]
        /// All Books, then the authors.
        let groups: [TrackGroup]
        /// Each row's counts, by group ID.
        let groupMarks: [String: GroupMarks]

        init(books: [Audiobook], record: CardContentsRecord?, selection: AudiobookSelection?,
             fileSizeLimit: FileSizeLimit?) {
            let marks = AudiobookMarks(record: record, selection: selection, fileSizeLimit: fileSizeLimit)
            self.marks = marks
            let booksByID = Dictionary(books.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            self.booksByID = booksByID
            let groups = AudiobookBrowserCache.groups(for: books)
            self.groups = groups
            groupMarks = Self.counts(for: groups, booksByID: booksByID, marks: marks)
        }

        /// The rows' counts, of the books each row lists: under a search,
        /// only the books found, so the list matches the table (#118).
        func groupMarks(for groups: [TrackGroup]) -> [String: GroupMarks] {
            Self.counts(for: groups, booksByID: booksByID, marks: marks)
        }

        private static func counts(for groups: [TrackGroup], booksByID: [String: Audiobook],
                                   marks: AudiobookMarks) -> [String: GroupMarks] {
            var counts: [String: GroupMarks] = [:]
            for group in groups {
                var count = GroupMarks()
                for book in group.trackIDs.compactMap({ booksByID[$0] }) {
                    count.total += 1
                    if marks.canSync(book) { count.syncable += 1 }
                    switch marks.placement(of: book) {
                    case .onPlayer: count.onPlayer += 1
                    case .nextSync: count.nextSync += 1
                    default: break
                    }
                }
                counts[group.id] = count
            }
            return counts
        }
    }

    /// All Books, then each author by name, then Unknown Author (see
    /// `AudiobookAuthors`, shared with the player page's Audiobooks tab). The
    /// rows' track IDs are the book IDs.
    static func groups(for books: [Audiobook]) -> [TrackGroup] {
        let all = TrackGroup(id: allID, title: "All Books", subtitle: nil, trackIDs: books.map(\.id))
        return [all] + AudiobookAuthors.groups(for: books)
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
