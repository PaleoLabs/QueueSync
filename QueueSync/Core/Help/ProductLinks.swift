//
//  ProductLinks.swift
//  QueueSync › Core › Help
//
//  PURPOSE
//  The web addresses the app's own links open, one per link: the website
//  (Help › QueueSync Website, the About panel, and the Help window when the
//  guide is missing), Help › Release Notes, a new version's download page
//  (builds that set UPDATE_CHECK), Help › Report a Problem…, Send a Player
//  Report… and Help › Buy Me a Coffee.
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

    /// The website's Support page: a report on GitHub, or an email. Not
    /// GitHub's own page (#205), which only shows a sign-in page to anyone
    /// without an account.
    static let reportProblem = URL(string: "https://emediadesigns.com/support")!

    /// The website's page for saying how a player works with QueueSync, or
    /// sending in one that isn't in the list: on GitHub, or by email (#265).
    static let playerReport = URL(string: "https://emediadesigns.com/queuesync/player-report")!

    /// The same page as the README's Buy Me a Coffee link.
    static let coffee = URL(string: "https://buymeacoffee.com/paleodev")!
}
