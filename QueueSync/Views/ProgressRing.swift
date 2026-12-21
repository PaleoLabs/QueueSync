//
//  ProgressRing.swift
//  QueueSync › Views
//
//  PURPOSE
//  The circular progress shown while a library or the card is read (#232):
//  a grey track and an accent arc with rounded ends, from 12 o'clock
//  clockwise, with the percentage inside at the large size. Plus the two
//  layouts that use it: the centred one (sync sheet, Photos placeholders)
//  and the sidebar footer's.
//
//  HOW IT FITS
//  Used by `SyncSheet`, `PhotoReadProgressView`, `AudiobookReadProgressView`,
//  `PodcastReadProgressView`, `LibraryNotReadView`, `LibraryStatusView`,
//  `AudiobookStatusView`, `PodcastStatusView` and `PhotoStatusView` (#235).
//  Reads without a count keep a
//  spinner in the ring's place. The main sync bar (`SyncProgressView`)
//  stays horizontal.
//

import SwiftUI

/// A ring that fills clockwise as `fraction` goes from 0 to 1.
struct ProgressRing: View {

    /// How far along, 0 to 1.
    var fraction: Double
    /// Across, in points.
    var size: CGFloat
    /// The ring's line width.
    var line: CGFloat
    /// The percentage inside (only at the large size).
    var showsPercent = false

    /// The large size: the sync sheet and the centred placeholders.
    static let largeSize: CGFloat = 64
    /// The sidebar footer's size.
    static let smallSize: CGFloat = 22

    private var clamped: Double { max(0, min(1, fraction)) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.25), lineWidth: line)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.2), value: clamped)
            if showsPercent {
                Text("\(Int(clamped * 100))%")
                    .font(.system(size: 15, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
        }
        // The line is drawn on the circle's edge: keep it inside the frame.
        .padding(line / 2)
        .frame(width: size, height: size)
        // VoiceOver reads it as `ProgressView` does.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int(clamped * 100)) percent")
    }
}

/// The ring and its percentage in a 64-point slot, or a spinner centred in
/// that slot before there's a count; then the title, the count in
/// secondary, and an optional quieter note. The sync sheet's steps and the
/// Photos placeholders.
struct ReadingProgressView: View {

    let title: String
    /// "4,120 of 10,300 songs", once there's a count.
    var count: String?
    /// How far along, once there's a count; `nil` shows a spinner.
    var fraction: Double?
    /// A side note under the status, in caption size.
    var note: String?

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                if let fraction {
                    ProgressRing(fraction: fraction, size: ProgressRing.largeSize, line: 5, showsPercent: true)
                } else {
                    ProgressView()
                }
            }
            .frame(width: ProgressRing.largeSize, height: ProgressRing.largeSize)
            VStack(spacing: 2) {
                Text(title)
                if let count {
                    Text(count)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
            if let note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
        }
    }
}

/// "Reading Apple Books…": a spinner, then the ring and the count (#235).
/// Used by the sidebar's Audiobooks browser, a player page's Audiobooks
/// tab and the sync sheet, so it looks the same in all three (copies
/// `PhotoReadProgressView`).
struct AudiobookReadProgressView: View {
    let progress: AudiobookReadProgress?

    var body: some View {
        ReadingProgressView(title: AudiobookReadProgress.title, count: progress?.countLine,
                            fraction: progress?.fraction)
    }
}

/// "Reading the Podcasts app…": a spinner, then the ring and the count
/// once episode lengths are read (#235). Used like
/// `AudiobookReadProgressView`.
struct PodcastReadProgressView: View {
    let progress: PodcastReadProgress?

    var body: some View {
        ReadingProgressView(title: PodcastReadProgress.title, count: progress?.countLine,
                            fraction: progress?.fraction)
    }
}

/// The sidebar footer's read: a small spinner, or once there's a count the
/// 22-point ring, beside the title and the count in secondary.
struct SidebarReadingStatus: View {

    let title: String
    var count: String?
    var fraction: Double?

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                if let fraction {
                    ProgressRing(fraction: fraction, size: ProgressRing.smallSize, line: 3)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .frame(width: ProgressRing.smallSize, height: ProgressRing.smallSize)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let count {
                    Text(count)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
