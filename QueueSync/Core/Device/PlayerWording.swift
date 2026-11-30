//
//  PlayerWording.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  The few words the app uses to name a player in its own text
//  (docs/PLAYERS.md §11): the short name from the profile when a player
//  is known ("your player" for a player), "player" when none is ("your player").
//  Steps on the player itself live in the definition, not here.
//
//  HOW IT FITS
//  Views and the sync engine build sentences from these. `WordingTests`
//  fails if a player's name appears in code outside player definitions
//  and extension code, so a new player never shows another's name.
//

import Foundation

/// How the app's own text names the player.
enum PlayerWording {

    /// The word used when no player is known: "your player".
    static let anyPlayer = "player"

    /// The ID of the "On …" column in the browsers. Saved column widths
    /// and the saved sort use it, so it never changes.
    static let onPlayerColumnID = "q2" // stable ID: saved column widths and sort

    /// The player's short name, e.g. "Q2", or "player" when none is known.
    static func name(_ profile: DeviceProfile?) -> String {
        profile?.playerShortName ?? anyPlayer
    }

    /// The "On …" column's title: ""On …"" for a player, "On Player" when no
    /// player is known.
    static func onPlayerTitle(_ profile: DeviceProfile?) -> String {
        onPlayerTitle(shortName: profile?.playerShortName)
    }

    /// The "On …" column's title from a short name, or "On Player" for `nil`.
    static func onPlayerTitle(shortName: String?) -> String {
        "On " + (shortName ?? "Player")
    }

    /// The player's short name for titles and menus, e.g. "Show Q2", or
    /// "Player" when none is known.
    static func titleName(_ profile: DeviceProfile?) -> String {
        profile?.playerShortName ?? "Player"
    }
}
