//
//  WelcomeWording.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The words of the welcome sheet (#108): three short pages saying what
//  QueueSync is, how it works, and that your libraries are never changed.
//
//  HOW IT FITS
//  `WelcomeSheet` shows `pages` in order. They're here, beside the Connect
//  page's words, because the first page names a few players' makers, which
//  views may not (`WordingTests`). `WelcomeWordingTests` checks that the
//  catalog really has those makers.
//

import Foundation

/// One page of the welcome sheet.
struct WelcomePage: Equatable {

    /// One icon, bold title and explanation.
    struct Point: Equatable {
        /// An SF Symbol.
        let symbol: String
        let title: String
        let text: String
    }

    /// The SF Symbol beside the title, or `nil` for the app's own icon.
    let symbol: String?
    let title: String
    /// A line under the title, if any.
    var introduction: String?
    let points: [Point]
}

/// The welcome sheet's pages.
enum WelcomeWording {

    /// The makers the first page names, as the player list names them.
    static let makers = ["Shanling", "HiBy", "FiiO", "Sony"]

    /// Every page, in order. The last is the one to acknowledge.
    static let pages = [welcome, howItWorks, beforeYouStart]

    private static let welcome = WelcomePage(
        symbol: nil,
        title: "Welcome to QueueSync",
        introduction: "Sync the music, audiobooks, podcasts and photos on your Mac to your music player, the way Finder syncs an iPod.",
        points: [
            .init(symbol: "square.stack.3d.up",
                  title: "Uses the apps you already have",
                  text: "Your library stays in Music, Books, Podcasts and Photos. To put something on your player, add it there first."),
            .init(symbol: "headphones",
                  title: "Made for music players",
                  text: "QueueSync knows players from \(makers.joined(separator: ", ")) and others, and iPods running Rockbox. Yours isn't listed? The custom player wizard walks you through adding it, and works with most players that show up on your Mac as a drive."),
            .init(symbol: "music.note",
                  title: "For your own files",
                  text: "Sync music you've ripped, downloaded or bought DRM-free. Copy-protected items, such as Apple Music subscription songs, can't be copied, and QueueSync shows you which ones."),
        ])

    private static let howItWorks = WelcomePage(
        symbol: "arrow.triangle.2.circlepath",
        title: "How It Works",
        points: [
            .init(symbol: "checklist",
                  title: "Choose what to sync",
                  text: "Make your choices on your player's page, then click Apply."),
            .init(symbol: "eye",
                  title: "Review every change",
                  text: "When you click Sync, you see what will be added, updated or removed before anything is copied."),
            .init(symbol: "waveform",
                  title: "Play more of your library",
                  text: "QueueSync can convert songs your player can't play. Your originals stay as they are."),
            .init(symbol: "sidebar.left",
                  title: "See what's on your player",
                  text: "Browse your library in the sidebar, even when your player isn't connected."),
        ])

    private static let beforeYouStart = WelcomePage(
        symbol: "lock.shield",
        title: "Before You Start",
        points: [
            .init(symbol: "music.note.house",
                  title: "Your libraries are never changed",
                  text: "QueueSync only reads Music, Books, Podcasts and Photos. It never changes, moves or deletes anything in them. Scripts you add yourself can make changes QueueSync doesn't."),
            .init(symbol: "externaldrive.badge.timemachine",
                  title: "Keep a backup anyway",
                  text: "Backups are best practice regardless of which apps you use. Please make sure you have a backup of your Mac (with Time Machine or another method) before you continue."),
        ])
}
