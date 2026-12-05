//
//  RootView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The main window: a Finder-style sidebar with a "Devices" section (your
//  player, with an Eject button) and a "Library" section (Artists, Albums,
//  Genres, Playlists), plus the detail area for whatever is selected.
//
//  HOW IT FITS
//  Owns no data itself. It reads `LibraryModel` and `DeviceMonitor` and
//  shows `DeviceView`, `LibraryCategoryView` or `NewDeviceSheet`.
//

import SwiftUI

/// Something that can be selected in the sidebar.
///
/// An `enum` with associated values lets one selection variable hold
/// either a device or a library category.
enum SidebarItem: Hashable {
    /// The connected player's page, by `KnownDevice.playerKey`: one item
    /// for the player, whichever of its drives is showing.
    case device(player: String)
    /// "Connect Your player", while no player is connected.
    case connectPlayer
    case library(BrowseCategory)
    /// Audiobooks › Books, shown while any player syncs audiobooks.
    case audiobooks
    /// Podcasts › Episodes, shown while any player syncs podcasts.
    case podcasts
    /// Photos › Albums, shown while any player syncs photos.
    case photos
}

/// The app's main window content.
struct RootView: View {

    let library: LibraryModel
    let devices: DeviceMonitor

    /// The sync coordinator, provided by `QueueSyncApp` via the environment.
    @Environment(SyncCoordinator.self) private var sync

    /// For the firmware sheets.
    @Environment(AutoSyncController.self) private var autoSync

    /// `true` once the one-time first-launch notice has been acknowledged.
    @AppStorage(FirstLaunchNoticeView.acknowledgedKey) private var noticeAcknowledged = false

