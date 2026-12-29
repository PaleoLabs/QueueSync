//
//  AppNavigation.swift
//  QueueSync › App
//
//  PURPOSE
//  Where you are in the main window, kept outside the views so the menus can
//  read and change it: the selected sidebar row, the player page's tab, the
//  songs selected in the library browser, and the search or filter field
//  Edit › Find would focus.
//
//  HOW IT FITS
//  Owned by `AutoSyncController`. `RootView` and `DeviceView` show what it
//  says; the commands in `AppCommands.swift` use it.
//

import AppKit
import Observation
import QuartzCore

/// A part of the player's General tab that a menu item can scroll to.
enum GeneralTabSection: Hashable {
    case firmwareUpdates
    case podData
}

/// The main window's selection, shared by its views and the menu bar.
@MainActor
@Observable
final class AppNavigation {

    /// The highlighted row and the page, which follows it (#407).
    private let sidebar: SidebarSelection<SidebarItem>

    /// The page showing. Starts on "Connect Your player" until a player
    /// has been set up on this Mac, then on Artists, or on the player's page
    /// if it's connected when the window first appears. Setting it moves the
    /// sidebar's highlight too, and overrides a click still waiting.
    var selection: SidebarItem? {
        get { sidebar.page }
        set { sidebar.show(newValue) }
    }

    /// The row the sidebar highlights, for its list only. A click sets it,
    /// and `selection` follows once the highlight is on screen: with one
    /// value for both, macOS drew the highlight only after the new page was
    /// built (#407).
    var highlightedRow: SidebarItem? {
        get { sidebar.highlighted }
        set { sidebar.choose(newValue) }
    }

    /// `false` until the main window has appeared once since launch. A
    /// sync can run in the menu bar with no window, so this isn't launch.
    @ObservationIgnored private var hasWindowAppeared = false

    /// Called when the sidebar leaves the player's page. Set by
    /// `AutoSyncController` to throw away unapplied edits.
    @ObservationIgnored var onLeaveDevicePage: (() -> Void)?

    /// The player the browser's player button just switched to (#103): when
    /// it connects, the page showing stays, instead of going to the
    /// player's page as a player plugged in does. Cleared by the next
    /// connect, whichever player it is.
    @ObservationIgnored var keepsPageForPlayer: String?

    /// Which tab of the player's page is showing. Kept while you visit the
    /// sidebar's browsers; back to General when a player connects or goes.
    var deviceTab: DeviceTab = .general

    /// The part of the General tab to scroll into view, set by a menu
    /// item whose result appears there. The tab clears it once there.
    var sectionToReveal: GeneralTabSection?

    /// Set by Player › New Custom Player…, which opens Settings: the Settings
    /// window opens the custom player wizard and clears it.
    var newPlayerRequested = false

    /// Set by Player › New Custom Player… and Edit Players…: the Settings window
    /// switches to its Players tab and clears it.
    var playersTabRequested = false

    /// `true` while Help › Welcome to QueueSync has the welcome sheet open.
    /// (On first launch `RootView` shows it without this.)
    var isShowingWelcome = false

    /// Files of the songs, books or episodes selected in a browser, for
    /// File › Show in Finder.
    var selectedFiles: [URL] = []

    /// `true` while the main window (or a sheet on it) is the one in use.
    /// `false` while it's closed or the help or Settings window is in front.
    private(set) var isMainWindowFront = false

    /// The filter fields on screen.
    private var filterFields = FilterFields()

    /// Goes up each time Find is chosen; the filter field on top watches it.
    private(set) var findRequests = 0

    /// The filter field Edit › Find would focus, if any is on screen.
    var filterField: FilterField? { filterFields.front }

