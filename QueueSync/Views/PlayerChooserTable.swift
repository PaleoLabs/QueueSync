//
//  PlayerChooserTable.swift
//  QueueSync › Views
//
//  PURPOSE
//  The player chooser sheet's list (#151): one row per player, under a
//  shaded bar for each group (each maker, Custom Players, Other). The bars
//  stay at the top while their group scrolls, as in the old iTunes and Mail
//  lists, and the rows are compact so many players fit. The list's parts,
//  Recognized Now, Your Players and the catalog ("Add a New Player"), get
//  a large heading instead, unshaded, in the normal text colour, with space
//  above it (#199); it can't be selected and scrolls away like a player row.
//
//  HOW IT FITS
//  `PlayerChooserSheet` gives it `PlayerCatalog.chooserSections`. An
//  `NSTableView` wrapped for SwiftUI, like the browsers' `GroupTableView`
//  (see `AppKitTableSupport.swift`): SwiftUI's `List` can't shade or pin
//  its section headers and spaces them far apart. Double-click a player
//  to choose it.
//
//  The selected row is always drawn blue (`SelectedRowView`): the search
//  field keeps the keyboard focus, and AppKit would otherwise draw the
//  selection grey, as if inactive, though Return chooses it.
//

import AppKit
import SwiftUI

/// The chooser's sectioned list, with single selection.
struct PlayerChooserTable: NSViewRepresentable {

