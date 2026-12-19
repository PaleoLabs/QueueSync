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
//  ("TrackTable" autosave).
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

    /// Called with the narrowest the pane can be without the table getting
    /// wider than it (#106), whenever that changes: the "On …" column
    /// renamed for a player, a column shown or hidden.
    var onNarrowestWidth: ((CGFloat) -> Void)? = nil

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
            if spec.id == "time" || spec.id == "number" { column.headerCell.alignment = .right }
            if spec.id == "number" { column.headerToolTip = Coordinator.numberToolTip }
            tableView.addTableColumn(column)
        }
        // Saves widths, order and hidden columns across launches.
        tableView.autosaveName = "TrackTable"
        tableView.autosaveTableColumns = true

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
        context.coordinator.onNarrowestWidth = onNarrowestWidth
        context.coordinator.reportNarrowestWidth()
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.onSelect = onSelect
        context.coordinator.onShowInfo = onShowInfo
        context.coordinator.onDoubleClick = onDoubleClick
        context.coordinator.onNarrowestWidth = onNarrowestWidth
        context.coordinator.setPlayer(player, title: PlayerWording.onPlayerTitle(name: columnName ?? player))
        context.coordinator.showOrder(places != nil)
        context.coordinator.update(tracks: tracks, places: places, marks: marks)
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

        /// The columns, in their default order. Clicking "#" (Order in
        /// playlists) sorts back to the natural (album or playlist) order.
        static let columns: [ColumnSpec] = [
            // "#" and Time are wide enough for their sort arrow (#121).
            ColumnSpec(id: "number", title: "#", width: 36, minWidth: 34, maxWidth: 60, sortKey: "position"),
            ColumnSpec(id: "title", title: "Title", width: 220, minWidth: 80, sortKey: "title"),
            ColumnSpec(id: "artist", title: "Artist", width: 160, minWidth: 60, sortKey: "artist"),
            ColumnSpec(id: "album", title: "Album", width: 180, minWidth: 60, sortKey: "album"),
            ColumnSpec(id: "time", title: "Time", width: 64, minWidth: 58, maxWidth: 90, sortKey: "time"),
            ColumnSpec(id: PlayerWording.onPlayerColumnID, title: PlayerWording.onPlayerTitle(name: nil), width: 48, minWidth: 48, maxWidth: 60, sortKey: PlayerWording.onPlayerColumnID),
            ColumnSpec(id: "file", title: "File", width: 300, minWidth: 80, hiddenByDefault: true),
        ]

        /// How narrow the pane can get before the table is wider than it:
        /// then, being inset, it draws square, edge-to-edge rows (#106).
        /// The shown columns at their narrowest, each with its spacing (17
        /// points), plus the inset style's 15 (measured) and a legacy
        /// (always shown) scroll bar's width.
        static func narrowestPaneWidth(minWidths: [CGFloat], spacing: CGFloat = 17) -> CGFloat {
            let scroller = NSScroller.preferredScrollerStyle == .legacy
                ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
            return minWidths.reduce(0) { $0 + $1 + spacing } + 15 + scroller
        }

        /// `narrowestPaneWidth` for the default columns, before the table
        /// reports its own (the "On …" column named for a player is wider).
        static var defaultNarrowestPaneWidth: CGFloat {
            narrowestPaneWidth(minWidths: columns.filter { !$0.hiddenByDefault }.map(\.minWidth))
        }

        var onNarrowestWidth: ((CGFloat) -> Void)?
        private var reportedNarrowestWidth: CGFloat?

        /// Tells `onNarrowestWidth` the narrowest the pane can be with the
        /// columns shown now, if that changed. After the current update:
        /// changing SwiftUI state during one isn't allowed.
        func reportNarrowestWidth() {
            guard let tableView, let onNarrowestWidth else { return }
            let shown = tableView.tableColumns.filter { !$0.isHidden }
            let width = Self.narrowestPaneWidth(minWidths: shown.map(\.minWidth),
                                                spacing: tableView.intercellSpacing.width)
            guard width != reportedNarrowestWidth else { return }
            reportedNarrowestWidth = width
            DispatchQueue.main.async { onNarrowestWidth(width) }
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
                // pane, so refit and report the new narrowest (#106).
                OnPlayerColumn.setTitle(title, of: column)
                TableColumnFit.shrinkToPane(tableView)
                reportNarrowestWidth()
            }
            guard shortName != player else { return }
            player = shortName
            tableView.reloadData()
        }

        /// Titles the number column Order in the Playlists browser and "#"
        /// elsewhere (#227). Order is sized to fit its title and sort
        /// arrow; "#" goes back to its own limits.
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
            // Max first, so the new min is never above the old max.
            column.maxWidth = max(spec.maxWidth ?? fit, fit)
            column.minWidth = fit
            if column.width < fit { column.width = fit }
            // A wider column can push the table past the pane (#106).
            TableColumnFit.shrinkToPane(tableView)
            reportNarrowestWidth()
        }

        /// Takes new songs or marks from SwiftUI. A different list reloads
        /// and clears the selection; changed marks, tags or places only
        /// redraw.
        func update(tracks newTracks: [Track], places newPlaces: [Int]?, marks: LibraryMarks?) {
            guard let tableView else { return }
            isUpdating = true
            defer { isUpdating = false }
            self.marks = marks
            let newIDs = newTracks.map(\.id)
            let newPlacements = newTracks.map { marks?.placement(of: $0.id) }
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
                                                        isUnchecked: marks?.isUnchecked(track.id) ?? false),
                                         TableIcon.converted(marks?.conversion(track.id))],
                                        placeholder: track.isCopyable && cantPlay == nil && placement == .notChosen,
                                        placeholderHelp: "Not chosen for your \(name). Choose it on the \(name)'s Music tab.")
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
                // Show or hide columns (Title always stays).
                for column in tableView.tableColumns where column.identifier.rawValue != "title" {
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
            let copy = NSMenuItem(title: urls.count > 1 ? "Copy Paths" : "Copy Path",
                                  action: urls.isEmpty ? nil : #selector(copyPaths), keyEquivalent: "")
            copy.target = self
            menu.addItem(copy)
        }

        @objc private func toggleColumn(_ item: NSMenuItem) {
            guard let column = item.representedObject as? NSTableColumn else { return }
            column.isHidden.toggle()
            // A column shown again can push the others past the pane.
            if let tableView { TableColumnFit.shrinkToPane(tableView) }
            reportNarrowestWidth()
        }

        /// Fits the columns to the pane whenever it changes size: when it
        /// first gets a width, and when it narrows (the info panel
        /// opening). Wider than the pane, the inset table loses its
        /// rounded rows (#106); `reportNarrowestWidth` keeps the pane wide
        /// enough for that to work. As `MediaTableView` does; selector-based,
        /// so the observer goes away with the coordinator.
        func fitColumnsWhenResized(in scrollView: NSScrollView) {
            let clip = scrollView.contentView
            clip.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(paneResized),
                                                   name: NSView.frameDidChangeNotification, object: clip)
        }

        @objc private func paneResized(_ notification: Notification) {
            if let tableView { TableColumnFit.shrinkToPane(tableView) }
        }

        @objc private func showInfo() { onShowInfo?() }

        @objc private func showInFinder() {
            NSWorkspace.shared.activateFileViewerSelecting(selectedTracks().compactMap(\.fileURL))
        }

        @objc private func copyPaths() {
            let paths = selectedTracks().compactMap(\.fileURL).map(\.path)
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(paths.joined(separator: "\n"), forType: .string)
        }
    }
}
