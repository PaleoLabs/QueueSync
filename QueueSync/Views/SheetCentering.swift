//
//  SheetCentering.swift
//  QueueSync
//
//  Keeps a sheet centred in the window it hangs from when its size changes.
//  macOS centres a sheet when it opens, but when SwiftUI later grows it
//  (Show Details) the sheet keeps its top edge and grows downward, so it
//  ends up low in the window. This re-centres it after every resize.
//

import AppKit
import SwiftUI

extension View {
    /// Re-centres the sheet this view is in on its parent window whenever
    /// the sheet changes size.
    func keepsSheetCentered() -> some View {
        background(SheetCenteringView())
    }
}

extension View {
    /// Reports the tallest this sheet may be: its parent window's height
    /// less the toolbar and an 8 pt margin, so it never hangs past the
    /// window's bottom. macOS itself lets a sheet grow to the screen's
    /// height (measured in a throwaway test app, 2026-12-19: a sheet hangs
    /// from under the 52 pt toolbar, so a 690 pt window fits a 630 pt
    /// sheet). Reported again whenever the parent window is resized.
    func readsSheetSpace(_ report: @escaping (CGFloat) -> Void) -> some View {
        background(SheetSpaceReader(report: report))
    }
}

private struct SheetSpaceReader: NSViewRepresentable {
    let report: (CGFloat) -> Void

    func makeNSView(context: Context) -> ReaderView { ReaderView(report: report) }
    func updateNSView(_ nsView: ReaderView, context: Context) { nsView.report = report }

    final class ReaderView: NSView {
        var report: (CGFloat) -> Void
        private var observer: NSObjectProtocol?

        init(report: @escaping (CGFloat) -> Void) {
            self.report = report
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            guard let window else { return }
            if let parent = window.sheetParent {
                follow(parent)
                return
            }
            // A sheet opened while QueueSync is in the background gets its
            // parent only as it begins (measured in a throwaway test app,
            // 2026-12-21, macOS 27.2).
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.willBeginSheetNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, let parent = self.window?.sheetParent else { return }
                    self.follow(parent)
                }
            }
        }

        /// Reports the space in `parent` now and whenever it's resized.
        private func follow(_ parent: NSWindow) {
            if let observer { NotificationCenter.default.removeObserver(observer) }
            send(parent)
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: parent, queue: .main
            ) { [weak self, weak parent] _ in
                MainActor.assumeIsolated {
                    guard let self, let parent else { return }
                    self.send(parent)
                }
            }
        }

        private func send(_ parent: NSWindow) {
            let toolbar = parent.frame.height - parent.contentLayoutRect.height
            let space = parent.frame.height - toolbar - 8
            // Outside the view update that moved this view into its window.
            DispatchQueue.main.async { [report] in report(space) }
        }
    }
}

private struct SheetCenteringView: NSViewRepresentable {
    func makeNSView(context: Context) -> CenteringView { CenteringView() }
    func updateNSView(_ nsView: CenteringView, context: Context) {}

    final class CenteringView: NSView {
        private var observer: NSObjectProtocol?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // Called with a nil window when the sheet closes: stop observing.
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            guard let window else { return }
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: window, queue: .main
            ) { [weak window] _ in
                MainActor.assumeIsolated {
                    guard let window else { return }
                    Self.center(window)
                }
            }
        }

        /// Puts the sheet's centre on its parent's centre (vertically and
        /// horizontally), keeping it on screen.
        @MainActor
        private static func center(_ sheet: NSWindow) {
            guard let parent = sheet.sheetParent else { return }
            let p = parent.frame
            var origin = NSPoint(x: p.midX - sheet.frame.width / 2,
                                 y: p.midY - sheet.frame.height / 2)
            if let visible = (parent.screen ?? NSScreen.main)?.visibleFrame {
                origin.y = min(max(origin.y, visible.minY), visible.maxY - sheet.frame.height)
            }
            origin.x = origin.x.rounded()
            origin.y = origin.y.rounded()
            if origin != sheet.frame.origin { sheet.setFrameOrigin(origin) }
        }
    }
}
