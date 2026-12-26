//
//  AppKitTableSupport.swift
//  QueueSync › Views
//
//  PURPOSE
//  Shared pieces for the library browser's two AppKit tables (the group
//  list and the song table): plain text and icon cells, and the icons
//  for where songs and groups stand with the player.
//
//  WHY APPKIT
//  SwiftUI's `Table` hosts a SwiftUI view in every cell. Scrolling long
//  lists built thousands of them, and removing them from the window took
//  seconds (each unhooks observers from a shared list), which hung the
//  app. `NSTableView` with plain AppKit cells reuses a screenful of cells
//  however long the list is.
//

import AppKit

/// An icon for a table cell: symbol, colour and tooltip.
struct TableIcon: Equatable {
    let symbol: String
    let color: NSColor
    let help: String

    /// The image, tinted by the image view that shows it.
    var image: NSImage? {
        NSImage(systemSymbolName: symbol, accessibilityDescription: help)
    }
}

extension TableIcon {

    private static let asOf = " (from QueueSync's record of the card when it was last connected)"

    /// A song's "On …" icon: on the player (green check), next sync
    /// (grey arrow), not chosen (none: the cell shows a dash), or can't be
    /// synced (orange, with the reason). `player` is the player's short
    /// name, or "player". `cantPlay` is set for a chosen song in a format
    /// the player can't play; `tooBig` for one over what the connected card's
    /// format can hold (#278); `isUnchecked` for one left out because it's
    /// unchecked in Music (#89: an empty grey box, unless a copy is still on
    /// the card).
    static func song(_ track: Track, placement: TrackPlacement?, player: String, cantPlay: CantPlay? = nil,
                     tooBig: FileSizeLimit? = nil,
                     isUnchecked: Bool = false) -> TableIcon? {
        if isUnchecked {
            guard placement == .onPlayer else {
                return TableIcon(symbol: "square", color: .secondaryLabelColor,
                                 help: "Unchecked in Music, so it isn't synced to your \(player).")
            }
            return TableIcon(symbol: "checkmark.circle.fill", color: .systemGreen,
                             help: "On your \(player), but unchecked in Music. The next sync offers to remove it.")
        }
        if !track.isCopyable {
            return TableIcon(symbol: track.availability.symbolName, color: .systemOrange,
                             help: "Can't be synced: \(track.unavailableReason.midSentence). Select it and open Song Info for more.")
        }
        if let tooBig { return .tooBig(tooBig) }
        if let cantPlay {
            let onCard = placement == .onPlayer ? " The copy on the card is removed at the next sync." : ""
            return TableIcon(symbol: CantPlay.symbolName, color: .systemOrange, help: "\(cantPlay.reason).\(onCard)")
        }
        switch placement {
        case .onPlayer, .nextSync:
            return item(placement, cantSync: nil, player: player)
        case .notChosen, .cantSync, nil:
            return nil
        }
    }

    /// The icon of a song, book or episode too big for the card's format.
    static func tooBig(_ limit: FileSizeLimit) -> TableIcon {
        TableIcon(symbol: FileSizeLimit.symbolName, color: .systemOrange, help: limit.reason + ".")
    }

    /// The mark beside a song converted on its way to the player (#14,
    /// #118), e.g. "Converted to AAC 256 kbps" or "Resampled".
    static func converted(_ target: ConversionTarget?, track: Track) -> TableIcon? {
        target.map {
            TableIcon(symbol: ConversionTarget.symbolName, color: .secondaryLabelColor,
                      help: $0.label(for: track))
        }
    }

    /// A book's or episode's "On …" icon, as for songs: on the player
    /// (green check), next sync (grey arrow), not chosen (none: the cell
    /// shows a dash), or `cantSync` (orange, with the reason) when it
    /// can't sync.
    static func item(_ placement: TrackPlacement?, cantSync: TableIcon?, player: String) -> TableIcon? {
        switch placement {
        case .onPlayer:
            return TableIcon(symbol: "checkmark.circle.fill", color: .systemGreen,
                             help: "On your \(player), as of QueueSync's record of the card.")
        case .nextSync:
            return TableIcon(symbol: "arrow.down.circle", color: .secondaryLabelColor,
                             help: "Chosen for your \(player) but not copied yet. It goes over at the next sync.")
        case .cantSync:
            return cantSync
        case .notChosen, nil:
            return nil
        }
    }

