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
//  A PLAYER WITH MORE THAN ONE DRIVE (docs/PLAYERS.md §7.1)
//  Built-in memory and a card show up as two drives. Once such a player
//  is chosen, the sheet says which drive this is: a line when it can tell
//  (a card reader, the other drive already set up, the drive's name or
//  size), or a "Which drive is this?" pop-up. When both drives are new,
//  one row per drive, both ticked: each is granted access in its own Open
//  panel. If the second panel is cancelled, the first drive stays set up
//  and the sheet comes back for the second, with the player and firmware
//  taken from the first; that's also how a drive turning up later (a card
//  put in after setup) is asked about.
//
//  CARD FORMAT
//  A card that isn't one volume on Master Boot Record (e.g. a reused
//  Raspberry Pi card: a small boot partition plus a Linux one) is warned
//  about here, where the user decides, with the Disk Utility steps; Later
//  becomes the default button. Continuing is still allowed. A drive in a
//  file system the chosen player can't read can't be set up for it.
//
//  STOCK FIRMWARE (direct download)
//  Picking an aftermarket firmware that installs from the card with no
//  stock firmware saved on the Mac shows `FirmwareStockSetupBox`, offering
//  to save the maker's file now so there's a way back. It's optional:
//  Continue without it is "later".
//

import SwiftUI

/// Asks which player a newly connected drive belongs to.
struct NewDeviceSheet: View {

    let volume: VolumeInfo
    let devices: DeviceMonitor
    #if FIRMWARE_INSTALL
    let installer: FirmwareInstaller

    /// The players whose stock firmware was already saved when the sheet
    /// opened (`nil` until it opens). The stock box shows only if the
    /// chosen player's wasn't, and stays to confirm a save.
    @State private var savedStockPlayersAtOpen: Set<PlayerID>?
    #endif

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

    /// The drives being set up, for a player with more than one drive:
    /// this one, then its new siblings. Empty for a player with one drive.
    @State private var driveRows: [DriveRow] = []

    /// The "Other…" row's tag: not a real player.
    private static let otherTag = PlayerID(rawValue: "other")

    /// The "Other or modified firmware…" row's tag: not a real firmware.
    private static let otherFirmwareTag = FirmwareID(rawValue: "other")

    private var player: PlayerDefinition? { playerID.flatMap(devices.catalog.definition) }

    /// A sibling already set up for this player: this drive is its other
    /// one, so only the drive is asked.
    private var setUpSibling: KnownDevice? {
        devices.pendingSetUpSibling.flatMap { $0.playerID == playerID ? $0 : nil }
    }

