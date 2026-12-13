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
        // A tab this player doesn't have (left from another card) shows General.
        let tab = tabs.contains(navigation.deviceTab) ? navigation.deviceTab : .general
        VStack(spacing: 0) {
            DeviceHeaderView(connected: connected, devices: devices,
                             isShowingGeneral: tab == .general,
                             showGeneral: { navigation.deviceTab = .general })
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

            Picker("Tab", selection: Binding(get: { tab }, set: { navigation.deviceTab = $0 })) {
                ForEach(tabs) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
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
        .navigationTitle(connected.device.name)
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
        let key = MusicTabCache.Key(
            selection: selection, libraryLoad: library.loadCount, trackCount: snapshot.tracks.count,
            manifestSavedAt: devices.cardManifest?.updatedAt, manifestCount: devices.cardManifest?.entries.count,
            record: devices.cardRecordState,
            totalBytes: connected.volume.totalCapacity ?? 0, freeBytes: connected.volume.availableCapacity ?? 0,
            cardReadable: connected.accessURL != nil,
            audiobooks: audiobookInputs.map { $0.books }, audiobookSettings: audiobookInputs?.selection,
            podcasts: podcastInputs.map { $0.shows }, podcastSettings: podcastInputs?.selection,
            photoLoad: photoInputs == nil ? nil : autoSync.photos.loadCount, photoSettings: photoInputs?.selection,
            playableFormats: connected.profile.playableFormats, conversion: shownConversion)
        let (resolved, estimate) = cache.values(for: key) {
            let formats = AudioOutputChooser(profile: connected.profile, conversion: shownConversion)
            let resolved = SelectionResolver.resolve(selection, in: snapshot, formats: formats)
            return (resolved, capacity(for: resolved))
        }
        return (resolved, estimate)
    }

    /// The General tab's conversion boxes (saved at once, like covers).
    private var shownConversion: MusicConversion { connected.device.effectiveMusicConversion }

    /// Apple Books' audiobooks and the shown Audiobooks settings, for the
    /// capacity bar, or `nil` if this player doesn't sync audiobooks or the
    /// books haven't been read.
    private var audiobookInputs: (books: [Audiobook], selection: AudiobookSelection)? {
        guard connected.profile.audiobooks != nil,
              case .loaded(let books) = autoSync.audiobooks.state else { return nil }
        return (books, devices.shownSyncSettings?.audiobooks ?? connected.device.effectiveAudiobooks)
    }

    /// The Podcasts app's downloaded episodes and the shown Podcasts
    /// settings, for the capacity bar, or `nil` if this player doesn't sync
    /// podcasts or the episodes haven't been read.
    private var podcastInputs: (shows: [PodcastShow], selection: PodcastSelection)? {
        guard connected.profile.podcasts != nil,
              case .loaded(let shows) = autoSync.podcasts.state else { return nil }
        return (shows, devices.shownSyncSettings?.podcasts ?? connected.device.effectivePodcasts)
    }

    /// The Photos library, the shown Photos settings and the size of one
    /// copy, for the capacity bar, or `nil` if this player doesn't sync
    /// photos or the library hasn't been read.
    private var photoInputs: (library: PhotoLibraryContents, selection: PhotoSelection, copyBytes: UInt64)? {
        guard let photos = connected.profile.photos,
              let library = autoSync.photos.contents else { return nil }
        return (library, devices.shownSyncSettings?.photos ?? connected.device.effectivePhotos,
                PhotoPlanner.estimatedCopyBytes(for: photos))
    }

    /// Capacity numbers for the connected card and a selection.
    ///
    /// - Parameter resolved: The resolved selection, or `nil` before the
    ///   library has been read.
    private func capacity(for resolved: ResolvedSelection?) -> CapacityEstimate {
        CapacityEstimate.compute(totalBytes: connected.volume.totalCapacity ?? 0,
                                 freeBytes: connected.volume.availableCapacity ?? 0,
                                 manifest: devices.cardManifest,
                                 record: devices.cardRecordState,
                                 selection: resolved,
                                 reserve: connected.profile.reservedFreeBytes,
                                 cardReadable: connected.accessURL != nil,
                                 audiobooks: audiobookInputs,
                                 podcasts: podcastInputs,
                                 photos: photoInputs,
                                 layout: CardLayout(profile: connected.profile, conversion: shownConversion))
    }
}

