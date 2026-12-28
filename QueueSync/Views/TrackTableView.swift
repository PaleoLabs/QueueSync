//
//  TrackTableView.swift
//  QueueSync › Views
//
//  PURPOSE
//  A sortable, Finder-style table of songs: number (the track number, or
//  in the Playlists browser the song's place in the playlist, titled
//  Order, #227), title, artist, album,
//  time, where each song stands with the player (including why it can't be
//  synced), and an optional File column, hidden by default (right-click
//  the header to show or hide columns). The file path on your Mac is in
//  each title's tooltip and the right-click menu (Show in Finder, Copy
//  Path).
//
//  HOW IT FITS
//  Shown on the right of `LibraryCategoryView`. An `NSTableView` wrapped
//  for SwiftUI (see `AppKitTableSupport.swift` for why AppKit): it
//  reuses a screenful of plain cells however many songs there are.
//  Column widths, order and visibility are saved by AppKit
//  ("TrackTable" autosave); View › Reset Window Layout puts them back
//  (`TableLayoutReset`, #239).
//

import AppKit
import SwiftUI

/// A table of songs.
struct TrackTableView: NSViewRepresentable {

    /// The songs to show, in their natural (album/playlist) order.
    let tracks: [Track]

    /// Each song's place in its playlist (parallel to `tracks`, from 1; 0
    /// leaves it blank), or `nil` outside playlists. When set, the number
    /// column is titled Order and shows these instead of track numbers
    /// (#227).
    var places: [Int]? = nil

    /// Which of the browser's lists the songs are from. When it changes,
    /// nothing stays selected and the table goes back to the top, even if the
    /// songs are the same, as All Songs is in Artists, Albums and Genres. A
    /// new table for each list did that too, but made switching slow (#406).
    var listID: String? = nil

    /// Player marks for the songs, or `nil` while they're being worked out.
    var marks: LibraryMarks? = nil

    /// The short name of the player the marks compare with, or `nil`
    /// when none is known: words the "On …" column's tips.
    var player: String? = nil
    /// The compared player's own name, for the "On …" column's title
    /// ("On Sam's iPod", #81); the short name when `nil`.
    var columnName: String? = nil

    /// Called with the selected songs whenever the selection changes (for
    /// the song inspector).
    var onSelect: ([Track]) -> Void = { _ in }

    /// Called by the right-click menu's "Show Info"; the item is left out
    /// without it.
    var onShowInfo: (() -> Void)? = nil

    /// Called by double-clicking a song.
    var onDoubleClick: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let tableView = NSTableView()
        tableView.style = .inset
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsMultipleSelection = true
        tableView.allowsColumnReordering = true
        tableView.allowsColumnResizing = true
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        tableView.rowHeight = 22

