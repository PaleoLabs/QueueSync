//
//  MissingPlaylists.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Notices when Music suddenly shows no playlists at all, and a sync would
//  take playlists, or songs chosen through them, off the player because of it.
//
//  WHY IT MATTERS
//  If macOS's library service stops just before a read asks for the
//  playlists, the read comes back with every song and no playlists, and
//  nothing says it went wrong. Every playlist then looks deleted, and an
//  automatic sync would remove them without asking.
//
//  HOW IT FITS
//  `SyncCoordinator` asks after planning and keeps the answer in
//  `SyncPlan.missingPlaylists`. `AutoSyncPolicy` stops for it, and Ready to
//  Sync shows its line. It never blocks a sync: someone who really deleted
//  every playlist clicks Sync.
//

import Foundation

/// What a sync would take off the player because Music shows no playlists.
enum MissingPlaylists: Equatable, Sendable {
    /// Playlist files, and how many.
    case files(Int)
    /// Only songs: the player gets no playlist files, or they're already gone.
    case songs

    /// Checks a planned sync.
    ///
    /// - Parameters:
    ///   - plan: The planned sync.
    ///   - selection: What's chosen on the player's Music tab.
    ///   - snapshot: The library just read.
    ///   - manifest: The card's record, as read before the sync.
    ///   - profile: The player.
    /// - Returns: What would go, or `nil` if Music has playlists, or nothing
    ///   would go because it has none.
    static func check(plan: SyncPlan, selection: SyncSelection, snapshot: LibrarySnapshot,
                      manifest: SyncManifest, profile: DeviceProfile) -> MissingPlaylists? {
        // Music off: the library isn't read, and removing its songs is the
        // user's choice.
        guard selection.isEnabled, !snapshot.playlists.contains(where: { $0.kind != .folder }) else { return nil }
        let removed = plan.playlistPlan.removals

        switch selection.mode {
        case .entireLibrary:
            // Every song is chosen anyway, so only the files can go.
            return removed.isEmpty ? nil : .files(removed.count)

        case .selectedItems:
            // Only playlists still ticked: unticking one is a choice.
            let ticked = selection.playlistIDs
            let files = removed.count { ticked.contains($0.playlistID) }
            if files > 0 { return .files(files) }
            // Ticks for deleted playlists stay saved. Where the card's record
            // lists playlists, it says whether these were ever synced, so an
            // old tick doesn't stop every later sync that removes a song.
            let wereSynced = profile.playlists == nil
                ? !ticked.isEmpty
                : manifest.playlistFiles.keys.contains { ticked.contains($0) }
            // Songs gone from Music too (`.notInLibrary`) weren't lost
            // through a playlist: a failed read has every song.
            return wereSynced && plan.removals.contains { $0.reason == .notChosen } ? .songs : nil
        }
    }

    /// The line in Ready to Sync, and an automatic sync's reason to stop.
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    func line(on drive: String) -> String {
        switch self {
        case .files(let count):
            "Music shows no playlists, so this sync would remove \(pluralized(count, "playlist")) from the \(drive)."
        case .songs:
            "Music shows no playlists, so this sync may remove songs you chose through them."
        }
    }
}