    var body: some View {
        // The sidebar can't be hidden (see `PinnedSidebar`).
        NavigationSplitView(columnVisibility: .constant(.all)) {
            sidebar
                .toolbar(removing: .sidebarToggle)
                .background(PinnedSidebar())
                // The one-time "read-only, keep a backup" notice. It comes
                // before anything else; the setup sheet waits for it.
                .sheet(isPresented: Binding(get: { !noticeAcknowledged }, set: { _ in })) {
                    FirstLaunchNoticeView()
                }
                // Room for long card names, without crowding out the page.
                // Keep this last: under `safeAreaInset` it was ignored.
                .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 320)
        } detail: {
            detail
                // The sync sheet (preview, progress, result). It's attached
                // here rather than next to the new-device sheet because one
                // view should present only one sheet.
                .sheet(isPresented: Binding(get: { sync.isPresentingSheet }, set: { _ in })) {
                    SyncSheet(sync: sync, devices: devices)
                        .deviceErrorAlert(devices) { sync.isPresentingSheet }
                }
                // The firmware sheets, each on its own invisible view so
                // every view presents only one sheet.
                #if FIRMWARE_INSTALL
                .background {
                    Color.clear.sheet(isPresented: Binding(
                        get: { autoSync.installer.isPresentingSheet && !sync.isPresentingSheet },
                        set: { if !$0 { autoSync.installer.close() } })) {
                        FirmwareInstallSheet(installer: autoSync.installer, devices: devices)
                            .deviceErrorAlert(devices) { autoSync.installer.isPresentingSheet }
                    }
                }
                #endif
                .background {
                    Color.clear.sheet(isPresented: Binding(
                        get: { autoSync.verifier.isPresentingSheet && !sync.isPresentingSheet },
                        set: { if !$0 { autoSync.verifier.close() } })) {
                        VerifyCardSheet(model: autoSync.verifier, devices: devices)
                            .deviceErrorAlert(devices) { autoSync.verifier.isPresentingSheet }
                    }
                }
                .background {
                    Color.clear.sheet(item: Binding(
                        get: { autoSync.podData.restoring.map(RestoreRequest.init) },
                        set: { if $0 == nil { autoSync.podData.restoring = nil } })) { request in
                        RestorePodDataSheet(model: autoSync.podData, backup: request.backup,
                                            deviceName: devices.connected?.device.name ?? "your player")
                            .deviceErrorAlert(devices) { autoSync.podData.restoring != nil }
                    }
                }
                #if FIRMWARE_INSTALL
                .background {
                    Color.clear.sheet(isPresented: Binding(
                        get: { isAskingAboutPendingFirmware },
                        set: { _ in })) {
                        FirmwareFinishedSheet(installer: autoSync.installer, devices: devices)
                            .deviceErrorAlert(devices) { isAskingAboutPendingFirmware }
                    }
                }
                #endif
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                // Refreshes whichever kind of content is showing, like
                // File › Refresh (⌘R), which has the same name (#133).
                let target = RefreshTarget(autoSync)
                Button {
                    Task { await target.refresh() }
                } label: {
                    Label(target.title, systemImage: "arrow.clockwise")
                }
                // Text beside the icon: a bare circle arrow was ambiguous.
                .labelStyle(.titleAndIcon)
                .disabled(target.isUnavailable)
                .help(target.help)
            }
        }
        // Read the Music library the first time the window is shown (once
        // the first-launch notice is accepted), so the views have something
        // to show. Not at app launch: QueueSync may run in the menu bar for
        // days without the window open. The player connecting also reads it
        // (see `AutoSyncController`).
        .task(id: noticeAcknowledged) {
            if noticeAcknowledged && library.state == .idle {
                await library.load()
            }
        }
        // The "Is this your player?" sheet appears whenever a new drive is pending.
        // `Binding(get:set:)` adapts the optional volume to the sheet's
        // `item:` parameter.
        .sheet(item: Binding(get: { volumeToSetUp },
                             set: { devices.pendingVolume = $0 })) { volume in
            #if FIRMWARE_INSTALL
            NewDeviceSheet(volume: volume, devices: devices, installer: autoSync.installer)
                .deviceErrorAlert(devices) { volumeToSetUp != nil }
            #else
            NewDeviceSheet(volume: volume, devices: devices)
                .deviceErrorAlert(devices) { volumeToSetUp != nil }
            #endif
        }
        .deviceErrorAlert(devices) { !isSheetShowingDeviceError }
        // Select the player automatically when it connects, like Finder does.
        // By player, not drive: showing another of the player's drives
        // stays on its page and tab (docs/PLAYERS.md §7.1).
        .onChange(of: devices.connectedPlayerKey) { _, key in
            autoSync.navigation.deviceChanged(to: key)
        }
        .onAppear {
            autoSync.navigation.reconcile(connected: devices.connectedPlayerKey)
        }
        // Books goes when no player syncs audiobooks any more: back to Artists.
        .onChange(of: devices.syncsOnAnyCard(.audiobooks), initial: true) { _, shows in
            if !shows, autoSync.navigation.selection == .audiobooks {
                autoSync.navigation.selection = .library(.artists)
            }
        }
        // Likewise Episodes when no player syncs podcasts any more.
        .onChange(of: devices.syncsOnAnyCard(.podcasts), initial: true) { _, shows in
            if !shows, autoSync.navigation.selection == .podcasts {
                autoSync.navigation.selection = .library(.artists)
            }
        }
        // And Albums when no player syncs photos any more.
        .onChange(of: devices.syncsOnAnyCard(.photos), initial: true) { _, shows in
            if !shows, autoSync.navigation.selection == .photos {
                autoSync.navigation.selection = .library(.artists)
            }
        }
    }

    /// `true` while "Did the Firmware Update Finish?" should be showing.
    /// Always `false` without FIRMWARE_INSTALL.
    private var isAskingAboutPendingFirmware: Bool {
        #if FIRMWARE_INSTALL
        noticeAcknowledged && autoSync.installer.isAskingAboutPending
            && !autoSync.installer.isPresentingSheet && !sync.isPresentingSheet
        #else
        false
        #endif
    }

    /// `true` while the Install Firmware sheet is open. Always `false`
    /// without FIRMWARE_INSTALL.
    private var isPresentingFirmwareSheet: Bool {
        #if FIRMWARE_INSTALL
        autoSync.installer.isPresentingSheet
        #else
        false
        #endif
    }

    /// The drive the "Is this your player?" sheet should be asking about.
    /// A player's other drive can turn up while its card is connected
    /// (docs/PLAYERS.md §7.1): the sheet then waits until nothing is using
    /// the card, so it never covers a sync.
    private var volumeToSetUp: VolumeInfo? {
        noticeAcknowledged && !autoSync.isInstallingFirmware && !autoSync.isCardInUse()
            ? devices.pendingVolume : nil
    }

    /// `true` while a sheet that presents the device error alert itself is
    /// open: every sheet but the first-launch notice, when there's no card to
    /// have errors about. The window's own alert stays out of the way then.
    private var isSheetShowingDeviceError: Bool {
        sync.isPresentingSheet || isPresentingFirmwareSheet
            || autoSync.verifier.isPresentingSheet || autoSync.podData.restoring != nil
            || isAskingAboutPendingFirmware || volumeToSetUp != nil
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        @Bindable var navigation = autoSync.navigation
        return List(selection: $navigation.selection) {
            Section("Devices") {
                if let connected = devices.connected {
                    DeviceSidebarRow(connected: connected, devices: devices)
                        .tag(SidebarItem.device(player: connected.device.playerKey))
                } else {
                    Label(devices.connectPageWording.sidebarTitle,
                          systemImage: "cable.connector")
                        .foregroundStyle(.secondary)
                        .tag(SidebarItem.connectPlayer)
                }
                // Other set-up cards and drives waiting to be set up, all in
                // ONE row that is always there (zero height when empty).
                // Adding a row to the sidebar while a sync sheet was open
                // blanked the whole list until the sheet closed; changing
                // what's inside an existing row doesn't, so plugging in or
                // ejecting another drive mid-sync shows up at once.
                OtherDrivesSidebarRow(devices: devices, isCardBusy: autoSync.isCardBusy)
                    .listRowInsets(EdgeInsets())
                    .selectionDisabled()
            }

            Section("Music Library") {
                ForEach(BrowseCategory.allCases) { item in
                    Label(item.rawValue, systemImage: item.symbolName)
                        .tag(SidebarItem.library(item))
                }
            }

            // One section per kind of content a player syncs, shown while any
            // known player syncs it (#70). Music is always shown: browsing the
            // library helps before setting up a player.
            if devices.syncsOnAnyCard(.audiobooks) {
                Section("Audiobooks") {
                    Label("Books", systemImage: "book.closed")
                        .tag(SidebarItem.audiobooks)
                }
            }
            if devices.syncsOnAnyCard(.podcasts) {
                Section("Podcasts") {
                    Label("Episodes", systemImage: "mic")
                        .tag(SidebarItem.podcasts)
                }
            }
            if devices.syncsOnAnyCard(.photos) {
                Section("Photos") {
                    Label("Albums", systemImage: "photo.on.rectangle")
                        .tag(SidebarItem.photos)
                }
            }
        }
        // Lets the other-drives row shrink to nothing when it's empty.
        .environment(\.defaultMinListRowHeight, 0)
        .safeAreaInset(edge: .bottom) {
            // Follows the selection: one line per source on a player's page,
            // book counts on Books, episode counts on Episodes, photo
            // counts on Albums, else songs.
            Group {
                if case .device = autoSync.navigation.selection, let connected = devices.connected {
                    DeviceSourcesStatusView(device: connected.device, profile: connected.profile, library: library,
                                            audiobooks: autoSync.audiobooks, podcasts: autoSync.podcasts,
                                            photos: autoSync.photos,
                                            navigation: autoSync.navigation)
                } else if autoSync.navigation.selection == .audiobooks {
                    AudiobookStatusView(model: autoSync.audiobooks)
                } else if autoSync.navigation.selection == .podcasts {
                    PodcastStatusView(model: autoSync.podcasts)
                } else if autoSync.navigation.selection == .photos {
                    PhotoStatusView(model: autoSync.photos)
                } else {
                    LibraryStatusView(library: library)
                }
            }
            .padding(10)
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        switch autoSync.navigation.selection {
        case .device:
            if let connected = devices.connected {
                DeviceView(connected: connected, devices: devices, library: library)
            } else {
                ConnectPlayerView(devices: devices)
            }
        case .connectPlayer:
            ConnectPlayerView(devices: devices)
        case .library(let category):
            LibraryCategoryView(library: library, devices: devices, category: category)
        case .audiobooks:
            AudiobookBrowserView(devices: devices)
        case .podcasts:
            PodcastBrowserView(devices: devices)
        case .photos:
            PhotoBrowserView(devices: devices)
        case nil:
            ContentUnavailableView("Nothing Selected", systemImage: "sidebar.left")
        }
    }
}

