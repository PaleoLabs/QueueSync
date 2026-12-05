//
//  ComparedPlayerToolbar.swift
//  QueueSync › Views
//
//  PURPOSE
//  The toolbar button on every browser (Artists, Albums, Books, Episodes,
//  Photo Albums…) naming the player it compares with, "🎵 Hiby-R1 ⌄"
//  (#103). With no player plugged in it's a menu of every player read;
//  with one plugged in, or only one known, it's greyed out, so it always
//  says which player you're looking at and the toolbar never shifts.
//  Replaces the sidebar's "Comparing with" menu (#81).
//

import SwiftUI

extension View {

    /// Adds the compared player's toolbar button.
    func comparedPlayerToolbar(_ devices: DeviceMonitor) -> some View {
        toolbar {
            ToolbarItem(placement: .navigation) {
                ComparedPlayerMenu(devices: devices)
            }
        }
    }
}

/// "🎵 Hiby-R1 ⌄": the player the browsers compare with, and the menu to
/// choose another while none is plugged in.
private struct ComparedPlayerMenu: View {
    let devices: DeviceMonitor

    var body: some View {
        if let compared = devices.comparedDevice {
            let isPluggedIn = devices.connected != nil
            Menu {
                ForEach(devices.pickablePlayers, id: \.volumeUUID) { device in
                    Toggle(isOn: Binding(get: { device.volumeUUID == compared.volumeUUID },
                                         set: { _ in devices.comparedVolumeUUID = device.volumeUUID })) {
                        Label(device.name, systemImage: symbol(device))
                    }
                }
            } label: {
                Label(compared.name, systemImage: symbol(compared))
                    .labelStyle(.titleAndIcon)
            }
            .fixedSize()
            .disabled(isPluggedIn || devices.pickablePlayers.count < 2)
            .help(isPluggedIn
                  ? "The plugged-in player is always the one compared."
                  : "The player these browsers compare with, as of when it was last connected.")
        }
    }

    private func symbol(_ device: KnownDevice) -> String {
        device.profile(in: devices.catalog)?.playerSymbolName ?? "externaldrive"
    }
}
