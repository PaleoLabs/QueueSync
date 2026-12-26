//
//  DroppedMediaSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  "QueueSync Doesn't Import Files": the sheet shown when files are dropped
//  on the main window (#107). New users may treat QueueSync like a library
//  app; this says it syncs from the Apple apps instead, and which app takes
//  each kind of dropped file, with a button to open it. Nothing is copied.
//
//  HOW IT FITS
//  `RootView` accepts file drops anywhere in the window, sorts them with
//  `DroppedMedia` (Core) and presents this sheet with the counts.
//

import AppKit
import SwiftUI

/// What was dropped, made `Identifiable` for `.sheet(item:)`.
struct DroppedFiles: Identifiable {
    let id = UUID()
    /// How many files belong where.
    let counts: [DropDestination: Int]
}

/// Explains where dropped files belong.
struct DroppedMediaSheet: View {

    let dropped: DroppedFiles

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: "tray.and.arrow.down")
                    .font(.system(size: 40))
                    .foregroundStyle(.tint)
                Text("QueueSync Doesn't Import Files")
                    .font(.title.bold())
            }

            // Podcasts isn't named: that app can't add your own files. Left
            // out when no app takes what was dropped (videos, other files).
            if destinations.contains(where: { $0.appBundleID != nil }) {
                Text("Add them to your Mac's Music, Books or Photos app, then choose them in QueueSync.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(destinations, id: \.self) { destination in
                row(destination, count: dropped.counts[destination] ?? 0)
            }

            HStack {
                Spacer()
                Button("OK") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
            }
        }
        .padding(28)
        .frame(width: 520)
    }

    /// The destinations with files, in order.
    private var destinations: [DropDestination] {
        dropped.counts.keys.sorted()
    }

    /// One icon + bold title + explanation (none for videos), and an Open
    /// button for an app.
    private func row(_ destination: DropDestination, count: Int) -> some View {
        let words = Self.words(for: destination, count: count)
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: words.symbol)
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(words.title).font(.headline)
                if let text = words.text {
                    Text(text).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let bundleID = destination.appBundleID, let app = words.app {
                Button("Open \(app)") { Self.open(bundleID) }
            }
        }
    }

    /// A row's wording.
    private static func words(for destination: DropDestination, count: Int)
        -> (symbol: String, title: String, text: String?, app: String?) {
        switch destination {
        case .music:
            return ("music.note", count == 1 ? "1 song: add it to Music" : "\(count) songs: add them to Music",
                    "In the Music app, choose File › Import….",
                    "Music")
        case .books:
            return ("book.closed", count == 1 ? "1 audiobook: add it to Books" : "\(count) audiobooks: add them to Books",
                    "In the Books app, choose File › Add to Library….",
                    "Books")
        case .photos:
            return ("photo.on.rectangle", count == 1 ? "1 picture: add it to Photos" : "\(count) pictures: add them to Photos",
                    "In the Photos app, choose File › Import….",
                    "Photos")
        case .video:
            return ("film", count == 1 ? "1 video isn't synced" : "\(count) videos aren't synced",
                    nil,
                    nil)
        case .other:
            return ("doc", count == 1 ? "1 other file isn't synced" : "\(count) other files aren't synced",
                    "QueueSync syncs songs, audiobooks, podcasts and photos.",
                    nil)
        }
    }

    /// Opens an Apple app by bundle ID. Does nothing if it isn't installed.
    private static func open(_ bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

#Preview {
    DroppedMediaSheet(dropped: DroppedFiles(counts: [.music: 12, .photos: 1, .video: 2]))
}
