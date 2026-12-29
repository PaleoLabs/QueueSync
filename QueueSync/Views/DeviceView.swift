//
//  DeviceView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The page shown when the player is selected in the sidebar, laid out like
//  Finder's iPod page: a header (icon, name, firmware, capacity, Eject)
//  and tabs in Finder's order: "General" (firmware and card), then what
//  to sync: "Music", "Audiobooks", "Podcasts" and "Photos".
//
//  HOW IT FITS
//  Shown by `RootView`. Actions go through `DeviceMonitor`; library data
//  comes from `LibraryModel`.
//

import AppKit
import SwiftUI

/// Header plus tabs for the connected player.
struct DeviceView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor
    let library: LibraryModel

    /// Holds which tab is showing, so the menus can switch it.
    @Environment(AutoSyncController.self) private var autoSync

    /// The last resolved selection and space numbers (see `MusicTabCache`).
    @State private var cache = MusicTabCache()

    var body: some View {
        let navigation = autoSync.navigation
        let (resolved, estimate) = resolvedSelection()
        let tabs = DeviceTab.tabs(for: connected.profile)
        let tab = navigation.deviceTab.shown(for: connected.profile)
        VStack(spacing: 0) {
            DeviceHeaderView(connected: connected, devices: devices,
                             showGeneral: { navigation.deviceTab = .general })
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

            Picker("Tab", selection: Binding(get: { tab }, set: { navigation.deviceTab = $0 })) {
                ForEach(tabs) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .modifier(EqualTabWidths(count: tabs.count))
            // A one-time tip on a new player's page, before anything is
            // chosen. The ID makes it a new offer, naming the right
            // player, when another one is shown.
            .background(TipAnchor(tip: ChooseContentTip(player: connected.profile.playerShortName),
                                  isOffered: offersChooseTip(tab: tab, tabs: tabs))
                .id(connected.device.volumeUUID))
            .padding(.bottom, 10)

            Divider()

            Group {
                switch tab {
                case .content(.music):
                    DeviceMusicView(connected: connected, devices: devices, library: library, resolved: resolved)
                case .content(.audiobooks):
                    DeviceAudiobooksView(connected: connected, devices: devices)
                case .content(.podcasts):
                    DevicePodcastsView(connected: connected, devices: devices)
                case .content(.photos):
                    DevicePhotosView(connected: connected, devices: devices)
                case .general:
                    DeviceGeneralView(connected: connected, devices: devices)
                        // Another player's page starts at the top, not at
                        // this one's scroll position (#259).
                        .id(connected.device.volumeUUID)
                }
            }
            // Fill the space so the Sync bar sits at the bottom on every tab.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            Divider()
            // Below every tab, like Finder: one Revert/Apply covers them all.
            DeviceSyncBar(connected: connected, devices: devices, estimate: estimate)
        }
        // Fill the whole detail area, pinned to the top, so the header
        // never floats to the middle when the content below is short.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .navigationTitle(connected.name)
        // Audiobooks, podcasts and photos count on the capacity bar on every tab.
        .task(id: connected.device.volumeUUID) {
            if connected.profile.audiobooks != nil { await autoSync.audiobooks.load() }
            if connected.profile.podcasts != nil { await autoSync.podcasts.load() }
            // Photos only when on: a big library takes a while to read.
            if connected.profile.photos != nil, connected.device.effectivePhotos.isEnabled {
                await autoSync.photos.load()
            }
        }
    }

    /// Whether the "Choose what to sync" tip is useful: General is showing,
    /// nothing is chosen, and QueueSync can write to the card.
    private func offersChooseTip(tab: DeviceTab, tabs: [DeviceTab]) -> Bool {
        tab == .general && tabs.count > 1 && devices.hasNothingToSync
            && connected.accessURL != nil && connected.profile.writeProblem(with: connected.volume) == nil
            && devices.cardRecordState != .fromQ2Sync && !autoSync.isShowingSheet
    }

    /// The shown music selection resolved against the library, and the
    /// capacity bar's numbers for it. Redone only when the selection,
    /// library or card changed, not on every redraw (typing in the filter,
    /// switching sections…).
    ///
    /// - Returns: `nil` for the selection before the library has been
    ///   read; the estimate then shows only what the card holds.
    private func resolvedSelection() -> (ResolvedSelection?, CapacityEstimate) {
        let selection = devices.shownSyncSettings?.music ?? connected.device.effectiveSelection
        // With music off the library isn't needed: nothing is chosen.
        guard let snapshot = library.snapshot ?? (selection.isEnabled ? nil : .empty) else {
            return (nil, capacity(for: nil))
        }
        // During a sync, the card as it was before (#398).
        let card = devices.barCard
        let key = MusicTabCache.Key(
            selection: selection, libraryLoad: library.loadCount, trackCount: snapshot.tracks.count,
            manifestSavedAt: card?.manifest?.updatedAt, manifestCount: card?.manifest?.entries.count,
            record: card?.record ?? .reading, cardListingID: devices.cardListingID,
            totalBytes: card?.totalBytes ?? 0, freeBytes: card?.freeBytes ?? 0,
            cardReadable: connected.accessURL != nil,
            audiobooks: audiobookInputs.map { $0.books }, audiobookSettings: audiobookInputs?.selection,
            podcasts: podcastInputs.map { $0.shows }, podcastSettings: podcastInputs?.selection,
            photoLoad: photoInputs == nil ? nil : autoSync.photos.loadCount, photoSettings: photoInputs?.selection,
            playableFormats: connected.profile.playableFormats, conversion: shownConversion,
            fileSizeLimit: connected.fileSizeLimit)
        let (resolved, estimate) = cache.values(for: key) {
            let formats = AudioOutputChooser(profile: connected.profile, conversion: shownConversion,
                                             fileSizeLimit: connected.fileSizeLimit)
            let resolved = SelectionResolver.resolve(selection, in: snapshot, formats: formats,
                                                     onCard: card?.manifest?.entries ?? [:])
            return (resolved, capacity(for: resolved))
        }
        return (resolved, estimate)
    }

    /// The General tab's conversion boxes (saved at once, like covers).
    private var shownConversion: MusicConversion { connected.device.effectiveMusicConversion }

    /// Apple Books' audiobooks and the shown Audiobooks settings, for the
    /// capacity bar, or `nil` if this player doesn't sync audiobooks or the
    /// books haven't been read (or have no list: a sync leaves the card's
    /// alone, #324). With audiobooks off they aren't needed: all go (#312).
    private var audiobookInputs: (books: [Audiobook], selection: AudiobookSelection)? {
        guard connected.profile.audiobooks != nil else { return nil }
        let settings = devices.shownSyncSettings?.audiobooks ?? connected.device.effectiveAudiobooks
        guard settings.isEnabled else { return ([], settings) }
        guard !autoSync.audiobooks.isListMissing,
              case .loaded(let books) = autoSync.audiobooks.state else { return nil }
        return (books, settings)
    }

    /// The Podcasts app's downloaded episodes and the shown Podcasts
    /// settings, for the capacity bar, or `nil` if this player doesn't sync
    /// podcasts or the episodes haven't been read. With podcasts off they
    /// aren't needed: all go (#312).
    private var podcastInputs: (shows: [PodcastShow], selection: PodcastSelection)? {
        guard connected.profile.podcasts != nil else { return nil }
        let settings = devices.shownSyncSettings?.podcasts ?? connected.device.effectivePodcasts
        guard settings.isEnabled else { return ([], settings) }
        guard case .loaded(let shows) = autoSync.podcasts.state else { return nil }
        return (shows, settings)
    }

    /// The Photos library, the shown Photos settings and the size of one
    /// copy, for the capacity bar, or `nil` if this player doesn't sync
    /// photos or the library hasn't been read. With photos off it isn't
    /// needed: all go (#354).
    private var photoInputs: (library: PhotoLibraryContents, selection: PhotoSelection, copyBytes: UInt64)? {
        guard let photos = connected.profile.photos else { return nil }
        let settings = devices.shownSyncSettings?.photos ?? connected.device.effectivePhotos
        let copyBytes = PhotoPlanner.estimatedCopyBytes(for: photos)
        guard settings.isEnabled else { return (PhotoLibraryContents(), settings, copyBytes) }
        guard let library = autoSync.photos.contents else { return nil }
        return (library, settings, copyBytes)
    }

    /// Capacity numbers for the connected card and a selection.
    ///
    /// - Parameter resolved: The resolved selection, or `nil` before the
    ///   library has been read.
    private func capacity(for resolved: ResolvedSelection?) -> CapacityEstimate {
        let card = devices.barCard
        return CapacityEstimate.compute(totalBytes: card?.totalBytes ?? 0,
                                        freeBytes: card?.freeBytes ?? 0,
                                        manifest: card?.manifest,
                                        missing: card?.missing ?? [],
                                        record: card?.record ?? .reading,
                                        selection: resolved,
                                        reserve: connected.profile.reservedFreeBytes,
                                        cardReadable: connected.accessURL != nil,
                                        audiobooks: audiobookInputs,
                                        podcasts: podcastInputs,
                                        photos: photoInputs,
                                        layout: CardLayout(profile: connected.profile, conversion: shownConversion),
                                        fileSizeLimit: connected.fileSizeLimit)
    }
}

