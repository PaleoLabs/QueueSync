//
//  ContentHealthCheck.swift
//  QueueSync › Core › Library
//
//  PURPOSE
//  The "OK to sync" checks for Apple Books, the Podcasts app and Photos, the
//  counterparts of the Music library's `LibraryHealthCheck`, plus the
//  "Read in 4s" wording shared by the sidebar footers.
//
//  WHY IT MATTERS
//  A Books folder that can't be reached, or a Podcasts app whose database
//  is gone, can look like "no books" or "no episodes". A sync would then
//  remove everything of that kind from the card. When a check fails, the
//  sync leaves that kind as it is on the card instead (`SyncCoordinator`).
//
//  HOW IT FITS
//  `AppleBooksSource` and `ApplePodcastsSource` call these through their
//  `health` methods. The footers show the result; `SyncCoordinator` acts on it.
//

import Foundation

/// Decides whether the audiobooks read from Apple Books can be trusted.
enum AudiobookHealthCheck {

    /// Checks Apple Books' folder. Books with missing files don't count,
    /// however many: they're listed under Can't Sync and their copies on the
    /// card stay (#322).
    ///
    /// - Parameters:
    ///   - folder: Apple Books' folder, which must be reachable.
    ///   - fileManager: Injectable for tests.
    /// - Returns: `.healthy`, or `.unsafe` with the reason.
    /// - Side effects: None. Only checks whether the folder exists.
    static func evaluate(folder: URL, fileManager: FileManager = .default) -> LibraryHealth {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .unsafe("Apple Books' folder isn't available, so QueueSync can't tell which audiobooks you have.")
        }
        return .healthy
    }
}

/// Decides whether the Podcasts app's downloads can be trusted.
enum PodcastHealthCheck {

    /// Checks the Podcasts app's folder.
    ///
    /// An empty episode list is still trusted: the Podcasts app deletes
    /// played downloads by default, so "nothing downloaded" is normal.
    ///
    /// - Parameters:
    ///   - folder: The Podcasts app's folder (the one access was allowed to).
    ///   - fileManager: Injectable for tests.
    /// - Returns: `.healthy`, or `.unsafe` with the reason.
    /// - Side effects: None. Only checks that two items exist.
    static func evaluate(folder: URL, fileManager: FileManager = .default) -> LibraryHealth {
        let database = folder.appending(path: ApplePodcastsSource.databasePath)
        guard fileManager.isReadableFile(atPath: database.path) else {
            return .unsafe("The Podcasts app's database can't be opened, so QueueSync can't tell which episodes you have.")
        }
        var isDirectory: ObjCBool = false
        let downloads = folder.appending(path: ApplePodcastsSource.downloadsPath, directoryHint: .isDirectory)
        guard fileManager.fileExists(atPath: downloads.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .unsafe("The Podcasts app's downloads folder isn't there, so QueueSync can't tell which episodes you have.")
        }
        return .healthy
    }
}

/// Decides whether the Photos library just read can be trusted.
enum PhotoHealthCheck {

    /// Why the card's photos were left alone when Photos had none. Worded
    /// for limited access too, where Photos may have some.
    static let emptyReason = "QueueSync found no photos in your Photos library."

    /// Checks the Photos library.
    ///
    /// An empty library is healthy (a new Mac, or a Mac that keeps no
    /// photos), but a sync never removes photos because of one:
    /// `PhotoPlanner.plan` leaves the card's alone, and says `emptyReason`
    /// (#324).
    ///
    /// - Parameter isAllowed: Access to Photos is allowed (fully, or for
    ///   the photos the user picked).
    /// - Returns: `.healthy`, or `.unsafe` with the reason.
    /// - Side effects: None.
    static func evaluate(isAllowed: Bool) -> LibraryHealth {
        guard isAllowed else {
            return .unsafe("QueueSync isn't allowed to read your Photos library, so it can't tell which photos you have.")
        }
        return .healthy
    }
}

/// Why a library can't be read, in the few words the sidebar's narrow boxes
/// have room for (#296). The same for every kind.
enum LibraryReadProblem: Equatable, Sendable {

    /// Access is turned off in System Settings (Music and Photos).
    case accessOff(message: String)
    /// Anything else that went wrong while reading it.
    case unreadable(message: String)

    /// The full message, for the hover tip.
    var message: String {
        switch self {
        case .accessOff(let message), .unreadable(let message): return message
        }
    }

    /// Beside the kind's name on a player's General tab.
    var lineText: String {
        switch self {
        case .accessOff: return "access is off"
        case .unreadable: return "couldn't be read"
        }
    }

    /// In the kind's own box, e.g. "Access to Music is off".
    func boxText(for kind: ContentKind) -> String {
        switch self {
        case .accessOff: return "Access to \(kind.title) is off"
        case .unreadable: return "\(kind.title) couldn't be read"
        }
    }
}

/// How long reading a library took, for the sidebar footers.
enum ReadTimeWording {

    /// "Read in 4s", or one decimal under a second: "Read in 0.4s".
    ///
    /// - Parameters:
    ///   - duration: How long the read took.
    ///   - locale: For the decimal separator. Injectable for tests.
    static func text(_ duration: Duration, locale: Locale = .current) -> String {
        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        if seconds < 0.95 {
            // At least 0.1s, so a very fast read never says "0.0s".
            let tenths = max(0.1, (seconds * 10).rounded() / 10)
            return "Read in \(tenths.formatted(.number.precision(.fractionLength(1)).locale(locale)))s"
        }
        return "Read in \(Int(seconds.rounded()))s"
    }
}
