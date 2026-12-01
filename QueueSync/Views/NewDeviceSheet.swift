//
//  NewDeviceSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The setup sheet shown the first time an eligible drive connects (or
//  from Set Up… in the sidebar). The user says which player the drive
//  belongs to, then which firmware it runs (for every built-in player,
//  even one with a single firmware; neither is guessed), and then grants
//  write access in an Open panel (docs/PLAYERS.md §8).
//
//  HOW IT FITS
//  Presented by `RootView` whenever `DeviceMonitor.pendingVolume` is set.
//  The player is preselected when the drive's USB identity matched a
//  player's signature, or else when the user picked their player on the
//  welcome page.
//
//  WHY ASK AT ALL
//  A different card or USB stick must never be mistaken for a player's
//  card. Only a drive the user explicitly confirms (remembered by its UUID)
//  is synced.
//
//  A PLAYER QUEUESYNC DOESN'T KNOW
//  The player list ends with "Other… (set up a new player)", which opens
//  the custom player wizard. Once it's saved, the new player is selected;
//  cancelled, the previous choice comes back.
//
//  FIRMWARE QUEUESYNC DOESN'T LIST
//  The firmware list ends with "Other or modified firmware…", which opens
//  the wizard started from the player's first firmware (docs/PLAYERS.md
//  §8.1). Saved, the new custom player is selected (custom players skip
//  the firmware step); cancelled, the previous firmware choice comes back.
//
//  CARD FORMAT
//  A card that isn't one volume on Master Boot Record (e.g. a reused
//  Raspberry Pi card: a small boot partition plus a Linux one) is warned
//  about here, where the user decides, with the Disk Utility steps; Later
//  becomes the default button. Continuing is still allowed. A drive in a
//  file system the chosen player can't read can't be set up for it.
//

import SwiftUI

/// Asks which player a newly connected drive belongs to.
struct NewDeviceSheet: View {

    let volume: VolumeInfo
    let devices: DeviceMonitor

    /// The player the user selects (or that was preselected).
    @State private var playerID: PlayerID?

    /// The firmware the user selects. Nothing is preselected when the
    /// player has more than one: a wrong guess would name the wrong menus
    /// on the player and check the wrong firmware, so Continue waits.
    @State private var firmwareID: FirmwareID?

    /// The player chosen before "Other…", restored if the wizard is
    /// cancelled.
    @State private var previousPlayerID: PlayerID?

    /// Whether the custom player wizard is open.
    @State private var showsWizard = false

    /// The firmware chosen before "Other or modified firmware…", restored
    /// if the wizard is cancelled.
    @State private var previousFirmwareID: FirmwareID?

    /// The built-in player whose unlisted firmware the wizard is
    /// describing, while it's open.
    @State private var otherFirmwarePlayer: PlayerDefinition?

    /// The "Other…" row's tag: not a real player.
    private static let otherTag = PlayerID(rawValue: "other")

    /// The "Other or modified firmware…" row's tag: not a real firmware.
    private static let otherFirmwareTag = FirmwareID(rawValue: "other")

    private var player: PlayerDefinition? { playerID.flatMap(devices.catalog.definition) }