/// Big icon, name, firmware and capacity, like Finder's device header.
struct DeviceHeaderView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor
    /// `true` while the General tab shows. Its Firmware Updates section
    /// already says an update is available, so the header doesn't repeat it.
    var isShowingGeneral = false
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
                Text(connected.device.name).font(.title2.bold())
                Text("\(connected.profile.displayName(firmwareCount: firmwares.count)) · \(connected.connection.worded(for: connected.profile).label)")
                    .foregroundStyle(.secondary)
                Text(capacityText).font(.callout).foregroundStyle(.secondary)
                if let notice = devices.otherFirmwareNotice(for: connected) {
                    Button(notice.problem, systemImage: "exclamationmark.triangle") {
                        showGeneral()
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                    .help("See why QueueSync won't sync it now")
                } else if connected.profile.writeProblem(with: connected.volume) != nil {
                    Button("This card is read-only", systemImage: "exclamationmark.triangle") {
                        showGeneral()
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                    .help("See why QueueSync can't sync to this card")
                } else if let advice = devices.formatAdvice(for: connected.volume, profile: connected.profile) {
                    Button(advice.summary, systemImage: advice.isConfirmed ? "exclamationmark.triangle" : "info.circle") {
                        showGeneral()
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                    .help("See what's wrong with the card's format")
                }
                #if FIRMWARE_INSTALL
                if !isShowingGeneral, let latest = autoSync.firmware.latest(for: connected.profile),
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
                  : devices.connectedDrives.count > 1 ? "Eject the \(connected.profile.playerShortName)'s drives"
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
                    Button("Grant Access…") { devices.regrantAccess() }
                }
            }

            if let notice = devices.otherFirmwareNotice(for: connected) {
                // Copies the Read-Only Card section below (#182).
                Section {
                    Label(notice.problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(notice.note)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } header: {
                    Text("Can't Sync Now")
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

            if let advice = devices.formatAdvice(for: connected.volume, profile: connected.profile) {
                CardFormatAdviceSection(advice: advice, helpAnchor: connected.profile.cardFormatHelpAnchor)
            }

            if firmwares.count > 1 {
                Section("Firmware") {
                    // A Binding that reads the current firmware and writes the
                    // user's choice back through the monitor (which saves it).
                    Picker("Firmware", selection: Binding(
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
                LabeledContent("When an automatic sync needs a decision") {
                    Button("Advanced…") { editingAnswers = true }
                }
                .disabled(connected.device.effectiveAutoSync != .automatic)
                .help("Answers chosen in advance, so an automatic sync goes ahead instead of stopping to ask.")
                if connected.device.effectiveAutoSync != .off {
                    OpenAtLoginPrompt()
                }
            } header: {
                Text("Auto-Sync")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if autoSync.isAutoSyncPaused, connected.device.effectiveAutoSync == .automatic {
                        Label("Automatic syncs are paused for every player. Resume them from the menu bar.",
                              systemImage: "pause.circle")
                            .foregroundStyle(.orange)
                    }
                    Text(connected.device.autoSyncAnswers.footer)
                        .help("Automatic syncs follow every safety rule. If anything needs your review (the first sync, removals, songs gone from your library, a failed check), they stop, open the preview here, and notify you, unless Advanced… has an answer for it. QueueSync must be running; it stays in the menu bar when its window is closed.")
                    if connected.device.effectiveAutoSync == .automatic, let summary = connected.device.autoSyncAnswers.summary {
                        Label(summary, systemImage: connected.device.autoSyncAnswers.removesAnything ? "exclamationmark.triangle" : "info.circle")
                            .foregroundStyle(connected.device.autoSyncAnswers.removesAnything ? .orange : .secondary)
                    }
                }
            }
            .sheet(isPresented: $editingAnswers) {
                AutoSyncAnswersSheet(answers: connected.device.autoSyncAnswers,
                                     playerName: "“\(connected.device.name)”",
                                     drive: PlayerWording.drive(connected.profile)) { devices.setAutoSyncAnswers($0) }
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
                        Text(Self.coversText(covers, profile: connected.profile))
                            .help(Self.coversHelp(profile: connected.profile))
                        if connected.profile.extensions.contains(.coverFlowRefresh) {
                            Text(CoverFlowRefresh.note).help(CoverFlowRefresh.help)
                        } else {
                            Text(connected.profile.coversNote)
                        }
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
                    Toggle("Only put new or changed playlists in the import folder", isOn: Binding(
                        get: { connected.device.effectiveImportOnlyChangedPlaylists },
                        set: { devices.setImportOnlyChangedPlaylists($0) }))
                    HStack {
                        if connected.device.reimportAllPlaylists == true {
                            Label("Every playlist goes up for import at your next sync.", systemImage: "clock")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Cancel") { devices.setReimportAllPlaylists(false) }
                        } else {
                            Text("After a reset or a new card, or if a playlist on the \(connected.profile.playerShortName) looks out of date.")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Put All Up for Import") { devices.setReimportAllPlaylists(true) }
                        }
                    }
                    .disabled(!connected.device.effectiveImportOnlyChangedPlaylists)
                } header: {
                    Text("Playlists")
                } footer: {
                    Text("On: the \(connected.profile.playerShortName)'s Import reads only new or changed playlists, which is faster. Off: it reads every playlist each time.")
                        .help("Off (the default): every playlist stays in the card's playlist folder, and the \(connected.profile.playerShortName)'s Import reads them all, which can take minutes. QueueSync can't see whether you ran Import on the \(connected.profile.playerShortName), so when playlists from an earlier sync are still in the folder, the sync window asks, and takes them out only if you tick \u{201C}I imported them on the \(connected.profile.playerShortName).\u{201D} Playlists already on the \(connected.profile.playerShortName) stay there either way.")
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
                               value: devices.partitionScheme(for: connected.volume)?.displayName
                                   ?? (connected.connection.isThroughPlayer && connected.profile.partitionTableHiddenOverUSB
                                       ? "Not visible over USB (check in a card reader)" : "Unknown"))
                LabeledContent("ID", value: connected.device.volumeUUID)
                    .textSelection(.enabled)
                LabeledContent("Remembered Since",
                               value: connected.device.addedDate.formatted(date: .abbreviated, time: .omitted))
                // What it does on the left, its button on the right, like
                // the Firmware Updates and Playlists rows.
                ButtonRow("Check the songs on the \(PlayerWording.drive(connected.profile)) against your Mac's copies.") {
                    Button("Verify \(PlayerWording.driveTitle(connected.profile))…") { autoSync.verifier.present() }
                        .disabled(connected.accessURL == nil || autoSync.isCardInUse(except: .verifier))
                        .help("Compare every song on the \(PlayerWording.drive(connected.profile)) with your Mac's copy and fix damaged ones")
                }
                ButtonRow("A log of every sync, kept on this Mac.") {
                    Button("Show Logs in Finder") { SupportActions.showSyncLogs() }
                }
                ButtonRow("Removes QueueSync's access to this \(connected.profile.playerShortName) and its settings. Nothing on the \(connected.profile.playerShortName) changes.") {
                    Button("Forget This \(connected.profile.playerShortName)…", role: .destructive) { confirmingForget = true }
                        .disabled(autoSync.isCardInUse())
                }
                // Why Forget is greyed out: macOS shows no tooltip on a
                // greyed-out button, so the reason is written here (#202).
                if autoSync.isCardInUse() {
                    Text("The \(connected.profile.playerShortName) is in use. You can forget it once the sync or check ends.")
                        .font(.callout).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("\(PlayerWording.driveTitle(connected.profile))")
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Forget “\(connected.device.name)”?", isPresented: $confirmingForget) {
            // A sync can start while the dialog is open (#202).
            Button("Forget", role: .destructive) {
                guard !autoSync.isCardInUse() else { return }
                devices.forgetConnectedDevice()
            }
        } message: {
            Text("QueueSync will ask again the next time this \(connected.profile.playerShortName) connects. Nothing on the \(connected.profile.playerShortName) is changed.")
        }
    }

    /// The Covers footer: which folders get a cover, named for the kinds
    /// the player holds, e.g. "Adds a cover.jpg to each album, audiobook
    /// and show folder, …".
    static func coversText(_ covers: AlbumCoverFeature, profile: DeviceProfile) -> String {
        // A player that shows only artwork inside the songs (#111).
        if !covers.writesFolderImage {
            return "Puts the album's cover inside each song copied to the \(profile.playerShortName) that has no artwork of its own, so it shows covers. Songs with their own artwork are copied as they are. This works for AAC, MP3 and FLAC songs."
        }
        var folders = ["album"]
        if profile.audiobooks != nil { folders.append("audiobook") }
        if profile.podcasts != nil { folders.append("show") }
        let list = folders.count == 1 ? folders[0]
            : folders.dropLast().joined(separator: ", ") + " and " + (folders.last ?? "")
        let yours = covers.folderArtworkNames.filter { $0.lowercased().hasSuffix(".jpg") }
        let ownNames = yours.count <= 1 ? (yours.first ?? covers.fileName)
            : yours.dropLast().joined(separator: ", ") + " and " + (yours.last ?? "")
        return "Adds a \(covers.fileName) to each \(list) folder, so the \(profile.playerShortName) shows covers even for files without artwork. Your own \(ownNames) files are never replaced."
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
        return list + ". Turning it on adds covers at your next sync; turning it off removes the covers QueueSync added. Artwork is only read, never changed."
    }
}

/// A General tab row: what it does in grey on the left, its button(s) on
/// the right, as in System Settings.
struct ButtonRow<Buttons: View>: View {

    let text: String
    @ViewBuilder let buttons: Buttons

    init(_ text: String, @ViewBuilder buttons: () -> Buttons) {
        self.text = text
        self.buttons = buttons()
    }

    var body: some View {
        HStack {
            Text(text)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            buttons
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
            Text("\(advice.consequence) QueueSync never erases or formats a card.")
        }
    }
}
