//
//  GroupTableView.swift
//  QueueSync › Views
//
//  PURPOSE
//  A browser's list on the left (artists, albums, genres, playlists,
//  authors, shows), with where each stands with the player (on the player /
//  partly / next sync) and its item count. Items that can't be copied are
//  marked on the right, in the item table, not here. Every column sorts
//  by its header (#104); the list opens in name order.
//
//  HOW IT FITS
//  The left pane of `LibraryCategoryView`, `AudiobookBrowserView`,
//  `PodcastBrowserView` and `PhotoBrowserView` (whose album list adds
//  section heading rows, "Media Types" and "My Albums"). An `NSTableView` wrapped for
//  SwiftUI, like `TrackTableView` (see `AppKitTableSupport.swift` for
//  why): plain reused cells however long the list is.
//

import AppKit
import SwiftUI

/// One row of the group list: the group plus its marks.
struct GroupRow: Identifiable, Equatable {
    let group: TrackGroup
    let marks: GroupMarks?
    let hasPlayer: Bool
    /// An SF Symbol for the row's kind, only in lists whose rows are of
    /// different kinds (Playlists: regular, smart, folder). `nil` in lists
    /// of one kind (artists, authors, shows), which show no icons.
    var symbol: String? = nil
    /// The kind in words, shown when hovering over `symbol`.
    var symbolHelp: String? = nil
    /// `true` for playlists: a song listed twice counts twice, as in Apple
    /// Music and in the songs beside the list (#218). The marks still count
    /// each song once.
    var countsRepeats = false
    /// For playlists on a player that gets only their songs: said in the
    /// "On …" icon's tip (#355).
    var songsOnlyNote: String? = nil
    var id: String { group.id }

    /// The number in the count column.
    var shownCount: Int {
        countsRepeats ? group.trackIDs.count : marks?.total ?? group.trackIDs.count
    }

    /// What the row shows, without comparing every song ID in the group
    /// (a big genre holds thousands). A group's songs only change with a
    /// new library read, which rebuilds the marks too.
    static func == (a: GroupRow, b: GroupRow) -> Bool {
        a.group.id == b.group.id && a.group.title == b.group.title && a.group.subtitle == b.group.subtitle
            && a.group.trackIDs.count == b.group.trackIDs.count && a.marks == b.marks && a.hasPlayer == b.hasPlayer && a.symbol == b.symbol && a.symbolHelp == b.symbolHelp
            && a.countsRepeats == b.countsRepeats && a.songsOnlyNote == b.songsOnlyNote
    }
}

/// The list of groups, with single selection.
struct GroupTableView: NSViewRepresentable {

