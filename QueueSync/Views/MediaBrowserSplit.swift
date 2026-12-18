//
//  MediaBrowserSplit.swift
//  QueueSync › Views
//
//  PURPOSE
//  The two panes of the Books, Episodes and Photos browsers: the group list
//  on the left, a `MediaTableView` on the right, and a divider between them.
//  Drawn the way the Music browser draws its split (`LibraryCategoryView`,
//  #106), so the table keeps its rounded rows and its last column (#229):
//  - the list opens at its usual width, drags like a divider, and is
//    remembered, but gives way down to its narrowest when the window has no
//    room;
//  - the list narrows so the table's pane is never narrower than its
//    columns at their minimums (as the table reports them), unless even the
//    narrowest list leaves less room than that. Then the window keeps its
//    size, and the table draws square rows and scrolls sideways.
//
//  HOW IT FITS
//  Used by `AudiobookBrowserView`, `PodcastBrowserView` and
//  `PhotoBrowserView`. `HSplitView` isn't used: it halves the space when it
//  first appears, ignores the ideal width, and never makes the list give way.
//

import AppKit
import SwiftUI

/// A list beside a table, split as in the Music browser.
struct MediaBrowserSplit<ListPane: View, TablePane: View>: View {

    /// Width of the list, as chosen by dragging (remembered per browser).
    @AppStorage private var listWidth: Double
    @State private var dragStartWidth: Double?
    /// The list's width on screen: less than `listWidth` when the window
    /// has no room for that.
    @State private var shownListWidth: Double = Self.listWidthRange.lowerBound

    /// The narrowest the table's pane can be before the table is wider than
    /// it and draws square rows, as the table reports it.
    @State private var tableNeedWidth: Double?
    /// The width the two panes and the divider have together.
    @State private var panesWidth: Double = 0

    /// The table's narrowest width before it reports its own.
    private let defaultTableWidth: Double
    private let list: ListPane
    /// Builds the table pane; give the function to the table's
    /// `onNarrowestWidth`.
    private let table: (@escaping (CGFloat) -> Void) -> TablePane

    // The list's widths are the ones these browsers had with `HSplitView`:
    // dragged between 180 and 360, opening at 230. How narrow the panes get
    // when space is short matches the Music browser, so the main window's
    // minimum (`QueueSyncApp.mainWindowMinSize`) fits either. Change these
    // widths together with `LibraryCategoryView`'s.
    private static var listWidthRange: ClosedRange<Double> { 180...360 }
    private static var usualListWidth: Double { 230 }
    private static var narrowestListWidth: Double { 180 }
    private static var narrowestTableWidth: Double { 220 }
    private static var dividerWidth: Double { 7 }

    /// - Parameters:
    ///   - widthKey: Where the list's chosen width is remembered.
    ///   - defaultTableWidth: The table's narrowest width before it
    ///     reports one (see `MediaTableView.defaultNarrowestWidth`).
    init(widthKey: String, defaultTableWidth: CGFloat,
         @ViewBuilder list: () -> ListPane,
         @ViewBuilder table: @escaping (@escaping (CGFloat) -> Void) -> TablePane) {
        _listWidth = AppStorage(wrappedValue: Self.usualListWidth, widthKey)
        self.defaultTableWidth = Double(defaultTableWidth)
        self.list = list()
        self.table = table
    }

    /// The list's width just now: the chosen width, or less if the table
    /// would be left narrower than its columns, but never under the list's
    /// narrowest (see PURPOSE).
    ///
    /// Unlike the Music browser, the table gets no SwiftUI minimum of its
    /// own: the list makes room for it instead. With a minimum, opening the
    /// info panel widened the window when the table needs more than the
    /// room left (All Episodes, about 650 points, with Episode Info open in
    /// the narrowest window): SwiftUI grew the
    /// window to fit before `panesWidth` caught up. This way the panes'
    /// minimums stay small, the window never grows, and a late
    /// `panesWidth` only leaves the list too wide for a moment.
    private var shownListMaxWidth: Double {
        let chosen = min(max(listWidth, Self.listWidthRange.lowerBound), Self.listWidthRange.upperBound)
        let leftForList = panesWidth - Self.dividerWidth - (tableNeedWidth ?? defaultTableWidth)
        return max(Self.narrowestListWidth, min(chosen, leftForList))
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
                list
                    .frame(minWidth: Self.narrowestListWidth, maxWidth: shownListMaxWidth, maxHeight: .infinity)
                    .layoutPriority(1)
                    .onGeometryChange(for: Double.self) { $0.size.width } action: { shownListWidth = $0 }

                splitDivider

                // Both panes fill the height, as in the Albums browser.
                table { tableNeedWidth = Double($0) }
                    .frame(minWidth: Self.narrowestTableWidth, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    /// A thin line with a wider grab area that resizes the list. As
    /// `LibraryCategoryView`'s.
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
                        let width = start + drag.translation.width
                        listWidth = min(max(width, Self.listWidthRange.lowerBound), Self.listWidthRange.upperBound)
                    }
                    .onEnded { _ in dragStartWidth = nil }
            )
            .padding(.horizontal, -3)
    }
}