        for spec in Coordinator.columns {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(spec.id))
            column.title = spec.title
            column.width = spec.width
            column.minWidth = spec.minWidth
            if let maxWidth = spec.maxWidth { column.maxWidth = maxWidth }
            column.isHidden = spec.hiddenByDefault
            if let key = spec.sortKey {
                column.sortDescriptorPrototype = NSSortDescriptor(key: key, ascending: true)
            }
            if Coordinator.rightAligned.contains(spec.id) { column.headerCell.alignment = .right }
            if spec.id == "number" { column.headerToolTip = Coordinator.numberToolTip }
            tableView.addTableColumn(column)
        }
        // Saves widths, order and hidden columns across launches.
        tableView.autosaveName = Coordinator.autosaveName
        tableView.autosaveTableColumns = true
        TableLayoutReset.applyIfMissed(to: tableView, autosaveName: Coordinator.autosaveName,
                                       columns: Coordinator.defaultLayout)

        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        context.coordinator.tableView = tableView
        tableView.target = context.coordinator
        tableView.doubleAction = #selector(Coordinator.rowDoubleClicked)

        let rowMenu = NSMenu()
        rowMenu.delegate = context.coordinator
        tableView.menu = rowMenu
        let headerMenu = NSMenu()
        headerMenu.delegate = context.coordinator
        tableView.headerView?.menu = headerMenu

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        context.coordinator.fitColumnsWhenResized(in: scrollView)
        context.coordinator.resetColumnsWhenLayoutResets()
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.onSelect = onSelect
        context.coordinator.onShowInfo = onShowInfo
        context.coordinator.onDoubleClick = onDoubleClick
        context.coordinator.setPlayer(player, title: PlayerWording.onPlayerTitle(name: columnName ?? player))
        context.coordinator.showOrder(places != nil)
        context.coordinator.update(tracks: tracks, places: places, marks: marks, listID: listID)
    }

    // MARK: - Coordinator

    /// Data source, delegate and menus.
    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {

        struct ColumnSpec {
            let id: String
            let title: String
            let width: CGFloat
            let minWidth: CGFloat
            var maxWidth: CGFloat? = nil
            var sortKey: String? = nil
            var hiddenByDefault = false
        }

        /// The number column's title and tooltip: track numbers, or in
        /// the Playlists browser each song's place in the playlist (#227).
        static let numberTitle = "#"
        static let numberToolTip = "Track number"
        static let orderTitle = "Order"
        static let orderToolTip = "Place in the playlist"

        /// Columns of numbers, with right-aligned headers.
        static let rightAligned: Set<String> = ["number", "time", "year", "size", "bitRate", "plays"]

        /// The columns, in their default order. Clicking "#" (Order in
        /// playlists) sorts back to the natural (album or playlist) order.
        static let columns: [ColumnSpec] = [
            // "#" and Time are wide enough for their sort arrow (#121).
            ColumnSpec(id: "number", title: "#", width: 36, minWidth: 34, maxWidth: 60, sortKey: "position"),
            ColumnSpec(id: "title", title: "Title", width: 220, minWidth: 80, sortKey: "title"),
            ColumnSpec(id: "artist", title: "Artist", width: 160, minWidth: 60, sortKey: "artist"),
            ColumnSpec(id: "album", title: "Album", width: 180, minWidth: 60, sortKey: "album"),
            // Off until shown from the header menu, as File is. Values are
            // the library's, as Song Info shows them: a converted song's
            // copy on the player differs.
            ColumnSpec(id: "year", title: "Year", width: 52, minWidth: 44, maxWidth: 70, sortKey: "year", hiddenByDefault: true),
            ColumnSpec(id: "time", title: "Time", width: 64, minWidth: 58, maxWidth: 90, sortKey: "time"),
            ColumnSpec(id: "size", title: "Size", width: 75, minWidth: 60, maxWidth: 90, sortKey: "size", hiddenByDefault: true),
            ColumnSpec(id: "bitRate", title: "Bit Rate", width: 76, minWidth: 64, maxWidth: 100, sortKey: "bitRate", hiddenByDefault: true),
            ColumnSpec(id: "kind", title: "Kind", width: 160, minWidth: 60, sortKey: "kind", hiddenByDefault: true),
            ColumnSpec(id: "plays", title: "Plays", width: 52, minWidth: 46, maxWidth: 70, sortKey: "plays", hiddenByDefault: true),
            ColumnSpec(id: "dateAdded", title: "Date Added", width: 110, minWidth: 90, maxWidth: 140, sortKey: "dateAdded", hiddenByDefault: true),
            ColumnSpec(id: "file", title: "File", width: 300, minWidth: 80, hiddenByDefault: true),
            // Last, at the right edge, in every browser.
            ColumnSpec(id: PlayerWording.onPlayerColumnID, title: PlayerWording.onPlayerTitle(name: nil), width: 48, minWidth: 48, maxWidth: 60, sortKey: PlayerWording.onPlayerColumnID),
        ]

        /// How narrow a pane can get before an inset table in it is wider
        /// than it: then it draws square, edge-to-edge rows (#106). The
        /// shown columns at their narrowest, each with its spacing (17
        /// points), plus the inset style's 15 (measured) and a legacy
        /// (always shown) scroll bar's width. `GroupTableView` reports it
        /// so the browsers' list is never narrower (#231).
        static func narrowestPaneWidth(minWidths: [CGFloat], spacing: CGFloat = 17) -> CGFloat {
            let scroller = NSScroller.preferredScrollerStyle == .legacy
                ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
            return minWidths.reduce(0) { $0 + $1 + spacing } + 15 + scroller
        }

        weak var tableView: NSTableView?
        var onSelect: ([Track]) -> Void = { _ in }
        var onShowInfo: (() -> Void)?
        var onDoubleClick: (() -> Void)?

        /// The songs in natural order, their marks, and the order shown
        /// (indexes into `tracks`, after sorting).
        private var tracks: [Track] = []
        private var trackIDs: [PersistentID] = []
        private var placements: [TrackPlacement?] = []
        /// Each song's place in its playlist, or `nil` outside playlists.
        private var places: [Int]?
        /// The list the songs are from (`TrackTableView.listID`).
        private var listID: String?
        private var order: [Int] = []
        /// The latest marks, for why the player can't play a song.
        private var marks: LibraryMarks?

        /// `true` while applying an update from SwiftUI: selection changes
        /// then aren't reported back (that would change SwiftUI state in
        /// the middle of its own update; the parent clears its selection
        /// itself when the list changes).
        private var isUpdating = false

        /// The player's short name for the "On …" column, or `nil`.
        private var player: String?

        /// Titles the "On …" column for a player, and redraws the rows
        /// when the player changes (their tips name it).
        func setPlayer(_ shortName: String?, title: String) {
            guard let tableView,
                  let column = tableView.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier(PlayerWording.onPlayerColumnID))
            else { return }
            if !OnPlayerColumn.shows(title, in: column) {
                // Sized to its title: the table can get wider than the
                // pane, so refit (#106).
                OnPlayerColumn.setTitle(title, of: column)
                TableColumnFit.shrinkToPane(tableView)
            }
            guard shortName != player else { return }
            player = shortName
            tableView.reloadData()
        }

        /// The "#" column's width before it was titled Order.
        private var numberWidth: CGFloat?

        /// Titles the number column Order in the Playlists browser and "#"
        /// elsewhere (#227). Order is sized to fit its title and sort
        /// arrow; "#" goes back to its own limits and width.
        func showOrder(_ showsOrder: Bool) {
            guard let tableView,
                  let column = tableView.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier("number")),
                  let spec = Self.columns.first(where: { $0.id == "number" })
            else { return }
            let title = showsOrder ? Self.orderTitle : Self.numberTitle
            guard column.title != title else { return }
            column.title = title
            column.headerToolTip = showsOrder ? Self.orderToolTip : Self.numberToolTip
            let fit = showsOrder
                ? max(spec.minWidth, ceil(column.headerCell.cellSize.width) + 12) : spec.minWidth
            // Before the new min, which can widen the column.
            if showsOrder { numberWidth = column.width }
            // Max first, so the new min is never above the old max.
            column.maxWidth = max(spec.maxWidth ?? fit, fit)
            column.minWidth = fit
            if column.width < fit { column.width = fit }
            if !showsOrder, let numberWidth { column.width = numberWidth }
            // A wider column can push the table past the pane (#106).
            TableColumnFit.shrinkToPane(tableView)
        }

        /// Takes new songs or marks from SwiftUI. Different songs reload
        /// and clear the selection; the same songs in another list only
        /// clear it and scroll up; changed marks, tags or places only redraw.
        func update(tracks newTracks: [Track], places newPlaces: [Int]?, marks: LibraryMarks?, listID newListID: String?) {
            guard let tableView else { return }
            isUpdating = true
            defer { isUpdating = false }
            self.marks = marks
            let newIDs = newTracks.map(\.id)
            let newPlacements = newTracks.map { marks?.placement(of: $0.id) }
            if newListID != listID {
                listID = newListID
                if newIDs == trackIDs {
                    tableView.deselectAll(nil)
                    if !order.isEmpty { tableView.scrollRowToVisible(0) }
                }
            }
            if newIDs != trackIDs {
                tracks = newTracks
                trackIDs = newIDs
                placements = newPlacements
                places = newPlaces
                sortRows()
                tableView.reloadData()
                tableView.deselectAll(nil)
                if !order.isEmpty { tableView.scrollRowToVisible(0) }
            } else if newPlacements != placements || newTracks != tracks || newPlaces != places {
                tracks = newTracks
                placements = newPlacements
                places = newPlaces
                // Sorted by "On …": the rows move, so re-sort (keeping the
                // selection) instead of redrawing in place.
                if tableView.sortDescriptors.first?.key == PlayerWording.onPlayerColumnID {
                    let selected = Set(selectedTracks().map(\.id))
                    sortRows()
                    tableView.reloadData()
                    let rows = IndexSet(order.indices.filter { selected.contains(tracks[order[$0]].id) })
                    tableView.selectRowIndexes(rows, byExtendingSelection: false)
                    return
                }
                // Redraw rows in place: `reloadData` would drop the selection.
                tableView.reloadData(forRowIndexes: IndexSet(integersIn: 0..<order.count),
                                     columnIndexes: IndexSet(integersIn: 0..<tableView.numberOfColumns))
            }
        }

        /// Applies the table's sort (or the natural order) to `order`.
        private func sortRows() {
            order = Array(tracks.indices)
            guard let descriptor = tableView?.sortDescriptors.first, let key = descriptor.key,
                  key != "position" || !descriptor.ascending else { return }
            let ascending = descriptor.ascending
            let tracks = tracks, placements = placements
            order.sort { i, j in
                let a = tracks[i], b = tracks[j]
                let result: ComparisonResult
                switch key {
                case "title":  result = SortKey.order(a.title, b.title)
                case "artist": result = SortKey.order(a.displayArtist, b.displayArtist)
                case "album":  result = SortKey.order(a.displayAlbum, b.displayAlbum)
                case "time":   result = a.durationSeconds < b.durationSeconds ? .orderedAscending
                                   : a.durationSeconds > b.durationSeconds ? .orderedDescending : .orderedSame
                // A missing value sorts as the smallest (a song with no year first).
                case "year":      result = valueOrder(a.year ?? 0, b.year ?? 0)
                case "size":      result = valueOrder(a.fileSize, b.fileSize)
                case "bitRate":   result = valueOrder(a.bitRate ?? 0, b.bitRate ?? 0)
                case "kind":      result = SortKey.order(a.fileKind ?? "", b.fileKind ?? "")
                case "plays":     result = valueOrder(a.playCount ?? 0, b.playCount ?? 0)
                case "dateAdded": result = valueOrder(a.dateAdded ?? .distantPast, b.dateAdded ?? .distantPast)
                case PlayerWording.onPlayerColumnID:     result = TrackPlacement.order(placements[i], placements[j])
                default:       result = .orderedSame // "position": natural order, reversed below.
                }
                if result == .orderedSame { return ascending ? i < j : i > j }
                return (result == .orderedAscending) == ascending
            }
        }

        // MARK: Data source and delegate

        func numberOfRows(in tableView: NSTableView) -> Int { order.count }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard let id = tableColumn?.identifier.rawValue, order.indices.contains(row) else { return nil }
            let index = order[row]
            let track = tracks[index]
            let path = track.fileURL?.path
            switch id {
            case "number":
                // In playlists, the song's place; elsewhere its track number.
                let number = places.map { $0.indices.contains(index) ? $0[index] : 0 } ?? track.trackNumber
                return TableCells.text(tableView, id: id, number > 0 ? "\(number)" : "",
                                       secondary: true, monospacedDigits: true, alignment: .right)
            case "title":
                return TableCells.text(tableView, id: id, track.title, toolTip: path ?? "No file on this Mac")
            case "artist":
                return TableCells.text(tableView, id: id, track.displayArtist)
            case "album":
                return TableCells.text(tableView, id: id, track.displayAlbum)
            case "time":
                return TableCells.text(tableView, id: id,
                                       Duration.seconds(track.durationSeconds).formatted(.time(pattern: .minuteSecond)),
                                       monospacedDigits: true, alignment: .right)
            case PlayerWording.onPlayerColumnID:
                let placement = placements[index]
                let name = player ?? PlayerWording.anyPlayer
                let cantPlay = marks?.cantPlay(track.id)
                return TableCells.icons(tableView, id: id,
                                        [TableIcon.song(track, placement: placement, player: name, cantPlay: cantPlay,
                                                        tooBig: marks?.tooBig(track.id),
                                                        isUnchecked: marks?.isUnchecked(track.id) ?? false),
                                         TableIcon.converted(marks?.conversion(track.id), track: track)],
                                        placeholder: track.isCopyable && cantPlay == nil && placement == .notChosen,
                                        placeholderHelp: "Not chosen for your \(name). Choose it on the \(name)'s Music tab.")
            case "year":
                return TableCells.text(tableView, id: id, track.year.map(String.init) ?? "",
                                       secondary: true, monospacedDigits: true, alignment: .right)
            case "size":
                return TableCells.text(tableView, id: id,
                                       track.fileSize > 0 ? Int64(track.fileSize).formatted(.byteCount(style: .file)) : "",
                                       secondary: true, monospacedDigits: true, alignment: .right)
            case "bitRate":
                return TableCells.text(tableView, id: id, track.bitRate.map { "\($0) kbps" } ?? "",
                                       secondary: true, monospacedDigits: true, alignment: .right)
            case "kind":
                return TableCells.text(tableView, id: id, track.fileKind ?? "", secondary: true, toolTip: track.fileKind)
            case "plays":
                return TableCells.text(tableView, id: id, track.playCount.map { $0.formatted() } ?? "",
                                       secondary: true, monospacedDigits: true, alignment: .right)
            case "dateAdded":
                return TableCells.text(tableView, id: id,
                                       track.dateAdded.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "",
                                       secondary: true)
            case "file":
                return TableCells.text(tableView, id: id, path ?? "—", secondary: true,
                                       truncation: .byTruncatingHead, toolTip: path ?? "No file on this Mac")
            default:
                return nil
            }
        }

        func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
            let selected = Set(selectedTracks().map(\.id))
            sortRows()
            tableView.reloadData()
            // Keep the same songs selected after re-sorting.
            let rows = IndexSet(order.indices.filter { selected.contains(tracks[order[$0]].id) })
            tableView.selectRowIndexes(rows, byExtendingSelection: false)
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            if !isUpdating { notifySelection() }
        }

        private func selectedTracks() -> [Track] {
            guard let tableView else { return [] }
            return tableView.selectedRowIndexes.compactMap { order.indices.contains($0) ? tracks[order[$0]] : nil }
        }

        private func notifySelection() { onSelect(selectedTracks()) }

        /// Double-clicking a song opens or closes Song Info. Double-clicks
        /// on the header or empty space report no row and are ignored.
        @objc func rowDoubleClicked() {
            guard let tableView, tableView.clickedRow >= 0 else { return }
            onDoubleClick?()
        }

        // MARK: Menus

        func menuNeedsUpdate(_ menu: NSMenu) {
            guard let tableView else { return }
            menu.removeAllItems()
            if menu === tableView.headerView?.menu {
                // Show or hide columns (Title and On Player always stay, #243).
                let alwaysShown: Set = ["title", PlayerWording.onPlayerColumnID]
                for column in tableView.tableColumns where !alwaysShown.contains(column.identifier.rawValue) {
                    let item = NSMenuItem(title: column.title, action: #selector(toggleColumn(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = column
                    item.state = column.isHidden ? .off : .on
                    menu.addItem(item)
                }
                return
            }
            // Right-clicking an unselected row acts on that row.
            let clicked = tableView.clickedRow
            if clicked >= 0, !tableView.selectedRowIndexes.contains(clicked) {
                tableView.selectRowIndexes([clicked], byExtendingSelection: false)
            }
            let urls = selectedTracks().compactMap(\.fileURL)
            if onShowInfo != nil {
                let info = NSMenuItem(title: "Show Info", action: #selector(showInfo), keyEquivalent: "")
                info.target = self
                menu.addItem(info)
                menu.addItem(.separator())
            }
            let finder = NSMenuItem(title: "Show in Finder", action: urls.isEmpty ? nil : #selector(showInFinder),
                                    keyEquivalent: "")
            finder.target = self
            menu.addItem(finder)
            menu.addItem(CopyPathItem(urls))
        }

        @objc private func toggleColumn(_ item: NSMenuItem) {
            guard let column = item.representedObject as? NSTableColumn else { return }
            column.isHidden.toggle()
            // A column shown again can push the others past the pane.
            if let tableView { TableColumnFit.shrinkToPane(tableView) }
        }

        /// Fits the columns to the pane whenever it changes size: when it
        /// first gets a width, and when it narrows (the info panel
        /// opening). Wider than the pane, the inset table loses its
        /// rounded rows (#106) and scrolls sideways: the browsers' list
        /// doesn't make room for it (#231). As `MediaTableView` does;
        /// selector-based, so the observer goes away with the coordinator.
        /// AppKit's name for saving the columns.
        static let autosaveName = "TrackTable"

        /// The columns as they first open, for Reset Window Layout.
        static var defaultLayout: [TableLayoutReset.Column] {
            columns.map { TableLayoutReset.Column(id: $0.id, width: $0.width, hidden: $0.hiddenByDefault) }
        }

        /// Puts the columns back as they first open when the window's
        /// layout is reset (#239). Selector-based, so the observer goes
        /// away with the coordinator.
        func resetColumnsWhenLayoutResets() {
            NotificationCenter.default.addObserver(self, selector: #selector(layoutReset),
                                                   name: TableLayoutReset.didReset, object: nil)
        }

        @objc private func layoutReset(_ notification: Notification) {
            guard let tableView else { return }
            TableLayoutReset.apply(to: tableView, autosaveName: Self.autosaveName,
                                   columns: Self.defaultLayout, fit: true)
        }

        func fitColumnsWhenResized(in scrollView: NSScrollView) {
            let clip = scrollView.contentView
            clip.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(paneResized),
                                                   name: NSView.frameDidChangeNotification, object: clip)
        }

        private var overflowFlash = OverflowFlash()

        @objc private func paneResized(_ notification: Notification) {
            guard let tableView else { return }
            TableColumnFit.shrinkToPane(tableView)
            overflowFlash.check(tableView)
        }

        @objc private func showInfo() { onShowInfo?() }

        @objc private func showInFinder() {
            NSWorkspace.shared.activateFileViewerSelecting(selectedTracks().compactMap(\.fileURL))
        }
    }
}