    let rows: [GroupRow]
    /// The first column's title, e.g. "Artist".
    let title: String
    /// The selected group's ID.
    @Binding var selection: String?
    /// Section headings, by the ID of the row each comes before. Only the
    /// Photos album list has them; other lists pass none.
    var headings: [String: String] = [:]
    /// A group's files, for the right-click menu's "Show in Finder"; `nil`
    /// where groups have no files (Photos albums): then there's no menu.
    var files: ((TrackGroup) -> [URL])? = { _ in [] }
    /// The count column's title, e.g. "Songs" or "Books".
    var countTitle = "Songs"
    /// The short name of the player the marks compare with, or `nil`
    /// when none is known: words the "On …" column's tips.
    var player: String? = nil
    /// The compared player's own name, for the "On …" column's title
    /// ("On Sam's iPod", #81); the short name when `nil`.
    var columnName: String? = nil
    /// Whether to offer the one-time tip on the "On …" column (#108):
    /// every browser does, once the column has marks to explain. It's one tip,
    /// so it shows in whichever is opened first (#317).
    var offersColumnTip = false
    /// Called with the narrowest the list can be before it's wider than
    /// its pane and draws square rows: its columns at their minimums.
    /// Called again when that changes. As `MediaTableView`'s; the browsers'
    /// split never makes the list narrower (#231).
    var onNarrowestWidth: ((CGFloat) -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSScrollView {
        let tableView = NSTableView()
        tableView.style = .inset
        tableView.usesAlternatingRowBackgroundColors = true
        // The empty stripes below the rows use this: as the table on the right.
        tableView.rowHeight = 22
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = true
        tableView.allowsColumnReordering = false
        // Only the name column takes or gives width (its resizing mask),
        // whatever the order of the columns.
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        // Headings scroll with the list, as in the Photos sidebar.
        tableView.floatsGroupRows = false

        let name = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        name.title = title
        // The list is never narrower than its columns at their minimums
        // (`onNarrowestWidth`, #231); this one's is what lets it get that
        // narrow, with the "On Player" and count columns whole, even when
        // an always-shown scroll bar takes its width (#211).
        name.minWidth = 80
        name.sortDescriptorPrototype = NSSortDescriptor(key: "name", ascending: true)
        name.resizingMask = [.autoresizingMask, .userResizingMask]
        tableView.addTableColumn(name)
        let songs = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("songs"))
        songs.title = countTitle
        // Wide enough for its title ("Episodes") with room for a sort
        // arrow, so the header isn't cut to "Episo…" (#102).
        let titleWidth = ceil(songs.headerCell.cellSize.width) + OnPlayerColumn.sortArrowRoom
        songs.width = max(48, titleWidth)
        songs.minWidth = max(40, titleWidth)
        songs.maxWidth = max(80, titleWidth)
        songs.headerCell.alignment = .right
        songs.sortDescriptorPrototype = NSSortDescriptor(key: "songs", ascending: true)
        songs.resizingMask = .userResizingMask
        tableView.addTableColumn(songs)
        // Name, count, then "On Player" last, at the right edge, as in the
        // tables on the right.
        let onPlayer = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(PlayerWording.onPlayerColumnID))
        OnPlayerColumn.setTitle(PlayerWording.onPlayerTitle(name: columnName ?? player), of: onPlayer)
        // Sorts what's on the player first, as in the tables on the right.
        onPlayer.sortDescriptorPrototype = NSSortDescriptor(key: PlayerWording.onPlayerColumnID, ascending: true)
        onPlayer.resizingMask = .userResizingMask
        tableView.addTableColumn(onPlayer)
        tableView.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]

        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        context.coordinator.tableView = tableView
        let rowMenu = NSMenu()
        rowMenu.delegate = context.coordinator
        tableView.menu = files == nil ? nil : rowMenu

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        context.coordinator.fitColumnsWhenResized(in: scrollView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.selection = $selection
        coordinator.files = files
        // By identifier, whatever the order of the columns.
        coordinator.tableView?.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier("name"))?.title = title
        coordinator.tableView?.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier("songs"))?.title = countTitle
        coordinator.setPlayer(player, title: PlayerWording.onPlayerTitle(name: columnName ?? player))
        coordinator.onNarrowestWidth = onNarrowestWidth
        coordinator.reportNarrowestWidth()
        coordinator.update(rows: rows, headings: headings, selection: selection)
        coordinator.offerColumnTip(offersColumnTip, player: player ?? PlayerWording.anyPlayer)
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        coordinator.columnTip.withdraw()
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {

        weak var tableView: NSTableView?
        var selection: Binding<String?>
        var files: ((TrackGroup) -> [URL])? = { _ in [] }

        var onNarrowestWidth: ((CGFloat) -> Void)?
        private var reportedNarrowestWidth: CGFloat?

        /// Tells `onNarrowestWidth` the narrowest the list can be with its
        /// columns now, if that changed. After the current update:
        /// changing SwiftUI state during one isn't allowed.
        func reportNarrowestWidth() {
            guard let tableView, let onNarrowestWidth else { return }
            let width = TrackTableView.Coordinator.narrowestPaneWidth(minWidths: tableView.tableColumns.map(\.minWidth),
                                                                      spacing: tableView.intercellSpacing.width)
            guard width != reportedNarrowestWidth else { return }
            reportedNarrowestWidth = width
            DispatchQueue.main.async { onNarrowestWidth(width) }
        }

        /// Fits the columns to the pane whenever it changes size, as the
        /// songs table does. With System Settings › Appearance › Show scroll
        /// bars on Always, the scroll bar takes its own width and covered
        /// the count column (#211); the name column now narrows instead.
        /// Selector-based, so the observer goes away with the coordinator.
        func fitColumnsWhenResized(in scrollView: NSScrollView) {
            let clip = scrollView.contentView
            clip.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(paneResized),
                                                   name: NSView.frameDidChangeNotification, object: clip)
        }

        @objc private func paneResized(_ notification: Notification) {
            if let tableView { TableColumnFit.shrinkToPane(tableView) }
        }

        /// A table row: a group, or a section heading above groups.
        enum Entry: Equatable {
            case group(GroupRow)
            case heading(String)

            var id: String {
                switch self {
                case .group(let row): row.id
                case .heading(let title): "heading:" + title
                }
            }

            var group: GroupRow? {
                if case .group(let row) = self { row } else { nil }
            }
        }

        private var rows: [Entry] = []
        /// The groups and headings as SwiftUI last gave them, in name order.
        private var groups: [GroupRow] = []
        private var headings: [String: String] = [:]
        private var rowIDs: [String] = []
        /// `true` when any row has a kind icon: then every row gets the
        /// slot, so titles line up.
        private var hasIcons = false
        /// `true` while applying an update from SwiftUI (see
        /// `TrackTableView.Coordinator.isUpdating`).
        private var isUpdating = false

        /// The player's short name for the "On …" column, or `nil`.
        private var player: String?

        /// Shows the "On …" column's one-time tip.
        let columnTip = TipPresenter()

        init(selection: Binding<String?>) { self.selection = selection }

        /// Offers the "On …" column's tip, pointing at its header, or takes
        /// it back.
        func offerColumnTip(_ isOffered: Bool, player: String) {
            guard isOffered else {
                columnTip.withdraw()
                return
            }
            columnTip.offer(OnPlayerColumnTip(player: player)) { [weak self] in
                guard let tableView = self?.tableView, let header = tableView.headerView else { return nil }
                let column = tableView.column(withIdentifier: NSUserInterfaceItemIdentifier(PlayerWording.onPlayerColumnID))
                guard column >= 0 else { return nil }
                // Below the header: its view is flipped, so that's `maxY`.
                return (header, header.headerRect(ofColumn: column), .maxY)
            }
        }

        /// Titles the "On …" column for a player, and redraws its tips
        /// at the next update when the player changes.
        func setPlayer(_ shortName: String?, title: String) {
            guard let column = tableView?.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier(PlayerWording.onPlayerColumnID)) else { return }
            if !OnPlayerColumn.shows(title, in: column) { OnPlayerColumn.setTitle(title, of: column) }
            if shortName != player {
                player = shortName
                rowIDs = []
            }
        }

        func update(rows groups: [GroupRow], headings: [String: String], selection selected: String?) {
            guard let tableView else { return }
            isUpdating = true
            defer { isUpdating = false }
            self.groups = groups
            self.headings = headings
            let newRows = sortedEntries()
            let newIDs = newRows.map(\.id)
            hasIcons = groups.contains { $0.symbol != nil }
            if newIDs != rowIDs {
                rows = newRows
                rowIDs = newIDs
                tableView.reloadData()
            } else if newRows != rows {
                rows = newRows
                // Marks changed: redraw rows in place (keeps the selection).
                tableView.reloadData(forRowIndexes: IndexSet(integersIn: 0..<rows.count),
                                     columnIndexes: IndexSet(integersIn: 0..<tableView.numberOfColumns))
            }
            // Follow the selection SwiftUI holds (cleared when the
            // category changes, say).
            let wanted = selected.flatMap { rowIDs.firstIndex(of: $0) }
            if tableView.selectedRow != (wanted ?? -1) {
                if let wanted {
                    tableView.selectRowIndexes([wanted], byExtendingSelection: false)
                    tableView.scrollRowToVisible(wanted)
                } else {
                    tableView.deselectAll(nil)
                }
            }
        }

        /// The rows in the header's sort, each heading kept above its
        /// section.
        private func sortedEntries() -> [Entry] {
            let descriptor = tableView?.sortDescriptors.first
            let compare: ((GroupRow, GroupRow) -> ComparisonResult)?
            switch descriptor?.key {
            case PlayerWording.onPlayerColumnID:
                compare = { GroupMarks.order($0.hasPlayer ? $0.marks : nil, $1.hasPlayer ? $1.marks : nil) }
            case "songs":
                compare = { a, b in
                    let x = a.shownCount, y = b.shownCount
                    return x < y ? .orderedAscending : x > y ? .orderedDescending : .orderedSame
                }
            default:
                compare = nil
            }
            let ascending = descriptor?.ascending ?? true
            // Each heading starts a section, sorted on its own under it.
            var sections: [(heading: String?, rows: [GroupRow])] = []
            for row in groups {
                if let heading = headings[row.id] {
                    sections.append((heading, [row]))
                } else if sections.isEmpty {
                    sections.append((nil, [row]))
                } else {
                    sections[sections.count - 1].rows.append(row)
                }
            }
            return sections.flatMap { section -> [Entry] in
                // The All row (All Songs, All Books…) stays first in any sort.
                let all = section.rows.filter { $0.id == LibrarySnapshot.allSongsID }
                let others = section.rows.filter { $0.id != LibrarySnapshot.allSongsID }
                let sorted = (all + GroupListSort.sorted(others, ascending: ascending, by: compare)).map(Entry.group)
                return section.heading.map { [.heading($0)] + sorted } ?? sorted
            }
        }

        func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

        func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
            let selected = selection.wrappedValue
            isUpdating = true
            defer { isUpdating = false }
            rows = sortedEntries()
            rowIDs = rows.map(\.id)
            tableView.reloadData()
            // The selected row stays selected, wherever it moved to.
            if let selected, let index = rowIDs.firstIndex(of: selected) {
                tableView.selectRowIndexes([index], byExtendingSelection: false)
                tableView.scrollRowToVisible(index)
            }
        }

        func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
            guard rows.indices.contains(row) else { return 22 }
            guard let group = rows[row].group else { return 26 }
            return group.group.subtitle != nil ? 34 : 22
        }

        func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool {
            rows.indices.contains(row) && rows[row].group == nil
        }

        func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
            rows.indices.contains(row) && rows[row].group != nil
        }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard rows.indices.contains(row) else { return nil }
            // A heading spans the row (AppKit asks with no column).
            if case .heading(let title) = rows[row] { return TableCells.heading(tableView, title) }
            guard let id = tableColumn?.identifier.rawValue, let item = rows[row].group else { return nil }
            switch id {
            case "name":
                return TableCells.twoLine(tableView, title: item.group.title, subtitle: item.group.subtitle,
                                          iconSlot: hasIcons, symbol: item.symbol, symbolHelp: item.symbolHelp)
            case PlayerWording.onPlayerColumnID:
                // Where the group stands with the player alone; can't-copy
                // locks are on the items.
                let name = player ?? PlayerWording.anyPlayer
                let icon = item.hasPlayer ? item.marks.flatMap {
                    TableIcon.groupOnPlayer($0, player: name, songsOnlyNote: item.songsOnlyNote)
                } : nil
                // Nothing on the player or coming: a dash, as for an item
                // not chosen in the table on the right (#108).
                let isNotChosen = item.hasPlayer && (item.marks?.syncable ?? 0) > 0
                return TableCells.icons(tableView, id: id, [icon], placeholder: isNotChosen,
                                        placeholderHelp: "Nothing here is on your \(name) or chosen for it.")
            case "songs":
                return TableCells.text(tableView, id: id, item.shownCount.formatted(),
                                       secondary: true, monospacedDigits: true, alignment: .right)
            default:
                return nil
            }
        }

        /// The right-click menu for a row. It acts on that row without
        /// changing the selection.
        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            guard let files, let row = tableView?.clickedRow, rows.indices.contains(row),
                  let group = rows[row].group?.group else { return }
            // Dimmed when one Finder window can't show the whole group.
            let items = FinderReveal.items(for: files(group))
            let finder = NSMenuItem(title: "Show in Finder", action: items == nil ? nil : #selector(showInFinder(_:)),
                                    keyEquivalent: "")
            finder.target = self
            finder.representedObject = items
            menu.addItem(finder)
        }

        @objc private func showInFinder(_ item: NSMenuItem) {
            guard let urls = item.representedObject as? [URL] else { return }
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard !isUpdating, let tableView else { return }
            let row = tableView.selectedRow
            let id = rows.indices.contains(row) ? rows[row].group?.id : nil
            if selection.wrappedValue != id { selection.wrappedValue = id }
        }
    }
}
