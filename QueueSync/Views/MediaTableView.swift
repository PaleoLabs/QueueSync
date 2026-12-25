//
//  MediaTableView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The right-hand table of the Books, Episodes and Photos browsers: one
//  row per book, episode or photo, sortable columns, and the "On …" (player) icon. The columns are
//  given by the caller (`MediaColumn`), so each media type keeps its own
//  columns on one shared table.
//
//  HOW IT FITS
//  Shown on the right of `AudiobookBrowserView`, `PodcastBrowserView` and
//  `PhotoBrowserView`. An `NSTableView` wrapped for SwiftUI, like
//  `TrackTableView` (see `AppKitTableSupport.swift` for why AppKit):
//  plain reused cells however long the list is. Columns can be dragged
//  into a new order and shown or hidden from the header's right-click
//  menu, as in the songs table (#233). Widths and order are saved by
//  AppKit under the caller's autosave name; the columns the user hid are
//  saved apart (`UserHiddenColumns`), because the app also hides some
//  itself (Author under one author). View › Reset Window Layout puts all
//  of it back (`TableLayoutReset`, #239).
//

import AppKit
import SwiftUI

/// One column of a `MediaTableView`.
struct MediaColumn<Item> {
    let id: String
    let title: String
    let width: CGFloat
    let minWidth: CGFloat
    var maxWidth: CGFloat? = nil
    /// Right-aligned header (numbers).
    var alignRight = false
    /// How the column sorts, or `nil` for a column that doesn't.
    var compare: ((Item, Item) -> ComparisonResult)? = nil
    /// Sorts by where each item stands with the player (the "On …"
    /// column), on the player first; `compare` is then unused.
    var sortsByPlacement = false
    /// Whether the header menu can hide it. The main column (Title, Name)
    /// and On Player (#243) always stay, as in the songs table.
    var canHide = true
    /// Hidden until shown from the header menu (Size in Books and
    /// Episodes), as the songs table's File column is.
    var hiddenByDefault = false
    /// Builds the cell for an item and its placement on the player.
    let cell: @MainActor (NSTableView, Item, TrackPlacement?) -> NSView
}

/// A sortable table of books, episodes or photos.
struct MediaTableView<Item: Identifiable & Equatable>: NSViewRepresentable where Item.ID == String {

    /// The items to show, in any order (the table sorts them).
    let items: [Item]

    /// The columns, in order.
    let columns: [MediaColumn<Item>]

    /// Columns the app hides just now (the Show column under one show,
    /// say), on top of those the user hid from the header menu.
    var hiddenColumns: Set<String> = []

    /// The sort to start with, by column ID.
    let initialSort: (column: String, ascending: Bool)

    /// AppKit's name for saving the column widths.
    let autosaveName: String

    /// Where each item stands with the player.
    let placement: (Item) -> TrackPlacement?

    /// The files "Show in Finder" reveals and "Copy Path" copies the paths
    /// of for an item; `nil` where items have no files (photos): then the
    /// menu has neither.
    var files: ((Item) -> [URL])? = { _ in [] }

    /// Called with the selected IDs whenever the selection changes.
    var onSelect: (Set<String>) -> Void = { _ in }

    /// Called by the right-click menu's "Show Info".
    var onShowInfo: () -> Void = {}

    /// Called by double-clicking a row.
    var onDoubleClick: () -> Void = {}

    func makeCoordinator() -> Coordinator { Coordinator(columns: columns) }

