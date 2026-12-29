//
//  SyncReviewSetting.swift
//  QueueSync › App
//
//  PURPOSE
//  Whether a sync you start shows Ready to Sync first (#247). Chosen from
//  the menu on the player page's Sync button, which also goes ahead with it
//  at once (#412), and remembered:
//
//      ✓ Review & Sync   Ready to Sync shows before every sync (the start)
//        Sync Now        syncs straight away; Ready to Sync still shows,
//                        saying why, when something needs you
//
//  One choice for every player, for Sync and Apply alike. The button reads
//  "Sync…" / "Apply…" while reviewing (it opens a sheet) and "Sync" /
//  "Apply" otherwise; the other ways to start a sync (Player menu, the
//  sidebar row, the Dock and the menu bar) read "Review & Sync…" or "Sync
//  Now" and follow the same choice. Automatic syncs are unchanged.
//
//  HOW IT FITS
//  `DeviceSyncBar` shows and changes it; `AutoSyncController.startSync`
//  reads it; with Sync Now the check is `AutoSyncPolicy.decide` with
//  `startedByYou`.
//

import Foundation

/// The remembered Review & Sync / Sync Now choice (#247).
enum SyncReviewSetting {

    /// Where the choice is kept: `true` (or unset) is Review & Sync.
    static let key = "reviewBeforeSync"

    /// The menu's names for the two choices.
    static let reviewTitle = "Review & Sync"
    static let syncNowTitle = "Sync Now"

    /// `true` while Review & Sync is chosen (the start).
    static var reviewsFirst: Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? true
    }

    /// The name of a menu item that starts a sync: "Review & Sync…" (it
    /// opens Ready to Sync) or "Sync Now".
    static func menuItemTitle(reviewsFirst: Bool) -> String {
        reviewsFirst ? "\(reviewTitle)…" : syncNowTitle
    }

    /// How Sync Complete says to see the extra files a sync left without
    /// Ready to Sync: "click Done, then Sync".
    static var howToReview: String {
        reviewsFirst ? "click Done, then Sync"
            : "click Done, then choose \(reviewTitle) from the Sync button's menu"
    }
}
