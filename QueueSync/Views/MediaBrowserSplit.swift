//
//  MediaBrowserSplit.swift
//  QueueSync › Views
//
//  PURPOSE
//  The two panes of every sidebar browser: the group list on the left, the
//  table on the right (`TrackTableView` in Music, `MediaTableView` in Books,
//  Episodes and Photos), and a divider between them. One split for all
//  four, so they can't drift apart; it keeps the Music browser's behaviour
//  (#106, #229):
//  - the list opens at 300, drags like a divider up to 560, and is
//    remembered, one width for all four browsers so switching doesn't move
//    it (#231), but gives way down to its narrowest when the window has no
//    room;
//  - its narrowest is its own columns at their minimums, as the list
//    reports them, so it's never cut off (#230);
//  - the list narrows so the table's pane is never narrower than its
//    columns at their minimums (as the table reports them), so the table
//    keeps its rounded rows and its last column, unless even the narrowest
//    list leaves less room than that. Then the window keeps its size, and
//    the table draws square rows and scrolls sideways.
//
//  HOW IT FITS
//  Used by `LibraryCategoryView`, `AudiobookBrowserView`,
//  `PodcastBrowserView` and `PhotoBrowserView`. `HSplitView` isn't used: it
//  halves the space when it first appears, ignores the ideal width, and
//  never makes the list give way.
//

import AppKit
import SwiftUI

/// A list beside a table, the split every sidebar browser uses.
struct MediaBrowserSplit<ListPane: View, TablePane: View>: View {

    /// Width of the list, as chosen by dragging: one width for every
    /// browser, so switching browsers doesn't move the list (#231).
    @AppStorage("browserListWidth") private var listWidth: Double = Self.usualListWidth
    @State private var dragStartWidth: Double?
    /// The list's width on screen: less than `listWidth` when the window
    /// has no room for that.
    @State private var shownListWidth: Double = Self.usualListWidth

    /// The narrowest the list can be before it's wider than its pane, as
    /// the list reports it: its columns at their minimums.
    @State private var listNeedWidth: Double?
    /// The narrowest the table's pane can be before the table is wider than
    /// it and draws square rows, as the table reports it.
    @State private var tableNeedWidth: Double?
    /// The width the two panes and the divider have together.
    @State private var panesWidth: Double = 0

    /// The table's narrowest width before it reports its own.
    private let defaultTableWidth: Double
    /// Builds the list pane; give the function to the list's
    /// `onNarrowestWidth`.
    private let list: (@escaping (CGFloat) -> Void) -> ListPane
    /// Builds the table pane; give the function to the table's
    /// `onNarrowestWidth`.
    private let table: (@escaping (CGFloat) -> Void) -> TablePane

    /// The list's width until it's dragged, the same in every browser
    /// (#231). At the window's minimum with an info panel open, it leaves
    /// the Music, Books and Photos tables their columns.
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
    private static var dividerWidth: Double { 7 }

    /// - Parameters:
    ///   - defaultTableWidth: The table's narrowest width before it
    ///     reports one (see `MediaTableView.defaultNarrowestWidth`).
    init(defaultTableWidth: CGFloat,
         @ViewBuilder list: @escaping (@escaping (CGFloat) -> Void) -> ListPane,
         @ViewBuilder table: @escaping (@escaping (CGFloat) -> Void) -> TablePane) {
        self.defaultTableWidth = Double(defaultTableWidth)
        self.list = list
        self.table = table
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

    /// The list's width just now: the chosen width, or less if the table
    /// would be left narrower than its columns, but never under the list's
    /// narrowest (see PURPOSE). As in the Music browser before #231, the
    /// list gives way when an info panel opens and there's no room.
    ///
    /// The table gets no SwiftUI minimum of its own: the list makes room
    /// for it instead. With a minimum, opening the info panel widened the
    /// window when the table needs more than the room left (All Episodes,
    /// about 650 points, with Episode Info open in the narrowest window):
    /// SwiftUI grew the window to fit before `panesWidth` caught up. This
    /// way the panes' minimums stay small, the window never grows, and a
    /// late `panesWidth` only leaves the list too wide for a moment.
    private var shownListMaxWidth: Double {
        let chosen = listWidth.clamped(to: listWidthRange)
        let leftForList = panesWidth - Self.dividerWidth - (tableNeedWidth ?? defaultTableWidth)
        return max(narrowestListWidth, min(chosen, leftForList))
    }

    var body: some View {
        // The clear view takes the width offered, even when the panes'
        // minimums add up to more, so it measures the room there is.
        ZStack {
            Color.clear
                .onGeometryChange(for: Double.self) { $0.size.width } action: { panesWidth = $0 }
            HStack(spacing: 0) {
                // The chosen width, or less if the table would be left with
                // too little. The priority gives the list its width first.
                list { listNeedWidth = Double($0) }
                    .frame(minWidth: narrowestListWidth, maxWidth: shownListMaxWidth, maxHeight: .infinity)
                    .layoutPriority(1)
                    .onGeometryChange(for: Double.self) { $0.size.width } action: { shownListWidth = $0 }

                splitDivider

                // Both panes fill the height, as in the Albums browser.
                table { tableNeedWidth = Double($0) }
                    .frame(minWidth: Self.narrowestTableWidth, maxWidth: .infinity, maxHeight: .infinity)
            }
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
