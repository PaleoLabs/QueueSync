//
//  SupportActions.swift
//  QueueSync › App
//
//  PURPOSE
//  The small "open something elsewhere" actions used by menus and buttons:
//  the sync logs, the release notes, a new version's download page,
//  reporting a problem or how a player works, the website, Buy Me a Coffee, and showing the card
//  in Finder.
//
//  PRIVACY
//  The web links are fixed addresses. Nothing about you, your Mac, your
//  library or your Q2 is put in them.
//

import AppKit

/// Actions that hand something to Finder or the web browser.
@MainActor
enum SupportActions {

    /// Help › QueueSync Website, and the About panel's link.
    static let website = ProductLinks.website

    /// Help › Release Notes.
    static let releaseNotes = ProductLinks.releaseNotes

    /// Help › Report a Problem….
    static let reportProblem = ProductLinks.reportProblem

    /// Send a Player Report…, in the Help menu and on a player's General tab.
    static let playerReport = ProductLinks.playerReport

    /// Help › Buy Me a Coffee.
    static let coffee = ProductLinks.coffee

    #if UPDATE_CHECK
    /// Opens the latest release's page, to download a new version. Only in
    /// builds that set UPDATE_CHECK.
    static func showLatestRelease() {
        NSWorkspace.shared.open(AppUpdateChecker.downloadPage)
    }
    #endif

    /// Opens the folder of sync logs in Finder, creating it if needed.
    static func showSyncLogs() {
        let folder = SyncLog.logsDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folder)
    }

    /// Opens the card in a Finder window.
    static func showCardInFinder(_ connected: ConnectedDevice) {
        let url = connected.accessURL ?? connected.volume.url
        // If macOS won't open the folder, select it in Finder instead.
        if !NSWorkspace.shared.open(url) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}
