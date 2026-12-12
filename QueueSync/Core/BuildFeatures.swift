//
//  BuildFeatures.swift
//  QueueSync › Core
//
//  PURPOSE
//  The one place that says what this build of QueueSync has. There is
//  one build, the direct download (Developer ID): the Debug and Release
//  configurations, scheme "QueueSync".
//
//  Three Swift compilation conditions, set per configuration in the
//  project, decide what's compiled in:
//    • FIRMWARE_INSTALL: Install Firmware…, firmware update checks, and
//      everything that downloads, checks or places firmware. Set in
//      Debug and Release. Kept as a switch so firmware installs can be
//      turned off in one place if they ever have to be: removing it from
//      the project leaves all that code out of the app.
//    • UPDATE_CHECK: Check for Updates… and the automatic check for new
//      versions of QueueSync. No build sets it yet: the direct download's
//      release feed isn't chosen.
//    • CATALOG_UPDATE: downloading the published player catalog daily, so
//      new and corrected players arrive without a release (#50,
//      docs/PLAYERS.md §16.5). Set in Debug and Release.
//  The code is left out at its files and call sites with `#if`, not
//  switched off at run time, so a build without a flag has none of it.
//
//  HOW IT FITS
//  The constants below are for wording and links that depend on the
//  flags. `swift test` (Package.swift) sets every flag, so the tests
//  cover everything.
//

import Foundation

/// What this build of QueueSync includes.
enum BuildFeatures {

    /// `true` in builds that can download and put firmware on the card
    /// (FIRMWARE_INSTALL).
    #if FIRMWARE_INSTALL
    static let installsFirmware = true
    #else
    static let installsFirmware = false
    #endif
}
