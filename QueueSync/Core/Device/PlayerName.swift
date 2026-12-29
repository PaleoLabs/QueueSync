//
//  PlayerName.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  What a player that's set up is called on screen (#409), so two players
//  whose cards have the same name can be told apart, and one player is
//  never called two things:
//    1. the name chosen in QueueSync, if there is one;
//    2. else, on a player with one drive, the card's name, which it follows;
//    3. else, on a player with built-in memory and a card, the model's
//       short name ("Y2"), since its drives each have a name of their own.
//  Also the gray line's state in Settings › Players › Your Players, and
//  the titles where several players are listed together.
//
//  HOW IT FITS
//  `KnownDevice` keeps the chosen name (`customName`) and the card's
//  (`volumeName`). Views show `ConnectedDevice.name`, or ask
//  `DeviceMonitor`. The card's own name is shown only for a single drive:
//  where Finder shows it too, and for the drives under a player.
//

import Foundation

/// The rules for a player's name.
enum PlayerName {

    /// What a player is called while no name is chosen for it.
    ///
    /// - Parameters:
    ///   - volumeName: The card's name.
    ///   - shortName: The model's short name, or `nil` if the player isn't known.
    ///   - hasManyDrives: `true` for a player with built-in memory and a card.
    static func standard(volumeName: String, shortName: String?, hasManyDrives: Bool) -> String {
        hasManyDrives ? shortName ?? volumeName : volumeName
    }

    /// The name to save for what was typed: `nil` if it's empty or the
    /// standard name, so the player goes on following that one.
    static func chosen(_ typed: String, standard: String) -> String? {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == standard ? nil : trimmed
    }

    /// "Connected", "Last synced Dec 26" or "Never synced". The year is
    /// added when it isn't this one.
    static func state(isConnected: Bool, lastSynced: Date?, now: Date = .now,
                      locale: Locale = .autoupdatingCurrent) -> String {
        isConnected ? "Connected" : syncState(lastSynced: lastSynced, now: now, locale: locale)
    }

    /// "Last synced Dec 26" or "Never synced".
    static func syncState(lastSynced: Date?, now: Date = .now, locale: Locale = .autoupdatingCurrent) -> String {
        guard let lastSynced else { return "Never synced" }
        var style = Date.FormatStyle(locale: locale).month(.abbreviated).day()
        if !Calendar.current.isDate(lastSynced, equalTo: now, toGranularity: .year) { style = style.year() }
        return "Last synced \(lastSynced.formatted(style))"
    }
}

extension KnownDevice {

    /// What the card's player is called while no name is chosen for it.
    func standardName(in catalog: PlayerCatalog) -> String {
        let player = catalog.definition(playerID)
        return PlayerName.standard(volumeName: volumeName, shortName: player?.identity.shortName,
                                   hasManyDrives: player?.storage.hasManyDrives ?? false)
    }

    /// What the card's player is called on screen.
    func name(in catalog: PlayerCatalog) -> String {
        customName ?? standardName(in: catalog)
    }

    /// The same, from the card's profile.
    func name(on profile: DeviceProfile) -> String {
        customName ?? PlayerName.standard(volumeName: volumeName, shortName: profile.playerShortName,
                                          hasManyDrives: profile.playerHasManyDrives)
    }
}

extension Array where Element == KnownDevice {

    /// `true` if one of these players is called `name`.
    func hasPlayer(named name: String, in catalog: PlayerCatalog) -> Bool {
        contains { $0.name(in: catalog) == name }
    }

    /// Titles for a list of these cards, by volume UUID: each player's
    /// name, with the drive after it where more than one drive of the same
    /// player is listed ("Y2 · Built-in", "Y2 · Card").
    func listTitles(in catalog: PlayerCatalog) -> [String: String] {
        let drivesListed = Dictionary(grouping: self, by: \.playerKey).mapValues(\.count)
        return Dictionary(map { device in
            var title = device.name(in: catalog)
            if drivesListed[device.playerKey, default: 0] > 1,
               let drive = catalog.definition(device.playerID)?.storage.drive(device.driveID) {
                title += " · \(drive.name)"
            }
            return (device.volumeUUID, title)
        }, uniquingKeysWith: { first, _ in first })
    }

    /// Titles for the "Comparing with" menu, by volume UUID: `listTitles`,
    /// with the last sync after those whose name another player listed has
    /// too (or whose title would be the same).
    ///
    /// - Parameter lastSynced: The last sync of each card, by volume UUID.
    func comparingTitles(in catalog: PlayerCatalog, lastSynced: [String: Date], now: Date = .now,
                         locale: Locale = .autoupdatingCurrent) -> [String: String] {
        let titles = listTitles(in: catalog)
        return Dictionary(map { device in
            let title = titles[device.volumeUUID] ?? device.name(in: catalog)
            let isShared = contains { other in
                guard other.volumeUUID != device.volumeUUID else { return false }
                return titles[other.volumeUUID] == title
                    || (other.playerKey != device.playerKey && other.name(in: catalog) == device.name(in: catalog))
            }
            guard isShared else { return (device.volumeUUID, title) }
            let state = PlayerName.syncState(lastSynced: lastSynced[device.volumeUUID], now: now, locale: locale)
            return (device.volumeUUID, "\(title) · \(state)")
        }, uniquingKeysWith: { first, _ in first })
    }
}
