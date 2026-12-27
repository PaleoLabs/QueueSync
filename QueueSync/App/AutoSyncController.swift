//
//  AutoSyncController.swift
//  QueueSync › App
//
//  PURPOSE
//  Connects the pieces that make QueueSync work in the background:
//    • when your player connects, it asks (notification) or syncs straight
//      away, depending on that card's "When This player Connects" setting;
//    • with several players plugged in, it queues the automatic ones and
//      syncs them one after another, in plug-in order (`PlayerQueue`, #85);
//    • it turns automatic syncs' outcomes into notifications;
//    • it handles the notification buttons (Sync Now, Eject, Verify Card,
//      Open);
//    • it tells you when something needs your input (a sync stopped for
//      review, a new player to set up, the firmware question): a notification
//      and the window ready behind your other windows, never taking focus
//      (`needsAttention`, #76).
//  Connect notifications are only posted while QueueSync isn't in front
//  (when it is, you're already looking at the player), and notification
//  permission is only asked for when one is actually posted.
//
//  SAFETY
//  Automatic syncs go through exactly the same engine and checks as
//  manual ones. `SyncCoordinator` consults `AutoSyncPolicy`, which stops
//  and leaves the preview open whenever anything needs your review (first
//  sync, failed checks, a different Music library…), whatever the player's
//  answers chosen in advance (`AutoSyncAnswers`, #99, #380). With other
//  players waiting, a stopped player goes to the back of the queue so they
//  sync first. What you no longer sync, or deleted from the Mac, is removed
//  without asking, as in a sync you start yourself (#244, #322).
//  Auto-sync never ejects unless its answer says to (#105).
//  Even then it counts down first (#126): Stay Connected, using QueueSync
//  at all, or Pause Automatic Syncs keeps the player connected.
//

import AppKit
import Observation
import os

/// Coordinates auto-sync, notifications and the menu bar.
@MainActor
@Observable
final class AutoSyncController {

    let library: LibraryModel
    let devices: DeviceMonitor
    let sync: SyncCoordinator

    /// The main window's selection, shared with the menus.
    let navigation: AppNavigation

    /// Posts notifications and reports their buttons.
    @ObservationIgnored let notifications = NotificationManager()

    #if FIRMWARE_INSTALL
    /// Optional Q2 Pod firmware update checks.
    let firmware = FirmwareModel()

    /// Puts firmware on the card when you ask, and asks afterwards whether
    /// the player installed it.
    let installer: FirmwareInstaller
    #endif

    #if UPDATE_CHECK
    /// Checks for new releases of QueueSync itself.
    let updates = AppUpdateModel()
    #endif

    #if CATALOG_UPDATE
    /// Downloads new player lists (#50).
    let catalogUpdates: CatalogUpdateModel
    #endif

    /// "Verify Card": compares the card's songs with the Mac's.
    let verifier: CardVerifyModel

    /// Backs up and restores Q2 Pod's own data on the card.
    let podData: PodDataModel

    /// The user's scripts to run before or after a sync (#174).
    let scripts = SyncScriptsModel()

    /// Permission to read Apple Books' audiobooks (one for all players).
    let booksAccess: BooksAccess

    /// The audiobooks in Apple Books, for the Audiobooks tab and syncing.
    let audiobooks: AudiobookLibraryModel

    /// Permission to read the Podcasts app's episodes (one for all players).
    let podcastsAccess: PodcastsAccess

    /// The Podcasts app's downloaded episodes, for the Podcasts tab and syncing.
    let podcasts: PodcastLibraryModel

    /// Permission to read the Photos library (one for all players).
    let photosAccess: PhotosAccess

    /// The Photos library's photos and albums, for the Photos tab and syncing.
    let photos: PhotoLibraryModel

    /// Opens (or brings forward) the main window. Set by a view that has
    /// SwiftUI's `openWindow` action, since only views can get it.
    @ObservationIgnored var openMainWindow: (() -> Void)?

    /// Creates the controller and starts watching for the player.
    init(library: LibraryModel, devices: DeviceMonitor, sync: SyncCoordinator) {
        self.library = library
        self.devices = devices
        self.sync = sync
        self.navigation = AppNavigation(hasKnownDevices: devices.hasKnownDevices)
        #if FIRMWARE_INSTALL
        self.installer = FirmwareInstaller(devices: devices)
        #endif
        #if CATALOG_UPDATE
        self.catalogUpdates = CatalogUpdateModel(devices: devices, notifications: notifications)
        #endif
        self.podData = PodDataModel(devices: devices)
        let booksAccess = BooksAccess()
        self.booksAccess = booksAccess
        self.audiobooks = AudiobookLibraryModel(access: booksAccess)
        let podcastsAccess = PodcastsAccess()
        self.podcastsAccess = podcastsAccess
        self.podcasts = PodcastLibraryModel(access: podcastsAccess)
        let photosAccess = PhotosAccess()
        self.photosAccess = photosAccess
        self.photos = PhotoLibraryModel(access: photosAccess)
        self.verifier = CardVerifyModel(library: library, audiobooks: audiobooks, podcasts: podcasts, photos: photos,
                                        devices: devices)

        notifications.configure()
        // `[weak self]` avoids a retain cycle: these closures are stored by
        // objects this controller owns references to.
        isAutoSyncPaused = UserDefaults.standard.bool(forKey: Self.pausedKey)
        watchForUse()
        devices.isCardBusy = { [weak self] in self?.isCardBusy ?? false }
        devices.onDeviceConnected = { [weak self] connected in self?.deviceConnected(connected) }
        devices.onOtherPlayerPluggedIn = { [weak self] device, volume in self?.otherPlayerPluggedIn(device, volume) }
        devices.onNewDriveNeedsSetUp = { [weak self] volume in self?.newDriveNeedsSetUp(volume) }
        navigation.onLeaveDevicePage = { [weak devices] in devices?.discardUnappliedChanges() }
        sync.scripts = scripts
        // The tabs and the capacity bar show what a sync just read (#292).
        sync.onAudiobooksRead = { [weak audiobooks] in audiobooks?.show($0, readBy: $1) }
        sync.onPodcastsRead = { [weak podcasts] in podcasts?.show($0) }
        sync.onPhotosRead = { [weak photos] in photos?.show($0) }
        sync.onAutomaticEvent = { [weak self] event in self?.handle(event) }
        devices.onDriveUnplugged = { [weak sync] uuid in sync?.cardDisconnected(volumeUUID: uuid) }
        notifications.onAction = { [weak self] action, player in self?.handle(action, for: player) }
        #if FIRMWARE_INSTALL
        // Check the firmwares the saved players run (#84).
        firmware.watchedFirmwares = { [weak devices] in InstallableFirmware.watched(by: devices?.knownDevices ?? []) }
        installer.onPendingQuestionAnswered = { [weak self] in
            guard let self, let connected = self.devices.connected else { return }
            // Asked because the player was clicked: clicking never runs
            // its connect setting (#85).
            guard !self.isAskingAfterSwitch else {
                self.isAskingAfterSwitch = false
                return
            }
            self.runConnectBehaviour(connected)
        }
        #endif
        // Start watching drives once the app is running. This init runs
        // while SwiftUI builds the app, before `NSApp` exists; a player already
        // plugged in would connect right away and could need the window
        // (e.g. "Did the firmware update finish?"). The main queue runs
        // this after launch.
        #if CATALOG_UPDATE
        // The last downloaded player list first, so a card connected at
        // launch is read with it.
        catalogUpdates.applyCached()
        #endif
        DispatchQueue.main.async { devices.start() }
        #if CATALOG_UPDATE
        DispatchQueue.main.async { [weak self] in self?.catalogUpdates.startAutomaticChecks() }
        #endif
        #if UPDATE_CHECK
        // Also after launch, so its window can be shown.
        DispatchQueue.main.async { [weak self] in
            self?.updates.startAutomaticChecks { self?.isOccupied ?? false }
        }
        #endif
    }