    /// Where a group stands with the player: all on it (green check),
    /// partly (teal half circle), coming at the next sync (grey arrow), or
    /// none when not chosen. Each state has its own shape and color;
    /// orange is only for songs that can't be synced. `songsOnlyNote` is set
    /// for a playlist on a player that gets no playlists (#355,
    /// `PlayerWording.songsNotPlaylistNote`).
    static func groupOnPlayer(_ marks: GroupMarks, player: String, songsOnlyNote: String? = nil) -> TableIcon? {
        func tip(_ text: String, isAllOnPlayer: Bool = false) -> String {
            PlayerWording.playlistTip(text, isAllOnPlayer: isAllOnPlayer, player: player, songsOnlyNote: songsOnlyNote)
        }
        if marks.syncable == 0 && marks.onPlayer == 0 { return nil }
        if marks.onPlayer >= marks.syncable {
            return TableIcon(symbol: "checkmark.circle.fill", color: .systemGreen,
                             help: tip("On your \(player)" + asOf + ".", isAllOnPlayer: true))
        }
        if marks.onPlayer > 0 {
            let next = marks.nextSync > 0 ? "; \(marks.nextSync) more at the next sync" : ""
            return TableIcon(symbol: "circle.lefthalf.filled", color: .systemTeal,
                             help: tip("\(marks.onPlayer) of \(marks.syncable) on your \(player)\(next)" + asOf + "."))
        }
        if marks.nextSync > 0 {
            return TableIcon(symbol: "arrow.down.circle.fill", color: .secondaryLabelColor,
                             help: tip("\(marks.nextSync) chosen for your \(player) but not copied yet. They go over at the next sync."))
        }
        return nil
    }
}

/// The browsers' On Player column: a headphones icon as its header, so
/// the one-icon column stays narrow (#243) and is the same width
/// whatever the player is called (#231). The header's tooltip names the
/// player compared with ("On Sam's iPod", #81), as do the toolbar's
/// player button, the cells' tips and the info panels. The column is
/// always shown: it's what the browsers are for.
@MainActor
enum OnPlayerColumn {

    /// The column's name where words are needed: VoiceOver, docs.
    static let title = PlayerWording.onPlayerTitle(name: nil)

    /// The header's icon (chosen over the player's own icon and drive
    /// icons from a throwaway app's screenshots, #243).
    static let symbol = "headphones"

    /// Room beside a header's title for the sort arrow, so the title
    /// isn't cut to "On Pla…" when sorted by it. 12 was too little:
    /// drawn in a throwaway app, "On Player" fitted at its width plus 20.
    static let sortArrowRoom: CGFloat = 20

    /// The narrowest the column gets. Drawn in a throwaway app (#243):
    /// narrower, the sort arrow beside the icon doesn't show.
    static let minimumWidth: CGFloat = 40

    /// `true` if the column already shows the icon with `playerTitle`
    /// (as `PlayerWording.onPlayerTitle(name:)` gives it) as its tooltip.
    static func shows(_ playerTitle: String, in column: NSTableColumn) -> Bool {
        column.headerToolTip == playerTitle && column.headerCell.attributedStringValue.containsAttachments
    }

    /// The headphones icon as a header title, at the header's font size.
    /// An attachment, because a header cell's `image` isn't drawn
    /// (throwaway app, #243).
    private static func iconTitle(for cell: NSTableHeaderCell) -> NSAttributedString {
        let font = cell.font ?? .systemFont(ofSize: NSFont.smallSystemFontSize)
        let attachment = NSTextAttachment()
        attachment.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?
            .withSymbolConfiguration(.init(pointSize: font.pointSize, weight: .regular))
        let string = NSMutableAttributedString(attachment: attachment)
        string.addAttributes([.font: font, .foregroundColor: NSColor.headerTextColor],
                             range: NSRange(location: 0, length: string.length))
        return string
    }

    /// Gives the column its icon header, with `playerTitle` as its
    /// tooltip, and sizes it to fit, with room for a sort arrow.
    static func setTitle(_ playerTitle: String, of column: NSTableColumn) {
        column.title = title
        column.headerCell.attributedStringValue = iconTitle(for: column.headerCell)
        column.headerCell.setAccessibilityLabel(title)
        column.headerToolTip = playerTitle
        column.isHidden = false
        let fit = max(minimumWidth, ceil(column.headerCell.cellSize.width) + sortArrowRoom)
        // Max first, so the new min is never above the old max.
        column.maxWidth = max(column.maxWidth, fit)
        column.minWidth = fit
        column.maxWidth = fit
        column.width = fit
    }
}

