//
//  FilterField.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Which search or filter field Edit › Find (⌘F) puts the cursor in, from
//  the ones on screen.
//
//  HOW IT FITS
//  Each field registers with `AppNavigation` while it's on screen, which
//  keeps a `FilterFields`.
//

/// A search or filter field that Edit › Find can put the cursor in. Each
/// browser has its own: when one replaces another, the new one appears before
/// the old one goes, so a shared name took the new one away too (#318).
enum FilterField: Equatable, Sendable {
    /// The toolbar's search field in the sidebar's Music browsers.
    case musicBrowser
    /// The same in the Books browser.
    case booksBrowser
    /// The same in the Episodes browser.
    case episodesBrowser
    /// The same in the Photos (Albums) browser.
    case photosBrowser
    /// "Filter" on the player's Music tab.
    case musicTab
    /// "Search" on the player's Audiobooks tab.
    case audiobooksTab
    /// "Search" on the player's Podcasts tab.
    case podcastsTab
    /// "Search" on the player's Photos tab.
    case photosTab
    /// The filter above the lists in the sync preview.
    case syncPreview
}

/// The search and filter fields on screen.
struct FilterFields: Sendable {

    private var fields: [FilterField] = []

    /// The field Find would focus, if any is on screen. The sync preview's
    /// comes first: it opens over a player's page.
    var front: FilterField? {
        fields.contains(.syncPreview) ? .syncPreview : fields.first
    }

    /// A field came on screen.
    mutating func appeared(_ field: FilterField) {
        disappeared(field)
        fields.append(field)
    }

    /// A field left the screen.
    mutating func disappeared(_ field: FilterField) {
        fields.removeAll { $0 == field }
    }
}