/// The sidebar lines for the connected player's drives (when it has more
/// than one), other mounted cards (click to switch) and drives waiting to
/// be set up (click to set up), stacked inside a single list row. See the
/// note where it's used for why it's one row.
private struct OtherDrivesSidebarRow: View {
    let devices: DeviceMonitor
    /// Switching cards isn't allowed while a sync or check uses the card.
    let isCardBusy: Bool

    /// Roughly a sidebar row's height, so the lines line up with real rows.
    private let lineHeight: CGFloat = 28

    /// How far a player's drive lines are indented under the player.
    private let driveIndent: CGFloat = 22

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The connected player's drives (docs/PLAYERS.md §7.1): the one
            // showing, others connected (click to show), and the rest greyed.
            ForEach(devices.connectedDriveLines) { line in
                driveLine(line)
            }
            // Other mounted cards already set up. One card is
            // shown at a time; clicking another switches to it.
            ForEach(devices.otherPlayersVolumes) { volume in
                Button {
                    devices.switchTo(volume)
                } label: {
                    Label(volume.name, systemImage: devices.playerSymbolName(for: volume))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: lineHeight, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isCardBusy)
                .help("Show “\(volume.name)”")
            }
            // A drive waiting to be set up: the whole line is the button
            // (a small "Set Up…" alone was hard to hit), and "Set Up…"
            // never shrinks, so it isn't cut off.
            ForEach(devices.postponedVolumes) { volume in
                Button {
                    devices.setUp(volume)
                } label: {
                    HStack {
                        Label(volume.name, systemImage: devices.waitingSymbolName(for: volume))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 6)
                        Text("Set Up…")
                            .font(.callout)
                            .foregroundStyle(.tint)
                            .fixedSize()
                    }
                    .frame(minHeight: lineHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Set up “\(volume.name)” as your player's card")
            }
        }
        // No extra padding: with the row's insets removed (so an empty
        // row takes no space), the sidebar already lines these up with
        // the rows above and below.
    }

    /// One drive of the connected player, indented under it.
    @ViewBuilder
    private func driveLine(_ line: PlayerDriveLine) -> some View {
        let label = Label(line.drive.name,
                          systemImage: line.drive.role == .builtIn ? "internaldrive" : "sdcard")
            .lineLimit(1)
            .padding(.leading, driveIndent)
            .frame(maxWidth: .infinity, minHeight: lineHeight, alignment: .leading)
            .contentShape(Rectangle())
        switch line.state {
        case .showing:
            label
                .help("Showing “\(devices.connected?.device.name ?? line.drive.name)”")
        case .connected(let volumeName):
            Button {
                if let uuid = line.volumeUUID { devices.showDrive(uuid: uuid) }
            } label: {
                label.foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .disabled(isCardBusy)
            .help("Show “\(volumeName)”")
        case .notConnected(let savedName):
            label
                .foregroundStyle(.tertiary)
                .help("“\(savedName)” isn't connected")
        case .notSetUp:
            label
                .foregroundStyle(.tertiary)
                .help("Not set up yet. Connect it to set it up.")
        }
    }
}

