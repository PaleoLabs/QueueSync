//
//  CapacityBarView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The Finder-style capacity bar at the bottom of the Music tab: one bar
//  split into coloured parts (files not from QueueSync, your synced music,
//  audiobooks, podcast episodes and photos, what's no longer selected, what the
//  sync would add, what it would free by making files smaller, free space,
//  the space the player keeps free, striped, #256, and in red what doesn't
//  fit, #142: red stripes on Reserved for what reaches into it, a solid
//  part past the card's end for what's more than the card holds),
//  a legend with sizes (hover an item for what it means), and a warning
//  when the selection won't fit. When the card can't be read it shows only
//  used and free space, with a short note to grant access (their tooltips
//  say more). The same while QueueSync's record of the card is still read
//  ("Calculating…") or if it couldn't be read (a note), #173.
//
//  HOW IT FITS
//  `DeviceMusicView` builds a `CapacityEstimate` (Core) from the card's
//  manifest, free space and the current selection, and passes it here.
//  This view only draws it.
//

import SwiftUI

/// Draws a `CapacityEstimate` as a segmented bar with a legend.
struct CapacityBarView: View {

    let estimate: CapacityEstimate

    /// The drive, as `PlayerWording.drive` says it: "card" or "built-in
    /// memory".
    let drive: String

    /// One coloured part of the bar.
    private struct Segment: Identifiable {
        let id: String
        let label: String
        /// Its width in the bar.
        let bytes: Int64
        let color: Color
        /// Shown when hovering over the legend item, if set.
        var help: String? = nil
        /// Also shown when hovering over the part itself, and read by
        /// VoiceOver: only the Over part, which is something to fix.
        var isFlagged = false
        /// Diagonal stripes in this colour over `color` (Reserved, #256).
        var stripes: Color? = nil
        /// The size in the legend, when it isn't `bytes`: Reserved and Over
        /// give their whole size, wherever they're drawn.
        var legendBytes: Int64? = nil
        /// How much of the part's left is covered by Over's red stripes.
        var overInside: Int64 = 0

        var shownBytes: Int64 { legendBytes ?? bytes }
    }

    /// Red stripes for the part of Over that reaches into Reserved.
    private static let overStripes = (line: Color.red, background: Color.red.opacity(0.18))

    /// Over's tooltip and VoiceOver label: how much doesn't fit, and how
    /// much of that is the space kept free (#256).
    private var overHelp: String {
        let size = Self.format(estimate.overBytes)
        if estimate.overInReservedBytes > 0 && estimate.overPastEndBytes > 0 {
            return "\(size) more than fits: \(Self.format(estimate.overPastEndBytes)) more than the \(drive) holds, plus the \(Self.format(estimate.reservedBytes)) kept free for the player (Reserved). Deselect about that much to sync."
        }
        if estimate.overInReservedBytes > 0 {
            return "Your selection reaches \(size) into the space kept free for the player (Reserved). Deselect about that much to sync."
        }
        return "\(size) more than fits on the \(drive). Deselect about that much to sync."
    }

    /// The part of the selection that doesn't fit (#142), red, drawn past
    /// the card's end only for what's more than the card holds; the rest
    /// is red stripes on Reserved. `nil` if it fits, counting what the sync
    /// removes first.
    private var overSegment: Segment? {
        guard estimate.overBytes > 0 else { return nil }
        switch estimate.fit {
        case .fits:
            return nil
        case .doesNotFit:
            return Segment(id: "over", label: "Over", bytes: estimate.overPastEndBytes, color: .red,
                           help: overHelp, isFlagged: true, legendBytes: estimate.overBytes)
        }
    }