    /// Creates the state and starts watching which window is in front.
    ///
    /// - Parameter hasKnownDevices: Whether a player has been set up before.
    init(hasKnownDevices: Bool) {
        sidebar = SidebarSelection(hasKnownDevices ? .library(.artists) : .connectPlayer) { showPage in
            // Waiting for the next turn isn't enough: macOS may redraw the
            // row only at the screen's next refresh, after the page is built
            // (about 1 time in 30, throwaway app). `flush` draws it now.
            DispatchQueue.main.async {
                CATransaction.flush()
                showPage()
            }
        }
        sidebar.onPageChange = { [weak self] old, new in
            // The tab is kept when you leave the player's page and come back
            // (#123), like the browsers keep their selection. A player that
            // connects opens on General (`deviceChanged`).
            if case .device = new { return }
            // Edits not applied are thrown away when you leave, like Finder.
            if case .device = old { self?.onLeaveDevicePage?() }
        }
        let center = NotificationCenter.default
        // A sheet never becomes the "main" window; its parent stays main.
        center.addObserver(forName: NSWindow.didBecomeMainNotification, object: nil, queue: .main) { [weak self] note in
            let window = note.object as? NSWindow
            MainActor.assumeIsolated {
                self?.isMainWindowFront = DockIconController.isMainWindow(window)
            }
        }
        center.addObserver(forName: NSWindow.didResignMainNotification, object: nil, queue: .main) { [weak self] note in
            let window = note.object as? NSWindow
            MainActor.assumeIsolated {
                if DockIconController.isMainWindow(window) { self?.isMainWindowFront = false }
            }
        }
    }

    /// Selects the player when it connects, like Finder, and leaves its page
    /// when it goes.
    ///
    /// - Parameter uuid: The connected player's key
    ///   (`KnownDevice.playerKey`), or `nil` if none is connected.
    func deviceChanged(to uuid: String?) {
        // Goes by the row clicked last, even if its page is still waiting.
        sidebar.showHighlighted()
        if let uuid {
            let keepsPage = keepsPageForPlayer == uuid
            keepsPageForPlayer = nil
            // Switched to from a browser's player button: the browser stays,
            // now following this player. On a player's page, its page.
            if keepsPage, selection?.browserKind != nil { return }
            // A player that connects opens on General, like Finder; coming
            // back to its page later keeps the tab you left it on.
            if selection != .device(player: uuid) { deviceTab = .general }
            selection = .device(player: uuid)
        } else if case .device = selection {
            selection = .connectPlayer
            deviceTab = .general
        }
    }

    /// Puts the sidebar right when the window appears: a player may have come
    /// or gone while it was closed. A library row stays selected, except
    /// the first time the window appears: a player already connected then is
    /// shown, like Finder shows a connected iPod when it opens (#95).
    func reconcile(connected uuid: String?) {
        defer { hasWindowAppeared = true }
        sidebar.showHighlighted()
        if !hasWindowAppeared, let uuid {
            deviceChanged(to: uuid)
            return
        }
        switch selection {
        case .device(let shown) where shown != uuid: deviceChanged(to: uuid)
        case .connectPlayer where uuid != nil: deviceChanged(to: uuid)
        default: break
        }
    }

    /// Keeps the selection on a browser the sidebar still shows (#81):
    /// when the browser showing is gone (another player compared, or its
    /// kind turned off), the first one still shown, in sidebar order
    /// (Music, Audiobooks, Podcasts, Photos). With none left, nothing is
    /// selected and the detail says nothing is turned on; with no player
    /// read yet, the Connect page.
    ///
    /// - Parameters:
    ///   - shown: The kinds the sidebar shows, in its order.
    ///   - hasComparedPlayer: `false` before any player has been read.
    func browsersChanged(shown: [ContentKind], hasComparedPlayer: Bool) {
        sidebar.showHighlighted()
        if let selection {
            // A Players row, or a browser still shown: stays.
            guard let kind = selection.browserKind, !shown.contains(kind) else { return }
        }
        if let first = shown.first {
            selection = .browser(for: first)
        } else {
            selection = hasComparedPlayer ? nil : .connectPlayer
        }
    }

    /// A filter field came on screen.
    func filterAppeared(_ field: FilterField) {
        filterFields.appeared(field)
    }

    /// A filter field left the screen.
    func filterDisappeared(_ field: FilterField) {
        filterFields.disappeared(field)
    }

    /// Asks the filter field on top to take the cursor.
    func find() {
        findRequests += 1
    }
}
