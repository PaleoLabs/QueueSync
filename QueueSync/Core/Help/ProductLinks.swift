//
//  ProductLinks.swift
//  QueueSync › Core › Help
//
//  PURPOSE
//  The web addresses the app's own links open, one per link: the website
//  (the About panel, and the Help window when the guide is missing),
//  Help › Release Notes, a new version's download page (builds that set
//  UPDATE_CHECK) and Help › Report a Problem….
//
//  HOW IT FITS
//  Used by `SupportActions`, `HelpView` and `AppUpdateChecker`. A player's
//  own links (Help pages, firmware) are in its definition, not here.
//
//  PRIVACY
//  Fixed addresses. Nothing about you, your Mac, your library or your
//  player is put in them.
//

import Foundation

/// Web addresses the app opens.
enum ProductLinks {

    /// QueueSync's page on the website. (queuesync.emediadesigns.com only
    /// serves the player list, `CatalogDownload`.)
    static let website = URL(string: "https://emediadesigns.com/queuesync")!

    /// Every release with its notes, newest first.
    static let releaseNotes = URL(string: "https://github.com/PaleoLabs/QueueSync/releases")!

    /// The newest release, to download it.
    static let latestRelease = URL(string: "https://github.com/PaleoLabs/QueueSync/releases/latest")!

    /// Where Report a Problem… goes until it opens GitHub Issues (#205).
    static let reportProblem = URL(string: "https://emediadesigns.com")!
}