    /// The player's short name, or "player" before one is chosen.
    private var shortName: String { player?.identity.shortName ?? "player" }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: player?.identity.symbolName ?? "externaldrive")
                    .font(.system(size: 40))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title2.bold())
                    Text(volumeDescription)
                        .foregroundStyle(.secondary)
                }
            }

            Label(connectionNote, systemImage: connection.isThroughPlayer ? "cable.connector" : "sdcard")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

            Text("QueueSync will only ever write to a drive you confirm here. It remembers this drive by its unique ID, so other drives are never mistaken for it.")
                .fixedSize(horizontal: false, vertical: true)

            if let setUpSibling, let player {
                Text("Your \(player.identity.fullName) is already set up on its \(player.storage.drive(setUpSibling.driveID).name) (“\(setUpSibling.name)”). This is its other drive.")
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                playerPicker
            }

            if let formatProblem {
                Label(formatProblem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let advice = formatAdvice {
                formatWarning(advice)
            }

            if let player, player.origin == .builtIn, setUpSibling == nil {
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

            driveSection

            #if FIRMWARE_INSTALL
            if let profile, FirmwareStockSetupBox.shows(for: profile),
               let atOpen = savedStockPlayersAtOpen, !atOpen.contains(profile.playerID) {
                FirmwareStockSetupBox(installer: installer, playerID: profile.playerID,
                                      firmwareName: profile.firmwareName)
            }
            #endif

            Label(grantAccessNote, systemImage: "info.circle")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button(showsSiblings ? "Ignore These Drives" : "Ignore This Drive") {
                    devices.ignoreDrive(volume, withSiblings: showsSiblings)
                }
                .help(showsSiblings ? "Never ask about these drives again" : "Never ask about this drive again")
                Spacer()
                // With a format warning, Return means Later, so a card that
                // probably needs erasing isn't approved by reflex.
                if formatAdvice == nil {
                    Button("Later") { devices.postpone(volume, withSiblings: showsSiblings) }
                        .keyboardShortcut(.cancelAction)
                    Button("Continue…") { confirm() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canContinue || isSavingStock)
                } else {
                    Button("Continue Anyway…") { confirm() }
                        .disabled(!canContinue || isSavingStock)
                    Button("Later") { devices.postpone(volume, withSiblings: showsSiblings) }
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
            #if FIRMWARE_INSTALL
            savedStockPlayersAtOpen = Set(installer.savedStocks.keys)
            installer.clearStockSaveError()
            #endif
            guard playerID == nil else { return }
            if let sibling = devices.pendingSetUpSibling, devices.catalog.definition(sibling.playerID) != nil {
                // This player's other drive: same player and firmware.
                playerID = sibling.playerID
                firmwareID = sibling.firmwareID
            } else {
                // Not a retired player the menu doesn't list.
                let matched = devices.catalog.preselection(matched: connection.matchedPlayer,
                                                           setUp: Set(devices.setUpPlayers.map(\.id)))
                // With nothing connected, the player whose connect steps
                // you're following. With a player connected, that's the
                // last one plugged in, already set up: a wrong guess, so
                // nothing is chosen.
                playerID = matched ?? (devices.connected == nil ? devices.chosenPlayerID : nil)
                choosePlayer()
            }
            updateDrives()
        }
        // A sibling mounted or unplugged while the sheet is up.
        .onChange(of: devices.pendingSiblings.map(\.id)) { updateDrives() }
    }

    /// Which player this is, ending with "Other…" for the wizard.
    /// `true` while a chosen stock file is being checked and saved.
    private var isSavingStock: Bool {
        #if FIRMWARE_INSTALL
        installer.isSavingStock
        #else
        false
        #endif
    }

    private var playerPicker: some View {
        Picker("Player:", selection: $playerID) {
            PlayerMenuItems(devices: devices)
            Divider()
            Text("Other… (set up a new player)").tag(Optional(Self.otherTag))
        }
        .pickerStyle(.menu)
        .fixedSize()
        .onChange(of: playerID) { old, new in
            if new == Self.otherTag {
                previousPlayerID = old
                showsWizard = true
            } else {
                choosePlayer()
                updateDrives()
            }
        }
        .sheet(isPresented: $showsWizard, onDismiss: {
            if playerID == Self.otherTag { playerID = previousPlayerID }
        }) {
            CustomPlayerWizard(devices: devices) { playerID = $0 }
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

    /// The chosen player's storage facts on one of its drives (`nil`: its
    /// Card drive), which are the same for every firmware: its first
    /// firmware's profile, before a firmware is chosen.
    private func storageProfile(drive: DriveID?) -> DeviceProfile? {
        guard let player, let firmware = player.firmwares.first else { return nil }
        return player.profile(firmware: firmware.id, drive: drive)
    }

    /// The storage facts for this drive.
    private var storageProfile: DeviceProfile? { storageProfile(drive: driveRows.first?.driveID) }

    /// Why the chosen player can't use this drive's format, if it can't
    /// (and the drive isn't left out).
    private var formatProblem: String? {
        guard driveRows.first?.isTicked ?? true else { return nil }
        return storageProfile?.formatProblem(with: volume)
    }

    /// `true` once a player and firmware are chosen, the format fits, and
    /// the ticked drives each name a different drive.
    private var canContinue: Bool {
        guard profile != nil, formatProblem == nil else { return false }
        guard !driveRows.isEmpty else { return true }
        let ticked = driveRows.filter(\.isTicked)
        return !ticked.isEmpty && sharedDriveName == nil
            && ticked.allSatisfy { $0.id == volume.id || siblingFormatProblem($0) == nil }
    }

    /// Sets the drive up with the chosen player and firmware; for a player
    /// with more than one drive, each ticked drive in turn, one Open panel
    /// each. A cancelled panel stops there: drives already granted stay
    /// set up, and the sheet comes back for the rest.
    private func confirm() {
        guard let playerID, let firmwareID, canContinue else { return }
        guard !driveRows.isEmpty else {
            devices.confirm(volume, player: playerID, firmware: firmwareID)
            return
        }
        // Unticked drives are left out once the first drive is granted.
        var leftOut = driveRows.filter { !$0.isTicked }.map(\.volume)
        for row in driveRows where row.isTicked {
            guard devices.confirm(row.volume, player: playerID, firmware: firmwareID, drive: row.driveID,
                                  leavingOut: leftOut) else { return }
            leftOut = []
        }
    }

    // MARK: - Drives

    /// One drive the sheet sets up, for a player with more than one drive.
    private struct DriveRow: Identifiable, Equatable {
        let volume: VolumeInfo
        /// Whether to set it up now.
        var isTicked = true
        /// What QueueSync could tell about which drive it is.
        var choice: DriveChoice
        /// The drive chosen: the choice's, or the user's from the pop-up.
        var driveID: DriveID
        var id: String { volume.id }
    }

    /// `true` when the sheet sets up more than one drive.
    private var showsSiblings: Bool { driveRows.count > 1 }

    /// Works out which drive each volume is, once a player is chosen,
    /// keeping the ticks and pop-up answers of drives already shown.
    private func updateDrives() {
        guard let player, player.storage.hasManyDrives else { driveRows = []; return }
        let volumes = [volume] + (setUpSibling == nil ? devices.pendingSiblings : [])
        let choices = devices.driveChoices(for: volumes, player: player.id) ?? []
        let old = Dictionary(driveRows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        driveRows = zip(volumes, choices).map { volume, choice in
            var row = DriveRow(volume: volume, choice: choice, driveID: choice.driveID)
            if let kept = old[volume.id], kept.choice == choice {
                row.isTicked = kept.isTicked
                row.driveID = kept.driveID
            }
            return row
        }
    }

    /// The drive's name, e.g. "Built-in".
    private func driveName(_ id: DriveID) -> String {
        player?.storage.drive(id).name ?? "Card"
    }

    /// The drive two ticked rows both name, if any.
    private var sharedDriveName: String? {
        let ticked = driveRows.filter(\.isTicked).map(\.driveID)
        return ticked.first { id in ticked.filter { $0 == id }.count > 1 }.map(driveName)
    }

    /// Why a sibling row's volume can't be used as its chosen drive.
    private func siblingFormatProblem(_ row: DriveRow) -> String? {
        storageProfile(drive: row.driveID)?.formatProblem(with: row.volume)
    }

    /// Why QueueSync is sure which drive this is, e.g. "in a card reader".
    private func reasonText(_ choice: DriveChoice) -> String? {
        guard case .sure(let id, let reason) = choice else { return nil }
        let other = player?.storage.effectiveDrives.first { $0.id != id }?.name ?? "other drive"
        switch reason {
        case .onlyDrive: return nil
        case .cardReader: return "in a card reader"
        case .otherDriveSetUp:
            return setUpSibling != nil ? "the \(other) is set up already" : "the other drive is the \(other)"
        case .hints: return "recognized by its name and size"
        }
    }

    /// e.g. "Card (in a card reader)", or the drive's name alone.
    private func sureLine(_ row: DriveRow) -> String {
        let name = driveName(row.driveID)
        return reasonText(row.choice).map { "\(name) (\($0))" } ?? name
    }

    /// A volume's size, e.g. "128 GB".
    private func sizeText(_ volume: VolumeInfo) -> String? {
        volume.totalCapacity.map { $0.formatted(ByteCountFormatStyle(style: .file)) }
    }

    /// The "Which drive is this?" pop-up for one row.
    private func drivePicker(_ row: Binding<DriveRow>) -> some View {
        Picker("Which drive is this?", selection: row.driveID) {
            ForEach(player?.storage.effectiveDrives ?? []) { drive in
                Text(drive.name).tag(drive.id)
            }
        }
        .pickerStyle(.menu)
        .fixedSize()
    }

    /// Which drive this is, or one row per drive when both are new.
    @ViewBuilder private var driveSection: some View {
        if driveRows.count == 1 {
            if driveRows[0].choice.asks {
                VStack(alignment: .leading, spacing: 4) {
                    drivePicker($driveRows[0])
                    Text("Your \(shortName) has \(driveList). QueueSync asks once and remembers.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                LabeledContent("Drive:") { Text(sureLine(driveRows[0])) }
                    .fixedSize()
            }
        } else if driveRows.count > 1 {
            VStack(alignment: .leading, spacing: 8) {
                Text("Your \(shortName) shows up as \(driveRows.count) drives. Untick one to leave it out for now.")
                    .fixedSize(horizontal: false, vertical: true)
                ForEach($driveRows) { $row in
                    VStack(alignment: .leading, spacing: 4) {
                        Toggle(isOn: $row.isTicked) { Text(rowTitle(row)) }
                        if row.isTicked {
                            VStack(alignment: .leading, spacing: 4) {
                                if row.choice.asks {
                                    drivePicker($row)
                                } else if let reason = reasonText(row.choice) {
                                    Text("“\(row.volume.name)”, \(reason)")
                                        .font(.callout)
                                        .foregroundStyle(.secondary)
                                }
                                if row.id != volume.id, let problem = siblingFormatProblem(row) {
                                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                                        .foregroundStyle(.orange)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.leading, 20)
                        }
                    }
                }
                if let sharedDriveName {
                    Label("Two drives can't both be the \(sharedDriveName).", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    /// A row's title: "Built-in, 8 GB" once the drive is known, else the
    /// volume's name and size.
    private func rowTitle(_ row: DriveRow) -> String {
        let name = row.choice.asks ? "“\(row.volume.name)”" : driveName(row.driveID)
        return [name, sizeText(row.volume)].compactMap { $0 }.joined(separator: ", ")
    }

    /// The player's drives in words, e.g. "a Built-in drive and a Card drive".
    private var driveList: String {
        let names = (player?.storage.effectiveDrives ?? []).map { "a \($0.name) drive" }
        return ListFormatter.localizedString(byJoining: names)
    }

    /// What happens next: one Open panel, or one per ticked drive.
    private var grantAccessNote: String {
        if driveRows.filter(\.isTicked).count > 1 {
            return "Next, macOS will show each drive in an Open window. You'll be asked twice, once for each drive: click Grant Access each time to let QueueSync change files on that drive only."
        }
        return "Next, macOS will show this drive in an Open window. Click Grant Access to let QueueSync change files on this drive only."
    }

    /// The sheet's title.
    private var title: String {
        guard let player else { return "Which player is this?" }
        if setUpSibling != nil { return "Set Up Your \(player.identity.shortName)’s Other Drive" }
        return "Is this your \(player.identity.fullName)?"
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

    /// e.g. "“MYCARD” · 256 GB · ExFAT", or "Two drives…" when the
    /// sheet sets up both of a player's drives.
    private var volumeDescription: String {
        if showsSiblings { return driveRows.count == 2 ? "Two drives on the same USB cable" : "\(driveRows.count) drives on the same USB cable" }
        let size = volume.totalCapacity.map { $0.formatted(ByteCountFormatStyle(style: .file)) }
        return ["“\(volume.name)”", size, volume.formatDescription]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

#Preview {
    let devices = DeviceMonitor()
    let volume = VolumeInfo(url: URL(filePath: "/Volumes/MYCARD"), uuid: "X", name: "MYCARD",
                            isRemovable: true, isEjectable: true, isInternal: false,
                            isRootFileSystem: false, formatDescription: "ExFAT",
                            totalCapacity: 256_000_000_000, availableCapacity: 255_000_000_000)
    #if FIRMWARE_INSTALL
    NewDeviceSheet(volume: volume, devices: devices, installer: FirmwareInstaller(devices: devices))
    #else
    NewDeviceSheet(volume: volume, devices: devices)
    #endif
}