    // MARK: - Connecting

    /// The player connected: first ask about firmware put on the card last
    /// time, if any; then do what its setting says.
    private func deviceConnected(_ connected: ConnectedDevice) {
        #if FIRMWARE_INSTALL
        // A question left from a click (its player unplugged mid-question)
        // mustn't stop this plug-in's setting.
        isAskingAfterSwitch = false
        installer.playerPluggedIn(connected.device.playerKey)
        if installer.askAboutPendingIfNeeded(for: connected) {
            // Auto-sync waits for the answer (it may change the firmware).
            needsAttention {
                $0.postFirmware(title: "Did the Firmware Update Finish?",
                                body: "Open QueueSync to tell it which firmware your \(connected.profile.playerShortName) runs now.",
                                player: NotifiedPlayer(volumeUUID: connected.device.volumeUUID, name: connected.device.name))
            }
            return
        }
        #endif
        runConnectBehaviour(connected)
    }

    /// Firmware check plus the "When this player connects" setting.
    private func runConnectBehaviour(_ connected: ConnectedDevice) {
        #if FIRMWARE_INSTALL
        Task { await checkFirmware(for: connected.device, profile: connected.profile) }
        #endif
        let mode = effectiveMode(connected.device)
        // Read (or refresh) the Music library now, so the device page is
        // ready to choose from. An automatic sync reads it itself. Not
        // before the first-launch notice has been accepted, and only with
        // Music on for this player (#81). `load` waits for access (#274).
        if mode != .automatic, ContentKind.music.syncs(connected.device.syncSettings, on: connected.profile),
           UserDefaults.standard.bool(forKey: WelcomeSheet.acknowledgedKey) {
            Task { await library.load() }
        }
        switch mode {
        case .off:
            break
        case .ask:
            // Only when QueueSync isn't in front: otherwise the player's page is
            // already showing, with its Sync button.
            postIfInBackground { $0.postConnected(NotifiedPlayer(volumeUUID: connected.device.volumeUUID, name: connected.device.name)) }
        case .automatic:
            startAutomaticSync()
        }
    }

    /// Starts an automatic sync of the player showing. The queue waits
    /// until it has started (asking for notification permission first can
    /// take a while), so another player isn't switched to meanwhile.
    private func startAutomaticSync() {
        isStartingAutoSync = true
        Task {
            await notifications.requestPermission()
            await startSync(automatic: true)
            isStartingAutoSync = false
            runQueueIfFree()
        }
    }

    // MARK: - Pause Automatic Syncs (#127)

    private static let pausedKey = "autoSyncPaused"

    /// `true` while automatic syncs are paused for every player, from the
    /// menu bar. Each player's own setting is left as it is, so resuming
    /// puts every player back as it was. Kept across relaunches.
    var isAutoSyncPaused = false {
        didSet {
            UserDefaults.standard.set(isAutoSyncPaused, forKey: Self.pausedKey)
            // Pausing during an automatic sync or its countdown keeps the
            // player connected too.
            if isAutoSyncPaused { keepConnected(.paused, detail: "Pause Automatic Syncs") }
        }
    }

    /// A player's "When This Player Connects" setting as it applies now:
    /// while paused, Sync Automatically asks instead (the notification
    /// still offers Sync Now).
    private func effectiveMode(_ device: KnownDevice) -> AutoSyncMode {
        let mode = device.effectiveAutoSync
        return isAutoSyncPaused && mode == .automatic ? .ask : mode
    }

    // MARK: - Using QueueSync keeps the player connected (#126)

    /// What first said to keep the player connected after the automatic
    /// sync running now: Stay Connected, using QueueSync (it came to the
    /// front, or you clicked or typed in it), or pausing. The "Kept
    /// connected" notification names it (#178). Cleared as each automatic
    /// sync starts.
    @ObservationIgnored private var keepConnectedReason: KeepConnectedReason?

    /// `true` once something said to keep the player connected after the
    /// automatic sync running now.
    private var keepsConnectedAfterAutoSync: Bool { keepConnectedReason != nil }

    private static let logger = Logger(subsystem: "com.emediadesigns.QueueSync", category: "autosync")