extension View {

    /// The "Something Went Wrong" alert for `DeviceMonitor.errorMessage`.
    ///
    /// An alert waits behind a sheet attached to the same window, so each
    /// sheet presents it itself, and the window only while none is open.
    ///
    /// - Parameter isActive: Whether this view is the one to show it. It's
    ///   read live: a sheet that's closing must neither show the error nor
    ///   clear it, so the window can show it next.
    func deviceErrorAlert(_ devices: DeviceMonitor,
                          isActive: @escaping @MainActor () -> Bool) -> some View {
        modifier(DeviceErrorAlert(devices: devices, isActive: isActive))
    }
}

/// Backs `deviceErrorAlert`.
///
/// A `ViewModifier` so that the error is read in a `body` of its own: a
/// change then redraws the view presenting the alert, without relying on a
/// `.sheet`'s content closure being run again.
private struct DeviceErrorAlert: ViewModifier {

    let devices: DeviceMonitor
    let isActive: @MainActor () -> Bool

    func body(content: Content) -> some View {
        let message = devices.errorMessage
        content.alert("Something Went Wrong",
                      isPresented: Binding(get: { isActive() && devices.errorMessage != nil },
                                           set: { if !$0 && isActive() { devices.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }
}

/// A backup to restore, made `Identifiable` for `.sheet(item:)`.
private struct RestoreRequest: Identifiable {
    let backup: PodDataBackupInfo
    var id: String { backup.folder?.path ?? backup.created.description }
}

/// The player's row in the sidebar, with an Eject button like Finder's.
struct DeviceSidebarRow: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor
    @Environment(AutoSyncController.self) private var autoSync

    var body: some View {
        row
            .contextMenu {
                Button("Sync Now") { Task { await autoSync.startSync(automatic: false) } }
                    .disabled(!autoSync.canStartCardOperation)
                Button("Eject") { Task { await autoSync.eject() } }
                    .disabled(devices.isEjecting || autoSync.isCardBusy)
                Divider()
                Button("Show in Finder") { SupportActions.showCardInFinder(connected) }
                    .disabled(devices.isEjecting)
            }
    }

    private var row: some View {
        HStack {
            Label {
                // A player with more than one drive is named here, and its
                // drives are listed under it (OtherDrivesSidebarRow).
                Text(devices.connectedDriveLines.isEmpty ? connected.device.name : connected.profile.playerShortName)
            } icon: {
                Image(systemName: connected.profile.playerSymbolName)
            }
            Spacer()
            if devices.isEjecting {
                ProgressView().controlSize(.small)
            } else {
                Button {
                    Task { await autoSync.eject() }
                } label: {
                    Image(systemName: "eject.fill")
                }
                .buttonStyle(.borderless)
                .disabled(autoSync.isCardBusy)
                .help("Eject “\(connected.device.name)”")
            }
        }
    }
}

#Preview {
    let library = LibraryModel(source: FixtureLibrarySource.preview)
    let devices = DeviceMonitor()
    let sync = SyncCoordinator()
    RootView(library: library, devices: devices)
        .environment(sync)
        .environment(AutoSyncController(library: library, devices: devices, sync: sync))
        .frame(width: 1100, height: 600)
}
