//
//  KindNeedsFirmwareView.swift
//  QueueSync › Views
//
//  PURPOSE
//  What a device-page tab shows when the card's firmware doesn't hold
//  that kind of content but another firmware of the player does: "Audiobook
//  Sync Needs Q2 Pod", why, and (in builds that can't install firmware)
//  where to read how to get it. Every word comes from the profile.
//
//  HOW IT FITS
//  Used by the Audiobooks, Podcasts and Photos tabs in place of their
//  content when `profile` lacks the kind's block.
//

import SwiftUI

/// A tab's content for a kind only another firmware holds.
struct KindNeedsFirmwareView: View {

    let kind: ContentKind
    let profile: DeviceProfile

    var body: some View {
        ContentUnavailableView {
            Label(profile.needsFirmwareTitle(for: kind), systemImage: kind.symbolName)
        } description: {
            Text(profile.needsFirmwareExplanation(for: kind))
        } actions: {
            // The App Store build can't install firmware: say where to read how.
            if !BuildFeatures.installsFirmware {
                ForEach(profile.firmwaresHoldingKind[kind] ?? [], id: \.self) { name in
                    if let url = profile.firmwareHowToGetURLs[name] {
                        Link("How to Get \(name)", destination: url)
                    }
                }
            }
        }
    }
}
