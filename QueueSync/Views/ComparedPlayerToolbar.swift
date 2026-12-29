//
//  ComparedPlayerToolbar.swift
//  QueueSync › Views
//
//  PURPOSE
//  The title of every browser (Artists, Albums, Books, Episodes, Photo
//  Albums…) with, to its right, a button naming the player it compares
//  with, "Artists | 🎵 Hiby-R1 ⌄" (#103). The title stays put however long
//  the player's name is. The button is a menu:
//    • players plugged in: those players; choosing one switches to it, as
//      clicking it in the sidebar does, but the browser stays showing;
//    • nothing plugged in: every player read; choosing one compares with it.
//  Players with the same name also show their last sync there (#409).
//  With nothing to choose from it's greyed out, but still names the player.
//  The first time there is, a tip points at it (`SwitchPlayersTip`, #108).
//  Replaces the sidebar's "Comparing with" menu (#81).
//

import SwiftUI

extension View {

    /// The browser's title and subtitle, a divider, and the compared
    /// player's button, in one toolbar item at the leading edge. The
    /// window's own title is left empty, not removed: with it removed, the
    /// browsers' buttons follow this item instead of sitting beside Search.
    /// The window is then named after the app.
    func browserTitle(_ title: String, subtitle: String, devices: DeviceMonitor) -> some View {
        navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(title).font(.headline)
                            if !subtitle.isEmpty {
                                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .fixedSize()
                        Divider().frame(height: 22)
                        ComparedPlayerMenu(devices: devices)
                    }
                    // Clear of the item's rounded corner.
                    .padding(.leading, 12)
                }
            }
    }
}

/// "🎵 Hiby-R1 ⌄": the player the browsers compare with, and the menu to
/// switch to another.
private struct ComparedPlayerMenu: View {
    let devices: DeviceMonitor
    @Environment(AutoSyncController.self) private var autoSync

    var body: some View {
        if let compared = devices.comparedDevice {
            Menu {
                if devices.connected != nil {
                    pluggedInChoices(showing: compared)
                } else {
                    readChoices(compared: compared)
                }
            } label: {
                Label(devices.name(of: compared), systemImage: symbol(compared))
                    .labelStyle(.titleAndIcon)
            }
            .fixedSize()
            .disabled(!hasChoices)
            .help(help)
            // A one-time tip, once there's another player to choose (#108).
            // The "On …" column's tip comes first.
            .background(TipAnchor(tip: SwitchPlayersTip(), isOffered: hasChoices && !autoSync.isShowingSheet,
                                  after: OnPlayerColumnTip(player: "")))
        }
    }

    /// Players plugged in: the one showing, checked, and the others, which
    /// it switches to.
    @ViewBuilder
    private func pluggedInChoices(showing: KnownDevice) -> some View {
        let titles = devices.comparingTitles
        Toggle(isOn: .constant(true)) {
            Label(titles[showing.volumeUUID] ?? devices.name(of: showing), systemImage: symbol(showing))
        }
        ForEach(devices.otherPlayersVolumes) { volume in
            Toggle(isOn: Binding(get: { false }, set: { _ in autoSync.switchToPlayer(volume, keepingPage: true) })) {
                Label(titles[volume.uuid ?? ""] ?? volume.name, systemImage: devices.playerSymbolName(for: volume))
            }
        }
    }

    /// Nothing plugged in: every player read, to compare with.
    private func readChoices(compared: KnownDevice) -> some View {
        let titles = devices.comparingTitles
        return ForEach(devices.pickablePlayers, id: \.volumeUUID) { device in
            Toggle(isOn: Binding(get: { device.volumeUUID == compared.volumeUUID },
                                 set: { _ in devices.comparedVolumeUUID = device.volumeUUID })) {
                Label(titles[device.volumeUUID] ?? devices.name(of: device), systemImage: symbol(device))
            }
        }
    }

    /// `true` if there's another player to choose.
    private var hasChoices: Bool {
        if devices.connected != nil { return !devices.otherPlayersVolumes.isEmpty && !autoSync.isCardBusy }
        return devices.pickablePlayers.count > 1
    }

    private var help: String {
        if devices.connected != nil {
            if devices.otherPlayersVolumes.isEmpty { return "The plugged-in player. Plug in another to switch between them." }
            if autoSync.isCardBusy { return "Wait until QueueSync is finished with this player to switch." }
            return "Switch to another plugged-in player."
        }
        return "The player these browsers compare with, as of when it was last connected."
    }

    private func symbol(_ device: KnownDevice) -> String {
        device.profile(in: devices.catalog)?.playerSymbolName ?? "externaldrive"
    }
}