/// Gives the tab bar one width per tab. Left to itself, macOS sometimes fits
/// each tab to its title and sometimes makes them all equal, so the bar
/// changed width between tabs (#259).
private struct EqualTabWidths: ViewModifier {
    let count: Int
    /// Fits "Audiobooks", the longest title.
    private let tabWidth: CGFloat = 96

    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.buttonSizing(.flexible).frame(width: CGFloat(count) * tabWidth)
        } else {
            content.fixedSize()
        }
    }
}

/// Big icon, name, firmware and capacity, like Finder's device header.
struct DeviceHeaderView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor
    /// Switches to the General tab (for the firmware update link).
    var showGeneral: () -> Void = {}

    @Environment(AutoSyncController.self) private var autoSync

    /// The firmwares the card's player can run.
    private var firmwares: [FirmwareDefinition] {
        devices.catalog.definition(connected.device.playerID)?.firmwares ?? []
    }

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: connected.profile.playerSymbolName)
                .font(.system(size: 44))
                .foregroundStyle(.tint)
                .frame(width: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(connected.name).font(.title2.bold()).lineLimit(1)
                Text("\(connected.profile.displayName(firmwareCount: firmwares.count)) · \(connected.connection.worded(for: connected.profile).label)")
                    .foregroundStyle(.secondary)
                Text(capacityText).font(.callout).foregroundStyle(.secondary)
                if connected.profile.writeProblem(with: connected.volume) != nil {
                    Button("This card is read-only", systemImage: "exclamationmark.triangle") {
                        showGeneral()
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                    .help("See why QueueSync can't sync to this card")
                } else if devices.cardRecordState == .fromQ2Sync {
                    Button("This \(PlayerWording.drive(connected.profile)) was set up by Q2 Sync", systemImage: "exclamationmark.triangle") {
                        showGeneral()
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                    .help("See why QueueSync can't sync to this \(PlayerWording.drive(connected.profile))")
                } else if let advice = devices.formatAdvice(for: connected.volume, profile: connected.profile) {
                    Button(advice.summary, systemImage: advice.isConfirmed ? "exclamationmark.triangle" : "info.circle") {
                        showGeneral()
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                    .help("See what's wrong with the card's format")
                }
                #if FIRMWARE_INSTALL
                // On every tab, General too, so the header keeps one height
                // and the tabs below don't move when you switch.
                if let latest = autoSync.firmware.latest(for: connected.profile),
                   autoSync.firmware.status(for: connected.device, profile: connected.profile)?.shouldNotify == true {
                    Button("\(connected.profile.firmwareName) \(latest.tag) is available", systemImage: "arrow.down.circle") { showGeneral() }
                        .buttonStyle(.link)
                        .font(.callout)
                }
                #endif
            }
            Spacer()
            Button {
                Task { await autoSync.eject() }
            } label: {
                Label("Eject", systemImage: "eject")
            }
            .disabled(devices.isEjecting || autoSync.isCardBusy)
            .help(autoSync.isCardBusy ? "QueueSync is using the \(PlayerWording.drive(connected.profile)). Wait for it to finish."
                  : devices.connectedDrives.count > 1 ? "Eject “\(connected.name)”"
                  : "Eject the \(PlayerWording.drive(connected.profile))")
        }
    }

    /// e.g. "256 GB · 255.1 GB available".
    private var capacityText: String {
        let style = ByteCountFormatStyle(style: .file)
        let total = connected.volume.totalCapacity.map { $0.formatted(style) } ?? "Unknown size"
        let free = connected.volume.availableCapacity.map { "\($0.formatted(style)) available" } ?? ""
        return [total, free].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// The General tab: firmware, after-sync steps and card details.
struct DeviceGeneralView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor

    /// Controls the "Forget this player?" confirmation.
    @State private var confirmingForget = false
    /// The Advanced… sheet of auto-sync answers is open (#99).
    @State private var editingAnswers = false

    /// For asking notification permission when auto-sync is turned on.
    @Environment(AutoSyncController.self) private var autoSync
    /// Opens the player report page in the browser.
    @Environment(\.openURL) private var openURL

    /// The firmwares the card's player can run.
    private var firmwares: [FirmwareDefinition] {
        devices.catalog.definition(connected.device.playerID)?.firmwares ?? []
    }

    var body: some View {
        ScrollViewReader { proxy in
            form
                // Scrolls to where a menu item's result appears.
                .task(id: autoSync.navigation.sectionToReveal) {
                    guard let section = autoSync.navigation.sectionToReveal else { return }
                    // Give a newly shown form a moment to lay out.
                    try? await Task.sleep(for: .milliseconds(100))
                    guard !Task.isCancelled else { return }
                    withAnimation { proxy.scrollTo(section, anchor: .top) }
                    autoSync.navigation.sectionToReveal = nil
                }
        }
    }

    private var form: some View {
        Form {
            if let problem = connected.accessProblem {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Button("Allow Access…") { devices.regrantAccess() }
                }
            }

            if let problem = connected.profile.writeProblem(with: connected.volume) {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } header: {
                    Text("Read-Only Card")
                }
            }

            if devices.cardRecordState == .fromQ2Sync {
                let problem = ManifestError.setUpByQ2Sync(drive: PlayerWording.drive(connected.profile))
                Section {
                    Label(problem.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    if let anchor = problem.helpAnchor { HelpLink("How to Fix This", anchor: anchor) }
                } header: {
                    Text("\(PlayerWording.driveTitle(connected.profile)) from Q2 Sync")
                }
            }

            if let advice = devices.formatAdvice(for: connected.volume, profile: connected.profile) {
                CardFormatAdviceSection(advice: advice, helpAnchor: connected.profile.cardFormatHelpAnchor)
            }

            PlayerNameSection(connected: connected, devices: devices)

            if firmwares.count > 1 {
                Section("Firmware") {
                    // A Binding that reads the current firmware and writes the
                    // user's choice back through the monitor (which saves it).
                    Picker("Installed on this \(connected.profile.playerShortName)", selection: Binding(
                        get: { connected.device.firmwareID },
                        set: { devices.setFirmware($0) })) {
                        ForEach(firmwares) { firmware in
                            Text(firmware.name).tag(firmware.id)
                        }
                    }
                    Text(connected.profile.versionLocationHint)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            #if FIRMWARE_INSTALL
            if connected.profile.extensions.contains(.firmwareInstall) {
                FirmwareUpdateSection(connected: connected, devices: devices, firmware: autoSync.firmware,
                                      installer: autoSync.installer)
            }
            #endif

            Section {
                Picker("When this \(connected.profile.playerShortName) connects", selection: Binding(
                    get: { connected.device.effectiveAutoSync },
                    set: { mode in
                        devices.setAutoSync(mode)
                        // Notifications need permission; ask when they're first needed.
                        if mode != .off { Task { await autoSync.notifications.requestPermission() } }
                    })) {
                    ForEach(AutoSyncMode.allCases) { Text($0.title).tag($0) }
                }
                // Only for Automatic, rather than a greyed-out row (#241).
                if connected.device.effectiveAutoSync == .automatic {
                    LabeledContent("When a sync needs a decision") {
                        Button("Advanced…") { editingAnswers = true }
                    }
                    .help("Answers chosen in advance for automatic syncs.")
                }
                if connected.device.effectiveAutoSync != .off {
                    OpenAtLoginPrompt()
                }
            } header: {
                Text("Auto-Sync")
            } footer: {
                // Nothing to say unless syncs run by themselves (#241).
                if connected.device.effectiveAutoSync == .automatic {
                    VStack(alignment: .leading, spacing: 6) {
                        if autoSync.isAutoSyncPaused {
                            Label("Paused for every player. Resume from the menu bar.",
                                  systemImage: "pause.circle")
                                .foregroundStyle(.orange)
                        }
                        Text(connected.device.autoSyncAnswers.footer)
                            .help("Automatic syncs follow every safety rule. If anything needs your review (the first sync, a different Music library, a failed check), they stop, open the preview here, and notify you. QueueSync must be running; it stays in the menu bar when its window is closed.")
                        if let summary = connected.device.autoSyncAnswers.summary {
                            Label(summary, systemImage: connected.device.autoSyncAnswers.removesAnything ? "exclamationmark.triangle" : "info.circle")
                                .foregroundStyle(connected.device.autoSyncAnswers.removesAnything ? .orange : .secondary)
                        }
                    }
                }
            }
            .sheet(isPresented: $editingAnswers) {
                AutoSyncAnswersSheet(answers: connected.device.autoSyncAnswers,
                                     playerName: "“\(connected.name)”",
                                     drive: PlayerWording.drive(connected.profile)) { devices.setAutoSyncAnswers($0) }
            }

            // The same setting as Sync Complete's "Don't show these steps again" (#290).
            Section {
                Toggle("Show what to do next after a sync", isOn: Binding(
                    get: { !devices.hidesSyncSteps(uuid: connected.device.volumeUUID) },
                    set: { devices.setHidesSyncSteps(!$0, uuid: connected.device.volumeUUID) }))
                    .help("Steps for playlists and covers still show when they're needed.")
            } header: {
                Text("Sync Complete")
            }

            if let covers = connected.profile.albumCovers {
                Section {
                    Toggle("Add covers", isOn: Binding(
                        get: { connected.device.effectiveAlbumCovers },
                        set: { devices.setAlbumCovers($0) }))
                } header: {
                    Text("Covers")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        // Where covers show on the player goes in the help
                        // tag, not on screen (#241).
                        let whereShown = connected.profile.extensions.contains(.coverFlowRefresh)
                            ? CoverFlowRefresh.help : connected.profile.coversNote
                        Text(Self.coversText(covers, profile: connected.profile))
                            .help(Self.coversHelp(profile: connected.profile) + " " + whereShown)
                        // The definition's note on covers, if any (#180).
                        if let note = connected.profile.featureNotes[.albumCovers] {
                            Text(note)
                        }
                    }
                }
            }

            ConversionSection(connected: connected, devices: devices)

            if connected.profile.importsPlaylists {
                Section {
                    Toggle("Import only new or changed playlists", isOn: Binding(
                        get: { connected.device.effectiveImportOnlyChangedPlaylists },
                        set: { devices.setImportOnlyChangedPlaylists($0) }))
                    HStack {
                        if connected.device.reimportAllPlaylists == true {
                            Label("Every playlist goes up for import at your next sync.", systemImage: "clock")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Cancel") { devices.setReimportAllPlaylists(false) }
                        } else {
                            Spacer()
                            Button("Put All Up for Import") { devices.setReimportAllPlaylists(true) }
                                .help("After a reset or a new card, or if a playlist on the \(connected.profile.playerShortName) looks out of date.")
                        }
                    }
                    .disabled(!connected.device.effectiveImportOnlyChangedPlaylists)
                } header: {
                    Text("Playlists")
                } footer: {
                    Text("Faster Import on the \(connected.profile.playerShortName).")
                        .help("On: the \(connected.profile.playerShortName)'s Import reads only new or changed playlists. Off (the default): every playlist stays in the card's playlist folder, and the \(connected.profile.playerShortName)'s Import reads them all, which can take minutes. QueueSync can't see whether you ran Import on the \(connected.profile.playerShortName), so when playlists from an earlier sync are still in the folder, the sync window asks, and takes them out only if you check \u{201C}I imported them on the \(connected.profile.playerShortName).\u{201D} Playlists already on the \(connected.profile.playerShortName) stay there either way.")
                }
            }

            // On any firmware of a player that has the backup, so the data
            // can be restored after switching back.
            if connected.profile.extensionsOnAnyFirmware.contains(.podDataBackup) {
                PodDataSection(model: autoSync.podData, connected: connected,
                               isBlocked: autoSync.isCardInUse(except: .podData))
            }

            Section {
                LabeledContent("Format", value: connected.volume.formatDescription ?? "Unknown")
                LabeledContent("Partition Scheme",
                               value: devices.partitionScheme(for: connected.volume, profile: connected.profile)?.displayName
                                   ?? (connected.connection.isThroughPlayer && connected.profile.partitionTableHiddenOverUSB
                                       ? "Not visible over USB (check in a card reader)" : "Unknown"))
                LabeledContent("ID", value: connected.device.volumeUUID)
                    .textSelection(.enabled)
                LabeledContent("Remembered Since",
                               value: connected.device.addedDate.formatted(date: .abbreviated, time: .omitted))
                // Buttons only; their help tags and Forget's dialog explain (#241).
                HStack {
                    Button("Verify \(PlayerWording.driveTitle(connected.profile))…") { autoSync.verifier.present() }
                        .disabled(connected.accessURL == nil || autoSync.isCardInUse(except: .verifier))
                        .help("Check every file QueueSync put on the \(PlayerWording.drive(connected.profile)) and fix damaged ones")
                    Button("Show Logs in Finder") { SupportActions.showSyncLogs() }
                        .help("A log of every sync, kept on this Mac")
                    Spacer()
                    Button("Forget This \(connected.profile.playerShortName)…", role: .destructive) { confirmingForget = true }
                        .help("Remove QueueSync's access to this \(connected.profile.playerShortName) and its settings")
                }
                // On its own row: the one above is full with long names (#265).
                Button("Send a Player Report…") { openURL(SupportActions.playerReport) }
                    .help("Say how your \(connected.profile.playerShortName) works with QueueSync, good or bad, on a page in your browser")
            } header: {
                Text("\(PlayerWording.driveTitle(connected.profile))")
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Forget “\(connected.name)”?", isPresented: $confirmingForget) {
            // Everything that uses the card covers the window with a sheet
            // (or blocks it), so the button itself needs no greying; but a
            // sync can start from the menu bar while this dialog is open (#202).
            Button("Forget", role: .destructive) {
                guard !autoSync.isCardInUse() else { return }
                devices.forgetConnectedDevice()
            }
        } message: {
            Text("QueueSync forgets its settings. If it connects again, QueueSync asks to set it up.")
        }
    }

    /// The Covers footer: which folders get a cover, named for the kinds
    /// the player holds, e.g. "Adds a cover.jpg to each album, audiobook
    /// and show folder, …".
    static func coversText(_ covers: AlbumCoverFeature, profile: DeviceProfile) -> String {
        // A player that shows only artwork inside the songs (#111).
        if !covers.writesFolderImage {
            return "Puts the album's cover inside AAC, MP3 and FLAC songs that have no artwork."
        }
        var folders = ["album"]
        if profile.audiobooks != nil { folders.append("audiobook") }
        if profile.podcasts != nil { folders.append("show") }
        let list = folders.count == 1 ? folders[0]
            : folders.dropLast().joined(separator: ", ") + " and " + (folders.last ?? "")
        return "Adds a \(covers.fileName) to each \(list) folder. Your own covers are kept."
    }

    /// The Covers footer's help tag: where each kind's cover comes from.
    static func coversHelp(profile: DeviceProfile) -> String {
        if profile.albumCovers?.writesFolderImage == false {
            return "Covers come from the album's artwork in Apple Music. Turning it on copies the songs without artwork again at your next sync, with a cover inside; turning it off copies them again without. Your Mac's files never change."
        }
        var sources = ["Album covers come from the album's artwork in Apple Music"]
        if profile.audiobooks != nil { sources.append("audiobook covers from the picture in the audiobook's file") }
        if profile.podcasts != nil { sources.append("show covers from the show's artwork in the Podcasts app") }
        let list = sources.count == 1 ? sources[0]
            : sources.dropLast().joined(separator: ", ") + ", and " + (sources.last ?? "")
        let yours = (profile.albumCovers?.folderArtworkNames ?? []).filter { $0.lowercased().hasSuffix(".jpg") }
        let kept = yours.isEmpty ? "" : " Your own \(yours.formatted(.list(type: .and))) files are never replaced."
        return list + ". Turning it on adds covers at your next sync; turning it off removes the covers QueueSync added." + kept
    }
}

/// The player's name in QueueSync (#409). Saved as it's typed, like the
/// Firmware Updates section's Installed version; emptied, it's the standard
/// name again.
private struct PlayerNameSection: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor

    @State private var nameText = ""

    /// What the player is called while no name is chosen for it.
    private var standardName: String { devices.standardName(of: connected.device) }

    var body: some View {
        Section {
            TextField("Name", text: $nameText, prompt: Text(standardName))
                .help("Shown only in QueueSync. Leave it empty to use “\(standardName)”.")
                .onChange(of: nameText) { _, text in save(text) }
        }
        .onAppear { nameText = connected.name }
        // Follow changes made elsewhere (Settings, the card renamed in
        // Finder), unless it's the user's own typing.
        .onChange(of: connected.name) { _, name in
            if PlayerName.chosen(nameText, standard: standardName) != connected.device.customName { nameText = name }
        }
    }

    private func save(_ text: String) {
        do {
            try devices.setName(text, uuid: connected.device.volumeUUID)
        } catch {
            devices.errorMessage = "Couldn't save the name: \(error.localizedDescription)"
        }
    }
}

/// Says what's wrong with the card's layout for its player and what it
/// means, with a link to the player's Help page (#152). It gives no erase
/// steps: QueueSync never formats a card itself.
struct CardFormatAdviceSection: View {

    let advice: CardFormatAdvice
    /// The `UserGuide` anchor of the player's "Card format" section.
    let helpAnchor: String

    var body: some View {
        Section {
            Label(advice.problem, systemImage: advice.isConfirmed ? "exclamationmark.triangle.fill" : "info.circle")
                .foregroundStyle(advice.isConfirmed ? AnyShapeStyle(Color.orange) : AnyShapeStyle(HierarchicalShapeStyle.secondary))
                .fixedSize(horizontal: false, vertical: true)
            HelpLink("How to Fix This", anchor: helpAnchor)
        } header: {
            Text("Card Format")
        } footer: {
            Text(advice.consequence)
        }
    }
}
