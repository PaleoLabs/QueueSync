//
//  KindNeedsFirmwareView.swift
//  QueueSync › Views
//
//  PURPOSE
//  What a device-page tab shows when the card's firmware doesn't hold
//  that kind of content but another firmware of the player does: "Audiobook
//  Sync Needs Q2 Pod", why, and, for a firmware QueueSync can't install on
//  this player, where to read how to get it and what to do afterwards
//  (#394). Every word comes from the profile.
//  When the drive still has that kind from another firmware, it also says
//  how much and in which folder, with Show in Finder (#46). QueueSync
//  never deletes it: the user does that in Finder, or keeps it for
//  switching back.
//
//  HOW IT FITS
//  Used by the Audiobooks, Podcasts and Photos tabs in place of their
//  content when `profile` lacks the kind's block. What's left comes from
//  `DeviceMonitor.cardLeftovers`.
//

import AppKit
import SwiftUI

/// A tab's content for a kind only another firmware holds.
struct KindNeedsFirmwareView: View {

    let kind: ContentKind
    let profile: DeviceProfile
    /// What another firmware left of this kind on the drive, if anything.
    var leftover: LeftoverContent? = nil
    /// The drive's root (with access), for Show in Finder.
    var driveRoot: URL? = nil

    var body: some View {
        ContentUnavailableView {
            Label(profile.needsFirmwareTitle(for: kind), systemImage: kind.symbolName)
        } description: {
            Text(profile.needsFirmwareExplanation(for: kind))
            if let leftover {
                Text(LeftoverContentFinder.tabMessage(leftover, current: profile))
            }
        } actions: {
            // Actions go side by side unless stacked.
            VStack(spacing: 12) {
                if let leftover, let driveRoot {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting(
                            [driveRoot.appending(path: leftover.folder, directoryHint: .isDirectory)])
                    }
                    // Without this it's as wide as the line below.
                    .fixedSize()
                }
                // A firmware QueueSync can't install here: where to read how, and what to do then.
                ForEach(profile.firmwaresToGet(for: kind)) { firmware in
                    VStack {
                        Link(firmware.linkTitle, destination: firmware.url)
                        Text(firmware.nextStep)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            // Wraps; without this it's cut off with "…".
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}