/// Builds and fills reusable table cells.
@MainActor
enum TableCells {

    /// A one-line text cell, reused by identifier.
    static func text(_ tableView: NSTableView, id: String, _ string: String, secondary: Bool = false,
                     monospacedDigits: Bool = false, alignment: NSTextAlignment = .natural,
                     truncation: NSLineBreakMode = .byTruncatingTail, toolTip: String? = nil) -> NSView {
        let identifier = NSUserInterfaceItemIdentifier("text." + id)
        let cell = tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTableCellView ?? {
            let cell = NSTableCellView()
            cell.identifier = identifier
            let field = NSTextField(labelWithString: "")
            field.translatesAutoresizingMaskIntoConstraints = false
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            cell.addSubview(field)
            cell.textField = field
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
                field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
            return cell
        }()
        let field = cell.textField!
        field.stringValue = string
        field.textColor = secondary ? .secondaryLabelColor : .labelColor
        let size = NSFont.systemFontSize
        field.font = monospacedDigits ? .monospacedDigitSystemFont(ofSize: size, weight: .regular) : .systemFont(ofSize: size)
        field.alignment = alignment
        field.lineBreakMode = truncation
        cell.toolTip = toolTip
        return cell
    }

    /// A one-line text cell with an optional grey icon after the text (a
    /// photo's favourite heart), reused by identifier.
    static func text(_ tableView: NSTableView, id: String, _ string: String, trailing symbol: String?,
                     trailingHelp: String?, toolTip: String? = nil) -> NSView {
        let identifier = NSUserInterfaceItemIdentifier("textIcon." + id)
        let cell = tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTableCellView ?? {
            let cell = NSTableCellView()
            cell.identifier = identifier
            let field = NSTextField(labelWithString: "")
            field.lineBreakMode = .byTruncatingTail
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let icon = NSImageView()
            icon.symbolConfiguration = .init(pointSize: NSFont.systemFontSize, weight: .regular)
            icon.contentTintColor = .secondaryLabelColor
            icon.setContentHuggingPriority(.required, for: .horizontal)
            let stack = NSStackView(views: [field, icon])
            stack.spacing = 4
            stack.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(stack)
            cell.textField = field
            cell.imageView = icon
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                stack.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor, constant: -2),
                stack.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
            return cell
        }()
        cell.textField?.stringValue = string
        cell.imageView?.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: trailingHelp) }
        cell.imageView?.toolTip = trailingHelp
        cell.imageView?.isHidden = symbol == nil
        cell.toolTip = toolTip
        return cell
    }

    /// A section heading row ("My Albums") in a group list: small, bold
    /// and grey, like a source list's headings.
    static func heading(_ tableView: NSTableView, _ title: String) -> NSView {
        let identifier = NSUserInterfaceItemIdentifier("heading")
        let cell = tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTableCellView ?? {
            let cell = NSTableCellView()
            cell.identifier = identifier
            let field = NSTextField(labelWithString: "")
            field.font = .boldSystemFont(ofSize: NSFont.smallSystemFontSize)
            field.textColor = .secondaryLabelColor
            field.lineBreakMode = .byTruncatingTail
            field.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(field)
            cell.textField = field
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
                field.bottomAnchor.constraint(equalTo: cell.bottomAnchor, constant: -3),
            ])
            return cell
        }()
        cell.textField?.stringValue = title
        return cell
    }

    /// A two-line cell (title, and a smaller grey subtitle when there is one).
    ///
    /// - Parameter symbol: With `iconSlot`, an SF Symbol before the text
    ///   for the row's kind (smart playlist, folder, Hidden album). The slot
    ///   keeps its width when `nil`, so titles line up down the list. Lists
    ///   whose rows are all one kind (artists, authors) pass no slot.
    /// - Parameter symbolHelp: The kind in words, shown when hovering over
    ///   the symbol ("Smart Playlist").
    static func twoLine(_ tableView: NSTableView, title: String, subtitle: String?,
                        iconSlot: Bool = false, symbol: String? = nil, symbolHelp: String? = nil) -> NSView {
        let identifier = NSUserInterfaceItemIdentifier(iconSlot ? "twoLine.icon" : "twoLine")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = identifier
            let titleField = NSTextField(labelWithString: "")
            titleField.lineBreakMode = .byTruncatingTail
            let subtitleField = NSTextField(labelWithString: "")
            subtitleField.lineBreakMode = .byTruncatingTail
            subtitleField.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            subtitleField.textColor = .secondaryLabelColor
            for field in [titleField, subtitleField] {
                field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            }
            let text = NSStackView(views: [titleField, subtitleField])
            text.orientation = .vertical
            text.alignment = .leading
            text.spacing = 1
            var views: [NSView] = [text]
            if iconSlot {
                let icon = NSImageView()
                icon.symbolConfiguration = .init(pointSize: NSFont.systemFontSize, weight: .regular)
                icon.contentTintColor = .secondaryLabelColor
                icon.translatesAutoresizingMaskIntoConstraints = false
                icon.widthAnchor.constraint(equalToConstant: 16).isActive = true
                cell.imageView = icon
                views.insert(icon, at: 0)
            }
            let stack = NSStackView(views: views)
            stack.spacing = 6
            stack.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(stack)
            cell.textField = titleField
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                stack.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
                stack.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        cell.textField?.stringValue = title
        let subtitleField = (cell.textField?.superview as? NSStackView)?.arrangedSubviews.last as? NSTextField
        subtitleField?.stringValue = subtitle ?? ""
        subtitleField?.isHidden = subtitle == nil
        cell.imageView?.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: symbolHelp) }
        cell.imageView?.toolTip = symbolHelp
        cell.toolTip = title
        return cell
    }

    /// A cell with up to two icons side by side, each in a fixed 16-point
    /// slot so icons line up down the column, at its left edge under the
    /// left-aligned header; the second is the songs' converted icon.
    /// `nil` leaves a slot empty; `placeholder` shows a grey dash when both
    /// are empty. `placeholderHelp` is the dash's tooltip.
    static func icons(_ tableView: NSTableView, id: String, _ icons: [TableIcon?], placeholder: Bool = false,
                      placeholderHelp: String = "") -> NSView {
        let identifier = NSUserInterfaceItemIdentifier("icons." + id)
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = identifier
            // Image views first, then the dash, in `subviews` order.
            var previous: NSView?
            for _ in icons.indices {
                let view = NSImageView()
                view.symbolConfiguration = .init(pointSize: NSFont.systemFontSize, weight: .regular)
                view.translatesAutoresizingMaskIntoConstraints = false
                cell.addSubview(view)
                NSLayoutConstraint.activate([
                    view.widthAnchor.constraint(equalToConstant: 16),
                    view.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                    previous.map { view.leadingAnchor.constraint(equalTo: $0.trailingAnchor, constant: 4) }
                        ?? view.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                ])
                previous = view
            }
            let dash = NSTextField(labelWithString: "—")
            dash.textColor = .tertiaryLabelColor
            dash.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(dash)
            NSLayoutConstraint.activate([
                dash.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                dash.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        let imageViews = cell.subviews.compactMap { $0 as? NSImageView }
        let dash = cell.subviews.last { $0 is NSTextField }
        var tips: [String] = []
        for (view, icon) in zip(imageViews, icons) {
            view.image = icon?.image
            view.contentTintColor = icon?.color
            view.toolTip = icon?.help
            if let help = icon?.help { tips.append(help) }
        }
        let showDash = placeholder && icons.allSatisfy { $0 == nil }
        dash?.isHidden = !showDash
        imageViews.forEach { $0.isHidden = showDash }
        cell.toolTip = tips.isEmpty ? (showDash ? placeholderHelp : nil) : tips.joined(separator: "\n")
        return cell
    }
}

/// Puts a browser table's columns back as they first open, for View ›
/// Reset Window Layout (#239). AppKit saves each table's widths, order
/// and hidden columns under its autosave name; this replaces them with
/// the defaults, and AppKit saves those in turn.
///
/// A table on screen resets at once (`didReset`). One that isn't (another
/// browser's) resets when it next opens: each reset raises a count, and a
/// table whose own count is behind it resets as it's made. So nothing here
/// depends on how AppKit stores its columns.
@MainActor
enum TableLayoutReset {

    /// One column as it first opens. `hidden` is `nil` for a column the
    /// app shows and hides itself (the Show column), so it's left alone.
    struct Column {
        let id: String
        let width: CGFloat
        var hidden: Bool? = false
    }

    /// Posted once the window has its reset size, so `sizeToFit` sees the
    /// pane's new width.
    static let didReset = Notification.Name("QueueSyncTableLayoutReset")

    private static let countKey = "tableLayoutResetCount"
    private static func tableKey(_ autosaveName: String) -> String { "tableLayoutReset \(autosaveName)" }

    /// Resets every table: those on screen now, the rest when they open.
    static func resetAll() {
        let defaults = UserDefaults.standard
        defaults.set(defaults.integer(forKey: countKey) + 1, forKey: countKey)
        NotificationCenter.default.post(name: didReset, object: nil)
    }

    /// Call as a table is made, after setting its autosave name (which
    /// loads the saved columns): puts back the defaults if a reset came
    /// while it was closed. Not fitted: the table's first layout widens
    /// the columns into the pane, as on a first launch. Returns `true` if
    /// it reset the table, so a table can reset what it saves itself
    /// (`UserHiddenColumns`).
    @discardableResult
    static func applyIfMissed(to tableView: NSTableView, autosaveName: String, columns: [Column]) -> Bool {
        let count = UserDefaults.standard.integer(forKey: countKey)
        guard UserDefaults.standard.integer(forKey: tableKey(autosaveName)) < count else { return false }
        apply(to: tableView, autosaveName: autosaveName, columns: columns, fit: false)
        return true
    }

    /// Puts back the default order, widths and hidden columns. `fit`
    /// spreads the columns across the pane as a first launch does (in a
    /// throwaway test app, default widths then `sizeToFit` matched a
    /// first launch's widths exactly).
    static func apply(to tableView: NSTableView, autosaveName: String, columns: [Column], fit: Bool) {
        for (index, spec) in columns.enumerated() {
            let current = tableView.column(withIdentifier: NSUserInterfaceItemIdentifier(spec.id))
            guard current >= 0 else { continue }
            if current != index { tableView.moveColumn(current, toColumn: index) }
            let column = tableView.tableColumns[index]
            if let hidden = spec.hidden { column.isHidden = hidden }
            column.width = spec.width
        }
        if fit { tableView.sizeToFit() }
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: countKey), forKey: tableKey(autosaveName))
    }
}

