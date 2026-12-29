//
//  NewDeviceSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The setup sheet shown the first time an eligible drive connects (or
//  from Set Up… in the sidebar). The user says which player the drive
//  belongs to, then which firmware it runs (for every built-in player,
//  even one with a single firmware), and then grants write access in an
//  Open panel (docs/PLAYERS.md §8). The firmware starts on the one the
//  drive's USB identity proves (Rockbox naming itself "Rockbox.org",
//  #181), else the maker's own, else the player's only one (#200), so
//  Continue works straight away.
//
//  HOW IT FITS
//  Presented by `RootView` whenever `DeviceMonitor.pendingVolume` is set.
//  The player is preselected when the drive's USB identity matched a
//  player's signature, or else when the user picked their player on the
//  welcome page and no card is set up for it yet (#411).
//
//  WHY ASK AT ALL
//  A different card or USB stick must never be mistaken for a player's
//  card. Only a drive the user explicitly confirms (remembered by its UUID)
//  is synced.
//
//  THE NAME (#409)
//  Filled in with the card's name (a player with built-in memory and a
//  card: the model's short name). Left as it is, or emptied, nothing is
//  saved and QueueSync goes on showing that one (`PlayerName`).
//
//  A PLAYER QUEUESYNC DOESN'T KNOW
//  The player chooser's "Set Up a Custom Player…" button opens
//  the custom player wizard. Once it's saved, the new player is selected;
//  cancelled, the previous choice stays.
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
//  A card that isn't one volume on the player's scheme (e.g. a reused
//  Raspberry Pi card: a small boot partition plus a Linux one) is warned
//  about here, where the user decides, with a "How to Fix This" link to
//  the player's Help page (no erase steps, #152); Later becomes the
//  default button. A scheme not checked on a real player is a grey note
//  that leaves the buttons alone. Continuing is still allowed. A drive in
//  a file system the chosen player can't read can't be set up for it.
//
//  COMING FROM Q2 SYNC
//  For a Q2, while Q2 Sync's settings are on this Mac, a button brings over
//  what the card was set to sync (`Q2SyncImport`). Like the Allow Access
//  button for Apple Books. Never asked, never shown for another player.
//  If Q2 Sync doesn't know the card (it was erased) but several others, a
//  dialog asks whose choices to use.
//  A card that still has only Q2 Sync's folder can't be set up (#388): the
//  sheet says so with a "How to Fix This" link, and leaves out the rest.
//
//  STOCK FIRMWARE
//  Setup doesn't offer to save the maker's firmware: setup names the
//  player, and the firmware choice here doesn't make a backup any more or
//  less needed. Install Firmware asks, at the point of risk (#94).
//

import SwiftUI

/// Asks which player a newly connected drive belongs to.
struct NewDeviceSheet: View {

    let volume: VolumeInfo
    let devices: DeviceMonitor

    /// The player the user selects (or that was preselected).
    @State private var playerID: PlayerID?

    /// The firmware the user selects. It starts on the player's starting
    /// firmware (`startingFirmware`, #200): the one the drive's USB
    /// identity proves (#181, Rockbox's USB name), else the maker's own,
    /// which is what most people run and don't know to change, else the
    /// player's only firmware. Anyone who installed another one changes it
    /// here; "Other or modified firmware…" is still there.
    @State private var firmwareID: FirmwareID?

    /// What was typed in the Name field; `nil` until it's changed, so the
    /// field shows the standard name for the player chosen.
    @State private var typedName: String?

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

    /// `true` if Q2 Sync's settings are on this Mac.
    @State private var hasQ2SyncSettings = Q2SyncChoices.exist()

    /// This card's choices from Q2 Sync, once the user brought them over.
    @State private var q2SyncChoices: DeviceSyncSettings?

    /// Why the choices couldn't be brought over, if so.
    @State private var q2SyncProblem: String?

    /// Q2 Sync's cards to pick from, when it doesn't know this one.
    @State private var q2SyncCards: [Q2SyncChoices.SavedCard] = []
    @State private var choosesQ2SyncCard = false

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

