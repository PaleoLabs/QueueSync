//
//  ComparedPlayer.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Which player the sidebar's browsers compare against, and which of them
//  the sidebar shows (#81): everything follows one player. The plugged-in
//  one while a player is connected; otherwise the one picked under
//  Players ("Comparing with …"), which starts on the player just
//  unplugged.
//
//  HOW IT FITS
//  `DeviceMonitor` holds the saved pick and the records, and asks this
//  for `comparedDevice`, `referenceContents` and `shownKinds`. `RootView`
//  and the View menu show the sidebar from `shownKinds`.
//

import Foundation

/// The rules for the one player the browsers and sidebar follow.
enum ComparedPlayer {

    /// The player compared with: the connected one, else the saved pick,
    /// else the player read most recently (before anything was picked).
    ///
    /// - Parameters:
    ///   - connected: The connected player's drive showing, if any.
    ///   - savedUUID: The volume UUID of the player picked or connected
    ///     last.
    ///   - known: Every card set up on this Mac.
    ///   - records: The Mac-side record of each card, by volume UUID.
    /// - Returns: `nil` when nothing is connected and no player has been
    ///   picked or read.
    static func choose(connected: KnownDevice?, savedUUID: String?, known: [KnownDevice],
                       records: [String: CardContentsRecord]) -> KnownDevice? {
        if let connected { return connected }
        if let savedUUID, let saved = known.first(where: { $0.volumeUUID == savedUUID }) {
            return saved
        }
        return known
            .compactMap { device in records[device.volumeUUID].map { (device, $0) } }
            .max { $0.1.checkedAt < $1.1.checkedAt }?.0
    }

    /// The players the "Comparing with" menu lists: every card that has
    /// been read, in the order they were set up.
    static func pickable(known: [KnownDevice], records: [String: CardContentsRecord]) -> [KnownDevice] {
        known.filter { records[$0.volumeUUID] != nil }
    }

    /// The kinds the sidebar shows a browser for: each kind turned on for
    /// the player (saved settings, not unapplied edits) on a firmware that
    /// holds it, Music included, in sidebar order (Music, Audiobooks,
    /// Podcasts, Photos). Empty with no player.
    static func shownKinds(settings: DeviceSyncSettings?, profile: DeviceProfile?) -> [ContentKind] {
        guard let settings, let profile else { return [] }
        return ContentKind.allCases.filter { $0.syncs(settings, on: profile) }
    }

    /// "Nothing is turned on for HiBy R1. …": what to show when every kind
    /// is off for the compared player, naming where to turn one on. Only
    /// the tabs the player has are listed; "Plug it in" only while it's
    /// not connected (choices are made only while it is).
    ///
    /// - Parameters:
    ///   - name: The player's name (`KnownDevice.name(in:)`).
    ///   - kinds: The kinds its player holds, in tab order.
    ///   - isConnected: `true` if it's plugged in.
    static func nothingOnMessage(name: String, kinds: [ContentKind], isConnected: Bool) -> String {
        let tabs = listed(kinds.map(\.title))
        let lead = "Nothing is turned on for \(name)."
        return isConnected
            ? "\(lead) Select it under Players, open its \(tabs) tab, and check “Sync … onto \(name)”."
            : "\(lead) Plug it in, select it under Players, then open its \(tabs) tab and check “Sync … onto \(name)”."
    }

    /// "Music", "Music or Audiobooks", "Music, Audiobooks or Podcasts".
    private static func listed(_ words: [String]) -> String {
        guard words.count > 1 else { return words.first ?? "Music" }
        return words.dropLast().joined(separator: ", ") + " or " + words.last!
    }
}

extension KnownDevice {

    /// The kinds the sidebar shows while this card is the one compared
    /// with (`ComparedPlayer.shownKinds`). Empty for a player the catalog
    /// doesn't know.
    func shownKinds(in catalog: PlayerCatalog) -> [ContentKind] {
        ComparedPlayer.shownKinds(settings: syncSettings, profile: profile(in: catalog))
    }
}