    /// Records why the player is kept connected; the first reason is kept.
    /// Every call is logged with its detail and whether an automatic sync
    /// or countdown was under way, to trace an eject called off for no
    /// visible reason (#178).
    private func keepConnected(_ reason: KeepConnectedReason, detail: String) {
        let during = ejectCountdown.map { "countdown, \($0) s left" } ?? (sync.isAutomatic ? "automatic sync" : "no automatic sync")
        Self.logger.notice("Keep connected: \(reason.rawValue, privacy: .public) (\(detail, privacy: .public)) during \(during, privacy: .public); first: \(self.keepConnectedReason == nil)")
        if keepConnectedReason == nil { keepConnectedReason = reason }
    }

    /// `true` once Eject Now was chosen during the countdown.
    @ObservationIgnored private var ejectsNow = false

    @ObservationIgnored private var useObserver: NSObjectProtocol?
    @ObservationIgnored private var useMonitor: Any?

    /// Watches for you using QueueSync. Any use after an automatic sync
    /// starts means you're probably there to change something, so a
    /// pending eject is called off. (Watched all the time: it only counts
    /// after an automatic sync starts, which clears it.)
    private func watchForUse() {
        useObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.keepConnected(.switchedToApp, detail: "key window: \(Self.describe(NSApp.keyWindow))")
            }
        }
        // Clicks and keys in QueueSync's own windows only. The event
        // passes on unchanged.
        DispatchQueue.main.async { [weak self] in
            self?.useMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { event in
                MainActor.assumeIsolated {
                    let kind = event.type == .keyDown ? "key \(event.keyCode)" : "click"
                    self?.keepConnected(.clickedOrTyped, detail: "\(kind) in \(Self.describe(event.window))")
                }
                return event
            }
        }
    }

    /// A window's kind and title, for the log only.
    private static func describe(_ window: NSWindow?) -> String {
        guard let window else { return "no window" }
        return "\(type(of: window)) \"\(window.title)\""
    }

    // MARK: - Several players plugged in (#85)

    /// Players set to Sync Automatically that were plugged in while another
    /// player showed, waiting for the card to be free.
    @ObservationIgnored private var playerQueue = PlayerQueue()

    /// `true` from the moment an automatic sync is decided until it has
    /// started: the card looks free, but isn't.
    @ObservationIgnored private var isStartingAutoSync = false

    /// `true` while waiting to hear that the card's state changed.
    @ObservationIgnored private var isWatchingCard = false

    /// A set-up player was plugged in while another shows: it waits its
    /// turn, asks, or does nothing, by its "When This Player Connects"
    /// setting.
    private func otherPlayerPluggedIn(_ device: KnownDevice, _ volume: VolumeInfo) {
        #if FIRMWARE_INSTALL
        // Plugged in again: its firmware question may be asked again (#101).
        installer.playerPluggedIn(device.playerKey)
        #endif
        guard let uuid = volume.uuid else { return }
        switch PlayerQueue.Arrival(mode: effectiveMode(device)) {
        case .queue:
            playerQueue.add(playerKey: device.playerKey, volumeUUID: uuid, reason: .pluggedIn)
            // Not from inside `DeviceMonitor.refresh`, which called this.
            Task {
                closeOldResultForAutomaticSync()
                runQueueIfFree()
            }
        case .notify:
            postIfInBackground { $0.postConnected(NotifiedPlayer(volumeUUID: uuid, name: device.name)) }
        case .nothing:
            break
        }
    }

    /// `true` while the next player can't be switched to: something is
    /// using the card, a sheet or alert is up (a review stop, a sync's
    /// result, the firmware question), or an automatic sync is starting.
    private var isQueueBlocked: Bool {
        isStartingAutoSync || isCardInUse() || isShowingSheet || isEjectingWhenDone
    }

    /// Switches to the next waiting player and runs its turn, if the card
    /// is free; otherwise waits for it to be.
    private func runQueueIfFree() {
        playerQueue.keepOnly(mounted: devices.mountedPlayers)
        guard !playerQueue.isEmpty else { return }
        guard !isQueueBlocked else {
            watchCard()
            return
        }
        guard let entry = playerQueue.takeNext() else { return }
        if devices.connected?.device.playerKey != entry.playerKey {
            guard let volume = devices.otherKnownVolumes.first(where: { $0.uuid == entry.volumeUUID }) else {
                runQueueIfFree()
                return
            }
            devices.switchTo(volume)
        }
        guard let connected = devices.connected, connected.device.playerKey == entry.playerKey else {
            runQueueIfFree()
            return
        }
        #if FIRMWARE_INSTALL
        // Its firmware question would hold up players that can sync by
        // themselves: it's asked once they have (#99).
        if entry.reason == .pluggedIn, playerQueue.hasPlayerReadyToSync,
           installer.wouldAskAboutPending(for: connected) {
            playerQueue.add(playerKey: entry.playerKey, volumeUUID: entry.volumeUUID, reason: .firmwareQuestion)
            runQueueIfFree()
            return
        }
        #endif
        switch entry.reason {
        case .pluggedIn, .firmwareQuestion:
            // As if it had just been plugged in: the firmware question if
            // one is pending, then its setting.
            deviceConnected(connected)
        case .syncNow, .review:
            // A review turn stops again for you, now that no one else waits.
            startAutomaticSync()
        }
        // A player now set to Ask Me or Off leaves the card free: the next
        // one goes on.
        Task { runQueueIfFree() }
    }

    /// `true` while the firmware question is up because a player was
    /// clicked in the sidebar, not plugged in.
    @ObservationIgnored private var isAskingAfterSwitch = false

    /// The sidebar's click on another plugged-in player: shows it, and asks
    /// about firmware put on its card last time, if any, as plugging it in
    /// would, once per plug-in (#101). Its "When This Player Connects"
    /// setting doesn't run: it was already plugged in (#85).
    ///
    /// - Parameters:
    ///   - volume: One of `DeviceMonitor.otherKnownVolumes`.
    ///   - keepingPage: `true` from a browser's player button (#103): the
    ///     browser stays showing instead of going to the player's page.
    func switchToPlayer(_ volume: VolumeInfo, keepingPage: Bool = false) {
        devices.switchTo(volume)
        // The sidebar follows the new player once SwiftUI sees the change,
        // after this returns. Only if the switch happened.
        if keepingPage, devices.connectedDrives.contains(where: { $0.device.volumeUUID == volume.uuid }) {
            navigation.keepsPageForPlayer = devices.connectedPlayerKey
        }
        #if FIRMWARE_INSTALL
        // Switched only if the card was free to switch.
        guard let connected = devices.connected,
              devices.connectedDrives.contains(where: { $0.device.volumeUUID == volume.uuid }) else { return }
        if installer.askAboutPendingIfNeeded(for: connected) { isAskingAfterSwitch = true }
        #endif
    }

    /// Runs the queue again once anything it waits for changes.
    private func watchCard() {
        guard !isWatchingCard else { return }
        isWatchingCard = true
        withObservationTracking {
            _ = isCardInUse()
            _ = isShowingSheet
            _ = isEjectingWhenDone
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.isWatchingCard = false
                self?.runQueueIfFree()
            }
        }
    }

    /// The plugged-in player that has this drive, by `KnownDevice.playerKey`.
    private func playerKey(forDrive uuid: String) -> String? {
        devices.mountedPlayers.first { $0.value.contains(uuid) }?.key
    }

    /// A new drive that looks like a player is waiting for setup, in a sheet in
    /// the main window.
    private func newDriveNeedsSetUp(_ volume: VolumeInfo) {
        needsAttention { $0.postNewDevice(name: volume.name) }
    }

    // MARK: - In front or not

    /// `true` if QueueSync is the active app with its main window showing.
    var isInFront: Bool {
        NSApp.isActive && NSApp.windows.contains {
            $0.identifier?.rawValue.hasPrefix(QueueSyncApp.mainWindowID) == true && $0.isVisible && !$0.isMiniaturized
        }
    }

    /// Posts a notification only if QueueSync isn't in front, asking for
    /// permission first (macOS asks the user once). Waits a moment so that,
    /// at launch, the window has had time to open before deciding.
    private func postIfInBackground(_ post: @escaping (NotificationManager) -> Void) {
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !isInFront else { return }
            await notifications.requestPermission()
            post(notifications)
        }
    }

    // MARK: - Needs your input (#76)

    /// Something needs your input: an automatic sync stopped for review,
    /// the "Did the firmware update finish?" question, a new player to set up,
    /// or a finished sync left files to review. The one rule for all of
    /// them, following macOS (an app in the background doesn't take focus):
    ///   • QueueSync in front: the window already shows it; no notification.
    ///   • In the background: the window opens behind your other windows
    ///     (Dock icon back, the sheet or preview ready), and `post` says
    ///     why. The notification's Open button brings it forward.
    ///   • Notifications off for QueueSync: also bounce the Dock icon, or you
    ///     might not find out. Until you switch to QueueSync if it's stuck
    ///     waiting for you; once if not.
    /// Waits a moment first so that, at launch, the window has had time to
    /// open before deciding whether it's in front.
    ///
    /// - Parameter blocking: `true` (a review stop, setup, the firmware
    ///   question) if QueueSync can't carry on until you answer; `false` for
    ///   something to look at when convenient (card-only files).
    private func needsAttention(blocking: Bool = true, _ post: @escaping (NotificationManager) -> Void) {
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !isInFront else { return }
            prepareMainWindow()
            await notifications.requestPermission()
            post(notifications)
            if !(await notifications.canShowAlerts()) {
                DockIconController.shared.bounce(untilActive: blocking)
            }
        }
    }

    /// Gets the main window ready without bringing it forward: the Dock
    /// icon comes back, and a closed window reopens behind your other
    /// windows. A minimised window stays in the Dock.
    private func prepareMainWindow() {
        DockIconController.shared.showDockIcon()
        guard !NSApp.windows.contains(where: DockIconController.isMainWindow) else { return }
        openMainWindow?()
        DockIconController.shared.keepBehind(where: DockIconController.isMainWindow)
    }

    // MARK: - Card busy state

    /// The things that can use the card.
    enum CardTool {
        case sync, verifier, podData
        #if FIRMWARE_INSTALL
        case installer
        #endif
    }

    /// `true` while something other than `tool` is using the card (or a
    /// sync sheet is open), so `tool` must not start. Every Sync, Install,
    /// Verify and Back Up / Restore button uses this, so they agree.
    func isCardInUse(except tool: CardTool? = nil) -> Bool {
        #if FIRMWARE_INSTALL
        if tool != .installer && installer.isBusy { return true }
        #endif
        return (tool != .sync && (sync.phase != .idle || sync.isUsingCard))
            || (tool != .verifier && verifier.isBusy)
            || (tool != .podData && podData.isBusy)
    }

    /// `true` while anything is reading or writing the card, so it must
    /// not be ejected. (An open preview or result sheet doesn't count: a
    /// stale preview can't be applied to an ejected card.)
    var isCardBusy: Bool {
        sync.isUsingCard || isInstallingFirmware || verifier.isBusy || podData.isBusy
    }

    /// `true` while firmware is being put on the card. Always `false` in
    /// builds without FIRMWARE_INSTALL.
    var isInstallingFirmware: Bool {
        #if FIRMWARE_INSTALL
        installer.isBusy
        #else
        false
        #endif
    }

    /// `true` while the firmware sheet or the "Did the firmware update
    /// finish?" question shows. Always `false` without FIRMWARE_INSTALL.
    private var isShowingFirmwareSheet: Bool {
        #if FIRMWARE_INSTALL
        installer.isPresentingSheet || installer.isAskingAboutPending
        #else
        false
        #endif
    }

    /// What's using the card, in words for the Quit warning, or `nil`.
    var cardBusyActivity: String? {
        if sync.phase == .running { return "A sync is in progress" }
        if case .runningScript(let name, _) = sync.phase { return "The script “\(name)” is running" }
        let drive = PlayerWording.drive(devices.connected?.profile)
        if isInstallingFirmware { return "Firmware is being put on the \(drive)" }
        if verifier.isBusy { return "Verify \(PlayerWording.driveTitle(devices.connected?.profile)) is running" }
        if podData.isBusy { return PodDataText.busyReason }
        return nil
    }

    /// The longest quitting waits for a sync to stop: enough to finish
    /// writing the current file to a slow card, but a card that doesn't
    /// answer can't hold up quitting, logging out or restarting.
    static let quitTimeLimit: Duration = .seconds(20)

    /// `true` while a sync, or Verify's re-copy, is changing the card and
    /// its record, which is saved when it stops.
    var isWritingWithRecord: Bool { sync.phase == .running || verifier.phase == .repairing }

    /// Stops a sync, or Verify's re-copy, as its Cancel button does, and
    /// waits until its record of the card is saved, or the time limit (#153).
    func stopWritingToQuit() async {
        let clock = ContinuousClock()
        let deadline = clock.now + Self.quitTimeLimit
        while isWritingWithRecord, clock.now < deadline {
            // Each time round: a player's next drive may just have started.
            if sync.phase == .running { sync.cancel() }
            if verifier.phase == .repairing { verifier.cancel() }
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    /// `true` if a new card operation (sync, install, verify) can start.
    var canStartCardOperation: Bool {
        devices.connected?.accessURL != nil && !isCardInUse()
    }

    /// `true` if the menus' sync item can start a sync. Not with changes on
    /// the player's page that aren't applied: the sync would leave them out
    /// without saying so (#338). Apply, on the page, syncs them.
    var canSyncFromMenu: Bool { canStartCardOperation && !devices.hasUnappliedChanges }

    /// Ejects the card, unless something is still using it. Every way to
    /// eject from outside a sheet comes through here: the sidebar, the player's
    /// page, the menus, the menu bar item, the Dock menu and the
    /// notification button. (The sheets' own Eject buttons call
    /// `DeviceMonitor` with the window in view.)
    ///
    /// If the main window isn't there to show what happened, a notification
    /// says the card was ejected or, with the window's alert, why not.
    ///
    /// - Returns: `true` if the card was ejected.
    @discardableResult
    func eject() async -> Bool {
        // During an automatic sync's countdown: eject now, its way (it
        // also closes the result sheet and says how it went).
        if ejectCountdown != nil {
            ejectsNow = true
            return true
        }
        // Read these first: ejecting changes what's connected, and another
        // card taking over can bring the window forward.
        let current = devices.connected
        let wasInFront = isInFront
        // A player with several drives is named as the player: all its
        // connected drives are ejected (docs/PLAYERS.md §7.1).
        let isWholePlayer = devices.connectedDrives.count > 1
        let name = isWholePlayer ? current?.profile.playerShortName : current?.device.name
        guard !isCardBusy else {
            let message = "QueueSync is still using the \(PlayerWording.drive(current?.profile)). Wait for it to finish, then eject."
            devices.errorMessage = message
            postEjectFailed(deviceName: name, message: message)
            return false
        }
        let ejected = await devices.eject()
        // With no card connected there was nothing to eject, and no error.
        if !ejected, name != nil, let message = devices.errorMessage {
            postEjectFailed(deviceName: name, message: message)
        }
        if ejected, !wasInFront, let current, let name { postEjected(current, name: name) }
        return ejected
    }

    private func postEjected(_ card: ConnectedDevice, name: String) {
        Task {
            await notifications.requestPermission()
            notifications.postEjected(deviceName: name, message: card.connection.worded(for: card.profile).ejectedMessage(playerName: card.profile.playerShortName))
        }
    }

    private func postEjectFailed(deviceName: String?, message: String) {
        postIfInBackground { $0.postEjectFailed(deviceName: deviceName ?? "Your player", message: message) }
    }

    /// Starts a sync of the connected player: every connected drive, one
    /// after another (docs/PLAYERS.md §7.1).
    ///
    /// - Parameters:
    ///   - automatic: `true` applies it without the preview when
    ///     `AutoSyncPolicy` allows; `false` is a sync you started.
    ///   - review: For a sync you started, whether Ready to Sync shows
    ///     first (#247); `nil` follows the Sync button's remembered choice
    ///     (`SyncReviewSetting`).
    func startSync(automatic: Bool, review: Bool? = nil) async {
        guard let connected = devices.connected else { return }
        if automatic { closeOldResultForAutomaticSync() }
        guard !isCardInUse() else { return }
        if automatic {
            keepConnectedReason = nil
            ejectsNow = false
        }
        syncTarget = SyncTarget(connected: connected, driveCount: devices.connectedDrives.count)
        if !automatic { showMainWindow() }
        photosAccess.refresh() // May have changed in System Settings.
        await sync.prepare(library: library, devices: devices,
                           audiobooks: audiobooks.source, podcasts: podcasts.source,
                           photos: photos.source, automatic: automatic,
                           review: review ?? SyncReviewSetting.reviewsFirst)
    }

    #if FIRMWARE_INSTALL
    /// Checks for firmware updates (if turned on, at most daily) and
    /// announces a new release for this player's firmware once, naming
    /// the player.
    private func checkFirmware(for device: KnownDevice, profile: DeviceProfile) async {
        guard profile.extensions.contains(.firmwareUpdateCheck), firmware.isEnabled else { return }
        await firmware.checkIfDue()
        guard let latest = firmware.latest(for: profile), firmware.status(for: device, profile: profile)?.shouldNotify == true,
              let key = InstallableFirmware(profile: profile)?.updateKey.description,
              firmware.shouldAnnounce(latest, for: profile) else { return }
        await notifications.requestPermission()
        notifications.postFirmware(title: "\(profile.firmwareName) \(latest.tag) Is Available",
                                   body: "For your \(profile.playerShortName) “\(device.name)”: see what's new, and put it on its card, on its General tab in QueueSync.",
                                   player: NotifiedPlayer(volumeUUID: device.volumeUUID, name: device.name),
                                   firmwareKey: key)
    }
    #endif

    // MARK: - Outcomes

    /// The player a sync started on, named as its notifications name it,
    /// so they're about that player even if another is showing by the time
    /// it ends (#85).
    private struct SyncTarget {
        let player: NotifiedPlayer
        /// `KnownDevice.playerKey`, for the queue.
        let playerKey: String
        /// "the card", "the built-in memory", or the player when several
        /// drives synced.
        let place: String

        init(connected: ConnectedDevice, driveCount: Int) {
            // A player with several drives is named as the player.
            let name = driveCount > 1 ? connected.profile.playerShortName : connected.device.name
            player = NotifiedPlayer(volumeUUID: connected.device.volumeUUID, name: name)
            playerKey = connected.device.playerKey
            place = driveCount > 1 ? "the \(PlayerWording.name(connected.profile))"
                : "the \(PlayerWording.drive(connected.profile))"
        }
    }

    /// Set by `startSync`.
    private var syncTarget: SyncTarget?

    private func handle(_ event: SyncCoordinator.AutomaticEvent) {
        let target = syncTarget ?? devices.connected.map {
            SyncTarget(connected: $0, driveCount: devices.connectedDrives.count)
        }
        let player = target?.player
        let name = player?.name ?? "Your player"
        let place = target?.place ?? "the card"
        // What went wrong with its scripts (#174), after the rest.
        let scripts = sync.scriptProblems
        switch event {
        case .upToDate(let results):
            // A library couldn't be read, so "up to date" isn't known
            // (#267). Never ejects: you may want to sync again.
            guard results.unreadSources.isEmpty else {
                notifications.postFinished(title: SyncPlan.nothingToSyncTitle(unreadSources: results.unreadSources),
                                           subtitle: player?.name,
                                           body: SyncNotificationText.upToDate(unreadSources: results.unreadSources, scripts: scripts),
                                           offerEject: true, player: player)
                return
            }
            let title = "“\(name)” Is Up to Date"
            if let target, ejectsWhenDone(target) {
                ejectThenPost(target, title: title) { SyncNotificationText.upToDate(connection: $0, scripts: scripts) }
                return
            }
            notifications.postFinished(title: title,
                                       body: SyncNotificationText.upToDate(connection: keptForScriptLine(target), scripts: scripts),
                                       offerEject: true, player: player)
        case .needsReview(let reasons):
            playerQueue.keepOnly(mounted: devices.mountedPlayers)
            if playerQueue.hasPlayerReadyToSync, let target {
                // Others can sync without you: this one goes to the back,
                // and they go first (#99). Its notification says so.
                playerQueue.add(playerKey: target.playerKey, volumeUUID: target.player.volumeUUID, reason: .review)
                notifications.postNeedsReview(reasons: reasons, player: player, othersFirst: true)
                Task {
                    sync.close()
                    runQueueIfFree()
                }
            } else {
                needsAttention { $0.postNeedsReview(reasons: reasons, player: player) }
            }
        case .finished(let results):
            // The title the result window has (#282).
            let title = results.outcome.title
            if results.succeeded {
                // A clean finish, and its answer is Eject (#105).
                if results.leavesNothingToReview, let target, ejectsWhenDone(target) {
                    ejectThenPost(target, title: title, subtitle: name) {
                        SyncNotificationText.finished(results, on: place, connection: $0, scripts: scripts)
                    }
                    return
                }
                // The notification can eject the card without the window
                // ever being seen, and the steps are there.
                let body = SyncNotificationText.finished(
                    results, on: place, connection: results.leavesNothingToReview ? keptForScriptLine(target) : nil,
                    scripts: scripts, nextSteps: true)
                if results.cardOnlyLeft > 0, !hasPlayerWaiting() {
                    // Something to review: the same rule as the other
                    // "needs your input" cases (no notification in front).
                    needsAttention(blocking: false) {
                        $0.postFinished(title: title, subtitle: player?.name, body: body, offerEject: true, offerOpen: true,
                                        player: player)
                    }
                } else {
                    // Extra files never hold up the next player: the
                    // notification counts them, and the next Sync lists them.
                    notifications.postFinished(title: title, subtitle: player?.name, body: body, offerEject: true, player: player)
                    closeResultForNextPlayer()
                }
            } else {
                // Not when it was unplugged mid-sync (#98).
                let stillConnected = devices.connectedDrives.contains { $0.device.volumeUUID == sync.deviceUUID }
                let connection = stillConnected ? "\(place.prefix(1).uppercased() + place.dropFirst()) is still connected." : nil
                notifications.postFinished(title: title, subtitle: player?.name,
                                           body: SyncNotificationText.finished(results, on: place, connection: connection,
                                                                               scripts: scripts),
                                           offerEject: false, player: player)
                closeResultForNextPlayer()
            }
        case .failed(let message):
            notifications.postFinished(title: SyncOutcome.stopped.title, subtitle: player?.name,
                                       body: SyncNotificationText.join([message] + scripts), offerEject: false, player: player)
            closeResultForNextPlayer()
        }
    }

    /// `true` while a player is being ejected after its automatic sync
    /// (#105). The queue waits for it, so the next player's turn can't
    /// switch the window to another player mid-eject; it starts as soon
    /// as the eject is done, whether or not it worked.
    private(set) var isEjectingWhenDone = false

    /// How long a clean automatic sync waits before ejecting (#126).
    static let ejectCountdownSeconds = 10

    /// Seconds left before an automatic sync's eject, while counting down;
    /// `nil` otherwise. The menu bar shows it with Stay Connected.
    private(set) var ejectCountdown: Int?

    /// Stay Connected: calls off the eject after the automatic sync running
    /// now, or counting down (#126).
    func stayConnected() {
        keepConnected(.stayConnected, detail: "Stay Connected")
    }

    /// `true` if the player that synced is still the one showing and its
    /// answers say to eject after a clean automatic sync (#105). Not while
    /// a script may still be using it (#174).
    private func ejectsWhenDone(_ target: SyncTarget) -> Bool {
        answersEject(target) && !sync.keepsConnectedForScripts
    }

    /// `true` if the player that synced is still the one showing and its
    /// answers say to eject, whether or not a script prevents it.
    private func answersEject(_ target: SyncTarget) -> Bool {
        guard let connected = devices.connected,
              connected.device.playerKey == target.playerKey else { return false }
        return connected.device.autoSyncAnswers.whenFinished == .eject
    }

    /// For the notification: says that a script kept the player connected
    /// though its answers say to eject (#174). `nil` otherwise.
    private func keptForScriptLine(_ target: SyncTarget?) -> String? {
        guard let target, sync.keepsConnectedForScripts, answersEject(target) else { return nil }
        return "The \(PlayerWording.name(devices.connected?.profile)) stayed connected in case a script is still using it."
    }

    /// Ejects every drive of the player that just finished a clean
    /// automatic sync, then posts its notification saying how the eject
    /// went: one notification, not a second one for the eject. If the
    /// eject fails, the player stays connected and the notification offers
    /// Eject again.
    ///
    /// - Parameters:
    ///   - target: The player that synced.
    ///   - title: The notification's title.
    ///   - subtitle: The player's name, for a title that doesn't have it.
    ///   - body: The notification's text, given how the eject went (`nil`
    ///     to leave that out).
    private func ejectThenPost(_ target: SyncTarget, title: String, subtitle: String? = nil,
                               body: @escaping (String?) -> String) {
        // Set now, before any queued turn runs (the coordinator has just
        // closed or is about to show the result).
        isEjectingWhenDone = true
        let worded = devices.connected.map { $0.connection.worded(for: $0.profile) }
        let playerName = devices.connected?.profile.playerShortName ?? "player"
        Task {
            // Count down first, so a player plugged in to change a setting
            // can be kept connected (#126).
            if !keepsConnectedAfterAutoSync {
                Self.logger.notice("Eject countdown started")
                notifications.postEjectCountdown(
                    title: title, subtitle: subtitle,
                    body: body("Ejecting in \(Self.ejectCountdownSeconds) seconds."),
                    player: target.player)
                for remaining in stride(from: Self.ejectCountdownSeconds, to: 0, by: -1) {
                    ejectCountdown = remaining
                    try? await Task.sleep(for: .seconds(1))
                    if keepsConnectedAfterAutoSync || ejectsNow || !ejectsWhenDone(target) { break }
                }
                ejectCountdown = nil
            }
            // Unplugged, ejected another way, or set to stay connected
            // meanwhile: nothing to do, but the notification mustn't go on
            // saying it's being ejected (#300).
            guard ejectsWhenDone(target) else {
                isEjectingWhenDone = false
                notifications.postFinished(title: title, subtitle: subtitle, body: body(nil),
                                           offerEject: isPluggedIn(target.player), player: target.player)
                closeResultForNextPlayer()
                runQueueIfFree()
                return
            }
            if let reason = keepConnectedReason, !ejectsNow {
                isEjectingWhenDone = false
                Self.logger.notice("Eject called off: \(reason.rawValue, privacy: .public)")
                notifications.postFinished(title: title, subtitle: subtitle, body: body(reason.notificationLine),
                                           offerEject: true, player: target.player)
                closeResultForNextPlayer()
                runQueueIfFree()
                return
            }
            let ejected: Bool
            if isCardBusy {
                ejected = false
                devices.errorMessage = "QueueSync is still using the \(PlayerWording.drive(devices.connected?.profile)). Eject it once it's finished."
            } else if case .finished = sync.phase {
                // Also closes the result sheet once ejected.
                ejected = await sync.ejectAfterSync(devices: devices)
            } else {
                ejected = await devices.eject()
            }
            isEjectingWhenDone = false
            let outcome = ejected
                ? SyncNotificationText.join(["Ejected.", worded?.ejectedMessage(playerName: playerName)])
                : devices.errorMessage ?? "It couldn't be ejected."
            notifications.postFinished(title: title, subtitle: subtitle, body: body(outcome),
                                       offerEject: !ejected, player: target.player)
            if !ejected { closeResultForNextPlayer() }
            runQueueIfFree()
        }
    }

    /// `true` while the player is plugged in, showing or not: a
    /// notification's Eject switches to it first.
    private func isPluggedIn(_ player: NotifiedPlayer) -> Bool {
        devices.connectedDrives.contains { $0.device.volumeUUID == player.volumeUUID }
            || devices.otherKnownVolumes.contains { $0.uuid == player.volumeUUID }
    }

    /// `true` if another plugged-in player is waiting its turn.
    private func hasPlayerWaiting() -> Bool {
        playerQueue.keepOnly(mounted: devices.mountedPlayers)
        return !playerQueue.isEmpty
    }

    /// An automatic sync finished or stopped: if another player is waiting
    /// its turn, closes the result or error (the
    /// notification has it, and the log is kept) so the queue moves on.
    /// With no one waiting it stays open, as before.
    private func closeResultForNextPlayer() {
        guard hasPlayerWaiting() else { return }
        // The coordinator shows the result just after telling us.
        Task {
            switch sync.phase {
            case .finished, .failed: sync.close()
            default: break
            }
        }
    }

    /// An automatic sync needs the window: closes what an earlier sync left
    /// open (Sync Complete, Sync Stopped, Already Up to Date), which would
    /// keep it from starting. Never a review, a sync that's running, or the countdown to
    /// an eject. Only called when an automatic sync is about to start or
    /// join the line, so a result otherwise stays until you close it.
    private func closeOldResultForAutomaticSync() {
        guard sync.isShowingOldResult, !isEjectingWhenDone, !isCardInUse(except: .sync) else { return }
        sync.close()
    }

    /// A notification button, for the player the notification is about:
    /// the one showing, or another plugged-in player, which is switched to
    /// first. A player no longer plugged in gets a note instead. While the
    /// card is in use, Sync Now queues the player; other buttons get a note
    /// (#85).
    private func handle(_ action: NotificationAction, for player: NotifiedPlayer?) {
        // Stay Connected is about whichever sync is ending: never a switch.
        guard action != .open, action != .stayConnected, let player,
              !devices.connectedDrives.contains(where: { $0.device.volumeUUID == player.volumeUUID }) else {
            handle(action)
            return
        }
        guard let volume = devices.otherKnownVolumes.first(where: { $0.uuid == player.volumeUUID }) else {
            notifications.postNote(title: "“\(player.name)” Isn't Connected",
                                   body: "Plug it in again, then use QueueSync.")
            return
        }
        if action == .syncNow { closeOldResultForAutomaticSync() }
        guard !isQueueBlocked else {
            if action == .syncNow, let key = playerKey(forDrive: player.volumeUUID) {
                playerQueue.add(playerKey: key, volumeUUID: player.volumeUUID, reason: .syncNow)
                runQueueIfFree()
                notifications.postNote(title: "“\(player.name)” Is Waiting to Sync",
                                       body: "QueueSync syncs it once it's finished with the player showing.")
                return
            }
            notifications.postNote(title: "QueueSync Is Busy",
                                   body: "Wait for it to finish with the player showing, then switch to “\(player.name)” in the sidebar.")
            return
        }
        devices.switchTo(volume)
        handle(action)
    }

    private func handle(_ action: NotificationAction) {
        switch action {
        case .syncNow:
            // From "connected — sync now?": same safety rules as auto-sync.
            Task { await startSync(automatic: true) }
        case .eject:
            // The notification may be old; never eject mid-operation.
            Task { await eject() }
        case .stayConnected:
            stayConnected()
        case .open:
            showMainWindow()
        case .verify:
            // From "Sync Complete": the same Verify Card as in the window.
            showMainWindow()
            // The finished sync's result sheet would block it: close it.
            if sync.phase == .finished { sync.close() }
            guard devices.connected?.accessURL != nil, !isCardInUse(except: .verifier) else { return }
            verifier.present()
        }
    }

    /// `true` while something has your attention, so news that can wait (a
    /// new version) shouldn't appear: the library or card is being read or
    /// written, or the main window or a panel is asking something. A sheet
    /// in a closed window doesn't count, as it isn't on screen.
    var isOccupied: Bool {
        // Reading the library includes macOS asking to allow it.
        if library.state == .loading || isCardBusy || NSApp.modalWindow != nil { return true }
        return NSApp.windows.contains {
            DockIconController.isMainWindow($0) && $0.isVisible && !$0.isMiniaturized
                && ($0.attachedSheet != nil || isShowingSheet)
        }
    }

    // MARK: - Menu actions

    /// `true` while the main window has (or is about to show) a sheet or
    /// alert. Menu navigation waits until it's gone.
    var isShowingSheet: Bool {
        sync.isPresentingSheet || isShowingFirmwareSheet
            || verifier.isPresentingSheet || podData.restoring != nil
            || devices.pendingVolume != nil || devices.errorMessage != nil
            || navigation.isShowingWelcome
    }

    /// Help › Welcome to QueueSync: shows the welcome sheet again.
    func showWelcome() {
        guard !isShowingSheet else { return }
        showMainWindow()
        navigation.isShowingWelcome = true
    }

    /// Shows a sidebar page, unless a sheet is open.
    ///
    /// - Returns: `true` if it's showing now.
    @discardableResult
    func show(_ item: SidebarItem) -> Bool {
        // The window check also covers sheets only a view knows about, such
        // as "Forget this player?".
        let hasAttachedSheet = NSApp.windows.contains {
            DockIconController.isMainWindow($0) && $0.attachedSheet != nil
        }
        guard !isShowingSheet, !hasAttachedSheet else { return false }
        navigation.selection = item
        return true
    }

    /// Shows the player's page (or "Connect Your player" with none connected).
    ///
    /// - Parameter tab: The tab to switch to; `nil` leaves it as it is, as
    ///   does a tab the card's player doesn't have.
    /// - Returns: `true` if it's showing now.
    @discardableResult
    func showPlayer(tab: DeviceTab? = nil) -> Bool {
        guard let connected = devices.connected else { return show(.connectPlayer) }
        guard show(.device(player: connected.device.playerKey)) else { return false }
        if let tab, DeviceTab.tabs(for: connected.profile).contains(tab) { navigation.deviceTab = tab }
        return true
    }

    #if FIRMWARE_INSTALL
    /// Player › Check for Firmware Updates: checks every watched firmware,
    /// on a player whose firmware has update checks (Q2 Pod). The result
    /// appears on the player's General tab.
    func checkForFirmwareUpdates() {
        guard let connected = devices.connected, connected.device.knownFirmware != nil,
              connected.profile.extensions.contains(.firmwareUpdateCheck) else { return }
        showMainWindow()
        guard showPlayer(tab: .general) else { return }
        navigation.sectionToReveal = .firmwareUpdates
        Task { await firmware.checkOnRequest() }
    }
    #endif

    /// `true` if the connected card's player has the data backup on some
    /// firmware (the General tab shows its section then).
    private var offersPodData: Bool {
        devices.connected?.profile.extensionsOnAnyFirmware.contains(.podDataBackup) == true
    }

    /// Player › Back Up Q2 Pod Data. The result appears on the player's
    /// General tab.
    func backUpPodData() {
        guard offersPodData else { return }
        showMainWindow()
        guard showPlayer(tab: .general) else { return }
        navigation.sectionToReveal = .podData
        // The tab may not have been shown yet, so look at the card now.
        podData.refresh()
        guard !podData.filesOnCard.isEmpty else { return }
        podData.backUp()
    }

    /// Player › Restore Q2 Pod Data…: asks which backup, from the player's
    /// General tab.
    func restorePodData() {
        guard offersPodData else { return }
        showMainWindow()
        guard showPlayer(tab: .general) else { return }
        navigation.sectionToReveal = .podData
        Task {
            // Let the window come forward before the Open panel covers it.
            try? await Task.sleep(for: .milliseconds(300))
            guard !isShowingSheet, !isCardInUse(except: .podData) else { return }
            podData.refresh()
            podData.chooseBackup()
        }
    }

    // MARK: - Windows

    /// Brings the app and its main window to the front: an open (or
    /// minimised) window is brought forward; a closed one is reopened.
    /// Only for something you just did (a menu item, a notification
    /// button); when QueueSync needs you, `needsAttention` doesn't take focus.
    func showMainWindow() {
        // `NSApp` is nil until the app has launched; try again then (the
        // window opens at launch anyway).
        guard NSApp != nil else {
            DispatchQueue.main.async { [weak self] in self?.showMainWindow() }
            return
        }
        // The Dock icon is hidden while the window is closed; bring it back
        // first.
        DockIconController.shared.showDockIcon()
        if !NSApp.windows.contains(where: DockIconController.isMainWindow) {
            openMainWindow?()
        }
        DockIconController.shared.bringToFront(where: DockIconController.isMainWindow)
    }
}
