//
//  HelpLink.swift
//  QueueSync › Views
//
//  PURPOSE
//  Opens the help window at a heading from anywhere in the app: the card
//  warnings' "How to Fix This" link goes to the player's "Card format"
//  section (#152).
//
//  HOW IT FITS
//  `HelpNavigator` holds the latest request; `HelpView` watches it and
//  scrolls there, whether the window was open already or opens now.
//  Anchors come from `UserGuide` (Core).
//

import SwiftUI

/// The heading the help window should show next.
@MainActor @Observable
final class HelpNavigator {

    static let shared = HelpNavigator()

    /// One request to show a heading. Each is new, so the same link
    /// followed twice scrolls twice.
    struct Request: Equatable {
        /// A `UserGuide` anchor, e.g. "guide/players/shanling-q2.md#card-format".
        let anchor: String
        let id = UUID()
    }

    /// The latest request, or `nil` before any.
    private(set) var request: Request?

    /// Asks the help window to show `anchor`.
    func show(_ anchor: String) {
        request = Request(anchor: anchor)
    }
}

/// A link that opens the help window at a heading.
struct HelpLink: View {

    let title: String
    /// The `UserGuide` anchor to show.
    let anchor: String

    @Environment(\.openWindow) private var openWindow

    init(_ title: String, anchor: String) {
        self.title = title
        self.anchor = anchor
    }

    var body: some View {
        Button(title) {
            HelpNavigator.shared.show(anchor)
            DockIconController.shared.openHelp { openWindow(id: QueueSyncApp.helpWindowID) }
        }
        .buttonStyle(.link)
    }
}