    func makeNSView(context: Context) -> NSScrollView {
        let tableView = NSTableView()
        tableView.style = .inset
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsMultipleSelection = true
        tableView.allowsColumnReordering = true
        tableView.allowsColumnResizing = true
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        tableView.rowHeight = 22

        for spec in columns {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(spec.id))
            column.title = spec.title
            column.width = spec.width
            column.minWidth = spec.minWidth
            if let maxWidth = spec.maxWidth { column.maxWidth = maxWidth }
            if spec.compare != nil || spec.sortsByPlacement {
                column.sortDescriptorPrototype = NSSortDescriptor(key: spec.id, ascending: true)
            }
            if spec.alignRight { column.headerCell.alignment = .right }
            if spec.id == PlayerWording.onPlayerColumnID { OnPlayerColumn.setTitle(spec.title, of: column) }
            tableView.addTableColumn(column)
        }
        tableView.sortDescriptors = [NSSortDescriptor(key: initialSort.column, ascending: initialSort.ascending)]
        tableView.autosaveName = autosaveName
        // Saves widths and order across launches (a column added since
        // comes back last). Hidden columns are set just below instead.
        tableView.autosaveTableColumns = true
        if TableLayoutReset.applyIfMissed(to: tableView, autosaveName: autosaveName,
                                          columns: Coordinator.defaultLayout(of: columns)) {
            UserHiddenColumns.clear(autosaveName)
        }
        context.coordinator.autosaveName = autosaveName

        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        context.coordinator.tableView = tableView
        context.coordinator.appHidden = hiddenColumns
        context.coordinator.applyHidden()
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
        context.coordinator.fitColumnsWhenNarrowed(in: scrollView)
        context.coordinator.resetColumnsWhenLayoutResets()
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.columns = columns
        coordinator.files = files
        coordinator.onSelect = onSelect
        coordinator.onShowInfo = onShowInfo
        coordinator.onDoubleClick = onDoubleClick
        coordinator.appHidden = hiddenColumns
        coordinator.applyHidden()
        // The "On Player" header's tooltip names the card compared with;
        // the cells' tips name it too, so redraw them when it changes.
        var titleChanged = false
        for spec in columns {
            guard let column = coordinator.tableView?.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier(spec.id))
            else { continue }
            if spec.id == PlayerWording.onPlayerColumnID {
                guard !OnPlayerColumn.shows(spec.title, in: column) else { continue }
                OnPlayerColumn.setTitle(spec.title, of: column)
            } else {
                guard column.title != spec.title else { continue }
                column.title = spec.title
            }
            titleChanged = true
        }
        if titleChanged {
            // The "On …" column is sized to its title, so the table can
            // get wider than the pane (#106).
            coordinator.fitColumns()
            coordinator.tableView?.reloadData()
        }
        coordinator.update(items: items, placements: items.map(placement))
    }

    // MARK: - Coordinator

    /// Data source, delegate and menu.
    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {

        weak var tableView: NSTableView?
        var columns: [MediaColumn<Item>]
        var files: ((Item) -> [URL])? = { _ in [] }
        var onSelect: (Set<String>) -> Void = { _ in }
        var onShowInfo: () -> Void = {}
        var onDoubleClick: () -> Void = {}

        /// The items as given, their marks, and the order shown (indexes
        /// into `items`, after sorting).
        private var items: [Item] = []
        private var itemIDs: [String] = []
        private var placements: [TrackPlacement?] = []
        private var order: [Int] = []

        /// `true` while applying an update from SwiftUI (see
        /// `TrackTableView.Coordinator.isUpdating`).
        private var isUpdating = false

        init(columns: [MediaColumn<Item>]) { self.columns = columns }

        /// The table's autosave name, for Reset Window Layout.
        var autosaveName = ""

        /// The columns as they first open: order and widths. Hidden columns
        /// are left to `applyHidden` (`hidden: nil`), since the app hides
        /// some itself (the Show column under one show).
        static func defaultLayout(of columns: [MediaColumn<Item>]) -> [TableLayoutReset.Column] {
            columns.map { TableLayoutReset.Column(id: $0.id, width: $0.width, hidden: nil) }
        }

        /// Columns the app hides just now (see `MediaTableView.hiddenColumns`).
        var appHidden: Set<String> = []

        /// Columns the user hid, or those hidden by default until the user
        /// changes anything (and again after Reset Window Layout).
        private var userHidden: Set<String> {
            UserHiddenColumns.load(autosaveName)
                ?? Set(columns.filter(\.hiddenByDefault).map(\.id))
        }

        /// Hides the columns the app or the user hid and shows the rest.
        /// A column shown again (Show under All Episodes) can push the
        /// last ones out of the pane, so the columns are then fitted.
        func applyHidden() {
            guard let tableView else { return }
            let userHidden = userHidden
            var shownChanged = false
            for column in tableView.tableColumns {
                let id = column.identifier.rawValue
                let canHide = columns.first { $0.id == id }?.canHide ?? true
                let hidden = appHidden.contains(id) || (canHide && userHidden.contains(id))
                if column.isHidden != hidden {
                    column.isHidden = hidden
                    shownChanged = true
                }
            }
            if shownChanged { fitColumns() }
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
            UserHiddenColumns.clear(autosaveName)
            applyHidden()
            TableLayoutReset.apply(to: tableView, autosaveName: autosaveName,
                                   columns: Self.defaultLayout(of: columns), fit: true)
        }

        /// Fits the columns whenever the pane changes size: when it first
        /// gets a width, and when it narrows (the info panel opening).
        /// Selector-based, so the observer goes away with the coordinator.
        func fitColumnsWhenNarrowed(in scrollView: NSScrollView) {
            let clip = scrollView.contentView
            clip.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(paneResized),
                                                   name: NSView.frameDidChangeNotification, object: clip)
        }

        private var overflowFlash = OverflowFlash()

        @objc private func paneResized(_ notification: Notification) {
            fitColumns()
            if let tableView { overflowFlash.check(tableView) }
        }

        /// Shrinks the shown columns to fit if they're wider than the pane
        /// (the defaults or saved widths in a narrow pane, the info panel
        /// opening, a column shown again), so the last column shows without
        /// scrolling sideways (#102, #110). Never widens them: otherwise the
        /// user's widths stand.
        func fitColumns() {
            if let tableView { TableColumnFit.shrinkToPane(tableView) }
        }

        /// Takes new items or marks. A different list reloads and clears
        /// the selection (and says so); the same items with new details
        /// re-sort and reload, keeping the selection; changed marks only
        /// redraw.
        func update(items newItems: [Item], placements newPlacements: [TrackPlacement?]) {
            guard let tableView else { return }
            isUpdating = true
            defer { isUpdating = false }
            let newIDs = newItems.map(\.id)
            if newIDs != itemIDs {
                let hadSelection = !tableView.selectedRowIndexes.isEmpty
                items = newItems
                itemIDs = newIDs
                placements = newPlacements
                sortRows()
                tableView.reloadData()
                tableView.deselectAll(nil)
                if !order.isEmpty { tableView.scrollRowToVisible(0) }
                // Reported after this update: changing SwiftUI state during
                // one isn't allowed.
                if hadSelection {
                    let onSelect = onSelect
                    DispatchQueue.main.async { onSelect([]) }
                }
            } else if newItems != items || newPlacements != placements {
                let itemsChanged = newItems != items
                items = newItems
                placements = newPlacements
                // Same IDs, new details (a book re-added with its title and
                // author, #146) or sorted by the "On …" column: the rows can
                // move, so sort again and reload (keeping the selection)
                // instead of redrawing in place.
                if itemsChanged || isSortedByPlacement {
                    let selected = selectedIDs()
                    sortRows()
                    tableView.reloadData()
                    let rows = IndexSet(order.indices.filter { selected.contains(items[order[$0]].id) })
                    tableView.selectRowIndexes(rows, byExtendingSelection: false)
                    return
                }
                tableView.reloadData(forRowIndexes: IndexSet(integersIn: 0..<order.count),
                                     columnIndexes: IndexSet(integersIn: 0..<tableView.numberOfColumns))
            }
        }

        /// Applies the table's sort to `order`.
        private func sortRows() {
            order = Array(items.indices)
            guard let descriptor = tableView?.sortDescriptors.first, let key = descriptor.key,
                  let column = columns.first(where: { $0.id == key }) else { return }
            let ascending = descriptor.ascending
            let items = items, placements = placements
            let compare: (Int, Int) -> ComparisonResult
            if column.sortsByPlacement {
                compare = { TrackPlacement.order(placements[$0], placements[$1]) }
            } else if let byItem = column.compare {
                compare = { byItem(items[$0], items[$1]) }
            } else {
                return
            }
            order.sort { i, j in
                let result = compare(i, j)
                if result == .orderedSame { return i < j }
                return (result == .orderedAscending) == ascending
            }
        }

        /// Whether the table is sorted by the "On …" column.
        private var isSortedByPlacement: Bool {
            guard let key = tableView?.sortDescriptors.first?.key else { return false }
            return columns.first { $0.id == key }?.sortsByPlacement == true
        }

        // MARK: Data source and delegate

        func numberOfRows(in tableView: NSTableView) -> Int { order.count }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard let id = tableColumn?.identifier.rawValue, order.indices.contains(row),
                  let column = columns.first(where: { $0.id == id }) else { return nil }
            let index = order[row]
            return column.cell(tableView, items[index], placements[index])
        }

        func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
            let selected = selectedIDs()
            sortRows()
            tableView.reloadData()
            // Keep the same items selected after re-sorting.
            let rows = IndexSet(order.indices.filter { selected.contains(items[order[$0]].id) })
            tableView.selectRowIndexes(rows, byExtendingSelection: false)
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            if !isUpdating { onSelect(selectedIDs()) }
        }

        private func selectedIDs() -> Set<String> { Set(selectedItems().map(\.id)) }

        private func selectedItems() -> [Item] {
            guard let tableView else { return [] }
            return tableView.selectedRowIndexes.compactMap { order.indices.contains($0) ? items[order[$0]] : nil }
        }

        /// Double-clicking a row opens or closes the Info panel. Double-
        /// clicks on the header or empty space report no row and are ignored.
        @objc func rowDoubleClicked() {
            guard let tableView, tableView.clickedRow >= 0 else { return }
            onDoubleClick()
        }

        // MARK: Menu

        func menuNeedsUpdate(_ menu: NSMenu) {
            guard let tableView else { return }
            menu.removeAllItems()
            if menu === tableView.headerView?.menu {
                buildHeaderMenu(menu, tableView: tableView)
                return
            }
            // Right-clicking an unselected row acts on that row.
            let clicked = tableView.clickedRow
            if clicked >= 0, !tableView.selectedRowIndexes.contains(clicked) {
                tableView.selectRowIndexes([clicked], byExtendingSelection: false)
            }
            let selected = selectedItems()
            let info = NSMenuItem(title: "Show Info", action: selected.isEmpty ? nil : #selector(showInfo),
                                  keyEquivalent: "")
            info.target = self
            menu.addItem(info)
            guard let files else { return }
            menu.addItem(.separator())
            let urls = selected.flatMap(files)
            let finder = NSMenuItem(title: "Show in Finder", action: urls.isEmpty ? nil : #selector(showInFinder(_:)),
                                    keyEquivalent: "")
            finder.target = self
            finder.representedObject = urls
            menu.addItem(finder)
            menu.addItem(CopyPathItem(urls))
        }

        /// Show or hide columns, in the order shown, as the songs table's
        /// header menu does. The main column always stays. A column the
        /// app hides just now (Show under one show) is dimmed with the
        /// user's choice ticked: changing it here would show nothing.
        private func buildHeaderMenu(_ menu: NSMenu, tableView: NSTableView) {
            let userHidden = userHidden
            for column in tableView.tableColumns {
                let id = column.identifier.rawValue
                guard columns.first(where: { $0.id == id })?.canHide == true else { continue }
                let item = NSMenuItem(title: column.title, action: nil, keyEquivalent: "")
                item.representedObject = id
                item.state = userHidden.contains(id) ? .off : .on
                if appHidden.contains(id) {
                    item.toolTip = "Hidden here, where every row shares it."
                } else {
                    item.action = #selector(toggleColumn(_:))
                    item.target = self
                }
                menu.addItem(item)
            }
        }

        @objc private func toggleColumn(_ item: NSMenuItem) {
            guard let id = item.representedObject as? String else { return }
            var userHidden = userHidden
            if userHidden.contains(id) { userHidden.remove(id) } else { userHidden.insert(id) }
            UserHiddenColumns.save(userHidden, for: autosaveName)
            applyHidden()
        }

        @objc private func showInfo() { onShowInfo() }

        @objc private func showInFinder(_ item: NSMenuItem) {
            guard let urls = item.representedObject as? [URL], !urls.isEmpty else { return }
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }
}

/// The columns the user hid from a `MediaTableView`'s header menu, saved
/// by the table's autosave name. Kept apart from AppKit's own saved
/// columns, which would also record the columns the app hides itself.
enum UserHiddenColumns {

    private static func key(_ autosaveName: String) -> String { "hiddenColumns \(autosaveName)" }

    /// `nil` until the user shows or hides a column, so the table's
    /// defaults apply.
    static func load(_ autosaveName: String) -> Set<String>? {
        UserDefaults.standard.stringArray(forKey: key(autosaveName)).map(Set.init)
    }

    static func save(_ ids: Set<String>, for autosaveName: String) {
        UserDefaults.standard.set(ids.sorted(), forKey: key(autosaveName))
    }

    static func clear(_ autosaveName: String) {
        UserDefaults.standard.removeObject(forKey: key(autosaveName))
    }
}

/// Compares two values with `<`, for a `MediaColumn`'s number and date
/// sorting.
func valueOrder<Value: Comparable>(_ a: Value, _ b: Value) -> ComparisonResult {
    a < b ? .orderedAscending : a > b ? .orderedDescending : .orderedSame
}
