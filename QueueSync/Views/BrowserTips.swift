//
//  BrowserTips.swift
//  QueueSync › Views
//
//  PURPOSE
//  The one-time tips (#108), small popovers pointing at a control the
//  first time it's useful:
//    • Choose what to sync: the tabs on a new player's page;
//    • Apply and Sync: the page's Sync or Apply button, straight
//      after the tabs' tip;
//    • What's on your player: the "On …" column of the first browser opened;
//    • Switch players: the browsers' player button, once it has another
//      player to offer.
//
//  HOW IT FITS
//  Apple's TipKit words them, remembers which have been seen, and spaces
//  them out (`BrowserTips.configure`, called by `QueueSyncApp`). All are
//  shown by `TipPresenter`, so they behave the same on an AppKit table
//  header (`GroupTableView`) and a SwiftUI control (`ComparedPlayerToolbar`,
//  `DeviceView`).
//  Add one only for something people would otherwise miss.
//

import AppKit
import SwiftUI
import TipKit

/// Points at the tabs on the player's page.
struct ChooseContentTip: Tip {
    /// The player's short name.
    let player: String

    // Fixed, so it's the same tip whichever player it names.
    var id: String { "ChooseContent" }
    var title: Text { Text("Choose what to sync") }
    var message: Text? {
        Text("Choose what goes on your \(player) in these tabs. You can review changes before anything is copied.")
    }
}

/// Points at the player page's Sync or Apply button, once the tabs' tip
/// has been closed.
struct SyncButtonTip: Tip {
    /// The player's short name.
    let player: String

    // Fixed, so it's the same tip whichever player it names.
    var id: String { "SyncButton" }
    var title: Text { Text("Apply and Sync") }
    var message: Text? {
        Text("When you've chosen what goes on your \(player), click here to apply your selection and sync.")
    }
    // Straight after the tabs' tip, not a day later: the two belong together.
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Points at a browser's "On …" column, in whichever is opened first.
struct OnPlayerColumnTip: Tip {
    /// The compared player's short name.
    let player: String

    // Fixed, so it's the same tip whichever player it names.
    var id: String { "OnPlayerColumn" }
    var title: Text { Text("What's on your player") }
    var message: Text? {
        Text("This column shows what's on your \(player) and what the next sync adds. Choose what to sync on the \(player)'s page.")
    }
}

/// Points at the player button beside every browser's title.
struct SwitchPlayersTip: Tip {
    var id: String { "SwitchPlayers" }
    var title: Text { Text("Switch players") }
    var message: Text? { Text("The browsers show what's on this player. Click to choose another.") }
}

/// Setting up and resetting the tips.
@MainActor
enum BrowserTips {

    /// Starts TipKit. Called once, as the app launches.
    ///
    /// - Side effects: Opens TipKit's own record of the tips seen. If that
    ///   fails, no tips are shown.
    static func configure() {
        if UserDefaults.standard.bool(forKey: showAgainKey) {
            UserDefaults.standard.removeObject(forKey: showAgainKey)
            // Only works before `configure`, hence at launch.
            try? Tips.resetDatastore()
        }
        #if DEBUG
        // No wait between tips, so all can be tried in one go.
        try? Tips.configure([.displayFrequency(.immediate)])
        #else
        try? Tips.configure([.displayFrequency(.daily)])
        #endif
    }

    /// Set by Help › Show Tips Again: the next launch forgets which tips
    /// were seen.
    private static let showAgainKey = "showTipsAgain"

    /// Help › Show Tips Again. Nothing else is reset: the welcome has its
    /// own Help menu item.
    ///
    /// - Side effects: Saves the request for the next launch, and says so.
    static func showAgain() {
        UserDefaults.standard.set(true, forKey: showAgainKey)
        let alert = NSAlert()
        alert.messageText = "Tips Will Show Again"
        alert.informativeText = "You'll see QueueSync's tips again after you quit and reopen it. "
            + "Your players and settings stay as they are."
        alert.runModal()
    }

    /// Returns once `tip` has been shown and closed, or when the task is
    /// cancelled. Waits for TipKit's updates: just after launch, `status`
    /// says "pending" even for a tip already seen.
    static func seen(_ tip: some Tip) async {
        for await status in tip.statusUpdates {
            if case .invalidated = status { return }
        }
    }
}

/// Shows one tip in a popover, once. It waits until TipKit allows it and
/// the main window is in front with no sheet over it.
@MainActor
final class TipPresenter: NSObject, NSPopoverDelegate {

    /// Where the popover points: a rectangle in a view, and the side of it.
    typealias Anchor = @MainActor () -> (view: NSView, rect: NSRect, edge: NSRectEdge)?

    private var waiting: Task<Void, Never>?
    private var popover: NSPopover?
    private var tip: (any Tip)?

    /// Offers a tip. Does nothing if it's already offered, or was seen.
    ///
    /// - Parameter earlier: A tip that comes first, where both could show.
    func offer(_ tip: some Tip, after earlier: (any Tip)? = nil, at anchor: @escaping Anchor) {
        guard waiting == nil else { return }
        self.tip = tip
        waiting = Task { [weak self] in
            if let earlier { await BrowserTips.seen(earlier) }
            guard !Task.isCancelled else { return }
            for await mayShow in tip.shouldDisplayUpdates where mayShow {
                // Let the window settle, then try until it's in front.
                repeat {
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled, let self else { return }
                    if self.show(tip, at: anchor) { break }
                } while true
                break
            }
            // The tip's X only marks it as closed: closing the popover is
            // up to the app.
            for await status in tip.statusUpdates {
                if case .invalidated = status {
                    self?.popover?.close()
                    return
                }
            }
        }
    }

    /// Takes the offer back, closing the tip if it's showing.
    func withdraw() {
        waiting?.cancel()
        waiting = nil
        popover?.close()
    }

    /// Shows the tip, unless the main window isn't ready for it.
    private func show(_ tip: some Tip, at anchor: Anchor) -> Bool {
        guard NSApp.isActive, let window = NSApp.keyWindow, DockIconController.isMainWindow(window),
              window.attachedSheet == nil,
              let (view, rect, edge) = anchor(), view.window != nil, !rect.isEmpty else { return false }
        let popover = TipNSPopover(tip, delegate: self)
        // Any click elsewhere closes it.
        popover.behavior = .transient
        popover.show(relativeTo: rect, of: view, preferredEdge: edge)
        self.popover = popover
        return true
    }

    /// However it was closed, it has been seen: never show it again.
    func popoverDidClose(_ notification: Notification) {
        popover = nil
        tip?.invalidate(reason: .tipClosed)
    }
}

/// An invisible view a tip points at, for a SwiftUI control's background.
struct TipAnchor<Content: Tip>: NSViewRepresentable {

    let tip: Content
    /// Whether the tip is useful now.
    let isOffered: Bool
    /// A tip that comes first.
    var after: (any Tip)? = nil
    /// The side of the control the tip points from.
    var edge: NSRectEdge = .minY

    func makeCoordinator() -> TipPresenter { TipPresenter() }

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        guard isOffered else {
            context.coordinator.withdraw()
            return
        }
        let edge = edge
        context.coordinator.offer(tip, after: after) { [weak view] in view.map { ($0, $0.bounds, edge) } }
    }

    static func dismantleNSView(_ view: NSView, coordinator: TipPresenter) {
        coordinator.withdraw()
    }
}
