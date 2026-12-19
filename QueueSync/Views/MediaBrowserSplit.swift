//
//  MediaBrowserSplit.swift
//  QueueSync › Views
//
//  PURPOSE
//  The two panes of every sidebar browser: the group list on the left, the
//  table on the right (`TrackTableView` in Music, `MediaTableView` in Books,
//  Episodes and Photos), and a divider between them. One split for all
//  four, so they can't drift apart (#231):
//  - the list opens at 300, drags like a divider up to 560, and is
//    remembered, one width for all four browsers so switching doesn't move
//    it;
//  - it never gets narrower than its own columns at their minimums, as the
//    list reports them, so it's never cut off (#230);
//  - it doesn't give way when an info panel opens: the table narrows, and
//    when it's narrower than its columns it draws square rows and scrolls
//    sideways, as in Apple Music. The window never grows.
//
//  HOW IT FITS
//  Used by `LibraryCategoryView`, `AudiobookBrowserView`,
//  `PodcastBrowserView` and `PhotoBrowserView`. `HSplitView` isn't used: it
//  halves the space when it first appears and ignores the ideal width.
//

import AppKit
import SwiftUI

/// What `MediaBrowserSplit` saves, outside the generic view so View ›
/// Reset Window Layout can name it.
enum MediaBrowserLayout {
    /// The list's dragged width, shared by every browser.
    static let listWidthKey = "browserListWidth"
}

/// A list beside a table, the split every sidebar browser uses.
struct MediaBrowserSplit<ListPane: View, TablePane: View>: View {

    /// Width of the list, as chosen by dragging: one width for every
    /// browser, so switching browsers doesn't move the list (#231).
    /// View › Reset Window Layout removes it, back to `usualListWidth` (#239).
    @AppStorage(MediaBrowserLayout.listWidthKey) private var listWidth: Double = Self.usualListWidth
    @State private var dragStartWidth: Double?
    /// The list's width on screen: less than `listWidth` when the window
    /// has no room for that.
    @State private var shownListWidth: Double = Self.usualListWidth

    /// The narrowest the list can be before it's wider than its pane, as
    /// the list reports it: its columns at their minimums.
    @State private var listNeedWidth: Double?
    /// Builds the list pane; give the function to the list's
    /// `onNarrowestWidth`.
    private let list: (@escaping (CGFloat) -> Void) -> ListPane
    private let table: TablePane

    /// The list's width until it's dragged, the same in every browser
    /// (#231). At the window's minimum with an info panel open, it leaves
    /// the Music, Books and Photos tables their columns; the Episodes
    /// table scrolls sideways.
    private static var usualListWidth: Double { 300 }
    /// The widest the list can be dragged.
    private static var widestListWidth: Double { 560 }

    // How narrow the panes get when space is short. The list's narrowest
    // is its columns' (reported), never more than `narrowestListCap`; with
    // the widest sidebar and info panel (320 + 300) that, the divider and
    // the table's narrowest still fit the main window's minimum
    // (`QueueSyncApp.mainWindowMinSize`, 1280); if not, the window's
    // content doesn't fit and is clipped. Change these widths together.
    private static var narrowestListBeforeReport: Double { 180 }
    private static var narrowestListCap: Double { 400 }
    private static var narrowestTableWidth: Double { 220 }

    /// - Parameters:
    ///   - list: Builds the list pane; give the function to the list's
    ///     `onNarrowestWidth`.
    ///   - table: The table pane.
    init(@ViewBuilder list: @escaping (@escaping (CGFloat) -> Void) -> ListPane,
         @ViewBuilder table: () -> TablePane) {
        self.list = list
        self.table = table()
    }

    /// The narrowest the list gets: its columns at their minimums, so it's
    /// never cut off (#230).
    private var narrowestListWidth: Double {
        min(listNeedWidth ?? Self.narrowestListBeforeReport, Self.narrowestListCap)
    }

    /// The widths the list can be dragged to.
    private var listWidthRange: ClosedRange<Double> {
        narrowestListWidth...max(narrowestListWidth, Self.widestListWidth)
    }

    /// The list's width: the chosen width, within its range. It doesn't
    /// give way when an info panel opens (#234): the table on the right
    /// narrows instead, and scrolls sideways when it's narrower than its
    /// columns, as in Apple Music. The table keeps a small SwiftUI minimum
    /// (`narrowestTableWidth`), never one it can't have: a minimum as wide
    /// as its columns made SwiftUI widen the window when an info panel
    /// opened (#229). With a list dragged very wide in a small window, the
    /// list's priority still leaves the table that minimum.
    private var shownListMaxWidth: Double {
        listWidth.clamped(to: listWidthRange)
    }

    var body: some View {
        HStack(spacing: 0) {
            // The chosen width; the priority gives the list its width
            // first, leaving the table at least its minimum.
            list { listNeedWidth = Double($0) }
                .frame(minWidth: narrowestListWidth, maxWidth: shownListMaxWidth, maxHeight: .infinity)
                .layoutPriority(1)
                .onGeometryChange(for: Double.self) { $0.size.width } action: { shownListWidth = $0 }

            splitDivider

            // Both panes fill the height, as in the Albums browser.
            table
                .frame(minWidth: Self.narrowestTableWidth, maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// A thin line with a wider grab area that resizes the list.
    private var splitDivider: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .frame(width: 1)
            .padding(.horizontal, 3)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
                // Not 0: a click alone mustn't replace the chosen width with
                // the one that fits just now.
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { drag in
                        let start = dragStartWidth ?? shownListWidth
                        dragStartWidth = start
                        listWidth = (start + drag.translation.width).clamped(to: listWidthRange)
                    }
                    .onEnded { _ in dragStartWidth = nil }
            )
            .padding(.horizontal, -3)
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
