//
//  WelcomeSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The welcome sheet (#108): three short pages saying what QueueSync is, how
//  it works, and, last, that it never changes your libraries and that
//  keeping your own backup (Time Machine or another) is best practice
//  anyway. On first launch the last page's "I Understand" is the only way
//  out. Help › Welcome to QueueSync shows it again, closed like any sheet.
//
//  HOW IT FITS
//  Presented by `RootView` until acknowledged, or when the Help menu asks
//  (`AppNavigation.isShowingWelcome`). Its words are `WelcomeWording`'s. The
//  acknowledgement is saved in UserDefaults under `acknowledgedKey`.
//  QueueSync deliberately has no backup feature: backups are your
//  responsibility.
//

import AppKit
import SwiftUI

/// The paged welcome, ending with the "read-only, keep a backup" notice.
struct WelcomeSheet: View {

    /// UserDefaults key recording that the last page was acknowledged.
    static let acknowledgedKey = "acknowledgedLibraryNotice"

    /// Writing `true` here (via the button) dismisses the notice forever.
    @AppStorage(acknowledgedKey) private var acknowledged = false

    /// Whether it must be acknowledged. Kept from when the sheet opened, so
    /// its button doesn't change while the sheet closes.
    @State private var isFirstLaunch = !UserDefaults.standard.bool(forKey: acknowledgedKey)

    /// The page showing.
    @State private var index = 0

    /// Closes the sheet when the Help menu opened it.
    let close: () -> Void

    private let pages = WelcomeWording.pages

    private var isLastPage: Bool { index == pages.count - 1 }

    var body: some View {
        VStack(spacing: 18) {
            // Every page is laid out and one is visible, so the sheet is as
            // tall as the tallest and its buttons stay put.
            ZStack(alignment: .topLeading) {
                ForEach(pages.indices, id: \.self) { number in
                    page(pages[number])
                        .opacity(number == index ? 1 : 0)
                        .accessibilityHidden(number != index)
                }
            }
            buttons
        }
        .padding(28)
        .frame(width: 520)
        // On first launch there's only one way out: the last page's button.
        .interactiveDismissDisabled(isFirstLaunch)
        .onExitCommand { if !isFirstLaunch { close() } }
    }

    /// Back (or Close), the page dots, and Continue (or the last button).
    private var buttons: some View {
        ZStack {
            HStack(spacing: 7) {
                ForEach(pages.indices, id: \.self) { number in
                    Circle()
                        .fill(number == index ? AnyShapeStyle(.secondary) : AnyShapeStyle(.quaternary))
                        .frame(width: 7, height: 7)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(index + 1) of \(pages.count)")

            HStack {
                if index > 0 {
                    Button("Back") { index -= 1 }
                } else if !isFirstLaunch {
                    Button("Close", action: close)
                }
                Spacer()
                Button(isLastPage ? (isFirstLaunch ? "I Understand" : "Done") : "Continue") {
                    if !isLastPage {
                        index += 1
                    } else if isFirstLaunch {
                        acknowledged = true
                    } else {
                        close()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
    }

    /// One page: icon and title, its introduction if any, and its points.
    private func page(_ page: WelcomePage) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                if let symbol = page.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 40))
                        .foregroundStyle(.tint)
                        .frame(height: 52)
                } else {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 52, height: 52)
                        .accessibilityHidden(true)
                }
                Text(page.title)
                    .font(.title.bold())
            }
            if let introduction = page.introduction {
                Text(introduction)
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(page.points, id: \.title) { point($0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One icon + bold title + explanation.
    private func point(_ point: WelcomePage.Point) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: point.symbol)
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(point.title).font(.headline)
                Text(point.text).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview {
    WelcomeSheet(close: {})
}