    /// The parts, in Finder's left-to-right order. Empty parts are dropped.
    private var segments: [Segment] {
        // QueueSync's record isn't read yet, or is damaged (#173): only
        // used and free space are known.
        if estimate.isCardReadable && estimate.record != .known {
            let help = estimate.record == .reading
                ? "QueueSync is still reading its record of this \(drive). What a sync would add shows once it's read."
                : estimate.record == .fromQ2Sync ? fromQ2SyncText : recordUnreadableHelp
            return [
                Segment(id: "used", label: "Used", bytes: estimate.otherBytes, color: .gray, help: help),
                Segment(id: "free", label: "Free", bytes: estimate.freeBytes, color: .secondary.opacity(0.15), help: help),
            ].filter { $0.bytes > 0 }
        }
        guard estimate.isCardReadable else {
            let unreadable = "QueueSync can't read this \(drive), so it can't show what's on it or what a sync would add. Allow access in the General tab."
            return [
                Segment(id: "used", label: "Used", bytes: estimate.otherBytes, color: .gray, help: unreadable),
                Segment(id: "free", label: "Free", bytes: estimate.freeBytes, color: .secondary.opacity(0.15), help: unreadable),
            ].filter { $0.bytes > 0 }
        }
        var otherHelp = "Everything else on the \(drive): the player's own data (its library and settings, say), playlists and album covers, and any music copied there another way."
        if estimate.mayIncludeOwnMusic {
            otherHelp += " Songs copied another way that match your library are kept at the next sync, not copied again, so less may be added; the sync preview checks exactly."
        }
        let parts: [Segment?] = [
            Segment(id: "music", label: "Music", bytes: estimate.selectedMusicBytes, color: .blue,
                    help: "The music you've selected, on the \(drive) or still to be copied."),
            Segment(id: "audiobooks", label: "Audiobooks", bytes: estimate.audiobookBytes, color: .purple,
                    help: "Audiobooks QueueSync copied to the \(drive)."),
            Segment(id: "podcasts", label: "Podcasts", bytes: estimate.podcastBytes, color: .teal,
                    help: "Podcast episodes QueueSync copied to the \(drive)."),
            Segment(id: "photos", label: "Photos", bytes: estimate.photoBytes, color: .orange,
                    help: "Photos QueueSync copied to the \(drive)."),
            // Less what the new songs take: removed before they're copied.
            Segment(id: "deselected", label: "Not selected", bytes: estimate.deselectedShownBytes, color: .blue.opacity(0.4),
                    help: "What's on the \(drive) but no longer selected. The next sync removes it."),
            // Only what fits; the rest is the Over part at the end (#142).
            Segment(id: "add", label: "To add", bytes: estimate.toAddFittingBytes, color: .green,
                    help: estimate.overBytes > 0
                        ? "What the next sync will copy to the \(drive), as much as fits. The rest is Over."
                        : "What the next sync will copy to the \(drive)."),
            // Space a sync frees by making files smaller (#126), next to
            // what it adds.
            Segment(id: "free-up", label: "To free", bytes: estimate.toFreeShownBytes, color: .orange.opacity(0.35),
                    help: "Space the next sync frees: songs converted smaller (General tab), and photos copied at full size by an earlier version redone at screen size."),
            // "Other", as in Finder: everything that isn't a song in Queue-
            // Sync's record. Not all of it is from elsewhere (playlists,
            // covers and QueueSync's own record count here too).
            Segment(id: "other", label: "Other", bytes: estimate.otherBytes, color: .yellow, help: otherHelp),
            // Without To free, Not selected and Reserved, which have their
            // own parts, so the parts add up to the card.
            Segment(id: "free", label: "Free", bytes: estimate.freeShownBytes,
                    color: .secondary.opacity(0.15),
                    help: freeHelp),
            // The space the player keeps free, at the card's end (#256),
            // always in the legend; what reaches into it is red stripes.
            Segment(id: "reserved", label: "Reserved", bytes: estimate.reservedShownBytes,
                    color: .secondary.opacity(0.12),
                    help: "Space QueueSync always leaves free on the \(drive) for the player's own use.",
                    stripes: .gray.opacity(0.55), legendBytes: estimate.reservedBytes,
                    overInside: estimate.overInReservedBytes),
            // Past the card's end, as in #142's sketch: the bar then shows
            // how much is more than the card holds.
            overSegment,
        ]
        return parts.compactMap { $0 }.filter { $0.shownBytes > 0 }
    }

    private var freeHelp: String {
        let besides = [estimate.toFreeBytes > 0 ? "what it frees (To free)" : nil,
                       estimate.reservedBytes > 0 ? "the space kept free for the player (Reserved)" : nil]
            .compactMap { $0 }
        return besides.isEmpty
            ? "Space left on the \(drive) after the next sync."
            : "Space left on the \(drive) after the next sync, besides \(besides.joined(separator: " and "))."
    }

