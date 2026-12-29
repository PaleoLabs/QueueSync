//
//  RootView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The main window: a Finder-style sidebar with a "Players" section (your
//  player, with an Eject button) and a "Music" section (Artists, Albums,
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
    /// A list in the sidebar's Music section, shown while Music is on for the compared player.
    case library(BrowseCategory)
    /// Audiobooks › Books, shown while the compared player syncs audiobooks.
    case audiobooks
    /// Podcasts › Episodes, shown while the compared player syncs podcasts.
    case podcasts
    /// Photos › Albums, shown while the compared player syncs photos.
    case photos

    /// The kind a browser row shows, or `nil` for the Players rows.
    var browserKind: ContentKind? {
        switch self {
        case .library: return .music
        case .audiobooks: return .audiobooks
        case .podcasts: return .podcasts
        case .photos: return .photos
        case .device, .connectPlayer: return nil
        }
    }

    /// A kind's first browser row: Artists for Music.
    static func browser(for kind: ContentKind) -> SidebarItem {
        switch kind {
        case .music: return .library(.artists)
        case .audiobooks: return .audiobooks
        case .podcasts: return .podcasts
        case .photos: return .photos
        }
    }
}

/// The app's main window content.
struct RootView: View {

    /// The sidebar's widths: room for long card names without crowding
    /// out the page. It opens at `ideal`, and View › Reset Window Layout
    /// puts it back there (#239).
    static let sidebarWidths: (min: CGFloat, ideal: CGFloat, max: CGFloat) = (190, 220, 320)

    let library: LibraryModel
    let devices: DeviceMonitor

    /// The sync coordinator, provided by `QueueSyncApp` via the environment.
    @Environment(SyncCoordinator.self) private var sync

    /// For the firmware sheets.
    @Environment(AutoSyncController.self) private var autoSync

    /// `true` once the welcome sheet's last page has been acknowledged.
    @AppStorage(WelcomeSheet.acknowledgedKey) private var noticeAcknowledged = false

    /// Whether QueueSync is the frontmost app. An automatic sync's sheet
    /// waits for it: a sheet opening in the background bounces the Dock
    /// icon, and a sync that needs nothing from you shouldn't (#128).
    @State private var appIsActive = NSApp.isActive

    /// Files just dropped on the window, while "QueueSync Doesn't Import
    /// Files" explains where they belong (#107).
    @State private var dropped: DroppedFiles?

