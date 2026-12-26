//
//  PlayerListNews.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  What a new player list brings, for the notification (#384): the players
//  added, and the user's own players with a change the next sync uses. Also
//  words it.
//
//  WHAT COUNTS AS A CHANGE
//  Only what a sync reads, for the firmware and drive of a card the user set
//  up, and only for what's turned on for that card (`Facts`). Sources, notes,
//  steps, names and warnings don't count. Nor does a kind the player gains:
//  nothing of it syncs until the user turns it on.
//
//  Neither does an entry with another folder name, or another playlist file
//  type. The next sync couldn't use that: QueueSync finds what it put on a
//  card by path, and `PathGuard` refuses the old folder (docs/PLAYERS.md §9).
//
//  HOW IT FITS
//  `CatalogUpdateModel` makes one when it starts using a new list, and
//  `NotificationManager` shows it. Pure: no files, no settings.
//

import Foundation

/// The news in a new player list.
struct PlayerListNews: Equatable, Sendable {

    /// Full names of the players added, in the list's order.
    let added: [String]
    /// Full names of the user's own players that changed, in the list's order.
    let changed: [String]

    /// Compares the players in use before and after a new list.
    ///
    /// - Parameter cards: The cards set up on this Mac. A forgotten player
    ///   isn't among them, and a custom player is in neither list.
    init(old: [PlayerDefinition], new: [PlayerDefinition], cards: [KnownDevice]) {
        let before = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // A retired player can't be set up anymore.
        added = new.filter { before[$0.id] == nil && !$0.retired }.map(\.identity.fullName)
        changed = new.filter { player in
            guard let was = before[player.id] else { return false }
            return cards.contains { $0.playerID == player.id && Self.nextSyncDiffers(for: $0, from: was, to: player) }
        }.map(\.identity.fullName)
    }

    // MARK: - What a sync reads

    /// Whether the next sync of this card uses something that changed.
    private static func nextSyncDiffers(for card: KnownDevice, from old: PlayerDefinition, to new: PlayerDefinition) -> Bool {
        guard let was = old.profile(firmware: card.firmwareID, drive: card.driveID),
              let now = new.profile(firmware: card.firmwareID, drive: card.driveID),
              !hasMoved(from: was, to: now) else { return false }
        return Facts(was, card) != Facts(now, card)
    }

    /// `true` if something QueueSync put on a card would be in another place,
    /// or under another file type.
    private static func hasMoved(from was: DeviceProfile, to now: DeviceProfile) -> Bool {
        func differ(_ was: String?, _ now: String?) -> Bool {
            guard let was, let now else { return false }
            return was != now
        }
        return was.appStateFolderName != now.appStateFolderName
            || ContentKind.allCases.contains { differ($0.folderName(in: was), $0.folderName(in: now)) }
            || differ(was.playlists?.folderName, now.playlists?.folderName)
            || differ(was.playlists?.format.fileExtension, now.playlists?.format.fileExtension)
    }

    /// What a sync of one card reads from its player's definition. What's
    /// turned off for the card is left out.
    private struct Facts: Equatable {
        let kinds: Set<ContentKind>
        var formats: Set<AudioFormat> = []
        var limits = AudioLimits.none
        var playlists: PlaylistFeature?
        var covers: AlbumCoverFeature?
        var photoSize: PixelSize?
        var nameRules: NameRules?
        var reservedBytes: Int64?
        var reservedItems: ReservedItemRules?

        init(_ profile: DeviceProfile, _ card: KnownDevice) {
            let settings = card.syncSettings
            kinds = Set(ContentKind.allCases.filter { $0.syncs(settings, on: profile) })
            guard !kinds.isEmpty else { return }
            nameRules = profile.nameRules
            reservedBytes = profile.reservedFreeBytes
            reservedItems = profile.reservedItems
            if !kinds.isDisjoint(with: [.music, .audiobooks, .podcasts]) {
                formats = Set(profile.playableFormats)
                covers = card.effectiveAlbumCovers ? profile.albumCovers : nil
                covers?.unknownFields = [:]
            }
            if kinds.contains(.music) {
                limits = profile.audioLimits
                playlists = profile.playlists
                playlists?.unknownFields = [:]
                playlists?.format.unknownFields = [:]
                // Says how a format is known, not what's written.
                playlists?.format.isVerifiedOnDevice = false
            }
            if kinds.contains(.photos) { photoSize = profile.photos?.outputSize }
        }
    }

    // MARK: - The words

    /// The notification's text, or `nil` if there's nothing to say.
    var notification: (title: String, body: String)? {
        guard !added.isEmpty else {
            guard let first = changed.first else { return nil }
            return changed.count == 1
                ? ("Changes for Your \(first)", "The next sync uses them.")
                : ("Changes for Your Players", "\(Self.names(changed)). The next sync uses them.")
        }
        var body = Self.names(added)
        if let first = changed.first {
            body += ". Also changes for your \(changed.count == 1 ? first : "players")."
        }
        return (added.count == 1 ? "New Player in QueueSync" : "New Players in QueueSync", body)
    }

    /// Up to two names, then how many more: "Mechen M30, Lotoo PAW Pico and
    /// 4 more".
    private static func names(_ names: [String]) -> String {
        names.count > 2 ? "\(names[0]), \(names[1]) and \(names.count - 2) more" : names.joined(separator: " and ")
    }
}