    let sections: [PlayerChooserSection]
    @Binding var selection: PlayerID?
    /// A double-clicked player.
    let onChoose: (PlayerID) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection, onChoose: onChoose) }

    func makeNSView(context: Context) -> NSScrollView {
        let tableView = NSTableView()
        tableView.style = .plain
        tableView.headerView = nil
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = true
        tableView.floatsGroupRows = true
        tableView.intercellSpacing = NSSize(width: 0, height: 0)
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("player"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        tableView.target = context.coordinator
        tableView.doubleAction = #selector(Coordinator.doubleClicked(_:))
        context.coordinator.tableView = tableView

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.selection = $selection
        context.coordinator.onChoose = onChoose
        context.coordinator.update(sections: sections, selection: selection)
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {

        weak var tableView: NSTableView?
        var selection: Binding<PlayerID?>
        var onChoose: (PlayerID) -> Void

        /// A table row: a part's large heading (Recognized Now, Your
        /// Players, Add a New Player: #199), a group's grey bar, or a player.
        enum Entry: Equatable {
            case partHeading(String)
            case heading(String)
            case player(PlayerID, name: String, symbol: String)

            var playerID: PlayerID? {
                if case .player(let id, _, _) = self { id } else { nil }
            }
        }

        private var rows: [Entry] = []
        /// `true` while applying an update from SwiftUI, so selecting a row
        /// doesn't write back.
        private var isUpdating = false
        /// Scroll to the selection only the first time, not after every search.
        private var hasScrolled = false

        init(selection: Binding<PlayerID?>, onChoose: @escaping (PlayerID) -> Void) {
            self.selection = selection
            self.onChoose = onChoose
        }

        func update(sections: [PlayerChooserSection], selection selected: PlayerID?) {
            guard let tableView else { return }
            isUpdating = true
            defer { isUpdating = false }
            let newRows = sections.flatMap { section -> [Entry] in
                var entries: [Entry] = []
                if section.startsCatalog { entries.append(.partHeading(PlayerChooserSection.catalogHeading)) }
                entries.append(section.isPart ? .partHeading(section.title) : .heading(section.title))
                return entries + section.players.map {
                    .player($0.id, name: $0.identity.fullName, symbol: $0.identity.symbolName)
                }
            }
            if newRows != rows {
                rows = newRows
                tableView.reloadData()
            }
            let wanted = selected.flatMap { id in rows.firstIndex { $0.playerID == id } }
            if tableView.selectedRow != (wanted ?? -1) {
                if let wanted {
                    tableView.selectRowIndexes([wanted], byExtendingSelection: false)
                } else {
                    tableView.deselectAll(nil)
                }
            }
            if let wanted, !hasScrolled {
                hasScrolled = true
                tableView.scrollRowToVisible(wanted)
            }
        }

        func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

        func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
            guard rows.indices.contains(row) else { return 24 }
            switch rows[row] {
            // Space above a part's heading, less at the very top.
            case .partHeading: return row == 0 ? 30 : 40
            case .heading: return 20
            case .player: return 24
            }
        }

        /// Grey bars only: they stay at the top while their group scrolls.
        /// A part's heading scrolls away like a player row.
        func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool {
            guard rows.indices.contains(row), case .heading = rows[row] else { return false }
            return true
        }

        func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
            rows.indices.contains(row) && rows[row].playerID != nil
        }

        func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
            guard rows.indices.contains(row) else { return nil }
            if case .partHeading = rows[row] {
                let identifier = NSUserInterfaceItemIdentifier("partHeading")
                return tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTableRowView ?? {
                    let view = NSTableRowView()
                    view.identifier = identifier
                    return view
                }()
            }
            guard rows[row].playerID == nil else {
                let identifier = NSUserInterfaceItemIdentifier("selectedRow")
                return tableView.makeView(withIdentifier: identifier, owner: nil) as? SelectedRowView ?? {
                    let view = SelectedRowView()
                    view.identifier = identifier
                    return view
                }()
            }
            let identifier = NSUserInterfaceItemIdentifier("shadedHeading")
            return tableView.makeView(withIdentifier: identifier, owner: nil) as? ShadedHeadingRowView ?? {
                let view = ShadedHeadingRowView()
                view.identifier = identifier
                return view
            }()
        }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard rows.indices.contains(row) else { return nil }
            switch rows[row] {
            case .partHeading(let title):
                return Self.cell(tableView, id: "part", text: title, symbol: nil)
            case .heading(let title):
                return Self.cell(tableView, id: "heading", text: title, symbol: nil)
            case .player(_, let name, let symbol):
                return Self.cell(tableView, id: "player", text: name, symbol: symbol)
            }
        }

        /// A part's heading (bold, at the bottom of its taller row, so the
        /// space is above it), a group's heading (small, bold, grey) or
        /// a player row (icon and name), inset from the edge so the text
        /// lines up under the search field.
        private static func cell(_ tableView: NSTableView, id: String, text: String, symbol: String?) -> NSView {
            let identifier = NSUserInterfaceItemIdentifier("chooser." + id)
            let cell = tableView.makeView(withIdentifier: identifier, owner: nil) as? ChooserCell ?? {
                let cell = ChooserCell()
                cell.identifier = identifier
                let field = NSTextField(labelWithString: "")
                field.lineBreakMode = .byTruncatingTail
                field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
                var views: [NSView] = [field]
                if id == "part" {
                    field.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
                    field.textColor = .labelColor
                } else if id == "heading" {
                    field.font = .boldSystemFont(ofSize: NSFont.smallSystemFontSize)
                    field.textColor = .secondaryLabelColor
                } else {
                    let icon = NSImageView()
                    icon.symbolConfiguration = .init(pointSize: NSFont.systemFontSize, weight: .regular)
                    icon.contentTintColor = .controlAccentColor
                    icon.translatesAutoresizingMaskIntoConstraints = false
                    icon.widthAnchor.constraint(equalToConstant: 18).isActive = true
                    cell.imageView = icon
                    views.insert(icon, at: 0)
                }
                let stack = NSStackView(views: views)
                stack.spacing = 6
                stack.translatesAutoresizingMaskIntoConstraints = false
                cell.addSubview(stack)
                cell.textField = field
                NSLayoutConstraint.activate([
                    stack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 14),
                    stack.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor, constant: -14),
                    id == "part" ? stack.bottomAnchor.constraint(equalTo: cell.bottomAnchor, constant: -6)
                        : stack.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                ])
                return cell
            }()
            cell.textField?.stringValue = text
            cell.imageView?.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
            return cell
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard !isUpdating, let tableView else { return }
            let row = tableView.selectedRow
            let id = rows.indices.contains(row) ? rows[row].playerID : nil
            if selection.wrappedValue != id { selection.wrappedValue = id }
        }

        @objc func doubleClicked(_ sender: NSTableView) {
            let row = sender.clickedRow
            guard rows.indices.contains(row), let id = rows[row].playerID else { return }
            onChoose(id)
        }
    }
}

/// A player row whose selection is drawn blue even while the search field
/// has the keyboard focus.
private final class SelectedRowView: NSTableRowView {
    override var isEmphasized: Bool {
        get { true }
        set {}
    }
}

/// A row's cell: the icon turns white on the blue selection, like the text.
private final class ChooserCell: NSTableCellView {
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet {
            imageView?.contentTintColor = backgroundStyle == .emphasized ? .alternateSelectedControlTextColor : .controlAccentColor
        }
    }
}

/// A section's bar: a light grey band with hairlines above and below,
/// opaque so rows scrolling under a pinned bar don't show through.
private final class ShadedHeadingRowView: NSTableRowView {

    override func drawBackground(in dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        NSColor.quaternarySystemFill.setFill()
        bounds.fill()
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 1 / max(1, window?.backingScaleFactor ?? 2)).fill()
        NSRect(x: 0, y: bounds.maxY - 1 / max(1, window?.backingScaleFactor ?? 2),
               width: bounds.width, height: 1 / max(1, window?.backingScaleFactor ?? 2)).fill()
    }
}
