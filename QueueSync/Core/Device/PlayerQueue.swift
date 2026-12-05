//
//  PlayerQueue.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  The players waiting for their turn when several are plugged in at once
//  (#85). One player shows at a time; a player set to Sync Automatically
//  that's plugged in while another shows waits here, and syncs once the
//  card is free, in the order the players were plugged in. A player whose
//  turn needs you (a review stop, the firmware question) waits until the
//  others have synced, so one question doesn't hold them all up (#99).
//
//  HOW IT FITS
//  `AutoSyncController` owns the queue: `DeviceMonitor` tells it when a
//  player is plugged in without showing, and it runs the next player when
//  nothing is using the card. This type is only the bookkeeping, so it can
//  be tested on its own.
//

import Foundation

/// Players waiting to sync, in plug-in order.
struct PlayerQueue: Equatable, Sendable {

    /// What a player plugged in while another shows does now.
    enum Arrival: Equatable, Sendable {
        /// Sync Automatically: waits its turn.
        case queue
        /// Ask Me: its own "Connected" notification.
        case notify
        /// Off: nothing.
        case nothing

        init(mode: AutoSyncMode) {
            switch mode {
            case .automatic: self = .queue
            case .ask: self = .notify
            case .off: self = .nothing
            }
        }
    }

    /// Why a player is waiting, which decides what happens on its turn.
    enum Reason: Equatable, Sendable {
        /// Plugged in: its "When This Player Connects" setting runs (the
        /// firmware question first, if one is pending).
        case pluggedIn
        /// "Sync Now" was clicked while QueueSync was busy: it syncs.
        case syncNow
        /// Its automatic sync stopped for your review while others were
        /// waiting: it went to the back so they could sync (#99). On its
        /// turn it syncs again, and stops for you there.
        case review
        /// The "Did the firmware update finish?" question was due while
        /// others were waiting (#99). On its turn it's asked.
        case firmwareQuestion

        /// `true` if its turn needs you, so it waits until every player
        /// that can sync by itself has.
        var needsYou: Bool { self == .review || self == .firmwareQuestion }
    }

    /// One waiting player.
    struct Entry: Equatable, Sendable {
        /// `KnownDevice.playerKey`: one entry per player, whichever of its
        /// drives was mounted first.
        let playerKey: String
        /// A mounted drive of the player, to switch to.
        var volumeUUID: String
        var reason: Reason
    }

    /// The waiting players, first in line first.
    private(set) var entries: [Entry] = []

    var isEmpty: Bool { entries.isEmpty }

    /// `true` if a player that can sync without you is waiting.
    var hasPlayerReadyToSync: Bool { entries.contains { !$0.reason.needsYou } }

    func contains(playerKey: String) -> Bool {
        entries.contains { $0.playerKey == playerKey }
    }

    /// Adds a player at the back of the queue. One already waiting keeps
    /// its place; "Sync Now" makes it sync on its turn.
    mutating func add(playerKey: String, volumeUUID: String, reason: Reason) {
        if let index = entries.firstIndex(where: { $0.playerKey == playerKey }) {
            if reason == .syncNow && !entries[index].reason.needsYou { entries[index].reason = .syncNow }
            return
        }
        entries.append(Entry(playerKey: playerKey, volumeUUID: volumeUUID, reason: reason))
    }

    /// Drops players that are no longer plugged in.
    ///
    /// - Parameter mounted: Each plugged-in player's key, with its mounted
    ///   drives. A waiting player whose drive went but whose other drive is
    ///   still here switches to that one.
    mutating func keepOnly(mounted: [String: [String]]) {
        entries = entries.compactMap { entry in
            guard let drives = mounted[entry.playerKey], let first = drives.first else { return nil }
            var kept = entry
            if !drives.contains(entry.volumeUUID) { kept.volumeUUID = first }
            return kept
        }
    }

    /// Takes the first player in line that can sync without you, or, when
    /// none is left, the first that needs you.
    mutating func takeNext() -> Entry? {
        guard let index = entries.firstIndex(where: { !$0.reason.needsYou }) ?? entries.indices.first else { return nil }
        return entries.remove(at: index)
    }
}
