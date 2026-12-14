//
//  KeepConnectedReason.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Why a player was kept connected after an automatic sync whose answers
//  say to eject (#126, #178). The first reason during a sync or its
//  countdown is the one kept, and the "Kept connected" notification
//  names it, so an eject called off for no visible reason can be traced.
//
//  HOW IT FITS
//  `AutoSyncController` records it (and logs every one, with details,
//  under the "autosync" category) and adds `notificationLine` to the
//  notification. Cleared as each automatic sync starts.
//

import Foundation

/// What called off an automatic sync's eject.
enum KeepConnectedReason: String, Sendable, CaseIterable {
    /// QueueSync came to the front.
    case switchedToApp
    /// A click or key press in one of QueueSync's windows or menus.
    case clickedOrTyped
    /// Stay Connected, in the notification or the menu bar.
    case stayConnected
    /// Pause Automatic Syncs, in the menu bar.
    case paused

    /// Ends the finished notification's body, after what the sync did.
    var notificationLine: String {
        switch self {
        case .switchedToApp: return "Kept connected because you switched to QueueSync."
        case .clickedOrTyped: return "Kept connected because you clicked or typed in QueueSync."
        case .stayConnected: return "Kept connected because you chose Stay Connected."
        case .paused: return "Kept connected because you paused automatic syncs."
        }
    }
}