            if let setUpSibling, let player {
                Text("Its \(player.storage.drive(setUpSibling.driveID).name) (“\(setUpSibling.volumeName)”) is already set up.")
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                playerPicker
                if player != nil, cardFromQ2Sync == nil { nameField }
            }

            if let cardFromQ2Sync {
                VStack(alignment: .leading, spacing: 6) {
                    Label(cardFromQ2Sync.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    if let anchor = cardFromQ2Sync.helpAnchor {
                        HelpLink("How to Fix This", anchor: anchor)
                            .font(.callout)
                    }
                }
            } else if let formatProblem {
                VStack(alignment: .leading, spacing: 6) {
                    Label(formatProblem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    if let storageProfile {
                        HelpLink("How to Fix This", anchor: storageProfile.cardFormatHelpAnchor)
                            .font(.callout)
                    }
                }
            } else if let writeProblem {
                Label(writeProblem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let advice = formatAdvice {
                formatWarning(advice)
            }

            if let player, player.origin == .builtIn, setUpSibling == nil, cardFromQ2Sync == nil {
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

            if cardFromQ2Sync == nil {
                if hasQ2SyncSettings && Q2SyncChoices.apply(to: playerID) { q2SyncSection }

                Label(grantAccessNote, systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button(showsSiblings ? "Ignore These Drives" : "Ignore This Drive") {
                    devices.ignoreDrive(volume, withSiblings: showsSiblings)
                }
                .help(showsSiblings ? "Never ask about these drives again" : "Never ask about this drive again")
                Spacer()
                // With a format warning, Return means Later, so a card that
                // probably needs fixing isn't approved by reflex. A grey
                // note (an unchecked scheme) doesn't change the buttons.
                if formatAdvice?.isConfirmed != true {
                    Button("Later") { devices.postpone(volume, withSiblings: showsSiblings) }
                        .keyboardShortcut(.cancelAction)
                    Button("Continue…") { confirm() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canContinue)
                } else {
                    Button("Continue Anyway…") { confirm() }
                        .disabled(!canContinue)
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
            guard playerID == nil else { return }
            if let sibling = devices.pendingSetUpSibling, devices.catalog.definition(sibling.playerID) != nil {
                // This player's other drive: same player and firmware.
                playerID = sibling.playerID
                firmwareID = sibling.firmwareID
            } else {
                let setUp = Set(devices.setUpPlayers.map(\.id))
                // Not a retired player the menu doesn't list. Without a USB
                // match, the player whose connect steps you're following,
                // unless it's already set up: then nothing is chosen (#411).
                playerID = devices.catalog.preselection(matched: connection.matchedPlayer, setUp: setUp)
                    ?? devices.catalog.preselection(chosen: devices.chosenPlayerID, setUp: setUp,
                                                    playerConnected: devices.connected != nil)
                choosePlayer()
            }
            updateDrives()
        }
        // A sibling mounted or unplugged while the sheet is up.
        .onChange(of: devices.pendingSiblings.map(\.id)) { updateDrives() }
    }

    /// What the player is called while no name is chosen for it (#409).
    private var standardName: String {
        PlayerName.standard(volumeName: volume.name, shortName: player?.identity.shortName,
                            hasManyDrives: player?.storage.hasManyDrives ?? false)
    }

    /// The player's name in QueueSync, filled in with the standard one, and
    /// a line if another player has that name already.
    private var nameField: some View {
        let name = PlayerName.chosen(typedName ?? "", standard: standardName) ?? standardName
        return VStack(alignment: .leading, spacing: 4) {
            LabeledContent("Name:") {
                TextField("Name", text: Binding(get: { typedName ?? standardName }, set: { typedName = $0 }),
                          prompt: Text(standardName))
                    .labelsHidden()
                    .frame(width: 220)
            }
            .fixedSize()
            .help("Shown only in QueueSync. You can change it later.")
            if devices.hasPlayer(named: name) {
                Text("Another player is already called “\(name)”.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Which player this is; the chooser's link opens the wizard.
    private var playerPicker: some View {
        PlayerChooserField(label: "Player:", devices: devices, selection: $playerID,
                           sheetTitle: "Choose Your Player",
                           sheetMessage: "Not listed? Set up a custom player.",
                           otherTitle: "Set Up a Custom Player…",
                           onOther: { showsWizard = true },
                           recognized: connection.matchedPlayers)
        .fixedSize()
        .onChange(of: playerID) {
            choosePlayer()
            updateDrives()
        }
        .sheet(isPresented: $showsWizard) {
            CustomPlayerWizard(devices: devices) { playerID = $0 }
        }
    }

    /// Picks a custom player's only firmware (it has no firmware step), or
    /// starts a built-in player on its starting firmware (#200): the one
    /// the drive's USB identity proves (#181), else the maker's own, else
    /// its only one. A firmware chosen for another player doesn't carry over.
    private func choosePlayer() {
        guard let player else { firmwareID = nil; return }
        if player.origin != .builtIn {
            firmwareID = player.firmwares.first?.id
        } else {
            firmwareID = devices.startingFirmware(for: volume, player: player.id)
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

    /// Set if this drive is a card from Q2 Sync, which has to be erased
    /// first (and the drive isn't left out).
    private var cardFromQ2Sync: ManifestError? {
        guard driveRows.first?.isTicked ?? true, let storageProfile else { return nil }
        return devices.q2SyncProblem(with: volume, profile: storageProfile)
    }

    /// Why the chosen player can't use this drive's format, if it can't
    /// (and the drive isn't left out).
    private var formatProblem: String? {
        guard driveRows.first?.isTicked ?? true else { return nil }
        return storageProfile?.formatProblem(with: volume)
    }

    /// Why QueueSync can't write to this drive although the format fits
    /// (it's read-only), if so (#110).
    private var writeProblem: String? {
        guard driveRows.first?.isTicked ?? true else { return nil }
        return storageProfile?.writeProblem(with: volume)
    }

    /// `true` once a player and firmware are chosen, the format fits, the
    /// drive can be written, and the ticked drives each name a different
    /// drive.
    private var canContinue: Bool {
        guard profile != nil, cardFromQ2Sync == nil, formatProblem == nil, writeProblem == nil else { return false }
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
        // A player's other drive takes the player's name when it joins it.
        let customName = PlayerName.chosen(typedName ?? "", standard: standardName)
        guard !driveRows.isEmpty else {
            devices.confirm(volume, player: playerID, firmware: firmwareID, customName: customName,
                            q2SyncChoices: Q2SyncChoices.apply(to: playerID) ? q2SyncChoices : nil)
            return
        }
        // Unticked drives are left out once the first drive is granted.
        var leftOut = driveRows.filter { !$0.isTicked }.map(\.volume)
        for row in driveRows where row.isTicked {
            guard devices.confirm(row.volume, player: playerID, firmware: firmwareID, drive: row.driveID,
                                  customName: customName, leavingOut: leftOut) else { return }
            leftOut = []
        }
    }

    // MARK: - Coming from Q2 Sync

    /// The button that brings over the card's choices, or that they're in.
    @ViewBuilder private var q2SyncSection: some View {
        if q2SyncChoices != nil {
            Label("Your selections from Q2 Sync will be used.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Button("Import My Selections from Q2 Sync…") { bringOverQ2SyncChoices() }
                    .help("Selects the same music, audiobooks, podcasts and photos as in Q2 Sync. Other settings aren't brought over.")
                if let q2SyncProblem {
                    Label(q2SyncProblem, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .confirmationDialog("Which card's selections do you want to import?", isPresented: $choosesQ2SyncCard) {
                ForEach(q2SyncCards) { card in
                    Button(card.title) { useQ2SyncChoices(card.choices) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Q2 Sync has selections for more than one card.")
            }
        }
    }

    private func bringOverQ2SyncChoices() {
        guard let uuid = volume.uuid else { return }
        switch Q2SyncImport.ask(cardUUID: uuid) {
        case .choices(let choices):
            useQ2SyncChoices(choices)
        case .several(let cards):
            q2SyncCards = cards
            q2SyncProblem = nil
            choosesQ2SyncCard = true
        case .cancelled:
            break
        case .problem(let text):
            q2SyncProblem = text
        }
    }

    private func useQ2SyncChoices(_ choices: DeviceSyncSettings) {
        q2SyncChoices = choices
        q2SyncProblem = nil
        if let player {
            firmwareID = Q2SyncChoices.firmware(for: choices, on: player, selected: firmwareID)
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
        guard let profile = storageProfile(drive: row.driveID) else { return nil }
        return devices.q2SyncProblem(with: row.volume, profile: profile)?.localizedDescription
            ?? profile.formatProblem(with: row.volume) ?? profile.writeProblem(with: row.volume)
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
                drivePicker($driveRows[0])
            } else {
                LabeledContent("Drive:") { Text(sureLine(driveRows[0])) }
                    .fixedSize()
            }
        } else if driveRows.count > 1 {
            VStack(alignment: .leading, spacing: 8) {
                Text("Your \(shortName) shows up as \(driveRows.count) drives. Uncheck one to leave it out for now.")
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

    /// What happens next: one Open panel, or one per ticked drive.
    private var grantAccessNote: String {
        if driveRows.filter(\.isTicked).count > 1 {
            return "Next, click Allow Access twice, once for each drive."
        }
        return "Next, click Allow Access in the window that opens."
    }

    /// The sheet's title.
    private var title: String {
        guard let player else { return "Which Player Is This?" }
        if setUpSibling != nil { return "Set Up Your \(player.identity.shortName)’s Other Drive" }
        return "Is this your \(player.identity.fullName)?"
    }

    /// Advice if the card's layout is wrong for the chosen player.
    private var formatAdvice: CardFormatAdvice? {
        storageProfile.flatMap { devices.formatAdvice(for: volume, profile: $0) }
    }

    /// The format warning: what's wrong, what it means, and a link to the
    /// player's Help page. Orange when confirmed, grey when the scheme is
    /// only research.
    private func formatWarning(_ advice: CardFormatAdvice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(advice.problem, systemImage: advice.isConfirmed ? "exclamationmark.triangle.fill" : "info.circle")
                .foregroundStyle(advice.isConfirmed ? AnyShapeStyle(Color.orange) : AnyShapeStyle(HierarchicalShapeStyle.secondary))
                .fixedSize(horizontal: false, vertical: true)
            Text(advice.consequence)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            if let storageProfile {
                HelpLink("How to Fix This", anchor: storageProfile.cardFormatHelpAnchor)
                    .font(.callout)
            }
        }
        .padding(12)
        .background(advice.isConfirmed ? AnyShapeStyle(Color.orange.opacity(0.1)) : AnyShapeStyle(Color.secondary.opacity(0.1)),
                    in: RoundedRectangle(cornerRadius: 8))
    }

    /// How the drive is connected.
    private var connection: CardConnection { devices.connection(for: volume) }

    /// Explains what the connection suggests.
    private var connectionNote: String {
        switch connection {
        case .player(let id):
            let name = devices.catalog.definition(id)?.identity.fullName ?? "player"
            // "the", not "a": "a iPod mini" reads wrong, and names start with
            // any letter.
            return "This drive looks like the \(name), connected by USB."
        case .lookalikePlayers(let ids):
            let names = ids.compactMap { devices.catalog.definition($0)?.identity.fullName }
            let list = ListFormatter.localizedString(byJoining: names)
            return "The \(list) look the same to your Mac. Choose yours below."
        case .otherDrive, .unknown:
            if player?.recognition.cardReaderOnly == true {
                return "The \(shortName) syncs through a card reader. Check that this drive is its memory card."
            }
            if connection == .unknown { return "QueueSync couldn't tell how this drive is connected." }
            // Only a card goes in a card reader; an iPod in Apple's disk
            // mode also ends up here.
            guard PlayerWording.isCard(storageProfile) else {
                return "QueueSync doesn't recognize this drive as your \(shortName). That's fine if it is."
            }
            // "your", not "a": "a R1" reads wrong (#223).
            return "This isn't your \(shortName) on a USB cable. That's fine if it's \(PlayerWording.yourDrive(storageProfile)) in a card reader."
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
    NewDeviceSheet(volume: volume, devices: devices)
}