    /// A part's colour, striped for Reserved.
    @ViewBuilder
    private static func fill(_ color: Color, stripes: Color?) -> some View {
        if let stripes {
            Stripes(line: stripes, background: color)
        } else {
            Rectangle().fill(color)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            bar
            legend
            status
        }
        .accessibilityElement(children: .combine)
    }

    /// The bar itself. `GeometryReader` gives us the available width so
    /// each part can be sized in proportion to its bytes.
    private var bar: some View {
        GeometryReader { geometry in
            // Over and Reserved can be in the legend with nothing to draw.
            let parts = segments.filter { $0.bytes > 0 }
            let widths = CapacityBarLayout.widths(of: parts.map(\.bytes), in: geometry.size.width, spacing: 1)
                .map { CGFloat($0) }
            // Over's tooltip and label go on its red stripes only when it
            // has no solid part of its own.
            let overHasPart = parts.contains { $0.id == "over" }
            HStack(spacing: 1) {
                ForEach(Array(parts.enumerated()), id: \.element.id) { index, segment in
                    ZStack(alignment: .leading) {
                        Self.fill(segment.color, stripes: segment.stripes)
                            .modifier(OptionalHelp(text: segment.isFlagged ? segment.help : nil))
                            .accessibilityLabel(segment.isFlagged ? Text(segment.help ?? segment.label) : Text(""))
                            .accessibilityHidden(!segment.isFlagged)
                        if segment.overInside > 0 {
                            Stripes(line: Self.overStripes.line, background: Self.overStripes.background)
                                .frame(width: max(2, widths[index] * CGFloat(segment.overInside) / CGFloat(segment.bytes)))
                                .modifier(OptionalHelp(text: overHasPart ? nil : overHelp))
                                .accessibilityLabel(Text(overHelp))
                                .accessibilityHidden(overHasPart)
                        }
                    }
                    .frame(width: widths[index])
                }
            }
            .frame(width: geometry.size.width, alignment: .leading)
        }
        .frame(height: 18)
        // Clipped here, at the bar's own size: clipping only the parts let
        // them run past the border when they added up to more than it.
        .clipShape(.rect(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
        // Lets a button beside this view line up with the bar, not with
        // the middle of the bar, legend and notes together.
        .alignmentGuide(.capacityBarCenter) { $0[VerticalAlignment.center] }
    }

    /// Coloured dots with labels and sizes, e.g. "● Music 266.6 MB".
    /// While the record is read, "Calculating…" ends the row, in the
    /// legend's own line so nothing moves when it goes (#173). With many
    /// items the gaps shrink before anything wraps: a second line moved the
    /// whole bottom row up when Revert appeared (#273).
    private var legend: some View {
        ViewThatFits(in: .horizontal) {
            legendRow(spacing: 14).fixedSize()
            legendRow(spacing: 10).fixedSize()
            legendRow(spacing: 6, itemSpacing: 3).fixedSize()
            // Narrower than all of them: the sizes wrap, none is cut off.
            legendRow(spacing: 6, itemSpacing: 3)
        }
        .font(.caption)
    }

    private func legendRow(spacing: CGFloat, itemSpacing: CGFloat = 4) -> some View {
        HStack(spacing: spacing) {
            ForEach(segments) { segment in
                HStack(spacing: itemSpacing) {
                    Self.fill(segment.color, stripes: segment.stripes)
                        .frame(width: 8, height: 8)
                        .clipShape(Circle())
                    Text(segment.label).foregroundStyle(.primary)
                    Text(Self.format(segment.shownBytes)).foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
                .modifier(OptionalHelp(text: segment.help))
            }
            if estimate.isCardReadable && estimate.record == .reading {
                HStack(spacing: itemSpacing) {
                    ProgressView().controlSize(.mini)
                    Text("Calculating…").foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Why the bar shows only used and free space on a card from Q2 Sync.
    private var fromQ2SyncText: String { ManifestError.setUpByQ2Sync(drive: drive).localizedDescription }

    /// Why the bar shows only used and free space when the record is damaged.
    private var recordUnreadableHelp: String {
        "QueueSync couldn't read its record of what it put on this \(drive), so it can't show what's on it or what a sync would add."
    }


    /// Things to act on: the card can't be read, or the selection doesn't
    /// fit. Explanations of what each part means are tooltips on the
    /// legend, so they don't add a row.
    @ViewBuilder
    private var status: some View {
        // Stays visible (it's something to fix); the longer why is the
        // Used / Free tooltip.
        if !estimate.isCardReadable {
            Label("QueueSync can't read this \(drive). Allow access in the General tab.",
                  systemImage: "lock")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if estimate.record == .unreadable {
            Label("QueueSync couldn't read its record of this \(drive).", systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.secondary)
                .help(recordUnreadableHelp)
        } else if estimate.record == .fromQ2Sync {
            Label("QueueSync can't sync this \(drive) yet.", systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.secondary)
                .help(fromQ2SyncText)
        }
        switch estimate.fit {
        case .fits:
            EmptyView()
        case .doesNotFit(let shortBy):
            Label("Your selection doesn't fit on the \(drive). Deselect about \(Self.format(shortBy)).",
                  systemImage: "xmark.octagon.fill")
                .font(.caption)
                .foregroundStyle(.red)
        }
    }

    private static func format(_ bytes: Int64) -> String {
        bytes.formatted(ByteCountFormatStyle(style: .file))
    }
}

#Preview {
    CapacityBarView(estimate: CapacityEstimate(
        totalBytes: 256_000_000_000, freeBytes: 230_000_000_000,
        selectedMusicBytes: 20_000_000_000, deselectedMusicBytes: 2_000_000_000,
        otherBytes: 4_000_000_000, toAddBytes: 8_000_000_000, fit: .fits), drive: PlayerWording.drive(nil))
        .padding()
        .frame(width: 600)
}

#Preview("Doesn't fit") {
    CapacityBarView(estimate: CapacityEstimate(
        totalBytes: 32_000_000_000, freeBytes: 6_000_000_000,
        selectedMusicBytes: 20_000_000_000, deselectedMusicBytes: 2_000_000_000,
        otherBytes: 4_000_000_000, toAddBytes: 9_100_000_000,
        fit: .doesNotFit(shortBy: 1_110_000_000), overBytes: 1_110_000_000), drive: PlayerWording.drive(nil))
        .padding()
        .frame(width: 600)
}

#Preview("Reaches into Reserved") {
    // A 535.8 MB card, 499.8 MB free, 200 MB kept free, 360.3 MB to add,
    // 33 MB deselected (#256).
    CapacityBarView(estimate: CapacityEstimate(
        totalBytes: 535_800_000, freeBytes: 499_800_000,
        selectedMusicBytes: 0, deselectedMusicBytes: 33_000_000,
        otherBytes: 3_000_000, toAddBytes: 360_300_000,
        fit: .doesNotFit(shortBy: 27_500_000), overBytes: 27_500_000,
        reservedBytes: 200_000_000), drive: PlayerWording.drive(nil))
        .padding()
        .frame(width: 600)
}

/// Diagonal stripes over a background colour: the bar's Reserved part and
/// the red of Over reaching into it (#256).
private struct Stripes: View {
    let line: Color
    let background: Color

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(background))
            var path = Path()
            var x = -size.height
            while x < size.width + size.height {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += 5
            }
            context.stroke(path, with: .color(line), lineWidth: 1.5)
        }
        // A canvas draws past its frame: keep the stripes in their part.
        .clipped()
    }
}

/// A tooltip only when there's text (an empty `.help("")` can still show
/// an empty tooltip).
private struct OptionalHelp: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        if let text { content.help(text) } else { content }
    }
}

extension VerticalAlignment {

    /// The middle of `CapacityBarView`'s bar (not its legend or notes).
    private enum CapacityBarCenter: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    /// Lines things up with the middle of the capacity bar, as Finder's
    /// Sync button is (use in an `HStack` beside a `CapacityBarView`).
    static let capacityBarCenter = VerticalAlignment(CapacityBarCenter.self)
}