/// Keeps a browser table's columns within its pane.
@MainActor
enum TableColumnFit {

    /// Shrinks the shown columns to fit if they're wider than the pane, so
    /// the last column shows without scrolling sideways (#102, #110) and
    /// an inset table keeps its rounded rows: wider than its pane, it
    /// draws them square, edge to edge (#106). Never widens them, so the
    /// user's widths otherwise stand.
    static func shrinkToPane(_ tableView: NSTableView) {
        guard let width = tableView.enclosingScrollView?.contentView.bounds.width, width > 0 else { return }
        let shown = tableView.tableColumns.filter { !$0.isHidden }
        let total = shown.reduce(0) { $0 + $1.width + tableView.intercellSpacing.width }
        if total > width { tableView.sizeToFit() }
    }
}

/// Briefly shows a browser table's scroll bars when the table becomes
/// wider than its pane, such as when an info panel opens: it then scrolls
/// sideways (#231), and with scroll bars shown only when scrolling,
/// nothing else says there's more to the right. Once per overflow: again
/// only after the table has fitted its pane.
@MainActor
struct OverflowFlash {
    private var overflowing = false

    /// Call after the pane changes size and the columns are refitted.
    mutating func check(_ tableView: NSTableView) {
        guard let scrollView = tableView.enclosingScrollView else { return }
        let pane = scrollView.contentView.bounds.width
        guard pane > 0 else { return }
        let now = tableView.frame.width > pane + 0.5
        // After this layout pass, so the scroll bar knows its new size.
        if now && !overflowing { DispatchQueue.main.async { scrollView.flashScrollers() } }
        overflowing = now
    }
}

/// "Copy Path" in the browsers' right-click menus, one path a line for
/// several files; dimmed with none.
final class CopyPathItem: NSMenuItem {

    private let paths: [String]

    init(_ files: [URL]) {
        paths = files.map(\.path)
        super.init(title: files.count > 1 ? "Copy Paths" : "Copy Path",
                   action: files.isEmpty ? nil : #selector(copyPaths), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("Not made from a nib") }

    @objc private func copyPaths() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(paths.joined(separator: "\n"), forType: .string)
    }
}
