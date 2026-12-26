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

    /// A player tab's summary with nothing to sync, in place of "0 songs".
    static let nothingChosen = "Nothing chosen"

    /// The orange note on a player's tab when the next sync removes everything
    /// of its type though the type is on, the same on all four tabs (#311,
    /// #330).
    ///
    /// - Parameter items: What goes: "songs", "books", "episodes", "photos".
    static func nothingToSyncNote(_ why: NothingToSync, _ items: String) -> String {
        let start = switch why {
        case .notChosen: nothingChosen
        case .cantSync: "Nothing chosen can be synced"
        }
        return "\(start): the next sync removes the \(items) QueueSync put on this card."
    }

    /// The hover tip on the size in a player tab's footer, the same on all four
    /// (#317). Music and Photos add how an estimate is made.
    ///
    /// - Parameter items: "songs", "audiobooks", "podcast episodes", "photos".
    static func sizeOnCardTip(_ items: String) -> String { "What these \(items) take on the card." }

    /// The line on the Music tab's Playlists list for a player that gets no
    /// playlists from QueueSync (#306); `nil` for one that does.
    static func songsNotPlaylistNote(_ profile: DeviceProfile) -> String? {
        profile.playlists == nil ? "The \(profile.playerShortName) gets the songs, not the playlist." : nil
    }

    /// The hover tip on a group's icon in the browsers' "On …" column, with how
    /// many of its items can't be synced (#371), in the words of the tabs'
    /// footers. `nil` for a group without an icon.
    ///
    /// - Parameters:
    ///   - asOf: Where the counts come from, before the full stop.
    ///   - songsOnlyNote: `songsNotPlaylistNote` for a playlist (#355), or `nil`.
    static func groupTip(_ marks: GroupMarks, player: String, asOf: String, songsOnlyNote: String? = nil) -> String? {
        var tip: String
        switch marks.standing {
        case .allOnPlayer where songsOnlyNote == nil:
            tip = "On your \(player)\(asOf)."
        case .allOnPlayer:
            tip = marks.cantSync == 0 ? "All its songs are on your \(player)."
                : "\(marks.onPlayer) of its \(marks.total) songs \(marks.onPlayer == 1 ? "is" : "are") on your \(player)."
        case .partlyOnPlayer:
            let next = marks.nextSync > 0 ? "; \(marks.nextSync) more at the next sync" : ""
            tip = "\(marks.onPlayer) of \(marks.possible) on your \(player)\(next)\(asOf)."
        case .nextSync:
            tip = "\(marks.nextSync) chosen for your \(player) but not copied yet. They go over at the next sync."
        case .notChosen, .cantSync:
            return nil
        }
        if marks.cantSync > 0 { tip += " \(marks.cantSync.formatted()) can't be synced." }
        return songsOnlyNote.map { tip + " " + $0 } ?? tip
    }

    /// The ID of the "On …" column in the browsers, also its sort key.
    static let onPlayerColumnID = "onPlayer"

    /// The player's short name, e.g. "Q2", or "player" when none is known.
    static func name(_ profile: DeviceProfile?) -> String {
        profile?.playerShortName ?? anyPlayer
    }

    /// The "On …" column's title: ""On …"" for a player, "On Player" when no
    /// player is known.
    static func onPlayerTitle(_ profile: DeviceProfile?) -> String {
        onPlayerTitle(name: profile?.playerShortName)
    }

    /// "On " and a name, or "On Player" for `nil`. The browsers' column is
    /// always titled "On Player" (#231); they pass the compared player's
    /// own name ("On Sam's iPod", #81) for the header's tooltip
    /// (`OnPlayerColumn`). The song list export uses it as a status.
    static func onPlayerTitle(name: String?) -> String {
        "On " + (name ?? "Player")
    }

    /// The player's short name for titles and menus, e.g. "Show Q2", or
    /// "Player" when none is known.
    static func titleName(_ profile: DeviceProfile?) -> String {
        profile?.playerShortName ?? "Player"
    }

    // MARK: The drive synced to (docs/PLAYERS.md §7.1 "Wording")

    /// What the app's sentences call the drive it syncs to: "card", or
    /// "built-in memory" on a player's Built-in drive, or the drive's own
    /// word from the definition ("iPod"). Used as "the card" / "the iPod".
    /// "card" when no player is known.
    static func drive(_ profile: DeviceProfile?) -> String {
        profile?.driveWord ?? "card"
    }

    /// The same for titles, menus and buttons: "Card", "Built-in Memory"
    /// or "iPod".
    static func driveTitle(_ profile: DeviceProfile?) -> String {
        profile?.driveTitleWord ?? "Card"
    }

    /// The drive as the user's own: "your Q2's card", "your Y2's built-in
    /// memory", or "your iPod" where the drive's own word already names
    /// the whole player. "your player's card" when no player is known.
    static func yourDrive(_ profile: DeviceProfile?) -> String {
        guard let profile else { return "your \(anyPlayer)'s card" }
        return profile.driveWord == profile.driveRole.word
            ? "your \(profile.playerShortName)'s \(profile.driveWord)"
            : "your \(profile.driveWord)"
    }

    /// `true` unless the drive is known not to be a removable card, so
    /// text about card readers and taking the card out fits.
    static func isCard(_ profile: DeviceProfile?) -> Bool {
        profile.map { $0.driveRole == .card } ?? true
    }
}
