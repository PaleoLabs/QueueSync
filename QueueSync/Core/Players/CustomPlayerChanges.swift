//
//  CustomPlayerChanges.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  What editing a custom player changes at the next sync, in plain words,
//  and which edits aren't allowed while a saved card uses the player
//  (docs/PLAYERS.md §9). Settings › Custom Players shows the list before saving
//  an edit to a player a card uses.
//
//  WHY SOME EDITS ARE LOCKED
//  The sync engine finds what it put on a card by path. If a folder is
//  renamed, the next sync would try to move everything out of the old
//  folder, and the path guard refuses: the old folder is no longer one of
//  QueueSync's. Old playlist files of another file type can't be removed
//  for the same reason. So while a card uses the player, its folder names
//  and playlist file type stay as they are.
//

import Foundation

/// Compares a custom player before and after an edit.
struct CustomPlayerChanges: Sendable {

    /// The saved player.
    let old: PlayerDefinition
    /// The edited player.
    let new: PlayerDefinition

    /// The features each one's first firmware ends up with.
    private var oldFeatures: Features { Self.features(of: old) }
    private var newFeatures: Features { Self.features(of: new) }

    // MARK: Locks

    /// `true` if `kind`'s folder can't be renamed while a card uses the
    /// player: the saved player already syncs into it.
    func isFolderLocked(_ kind: ContentKind) -> Bool {
        kind.folderName(in: oldFeatures) != nil
    }

    /// `true` if the playlist folder can't be renamed while a card uses the
    /// player.
    var isPlaylistFolderLocked: Bool { oldFeatures.playlists != nil }

    /// `true` if the playlist file type can't change while a card uses the
    /// player.
    var isPlaylistTypeLocked: Bool { oldFeatures.playlists != nil }

    /// `true` if built-in storage can't be turned off while a card uses
    /// the player: a card may be set up as its Built-in drive.
    var isBuiltInStorageLocked: Bool { Self.hasBuiltIn(old) }

    private static func hasBuiltIn(_ player: PlayerDefinition) -> Bool {
        player.storage.drives.contains { $0.role == .builtIn }
    }

    /// Why the edit can't be saved while a card uses the player, or none.
    var refusals: [String] {
        var reasons: [String] = []
        for kind in ContentKind.allCases {
            if let before = kind.folderName(in: oldFeatures), let after = kind.folderName(in: newFeatures),
               before != after {
                reasons.append("The \(kind.title.lowercased()) folder can't be renamed from “\(before)” while a card uses this player: QueueSync can't move what's already in it.")
            }
        }
        if let before = oldFeatures.playlists, let after = newFeatures.playlists {
            if before.folderName != after.folderName {
                reasons.append(before.folderName.isEmpty || after.folderName.isEmpty
                    ? "Where playlists go can't change while a card uses this player: QueueSync can't move the playlists already on the card."
                    : "The playlist folder can't be renamed from “\(before.folderName)” while a card uses this player: QueueSync can't move the playlists already in it.")
            }
            if before.format.fileExtension.lowercased() != after.format.fileExtension.lowercased() {
                reasons.append("The playlist file type can't change from .\(before.format.fileExtension) while a card uses this player: QueueSync couldn't remove the playlists it already wrote.")
            }
        }
        if isBuiltInStorageLocked && !Self.hasBuiltIn(new) {
            reasons.append("Built-in storage can't be turned off while a card uses this player: one of its drives may be the built-in storage.")
        }
        return reasons
    }

    // MARK: What changes

