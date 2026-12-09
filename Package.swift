// swift-tools-version: 6.2
//
//  Package.swift
//  QueueSync
//
//  PURPOSE
//  This Swift Package exists only so the app's "engine" code can be unit
//  tested quickly from the command line (`swift test`) or from Xcode.
//
//  HOW IT FITS
//  The Xcode app target already compiles everything inside `QueueSync/`,
//  including `QueueSync/Core`. This package points at the *same* `Core`
//  folder (no copies), so:
//
//      QueueSync/Core/...   ← compiled into the app AND into this package
//      Tests/...          ← compiled only into the test target here
//
//  The Core folder must therefore never import SwiftUI or AppKit-only UI
//  code: it is the UI-free, testable heart of the app.
//
//  It also holds `make-players` (Tools/), which writes the built-in
//  players' BuiltInPlayers.json from PlayerDefinitions/ (#168). The app
//  never builds it.
//

import PackageDescription

/// Compiler settings shared by the library and its tests.
///
/// They mirror the Xcode app target's "Approachable Concurrency" settings so
/// the Core code behaves the same way whether it's built by Xcode or by
/// `swift test`.
let sharedSwiftSettings: [SwiftSetting] = [
    // `nonisolated async` functions run on the caller's actor unless marked
    // `@concurrent`. This matches Xcode's SWIFT_APPROACHABLE_CONCURRENCY.
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
    // Every build flag (see Core/BuildFeatures.swift), so the tests cover
    // firmware install, the update check and the catalog download. The App
    // Store build sets none; it's compile-checked with xcodebuild, not
    // tested here.
    .define("FIRMWARE_INSTALL"),
    .define("UPDATE_CHECK"),
    .define("CATALOG_UPDATE"),
]

let package = Package(
    name: "QueueSyncCore",
    platforms: [.macOS("15.0")],
    products: [
        .library(name: "QueueSyncCore", targets: ["QueueSyncCore"]),
    ],
    targets: [
        // LAME, the MP3 encoder (#130), from `Vendor/lame` (see its
        // QUEUESYNC.md). The app builds it as its own framework instead.
        .target(
            name: "LAME",
            path: "Vendor/lame",
            exclude: ["COPYING", "LICENSE", "README", "QUEUESYNC.md", "config.h", "module.modulemap"],
            sources: ["libmp3lame"],
            publicHeadersPath: "include",
            cSettings: [
                .define("HAVE_CONFIG_H"),
                .headerSearchPath("."),
                .headerSearchPath("libmp3lame"),
                .unsafeFlags(["-w"]),
            ]
        ),
        .target(
            name: "QueueSyncCore",
            dependencies: ["LAME"],
            path: "QueueSync/Core",
            // The built-in players' JSON catalog (#55). The app bundles it
            // through its `QueueSync` folder; here it's `Bundle.module`.
            resources: [.process("Players/BuiltInPlayers.json")],
            swiftSettings: sharedSwiftSettings,
            linkerSettings: [
                // Apple's read-only framework for reading the Music library.
                .linkedFramework("iTunesLibrary"),
            ]
        ),
        // Build time only (#168): makes BuiltInPlayers.json from the files
        // in PlayerDefinitions/. Not part of the app.
        .target(
            name: "PlayerSources",
            path: "Tools/PlayerSources",
            swiftSettings: sharedSwiftSettings
        ),
        .executableTarget(
            name: "make-players",
            dependencies: ["PlayerSources"],
            path: "Tools/MakePlayers",
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "QueueSyncCoreTests",
            dependencies: ["QueueSyncCore", "PlayerSources"],
            path: "Tests/QueueSyncCoreTests",
            // A tenth of a second of silence as AAC and Apple Lossless, for
            // `AudioFormatTests`: committed, since encoding isn't available
            // everywhere tests run (Claude Code's Bash sandbox).
            resources: [.copy("Fixtures/aac.m4a"), .copy("Fixtures/alac.m4a")],
            swiftSettings: sharedSwiftSettings
        ),
    ]
)
