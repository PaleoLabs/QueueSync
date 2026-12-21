//
//  ConnectPlayerView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The welcome / "Connect Your Player" page: shown from the sidebar's
//  Devices section while no player is connected (and selected on first
//  launch). It asks which player you have and shows that player's connect
//  steps (from its definition), so a new user knows what to do before
//  plugging it in.
//
//  HOW IT FITS
//  `RootView` lists it as the Devices row whenever `DeviceMonitor.connected`
//  is `nil`. The title and the line under it follow the players set up on
//  this Mac (`ConnectPageWording`). The player picked in the menu only picks
//  the steps shown; it's saved (`DeviceMonitor.chosenPlayerID`), changes to
//  the player of each card that connects, and is preselected in the setup
//  sheet when a drive's USB identity names no player. When a card connects,
//  the sidebar switches to it.
//

import SwiftUI

/// Which player you have, how to connect it, and what happens next.
struct ConnectPlayerView: View {

    let devices: DeviceMonitor

    /// The chosen player's definition, if one is chosen.
    private var player: PlayerDefinition? { devices.chosenPlayerID.flatMap(devices.catalog.definition) }

    /// `true` once a card has been set up on this Mac (changes the wording).
    private var hasSetUpBefore: Bool { devices.hasKnownDevices }

    /// Names of connected drives waiting in the sidebar with "Set Up…"
    /// (card readers and other drives don't pop up the setup sheet).
    private var waitingDrives: [String] { devices.postponedVolumes.map(\.name) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    Image(systemName: player?.identity.symbolName ?? "hifispeaker")
                        .font(.system(size: 44))
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(wording.title)
                            .font(.title.bold())
                        Text(wording.subtitle)
                            .foregroundStyle(.secondary)
                    }
                }

                PlayerChooserField(label: "Your player:", devices: devices,
                                   selection: Binding(get: { devices.chosenPlayerID },
                                                      set: { devices.chosenPlayerID = $0 }))
                .fixedSize()

                if let player {
                    connectSteps(for: player)
                }

                if !hasSetUpBefore {
                    Divider()
                    Text("What happens next").font(.headline)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• QueueSync asks which player the drive belongs to and, if it has more than one, which firmware it runs.")
                        Text("• macOS asks you to grant access to the card, once.")
                        Text("• You choose your music: your entire library, or the artists, albums, genres and playlists you want.")
                        Text("• You review every change, then click Sync.")
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    Text("Meanwhile, browse your Music library in the sidebar.")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(32)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    /// The title and the line under it.
    private var wording: ConnectPageWording { devices.connectPageWording }

    /// The chosen player's connect steps, waiting drives, and card reader note.
    @ViewBuilder
    private func connectSteps(for player: PlayerDefinition) -> some View {
        let shortName = player.identity.shortName
        if player.recognition.connectSteps.isEmpty {
            Text(player.recognition.cardReaderOnly
                 ? "Turn off your \(shortName), take out its memory card and put the card in a card reader connected to your Mac."
                 : "Connect your \(shortName) to your Mac as a drive (USB storage), or put its card in a card reader.")
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(player.recognition.connectSteps.enumerated()), id: \.offset) { index, text in
                    step(index + 1, text)
                }
            }
        }

        if !waitingDrives.isEmpty {
            // With several drives, nothing says yet which one is waiting.
            let yourDrive = player.storage.hasManyDrives
                ? "one of your \(shortName)'s drives"
                : PlayerWording.yourDrive(player.firmwares.first.flatMap { player.profile(firmware: $0.id) })
            Label("Connected: \(waitingDrives.map { "“\($0)”" }.joined(separator: ", ")). If that's \(yourDrive), click Set Up… next to it in the sidebar.",
                  systemImage: "externaldrive.badge.questionmark")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }

        if let note = player.recognition.cardReaderNote {
            Label(note, systemImage: "sdcard")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        Label(text, systemImage: "\(number).circle.fill")
            .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview {
    ConnectPlayerView(devices: DeviceMonitor())
}