    /// What changes on the card at the next sync, one sentence each; empty
    /// if nothing does.
    var list: [String] {
        var lines: [String] = []
        let before = oldFeatures, after = newFeatures

        for kind in ContentKind.allCases where kind != .music {
            let name = kind.title
            switch (kind.folderName(in: before), kind.folderName(in: after)) {
            case (nil, let folder?):
                lines.append("\(name) turn on: they sync to the “\(folder)” folder.")
            case (_?, nil):
                lines.append("\(name) turn off: QueueSync stops syncing them, and those already on the card stay there.")
            case (let was?, let now?) where was != now:
                lines.append("\(name) move from the “\(was)” folder to “\(now)”.")
            default:
                break
            }
        }
        if let was = before.music?.folderName, let now = after.music?.folderName, was != now {
            lines.append("Music moves from the “\(was)” folder to “\(now)”.")
        }
        if let was = before.music?.playableFormats, let now = after.music?.playableFormats {
            let removed = Set(was).subtracting(now), added = Set(now).subtracting(was)
            if !removed.isEmpty {
                lines.append("\(removed.namesJoinedWithOr) songs, audiobooks and podcast episodes are removed from the card, and no longer synced.")
            }
            if !added.isEmpty {
                lines.append("\(added.namesJoinedWithOr) songs, audiobooks and podcast episodes sync to the card again.")
            }
        }

        switch (before.playlists, after.playlists) {
        case (nil, let playlists?):
            lines.append("Playlists turn on: they're written \(Self.place(of: playlists)).")
        case (_?, nil):
            lines.append("Playlists turn off: QueueSync stops writing them, and those already on the card stay there.")
        case (let was?, let now?):
            lines += playlistChanges(from: was, to: now)
        default:
            break
        }

        switch (before.albumCovers, after.albumCovers) {
        case (nil, _?): lines.append("Album covers turn on: QueueSync writes a cover in each album folder.")
        case (_?, nil): lines.append("Album covers turn off: QueueSync stops writing them.")
        default: break
        }

        if let was = before.photos, let now = after.photos, was.outputSize != now.outputSize {
            lines.append("Photos synced from now on fit \(now.outputSize.width) × \(now.outputSize.height) pixels; photos already on the card stay as they are.")
        }
        if !Self.hasBuiltIn(old) && Self.hasBuiltIn(new) {
            lines.append("Built-in storage turns on: when the player is connected, QueueSync offers to set it up as the player's other drive.")
        }
        return lines
    }

    /// What changes in the playlist files.
    private func playlistChanges(from was: PlaylistFeature, to now: PlaylistFeature) -> [String] {
        var lines: [String] = []
        if was.folderName != now.folderName {
            lines.append("Playlists move from \(Self.place(of: was, from: true)) to \(Self.place(of: now, from: true)).")
        }
        var rewritten: [String] = []
        if was.format.fileExtension != now.format.fileExtension { rewritten.append("as .\(now.format.fileExtension) files") }
        if was.format.pathStyle != now.format.pathStyle || was.format.usesBackslashes != now.format.usesBackslashes {
            rewritten.append("with new song paths")
        }
        if was.format.includesByteOrderMark != now.format.includesByteOrderMark {
            rewritten.append(now.format.includesByteOrderMark ? "with a byte-order mark" : "without a byte-order mark")
        }
        if was.format.lineEnding != now.format.lineEnding { rewritten.append("with new line endings") }
        if !rewritten.isEmpty {
            lines.append("Every playlist is written again, \(ListFormatter.localizedString(byJoining: rewritten)).")
        }
        if was.loading != now.loading {
            lines.append(now.loading == .imported
                ? "You import playlists on the player after a sync that changes them."
                : "The player reads playlists itself; there's no import step.")
        }
        return lines
    }

    /// Where playlists go, in words: "to the “Playlists” folder" or "at the
    /// top of the card"; with `from`, "the “Playlists” folder" or "the top
    /// of the card".
    private static func place(of playlists: PlaylistFeature, from: Bool = false) -> String {
        if playlists.folderName.isEmpty { return from ? "the top of the card" : "at the top of the card" }
        return from ? "the “\(playlists.folderName)” folder" : "to the “\(playlists.folderName)” folder"
    }

    private static func features(of player: PlayerDefinition) -> Features {
        player.baseFeatures.patched(with: player.firmwares.first?.features ?? Features())
    }
}
