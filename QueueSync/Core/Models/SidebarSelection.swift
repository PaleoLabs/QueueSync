//
//  SidebarSelection.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Which sidebar row is highlighted and which page is showing. They're the
//  same, except for a moment after a click: the highlight is drawn first,
//  and the page, which takes longer to build, follows (#407).
//
//  HOW IT FITS
//  Owned by `AppNavigation`, whose `highlightedRow` and `selection` are
//  this one's `highlighted` and `page`.
//

import Observation

/// The sidebar's highlighted row and the page showing.
///
/// There's no list of waiting clicks: a page switch that comes due always
/// goes to the row highlighted by then. So the last click wins, and one from
/// before the app chose a page itself does nothing.
@MainActor
@Observable
final class SidebarSelection<Item: Equatable> {

    /// The row the sidebar highlights.
    private(set) var highlighted: Item?

    /// The page showing: what the rest of the app goes by.
    private(set) var page: Item?

    /// Called after the page changed, with the page before and the new one.
    @ObservationIgnored var onPageChange: ((_ old: Item?, _ new: Item?) -> Void)?

    /// Runs its closure later, once the highlight has been drawn.
    @ObservationIgnored private let afterDrawing: (@escaping @MainActor () -> Void) -> Void

    /// - Parameters:
    ///   - item: The row and page to start on.
    ///   - afterDrawing: Runs its closure later, once what changed in the
    ///     window has been drawn.
    init(_ item: Item?, afterDrawing: @escaping (@escaping @MainActor () -> Void) -> Void) {
        highlighted = item
        page = item
        self.afterDrawing = afterDrawing
    }

    /// A row was chosen in the sidebar, with the mouse or the keyboard:
    /// highlights it now, and shows its page once that's drawn.
    func choose(_ item: Item?) {
        guard item != highlighted else { return }
        highlighted = item
        afterDrawing { [weak self] in self?.showHighlighted() }
    }

    /// The app chose a page itself: the highlight and the page both change now.
    func show(_ item: Item?) {
        if highlighted != item { highlighted = item }
        showHighlighted()
    }

    /// Shows the highlighted row's page now, if it's still waiting.
    func showHighlighted() {
        guard page != highlighted else { return }
        let old = page
        page = highlighted
        onPageChange?(old, page)
    }
}