    /// The player's short name, or "player" before one is chosen.
    private var shortName: String { player?.identity.shortName ?? "player" }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: player?.identity.symbolName ?? "externaldrive")
                    .font(.system(size: 40))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(player.map { "Is this your \($0.identity.fullName)?" } ?? "Which player is this?")
                        .font(.title2.bold())
                    Text(volumeDescription)
                        .foregroundStyle(.secondary)
                }
            }

            Label(connectionNote, systemImage: connection.isThroughPlayer ? "cable.connector" : "sdcard")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

            Text("QueueSync will only ever write to a card you confirm here. It remembers this card by its unique ID, so other drives are never mistaken for it.")
                .fixedSize(horizontal: false, vertical: true)

            Picker("Player:", selection: $playerID) {
                // The tags are optional to match the selection, which may
                // start empty.
                ForEach(devices.catalog.players) { player in
                    Text(player.identity.fullName).tag(Optional(player.id))
                }
                Text("Other… (set up a new player)").tag(Optional(Self.otherTag))
            }
            .pickerStyle(.radioGroup)
            .onChange(of: playerID) { old, new in
                if new == Self.otherTag {
                    previousPlayerID = old
                    showsWizard = true
                } else {
                    choosePlayer()
                }
            }
            .sheet(isPresented: $showsWizard, onDismiss: {
                if playerID == Self.otherTag { playerID = previousPlayerID }
            }) {
                CustomPlayerWizard(devices: devices) { playerID = $0 }
            }

            if let formatProblem {
                Label(formatProblem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let advice = formatAdvice {
                formatWarning(advice)
            }

            if let player, player.origin == .builtIn {
                VStack(alignment: .leading, spacing: 4) {
                    Picker("Firmware on this \(shortName):", selection: $firmwareID) {
                        ForEach(player.firmwares) { firmware in
                            Text(firmware.name).tag(Optional(firmware.id))
                        }
                        Text("Other or modified firmware…").tag(Optional(Self.otherFirmwareTag))
                    }
                    .pickerStyle(.radioGroup)
                    if let hint = player.recognition.firmwareHint {
                        Text(hint)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Label("Next, macOS will show this card in an Open window. Click Grant Access to let QueueSync change files on this card only.",
                  systemImage: "info.circle")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Ignore This Drive") { devices.ignoreDrive(volume) }
                    .help("Never ask about this drive again")
                Spacer()
                // With a format warning, Return means Later, so a card that
                // probably needs erasing isn't approved by reflex.
                if formatAdvice == nil {
                    Button("Later") { devices.postpone(volume) }
                        .keyboardShortcut(.cancelAction)
                    Button("Continue…") { confirm() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canContinue)
                } else {
                    Button("Continue Anyway…") { confirm() }
                        .disabled(!canContinue)
                    Button("Later") { devices.postpone(volume) }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 460)
        // Here, not on the firmware picker: saving selects a custom player,
        // which hides the picker while the wizard closes.
        .onChange(of: firmwareID) { old, new in
            guard new == Self.otherFirmwareTag else { return }
            previousFirmwareID = old
            otherFirmwarePlayer = player
        }
        .sheet(item: $otherFirmwarePlayer, onDismiss: {
            // Cancelled: "Other…" is still chosen, which has no profile.
            // (Saved: the custom player is chosen, with its own firmware.)
            if profile == nil { firmwareID = previousFirmwareID }
        }) { source in
            CustomPlayerWizard(devices: devices, otherFirmwareOf: source) { playerID = $0 }
        }
        .onAppear {
            guard playerID == nil else { return }
            playerID = connection.matchedPlayer ?? devices.chosenPlayerID
            choosePlayer()
        }
    }

    /// Picks a custom player's only firmware (it has no firmware step), or
    /// clears a firmware the chosen built-in player doesn't have.
    private func choosePlayer() {
        guard let player else { firmwareID = nil; return }
        if player.origin != .builtIn {
            firmwareID = player.firmwares.first?.id
        } else if let firmwareID, player.firmware(firmwareID) == nil {
            self.firmwareID = nil
        }
    }

    /// The chosen player's profile, once a firmware is chosen too.
    private var profile: DeviceProfile? {
        guard let player, let firmwareID else { return nil }
        return player.profile(firmware: firmwareID)
    }

    /// The chosen player's storage facts, which are the same for every
    /// firmware: its first firmware's profile, before a firmware is chosen.
    private var storageProfile: DeviceProfile? {
        guard let player, let firmware = player.firmwares.first else { return nil }
        return player.profile(firmware: firmware.id)
    }

    /// Why the chosen player can't use this drive's format, if it can't.
    private var formatProblem: String? {
        storageProfile?.formatProblem(with: volume)
    }

    /// `true` once a player and firmware are chosen and the format fits.
    private var canContinue: Bool { profile != nil && formatProblem == nil }

    /// Sets the drive up with the chosen player and firmware.
    private func confirm() {
        guard let playerID, let firmwareID, canContinue else { return }
        devices.confirm(volume, player: playerID, firmware: firmwareID)
    }

    /// Whether the Disk Utility steps are shown.
    @State private var showsSteps = false

    /// Advice if the card's layout is wrong for the chosen player.
    private var formatAdvice: CardFormatAdvice? {
        storageProfile.flatMap { devices.formatAdvice(for: volume, profile: $0) }
    }

    /// The format warning, with the Disk Utility steps behind a disclosure.
    private func formatWarning(_ advice: CardFormatAdvice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(advice.problem, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
            Text("Erase it in Disk Utility before using it with the \(shortName). QueueSync never erases or formats a card.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            DisclosureGroup("How to Erase It", isExpanded: $showsSteps) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(advice.steps.enumerated()), id: \.offset) { index, step in
                        Label(step, systemImage: "\(index + 1).circle")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Button("Open Disk Utility") { CardFormatAdviceSection.openDiskUtility() }
                }
                .font(.callout)
                .padding(.top, 4)
            }
        }
        .padding(12)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }

    /// How the drive is connected.
    private var connection: CardConnection { devices.connection(for: volume) }

    /// Explains what the connection suggests.
    private var connectionNote: String {
        switch connection {
        case .player(let id):
            let name = devices.catalog.definition(id)?.identity.fullName ?? "player"
            return "This drive looks like a \(name) connected by USB."
        case .lookalikePlayers(let ids):
            let names = ids.compactMap { devices.catalog.definition($0)?.identity.fullName }
            let list = ListFormatter.localizedString(byJoining: names)
            return "This drive is a player connected by USB. The \(list) look the same to your Mac, so choose which one this is below."
        case .otherDrive:
            return "This drive is in a card reader or is another kind of drive, not a \(shortName) on a USB cable. That's fine if it's your \(shortName)'s card."
        case .unknown:
            return "QueueSync couldn't tell how this drive is connected."
        }
    }

    /// e.g. "“MYCARD” · 256 GB · ExFAT".
    private var volumeDescription: String {
        let size = volume.totalCapacity.map { $0.formatted(ByteCountFormatStyle(style: .file)) }
        return ["“\(volume.name)”", size, volume.formatDescription]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

#Preview {
    NewDeviceSheet(
        volume: VolumeInfo(url: URL(filePath: "/Volumes/MYCARD"), uuid: "X", name: "MYCARD",
                           isRemovable: true, isEjectable: true, isInternal: false,
                           isRootFileSystem: false, formatDescription: "ExFAT",
                           totalCapacity: 256_000_000_000, availableCapacity: 255_000_000_000),
        devices: DeviceMonitor())
}
