//
//  PlayerMenuItems.swift
//  QueueSync › Views
//
//  PURPOSE
//  The items of a "Your player:" pop-up menu: the players with a card set up
//  on this Mac first, then every other player. The catalog keeps growing,
//  so these menus are pop-ups, not radio buttons.
//
//  HOW IT FITS
//  Used inside a `Picker` with an optional `PlayerID` selection by
//  `ConnectPlayerView`, `NewDeviceSheet` and the custom player wizard's
//  Start From page, so the menus match.
//

import SwiftUI

/// "Choose a player", your players, a divider, then the rest of the catalog.
struct PlayerMenuItems: View {

    let devices: DeviceMonitor

    /// The first item, for no player (`nil`).
    var noPlayerTitle = "Choose a Player"

    var body: some View {
        let split = devices.catalog.splitForMenu(setUp: Set(devices.setUpPlayers.map(\.id)))
        // The tags are optional to match the selection, which may start
        // empty: nothing is guessed.
        Text(noPlayerTitle).tag(PlayerID?.none)
        Divider()
        if !split.yours.isEmpty {
            Section("Your Players") {
                items(split.yours)
            }
            Divider()
        }
        items(split.others)
    }

    private func items(_ players: [PlayerDefinition]) -> some View {
        ForEach(players) { player in
            Text(player.identity.fullName).tag(Optional(player.id))
        }
    }
}
