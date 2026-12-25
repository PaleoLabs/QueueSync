//
//  LibraryUse.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Whether a sync reads Apple Books, the Podcasts app or Photos (#312). A type
//  that's off for the player isn't read, with or without access: what QueueSync
//  put on the card is planned as removals, as in Finder. A type that's on
//  without access is left as it is on the card.
//
//  HOW IT FITS
//  `SyncCoordinator` asks once per type. Music has its own rule: without its
//  library, a sync with Music on stops.
//

/// What a sync does about one type's library.
enum LibraryUse<Source> {
    /// The type is off: not read, and planned with an empty list, so
    /// everything QueueSync put on the card goes.
    case off
    /// The type is on: read it now.
    case read(Source)
    /// The type is on, but QueueSync may not read it: not planned at all.
    case noAccess

    /// - Parameters:
    ///   - isOn: The player's "Sync … onto" checkbox.
    ///   - source: Reads the library; `nil` without access.
    init(isOn: Bool, source: Source?) {
        if !isOn {
            self = .off
        } else if let source {
            self = .read(source)
        } else {
            self = .noAccess
        }
    }

    /// `true` if the sync reads the library: a step of its own.
    var isRead: Bool {
        if case .read = self { return true }
        return false
    }
}
