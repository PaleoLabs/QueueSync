//
//  WindowMinimumSize.swift
//  QueueSync › Views
//
//  PURPOSE
//  Keeps the main window at least `QueueSyncApp.mainWindowMinSize`, with an
//  AppKit constraint on the window's content view.
//
//  HOW IT FITS
//  `QueueSyncApp` puts this behind `RootView`. It replaces a SwiftUI
//  `.frame(minWidth:minHeight:)` on the window's content (#228): such a frame
//  takes on its content's width when that's wider than the window, and while
//  a Song Info, Book Info or other info panel slides in, SwiftUI's split view
//  reports its width plus the panel's. The frame then grew past the window
//  and was centered in it, pushing the sidebar out of view until the slide
//  ended. A constraint outside SwiftUI's layout keeps the same minimum
//  without that. A maximum width on the frame, an inner frame filling the
//  window, a custom layout and `.windowResizability(.contentMinSize)` each
//  either kept the glitch or lost the minimum.
//

import AppKit
import SwiftUI

/// An invisible view that keeps its window's content at least `size`.
struct WindowMinimumSize: NSViewRepresentable {

    /// The smallest content size, below the toolbar.
    let size: CGSize

    func makeNSView(context: Context) -> Probe { Probe(size: size) }

    func updateNSView(_ view: Probe, context: Context) {}

    /// The AppKit view that constrains its window once it's in one.
    final class Probe: NSView {

        let size: CGSize
        private weak var constrainedWindow: NSWindow?

        init(size: CGSize) {
            self.size = size
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, window !== constrainedWindow, let content = window.contentView else { return }
            constrainedWindow = window
            // The content view reaches under the toolbar, so its height
            // includes it; the minimum is for the content below. A
            // constraint on the window's content layout guide instead was
            // broken by AppKit when the window was dragged smaller.
            let toolbar = content.frame.height - window.contentLayoutRect.height
            NSLayoutConstraint.activate([
                content.widthAnchor.constraint(greaterThanOrEqualToConstant: size.width),
                content.heightAnchor.constraint(greaterThanOrEqualToConstant: size.height + toolbar),
            ])
        }
    }
}
