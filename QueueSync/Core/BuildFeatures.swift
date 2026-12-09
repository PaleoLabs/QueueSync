//
//  BuildFeatures.swift
//  QueueSync › Core
//
//  PURPOSE
//  The one place that says what this build of QueueSync has. The same
//  code makes two builds:
//    • the direct download (Developer ID), the one released: the Debug
//      and Release configurations, scheme "QueueSync";
//    • an App Store build, not released, kept so one could be:
//      Debug-AppStore and Release-AppStore, scheme "QueueSync App Store".
//
//  Three Swift compilation conditions, set per configuration in the
//  project, decide what's compiled in:
//    • FIRMWARE_INSTALL: Install Firmware…, firmware update checks, and
//      everything that downloads, checks or places firmware. Direct
//      download only.
//    • UPDATE_CHECK: Check for Updates… and the automatic check for new
//      versions of QueueSync. No build sets it yet: the direct download's
//      release feed isn't chosen.
//    • CATALOG_UPDATE: downloading the published player catalog daily, so
//      new and corrected players arrive without a release (#50,
//      docs/PLAYERS.md §16.5). Direct download only, for now (§16.10).
//  None is set in the App Store build. App Review inspects the binary,
//  so that code is left out at its files and call sites with `#if`, not
//  switched off at run time.
//
//  HOW IT FITS
//  The constants below are for wording and links that differ between the
//  builds. `swift test` (Package.swift) sets every flag, so the tests
//  cover everything. Scripts/check-app-store-build.sh checks that the App
//  Store build really leaves the code and the network entitlement out.
//

import Foundation

/// What this build of QueueSync includes.
enum BuildFeatures {

    /// `true` in builds that can download and put firmware on the card
    /// (FIRMWARE_INSTALL): the direct download.
    #if FIRMWARE_INSTALL
    static let installsFirmware = true
    #else
    static let installsFirmware = false
    #endif
}