    var body: some View {
        // The sidebar can't be hidden (see `PinnedSidebar`).
        NavigationSplitView(columnVisibility: .constant(.all)) {
            sidebar
                .toolbar(removing: .sidebarToggle)
                .background(PinnedSidebar())
                // The welcome, ending with "read-only, keep a backup". On
                // first launch it comes before anything else; the setup
                // sheet waits for it. Opened again from the Help menu, it
                // makes way for any other sheet instead.
                .sheet(isPresented: Binding(
                    get: { !noticeAcknowledged || autoSync.navigation.isShowingWelcome },
                    set: { if !$0 { autoSync.navigation.isShowingWelcome = false } })) {
                    WelcomeSheet { autoSync.navigation.isShowingWelcome = false }
                        // The window closing with it open counts as closing it.
                        .onDisappear { autoSync.navigation.isShowingWelcome = false }
                }
                .onChange(of: isSheetShowingDeviceError || devices.errorMessage != nil) { _, isNeeded in
                    if isNeeded { autoSync.navigation.isShowingWelcome = false }
                }
                // Room for long card names, without crowding out the page.
                // Keep this last: under `safeAreaInset` it was ignored.
                .navigationSplitViewColumnWidth(min: Self.sidebarWidths.min, ideal: Self.sidebarWidths.ideal,
                                                max: Self.sidebarWidths.max)
        } detail: {
            detail
                // The sync sheet (preview, progress, result). It's attached
                // here rather than next to the new-device sheet because one
                // view should present only one sheet.
                .sheet(isPresented: Binding(get: { showsSyncSheet }, set: { _ in })) {
                    SyncSheet(sync: sync, devices: devices)
                        .deviceErrorAlert(devices) { showsSyncSheet }
                        .allowsQuitting()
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
                            .allowsQuitting()
                    }
                }
                #endif
                .background {
                    Color.clear.sheet(isPresented: Binding(
                        get: { autoSync.verifier.isPresentingSheet && !sync.isPresentingSheet },
                        set: { if !$0 { autoSync.verifier.close() } })) {
                        VerifyCardSheet(model: autoSync.verifier, devices: devices)
                            .deviceErrorAlert(devices) { autoSync.verifier.isPresentingSheet }
                            .allowsQuitting()
                    }
                }
                .background {
                    Color.clear.sheet(item: Binding(
                        get: { autoSync.podData.restoring.map(RestoreRequest.init) },
                        set: { if $0 == nil { autoSync.podData.restoring = nil } })) { request in
                        RestorePodDataSheet(model: autoSync.podData, backup: request.backup,
                                            deviceName: devices.connected?.name ?? "your player")
                            .deviceErrorAlert(devices) { autoSync.podData.restoring != nil }
                            .allowsQuitting()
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
            let target = RefreshTarget(autoSync)
            // Where there's nothing to refresh, the button stays but is
            // invisible, so the title bar never changes height (#248).
            // macOS 26 draws a glass capsule behind every toolbar item, even
            // an invisible one, so that's hidden too. macOS reads that
            // setting only when it first draws an item, so `refreshItem`
            // gives the item a new id whenever it hides or shows.
            if #available(macOS 26, *) {
                refreshItem(target)
                    .sharedBackgroundVisibility(target.isHidden ? .hidden : .automatic)
            } else {
                refreshItem(target)
            }
        }
        // Read the Music library the first time the window is shown with
        // Music on for the compared player (or ticked on the connected
        // player's Music tab), once the first-launch notice is accepted.
        // Not at app launch: QueueSync may run in the menu bar for days
        // without the window open. Not while Music is off (#81), and never
        // before access was given (`LibraryModel.load`, #274). A player
        // connecting also reads it (`AutoSyncController`), and so does
        // opening its Music tab.
        .task(id: noticeAcknowledged && devices.wantsMusicLibrary) {
            if noticeAcknowledged && devices.wantsMusicLibrary && library.state == .idle {
                await library.load()
            }
        }
        // The "Is this your player?" sheet appears whenever a new drive is pending.
        // `Binding(get:set:)` adapts the optional volume to the sheet's
        // `item:` parameter.
        .sheet(item: Binding(get: { volumeToSetUp },
                             set: { devices.pendingVolume = $0 })) { volume in
            NewDeviceSheet(volume: volume, devices: devices)
                .deviceErrorAlert(devices) { volumeToSetUp != nil }
        }
        .deviceErrorAlert(devices) { !isSheetShowingDeviceError }
        // Files dropped anywhere in the window, sidebar browsers and
        // player page alike (#107). The drop is accepted, with the normal
        // drag look, so the window learns the files were let go and can
        // explain where they belong. Nothing is imported or copied.
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            guard !files.isEmpty, noticeAcknowledged else { return false }
            dropped = DroppedFiles(counts: DroppedMedia.sort(files))
            return true
        }
        .background {
            Color.clear.sheet(item: $dropped) { DroppedMediaSheet(dropped: $0) }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didBecomeActiveNotification)) { _ in appIsActive = true }
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didResignActiveNotification)) { _ in appIsActive = false }
        // Select the player automatically when it connects, like Finder does.
        // By player, not drive: showing another of the player's drives
        // stays on its page and tab (docs/PLAYERS.md §7.1).
        .onChange(of: devices.connectedPlayerKey) { _, key in
            autoSync.navigation.deviceChanged(to: key)
        }
        .onAppear {
            autoSync.navigation.reconcile(connected: devices.connectedPlayerKey)
        }
        // The browsers follow the compared player (#81): when the one
        // showing goes, the first one still shown, else the "Nothing is
        // turned on" line.
        .onChange(of: devices.shownKinds, initial: true) { _, kinds in
            autoSync.navigation.browsersChanged(shown: kinds, hasComparedPlayer: devices.comparedDevice != nil)
        }
    }

    /// The toolbar's Refresh button: re-reads whichever kind of content is
    /// showing, like File › Refresh (⌘R), which has the same name (#133).
    /// Where there's nothing to refresh (#81) it's invisible, greyed out and
    /// hidden from VoiceOver, but keeps its place, so the window's title bar
    /// stays the same height (#248). Its id changes with `isHidden`, so
    /// macOS draws a new item each time: an item keeps the glass capsule it
    /// was first drawn with, so a button that hid left an empty pill, and
    /// one that showed after starting hidden had no capsule (throwaway test
    /// app, macOS 27).
    @ToolbarContentBuilder
    private func refreshItem(_ target: RefreshTarget) -> some ToolbarContent {
        ToolbarItem(id: target.isHidden ? "refresh-hidden" : "refresh", placement: .primaryAction) {
            Button {
                Task { await target.refresh() }
            } label: {
                Label(target.title, systemImage: "arrow.clockwise")
            }
            // Text beside the icon: a bare circle arrow was ambiguous.
            .labelStyle(.titleAndIcon)
            .disabled(target.isUnavailable)
            .help(target.help)
            .opacity(target.isHidden ? 0 : 1)
            .accessibilityHidden(target.isHidden)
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

    /// `true` while the sync sheet (preview, progress, result) is open. An
    /// automatic sync that needs nothing from you shows it only once
    /// QueueSync is in front; until then the notification and the menu bar
    /// icon say what's happening (#128). A review or failure shows at once.
    private var showsSyncSheet: Bool {
        sync.isPresentingSheet && (appIsActive || !sync.isQuietAutomatic)
    }

    /// `true` while a sheet that presents the device error alert itself is
    /// open: every sheet but the welcome, when there's no card to have errors
    /// about (or it closes for one). The window's own alert stays out of the way then.
    private var isSheetShowingDeviceError: Bool {
        showsSyncSheet || isPresentingFirmwareSheet
            || autoSync.verifier.isPresentingSheet || autoSync.podData.restoring != nil
            || isAskingAboutPendingFirmware || volumeToSetUp != nil
    }

    // MARK: - Sidebar

    /// `true` if `OtherDrivesSidebarRow` has a line to show.
    private var hasOtherDrives: Bool {
        !devices.connectedDriveLines.isEmpty || !devices.otherPlayersVolumes.isEmpty
            || !devices.postponedVolumes.isEmpty
    }

    private var sidebar: some View {
        @Bindable var navigation = autoSync.navigation
        // The box sits below the list, not over it: as a bottom inset, the
        // end of a long list showed through it (#260).
        return VStack(spacing: 0) {
            List(selection: $navigation.highlightedRow) {
                Section("Players") {
                    if let connected = devices.connected {
                        DeviceSidebarRow(connected: connected, devices: devices)
                            .tag(SidebarItem.device(player: connected.device.playerKey))
                    } else {
                        Label(devices.connectPageWording.sidebarTitle,
                              systemImage: "cable.connector")
                            .foregroundStyle(.secondary)
                            .tag(SidebarItem.connectPlayer)
                    }
                    // The player's drives, other set-up cards and drives
                    // waiting to be set up, all in one row, there only when it
                    // has something: macOS makes every sidebar row at least
                    // 32 pt tall, so an empty one left a gap.
                    if hasOtherDrives {
                        OtherDrivesSidebarRow(devices: devices, autoSync: autoSync, isCardBusy: autoSync.isCardBusy)
                            .listRowInsets(EdgeInsets())
                            .selectionDisabled()
                    }
                }

                // One section per kind turned on for the compared player (#81):
                // the plugged-in one, else the one picked under Players.
                let kinds = devices.shownKinds
                if kinds.contains(.music) {
                    Section("Music") {
                        ForEach(BrowseCategory.allCases) { item in
                            Label(item.rawValue, systemImage: item.symbolName)
                                .tag(SidebarItem.library(item))
                        }
                    }
                }
                if kinds.contains(.audiobooks) {
                    Section("Audiobooks") {
                        Label("Books", systemImage: "book.closed")
                            .tag(SidebarItem.audiobooks)
                    }
                }
                if kinds.contains(.podcasts) {
                    Section("Podcasts") {
                        Label("Episodes", systemImage: "mic")
                            .tag(SidebarItem.podcasts)
                    }
                }
                if kinds.contains(.photos) {
                    Section("Photos") {
                        Label("Albums", systemImage: "photo.on.rectangle")
                            .tag(SidebarItem.photos)
                    }
                }
            }
            statusBox
                .padding(10)
        }
    }

    /// The box under the list. It follows the selection: on a player's page
    /// the open tab's library (#305), or one line per source on General;
    /// book counts on Books, episode counts on Episodes, photo counts on
    /// Albums, else songs (with Music on).
    @ViewBuilder
    private var statusBox: some View {
        let navigation = autoSync.navigation
        if case .device = navigation.selection, let connected = devices.connected {
            if let kind = navigation.deviceTab.libraryKind(for: connected.profile) {
                statusBox(for: kind)
            } else {
                DeviceSourcesStatusView(device: connected.device, profile: connected.profile, library: library,
                                        audiobooks: autoSync.audiobooks, podcasts: autoSync.podcasts,
                                        photos: autoSync.photos, navigation: navigation)
            }
        } else if let kind = navigation.selection?.browserKind, kind != .music {
            statusBox(for: kind)
        } else if devices.wantsMusicLibrary {
            // Not while Music is off: it isn't read then (#81).
            statusBox(for: .music)
        }
    }

    /// One kind's own box, the same on its tab and in its browsers.
    @ViewBuilder
    private func statusBox(for kind: ContentKind) -> some View {
        switch kind {
        case .music: LibraryStatusView(library: library)
        case .audiobooks: AudiobookStatusView(model: autoSync.audiobooks)
        case .podcasts: PodcastStatusView(model: autoSync.podcasts)
        case .photos: PhotoStatusView(model: autoSync.photos)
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
            if let compared = devices.comparedDevice, devices.shownKinds.isEmpty {
                NothingTurnedOnView(device: compared, devices: devices)
            } else {
                ContentUnavailableView("Nothing Selected", systemImage: "sidebar.left")
            }
        }
    }
}

/// The sidebar lines for the connected player's drives (when it has more
/// than one), other mounted cards (click to switch) and drives waiting to
/// be set up (click to set up), stacked inside a single list row. See the
/// note where it's used for why it's one row.
private struct OtherDrivesSidebarRow: View {
    let devices: DeviceMonitor
    let autoSync: AutoSyncController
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
            let titles = devices.otherPlayersTitles
            ForEach(devices.otherPlayersVolumes) { volume in
                let title = titles[volume.uuid ?? ""] ?? volume.name
                Button {
                    autoSync.switchToPlayer(volume)
                } label: {
                    Label(title, systemImage: devices.playerSymbolName(for: volume))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: lineHeight, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isCardBusy)
                .help("Show “\(title)”")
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
                .help("Set up “\(volume.name)” as your player's drive")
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
                .help("Showing “\(devices.connected?.device.volumeName ?? line.drive.name)”")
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

/// The detail area when every kind is turned off for the compared player
/// (#81): says where to turn one on.
private struct NothingTurnedOnView: View {
    let device: KnownDevice
    let devices: DeviceMonitor

    var body: some View {
        let isConnected = devices.connected?.device.volumeUUID == device.volumeUUID
        let kinds = device.profile(in: devices.catalog)?.contentKinds ?? []
        ContentUnavailableView("Nothing Is Turned On", systemImage: "music.note.list",
                               description: Text(ComparedPlayer.nothingOnMessage(
                                name: devices.name(of: device), kinds: kinds, isConnected: isConnected)))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
    /// The Sync button's remembered choice (#247): names Sync Now's item.
    @AppStorage(SyncReviewSetting.key) private var reviewsFirst = true

    var body: some View {
        row
            .contextMenu {
                Button(SyncReviewSetting.menuItemTitle(reviewsFirst: reviewsFirst)) {
                    Task { await autoSync.startSync(automatic: false) }
                }
                    .disabled(!autoSync.canSyncFromMenu)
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
                // The drives of a player with more than one are listed
                // under it (OtherDrivesSidebarRow).
                Text(connected.name)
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
                .help("Eject “\(connected.name)”")
            }
        }
    }
}

#Preview {
    let library = LibraryModel(source: FixtureLibrarySource.preview, access: MusicAccess(status: .allowed))
    let devices = DeviceMonitor()
    let sync = SyncCoordinator()
    RootView(library: library, devices: devices)
        .environment(sync)
        .environment(AutoSyncController(library: library, devices: devices, sync: sync))
        .frame(width: 1100, height: 600)
}
