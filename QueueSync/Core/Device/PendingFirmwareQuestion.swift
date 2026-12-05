//
//  PendingFirmwareQuestion.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  "Did the Firmware Update Finish?" is asked once per plug-in (#101).
//  Switching back to a player that's still plugged in doesn't ask again,
//  whether it was answered "Not Yet" or left unanswered; unplugging it and
//  plugging it in again does.
//
//  HOW IT FITS
//  `FirmwareInstaller` holds one and consults it in
//  `askAboutPendingIfNeeded`; `AutoSyncController` reports each plug-in
//  (the player that shows, and one plugged in while another shows).
//

import Foundation

/// Which plugged-in players have been asked about their pending firmware
/// since they were plugged in, by `KnownDevice.playerKey` (a player with two
/// drives is asked once).
struct PendingFirmwareQuestion: Sendable, Equatable {

    /// Players asked during their current plug-in.
    private var asked: Set<String> = []

    /// A player was plugged in: it may be asked again.
    mutating func pluggedIn(_ playerKey: String) {
        asked.remove(playerKey)
    }

    /// `true` the first time it's called for a player since it was plugged
    /// in (or since launch), then `false` until `pluggedIn` again.
    mutating func shouldAsk(_ playerKey: String) -> Bool {
        asked.insert(playerKey).inserted
    }

    /// `true` if `shouldAsk` would say yes, without counting as asked.
    func wouldAsk(_ playerKey: String) -> Bool {
        !asked.contains(playerKey)
    }
}
