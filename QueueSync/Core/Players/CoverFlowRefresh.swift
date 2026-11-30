//
//  CoverFlowRefresh.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The `coverFlowRefresh` extension (docs/PLAYERS.md §5.5): what the
//  General tab's Covers section says on a firmware whose Cover Flow needs
//  a refresh after album covers change. Other firmwares show their
//  definition's `coversNote` instead.
//

import Foundation

/// Text for a firmware with the `coverFlowRefresh` extension (Q2 Pod).
enum CoverFlowRefresh {

    /// The Covers section's note.
    static let note = "After syncing, refresh Cover Flow on the Q2: System settings → Display → Coverflow → Refresh Coverflow (needs 16 MB free)."

    /// The note's help tag, with more detail.
    static let help = "After changing this and syncing, refresh Cover Flow, then open Cover Flow: the covers rebuild then. The rebuild needs at least 16 MB free on the card."
}
