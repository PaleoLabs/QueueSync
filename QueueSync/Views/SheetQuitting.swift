//
//  SheetQuitting.swift
//  QueueSync › Views
//
//  PURPOSE
//  Lets QueueSync quit while a sheet is open. By default macOS ignores Quit
//  then, without asking the app, so nothing happened during a sync (#222).
//
//  HOW IT FITS
//  On the sheets that work with the card (sync, firmware, Verify, restore),
//  so `AppDelegate` gets to ask "Quit QueueSync?". Sheets you fill in, such
//  as the custom player wizard, keep macOS's default.
//

import SwiftUI

extension View {
    /// Lets the app quit while the sheet with this content is open.
    func allowsQuitting() -> some View { background(QuittingAllowed()) }
}

/// An invisible view that changes the setting on its own window, the sheet.
private struct QuittingAllowed: NSViewRepresentable {

    func makeNSView(context: Context) -> Probe { Probe() }

    func updateNSView(_ view: Probe, context: Context) {}

    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.preventsApplicationTerminationWhenModal = false
        }
    }
}
