//
//  BuildFeatures.swift
//  QueueSync › Core
//
//  PURPOSE
//  The one place that says what this build of QueueSync has. QueueSync
//  ships as two builds from the same code:
//    • the direct download (Developer ID): the Debug and Release
//      configurations, scheme "QueueSync";
//    • the App Store build: Debug-AppStore and Release-AppStore, scheme
//      "QueueSync App Store".
//
//  Two Swift compilation conditions, set per configuration in the
//  project, decide what's compiled in:
//    • FIRMWARE_INSTALL: Install Firmware…, firmware update checks, and
//      everything that downloads, checks or places firmware. Direct
//      download only.
//    • UPDATE_CHECK: Check for Updates… and the automatic check for new
//      versions of QueueSync. No build sets it yet: the direct download's
//      release feed isn't chosen.
//  Neither is set in the App Store build. App Review inspects the binary,
//  so that code is left out at its files and call sites with `#if`, not
//  switched off at run time.
//
//  HOW IT FITS
//  The constants below are for wording and links that differ between the
//  builds. `swift test` (Package.swift) sets both flags, so the tests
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
