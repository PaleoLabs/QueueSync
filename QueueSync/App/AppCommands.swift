//
//  AppCommands.swift
//  QueueSync › App
//
//  PURPOSE
//  The menu bar menus: what QueueSync adds to the app, File, Edit, View,
//  Device and Help menus, with their keyboard shortcuts.
//
//  HOW IT FITS
//  `QueueSyncApp` lists these with `.commands`. Navigation goes through
//  `AppNavigation`, card actions through `AutoSyncController`. A new or
//  changed shortcut also goes in the user guide's "Keyboard shortcuts".
//

import SwiftUI
import UniformTypeIdentifiers

/// Replaces "About QueueSync" so the panel shows the build number and the git
/// commit it was built from, e.g. "Version 0.1 (142 · 0e7d893)", with links
/// to the project and its license. The number and commit are written into
/// the built Info.plist by `Scripts/stamp-version.sh`.
struct AboutCommand: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About QueueSync") { Self.showAboutPanel() }
        }
    }

    /// Shows the About panel, from the app menu or the menu bar item.
    @MainActor static func showAboutPanel() {
        let info = Bundle.main.infoDictionary
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let commit = info?["QueueSyncBuildCommit"] as? String ?? "unknown"
        DockIconController.shared.showAboutPanel(options: [
            .version: "\(build) · \(commit)",
            .credits: credits,
        ])
    }

    /// The links under the version, one per line.
    @MainActor private static var credits: NSAttributedString {
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        centered.paragraphSpacing = 4
        let plain: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: centered,
        ]
        let links = [
            ("QueueSync Website", SupportActions.website),
        ]
        let text = NSMutableAttributedString()
        for (title, url) in links {
            if text.length > 0 { text.append(NSAttributedString(string: "\n", attributes: plain)) }
            let link = plain.merging([.link: url]) { $1 }
            text.append(NSAttributedString(string: title, attributes: link))
        }
        return text
    }
}

#if UPDATE_CHECK
/// QueueSync › Check for Updates…, under About: looks for a newer release.
/// Only in builds that set UPDATE_CHECK.
struct UpdateCommand: Commands {
    let controller: AutoSyncController

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") { Task { await controller.updates.checkOnRequest() } }
                .disabled(controller.updates.isCheckingOnRequest)
        }
    }
}
#endif

/// The Help menu: the user guide (⌘?), the welcome sheet again (#108), sync
/// logs, and web links.
struct HelpCommand: Commands {
    let controller: AutoSyncController

    // On first launch the sheet is already open, or about to be.
    @AppStorage(WelcomeSheet.acknowledgedKey) private var noticeAcknowledged = false
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openURL) private var openURL

    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("QueueSync Help") { openWindow(id: QueueSyncApp.helpWindowID) }
                .keyboardShortcut("?", modifiers: .command)
            Button("Welcome to QueueSync") { controller.showWelcome() }
                .disabled(!noticeAcknowledged || controller.isShowingSheet)
            Divider()
            Button("Show Sync Logs") { SupportActions.showSyncLogs() }
            Button("Report a Problem…") { openURL(SupportActions.reportProblem) }
            Button("Send a Player Report…") { openURL(SupportActions.playerReport) }
            Divider()
            Button("Release Notes") { openURL(SupportActions.releaseNotes) }
            Button("QueueSync Website") { openURL(SupportActions.website) }
            Button("Buy Me a Coffee") { openURL(SupportActions.coffee) }
        }
    }
}

/// What Refresh re-reads: whatever the sidebar is showing (#133), and on
/// a player's page, whatever its open tab lists (#158). The
/// toolbar's Refresh button and File › Refresh (⌘R) both use it, so their
/// names and what they do always agree.
@MainActor
struct RefreshTarget {
    /// e.g. "Refresh Audiobooks".
    let title: String
    /// The toolbar button's tooltip.
    let help: String
    /// `true` while it's being read, or it can't be read yet.
    let isUnavailable: Bool
    /// `true` where there's nothing to refresh (#81): the Connect page,
    /// "Nothing is turned on", and a player page's General tab with Music
    /// off, or a tab that only says which firmware the kind needs (#342). The toolbar button is invisible then but keeps its
    /// place, so the title bar keeps its height (#248); File › Refresh is
    /// dimmed.
    let isHidden: Bool
    let refresh: () async -> Void

    /// The Books, Episodes and Albums (Photos) browsers refresh their own
    /// source, and so do the player page's Audiobooks, Podcasts and Photos
    /// tabs (#158); the sidebar's Music lists, the player page's Music tab
    /// and its General tab (with Music on for it), the Music library.
    /// Which tab counts as showing is the page's own rule (#342).
    init(_ controller: AutoSyncController) {
        switch controller.navigation.selection {
        case .connectPlayer?, nil:
            self.init(nothing: ())
        case .device?:
            // Music on for the connected player, saved or ticked on its tab.
            let devices = controller.devices
            guard let profile = devices.connected?.profile,
                  let kind = controller.navigation.deviceTab.refreshKind(
                    for: profile, syncsMusic: devices.shownSyncSettings?.music.isEnabled == true) else {
                self.init(nothing: ())
                return
            }
            switch kind {
            case .music: self.init(music: controller.library)
            case .audiobooks: self.init(audiobooks: controller.audiobooks)
            case .podcasts: self.init(podcasts: controller.podcasts)
            case .photos: self.init(photos: controller.photos)
            }
        case .audiobooks?:
            self.init(audiobooks: controller.audiobooks)
        case .podcasts?:
            self.init(podcasts: controller.podcasts)
        case .photos?:
            self.init(photos: controller.photos)
        case .library?:
            self.init(music: controller.library)
        }
    }

    /// Refresh Music.
    private init(music library: LibraryModel) {
        self.init(title: "Refresh Music", help: LibraryWording.refreshHelp,
                  isUnavailable: library.state == .loading || library.access.status == .notAllowed) {
            await library.load()
        }
    }

    /// Refresh Audiobooks.
    private init(audiobooks model: AudiobookLibraryModel) {
        self.init(title: "Refresh Audiobooks", help: LibraryWording.refreshAudiobooksHelp,
                  isUnavailable: model.isReading || model.source == nil) { await model.load() }
    }

    /// Refresh Podcasts.
    private init(podcasts model: PodcastLibraryModel) {
        self.init(title: "Refresh Podcasts", help: LibraryWording.refreshPodcastsHelp,
                  isUnavailable: model.isReading || model.source == nil) { await model.load() }
    }

    /// Refresh Photos.
    private init(photos model: PhotoLibraryModel) {
        self.init(title: "Refresh Photos", help: LibraryWording.refreshPhotosHelp,
                  isUnavailable: model.isReading || model.source == nil) { await model.load() }
    }

    /// Nothing to refresh: plain "Refresh", hidden and dimmed.
    private init(nothing: Void) {
        self.init(title: "Refresh", help: "", isUnavailable: true, isHidden: true) {}
    }

    private init(title: String, help: String, isUnavailable: Bool, isHidden: Bool = false,
                 refresh: @escaping () async -> Void) {
        self.title = title
        self.help = help
        self.isUnavailable = isUnavailable
        self.isHidden = isHidden
        self.refresh = refresh
    }
}

/// File › Refresh (⌘R), named for what the sidebar shows (Refresh Music,
/// Refresh Audiobooks…), and Show in Finder (⇧⌘R).
struct LibraryCommands: Commands {
    let controller: AutoSyncController

    // Nothing reads the library before the first-launch notice is accepted.
    @AppStorage(WelcomeSheet.acknowledgedKey) private var noticeAcknowledged = false

    var body: some Commands {
        CommandGroup(after: .newItem) {
            let navigation = controller.navigation
            let target = RefreshTarget(controller)
            Button(target.title) { Task { await target.refresh() } }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(!noticeAcknowledged || target.isUnavailable)
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting(navigation.selectedFiles)
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(!navigation.isMainWindowFront || navigation.selectedFiles.isEmpty
                      || controller.isShowingSheet)
        }
    }
}

/// Edit › Find (⌘F): puts the cursor in the search or filter field on
/// screen (the library browser, the player's Music tab or the sync preview).
/// Dimmed where there's none.
struct FindCommands: Commands {
    let controller: AutoSyncController

    var body: some Commands {
        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Find") { controller.navigation.find() }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(!available)
        }
    }

    private var available: Bool {
        let navigation = controller.navigation
        guard navigation.isMainWindowFront, let field = navigation.filterField else { return false }
        // Under another sheet, the window's own fields can't be reached.
        return field == .syncPreview || !controller.isShowingSheet
    }
}

/// View: the library lists (⌘1–⌘4), Audiobooks (⌘6), Podcasts (⌘7) and
/// Photos (⌘8) while the sidebar shows them (#81), the player's page (⌘5),
/// and each of its tabs. The last three are named for their sidebar
/// sections, not their rows (Books, Episodes, Albums), since the menu shows
/// no section headers (#252).
struct NavigationCommands: Commands {
    let controller: AutoSyncController

    @AppStorage(WelcomeSheet.acknowledgedKey) private var noticeAcknowledged = false

    var body: some Commands {
        CommandGroup(before: .sidebar) {
            let unavailable = !noticeAcknowledged || !controller.navigation.isMainWindowFront
                || controller.isShowingSheet
            let connected = controller.devices.connected
            // The browsers the sidebar shows: those turned on for the
            // compared player (#81).
            let kinds = controller.devices.shownKinds
            if kinds.contains(.music) {
                ForEach(Array(BrowseCategory.allCases.enumerated()), id: \.element) { index, category in
                    Button(category.rawValue) { controller.show(.library(category)) }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                        .disabled(unavailable)
                }
            }
            if kinds.contains(.audiobooks) {
                Button("Audiobooks") { controller.show(.audiobooks) }
                    .keyboardShortcut("6", modifiers: .command)
                    .disabled(unavailable)
            }
            if kinds.contains(.podcasts) {
                Button("Podcasts") { controller.show(.podcasts) }
                    .keyboardShortcut("7", modifiers: .command)
                    .disabled(unavailable)
            }
            if kinds.contains(.photos) {
                // Not "Albums": Music's Albums (⌘2) is already in this menu (#131).
                Button("Photos") { controller.show(.photos) }
                    .keyboardShortcut("8", modifiers: .command)
                    .disabled(unavailable)
            }
            Divider()
            // Names only a connected player: with none connected it's
            // "Show Player", the "Connect Your Player" page, as an
            // unplugged player's page can't open.
            let shown = connected?.profile
            Button("Show \(PlayerWording.titleName(shown))") { controller.showPlayer() }
                .keyboardShortcut("5", modifiers: .command)
                .disabled(unavailable)
            // One per tab of the connected player, in the tab bar's order
            // (#132); none with no player connected.
            if let shown {
                ForEach(DeviceTab.tabs(for: shown)) { tab in
                    Button("Show \(PlayerWording.titleName(shown)) \(tab.title)") { controller.showPlayer(tab: tab) }
                        .disabled(unavailable)
                }
            }
            Divider()
        }
    }
}

/// The Player menu in the menu bar. Ends with New Custom Player… and Edit
/// Players…, which open Settings › Custom Players and work with no card connected.
struct DeviceCommands: Commands {
    let controller: AutoSyncController
    @AppStorage(WelcomeSheet.acknowledgedKey) private var noticeAcknowledged = false
    /// The Sync button's remembered choice (#247): names Sync Now's item.
    @AppStorage(SyncReviewSetting.key) private var reviewsFirst = true
    @Environment(\.openSettings) private var openSettings

    var body: some Commands {
        CommandMenu("Player") {
            let connected = controller.devices.connected
            let podData = controller.podData
            // The same rules as the General tab's Q2 Pod Data buttons, and
            // not while a sheet is open over them.
            let podDataUnavailable = !noticeAcknowledged || connected?.accessURL == nil || podData.isBusy
                || controller.isCardInUse(except: .podData) || controller.isShowingSheet

            Button(SyncReviewSetting.menuItemTitle(reviewsFirst: reviewsFirst)) {
                Task { await controller.startSync(automatic: false) }
            }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(!controller.canSyncFromMenu)
            #if FIRMWARE_INSTALL
            // Hidden only when the connected card's firmware can't install
            // firmware; with no card connected they're there, dimmed.
            if connected.map({ $0.profile.extensions.contains(.firmwareInstall) }) ?? true {
                Divider()
                Button("Install Firmware…") {
                    controller.showMainWindow()
                    controller.installer.present()
                }
                .disabled(connected?.accessURL == nil || controller.isCardInUse(except: .installer))
                // Only for a firmware with an update source to check, and
                // dimmed until it's known which firmware the player runs.
                let canCheck = connected.map { $0.device.knownFirmware != nil
                    && $0.profile.extensions.contains(.firmwareUpdateCheck) } == true
                    && !controller.firmware.isChecking
                Button("Check for Firmware Updates") { controller.checkForFirmwareUpdates() }
                    .disabled(!noticeAcknowledged || !canCheck || controller.isShowingSheet)
            }
            #endif
            Divider()
            Button("Verify \(PlayerWording.driveTitle(connected?.profile))…") {
                controller.showMainWindow()
                controller.verifier.present()
            }
            .disabled(connected?.accessURL == nil || controller.isCardInUse(except: .verifier))
            // Hidden only when the connected card's player has no data
            // backup on any firmware, like the General tab's section.
            if connected.map({ $0.profile.extensionsOnAnyFirmware.contains(.podDataBackup) }) ?? true {
                Button(PodDataText.backUpMenuTitle) { controller.backUpPodData() }
                    .disabled(podDataUnavailable || podData.backupFolder.folder == nil)
                Button(PodDataText.restoreMenuTitle) { controller.restorePodData() }
                    .disabled(podDataUnavailable)
            }
            // Eject in its own section under Verify and the backups, with
            // Show in Finder below it (#253).
            Divider()
            Button("Eject") { Task { await controller.eject() } }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(connected == nil || controller.devices.isEjecting || controller.isCardBusy)
            Button("Show \(PlayerWording.driveTitle(connected?.profile)) in Finder") {
                if let connected { SupportActions.showCardInFinder(connected) }
            }
            .disabled(connected == nil || controller.devices.isEjecting)
            Divider()
            // The wizard lives in Settings › Players; these open it there.
            Button("New Custom Player…") {
                controller.navigation.newPlayerRequested = true
                controller.navigation.playersTabRequested = true
                DockIconController.shared.openSettings { openSettings() }
            }
            Button("Edit Players…") {
                controller.navigation.playersTabRequested = true
                DockIconController.shared.openSettings { openSettings() }
            }
                .disabled(controller.devices.catalog.customPlayers.isEmpty)
        }
    }
}

/// View › Show Song Info (⌘I): shows or hides the panel with the selected
/// song's details. On the Books browser it's Show Book Info instead, and
/// on the Episodes browser Show Episode Info, and on the Albums browser
/// Show Photo Info.
/// Dimmed unless the main window is on one of those.
struct SongInfoCommands: Commands {
    // The same stored settings the browsers' panels and toolbars use.
    @AppStorage("showSongInfo") private var showSongInfo = false
    @AppStorage("showBookInfo") private var showBookInfo = false
    @AppStorage("showEpisodeInfo") private var showEpisodeInfo = false
    @AppStorage("showPhotoInfo") private var showPhotoInfo = false

    /// Set by `LibraryCategoryView` while it's in the frontmost window.
    @FocusedValue(\.offersSongInfo) private var offersSongInfo
    /// Set by `AudiobookBrowserView` while it's in the frontmost window.
    @FocusedValue(\.offersBookInfo) private var offersBookInfo
    /// Set by `PodcastBrowserView` while it's in the frontmost window.
    @FocusedValue(\.offersEpisodeInfo) private var offersEpisodeInfo
    /// Set by `PhotoBrowserView` while it's in the frontmost window.
    @FocusedValue(\.offersPhotoInfo) private var offersPhotoInfo

    var body: some Commands {
        CommandGroup(after: .sidebar) {
            if offersPhotoInfo == true {
                Button(showPhotoInfo ? "Hide Photo Info" : "Show Photo Info") {
                    showPhotoInfo.toggle()
                }
                .keyboardShortcut("i", modifiers: .command)
            } else if offersEpisodeInfo == true {
                Button(showEpisodeInfo ? "Hide Episode Info" : "Show Episode Info") {
                    showEpisodeInfo.toggle()
                }
                .keyboardShortcut("i", modifiers: .command)
            } else if offersBookInfo == true {
                Button(showBookInfo ? "Hide Book Info" : "Show Book Info") {
                    showBookInfo.toggle()
                }
                .keyboardShortcut("i", modifiers: .command)
            } else {
                let available = offersSongInfo == true
                Button(available && showSongInfo ? "Hide Song Info" : "Show Song Info") {
                    showSongInfo.toggle()
                }
                .keyboardShortcut("i", modifiers: .command)
                .disabled(!available)
            }
        }
    }
}

/// View › Reset Window Layout: puts the main window back as it first opens
/// (#239). Its size (`QueueSyncApp.mainWindowDefaultSize`, centered on its
/// screen and kept inside it, not in full screen), then the sizes inside
/// it: the sidebar's width, the browsers' list width and every browser
/// table's columns. Sort order isn't layout, so it stays.
struct WindowLayoutCommands: Commands {
    let controller: AutoSyncController

    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Divider()
            Button("Reset Window Layout") { Self.resetMainWindow() }
                .disabled(!controller.navigation.isMainWindowFront)
        }
    }

    @MainActor private static func resetMainWindow() {
        guard let window = NSApp.windows.first(where: DockIconController.isMainWindow) else { return }
        if !window.styleMask.contains(.fullScreen) { resetFrame(of: window) }
        UserDefaults.standard.removeObject(forKey: MediaBrowserLayout.listWidthKey)
        resetSidebar(in: window)
        // The tables fit their columns to their panes' new widths, so lay
        // the window out first (checked in a throwaway test app: without
        // this, the columns stretched as the panes widened afterwards).
        window.layoutIfNeeded()
        TableLayoutReset.resetAll()
    }

    /// Moves the sidebar's divider back to its width on a first launch.
    /// SwiftUI's split view is an AppKit one underneath (as `PinnedSidebar`
    /// finds), and saves where its divider is moved to.
    @MainActor private static func resetSidebar(in window: NSWindow) {
        func split(in view: NSView) -> NSSplitView? {
            if let split = view as? NSSplitView, split.delegate is NSSplitViewController { return split }
            return view.subviews.lazy.compactMap(split(in:)).first
        }
        guard let content = window.contentView, let split = split(in: content) else { return }
        split.setPosition(RootView.sidebarWidths.ideal, ofDividerAt: 0)
    }

    /// The window's size on a first launch, centered on its screen.
    @MainActor private static func resetFrame(of window: NSWindow) {
        let size = QueueSyncApp.mainWindowDefaultSize
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            // On a screen shorter than the default, the window's minimum
            // height still applies; otherwise fit it to the screen.
            let minHeight = window.frameRect(forContentRect: NSRect(origin: .zero, size: QueueSyncApp.mainWindowMinSize)).height
            frame.size.height = max(minHeight, min(frame.height, visible.height))
            frame.origin = NSPoint(x: visible.midX - frame.width / 2, y: visible.midY - frame.height / 2)
        }
        window.setFrame(frame, display: true, animate: true)
    }
}

/// File › Export Song List…: saves a CSV (for Excel or Numbers) of the
/// songs on the player or chosen for the next sync. A menu item only, so the
/// window stays uncluttered.
struct SongListCommands: Commands {
    let controller: AutoSyncController

    var body: some Commands {
        CommandGroup(after: .importExport) {
            Button("Export Song List…") { export() }
                .disabled(controller.library.snapshot == nil || controller.devices.referenceContents == nil)
        }
    }

    /// Asks where to save, then writes the CSV.
    ///
    /// - Side effects: Writes one file where the user chooses. Shows an
    ///   alert if that fails.
    @MainActor private func export() {
        guard let snapshot = controller.library.snapshot,
              let reference = controller.devices.referenceContents else { return }
        let profile = reference.device.profile(in: controller.devices.catalog)
        let marks = LibraryMarks(snapshot: snapshot, record: reference.record,
                                 selection: reference.device.effectiveSelection,
                                 formats: profile.map {
                                     AudioOutputChooser(profile: $0, conversion: reference.device.effectiveMusicConversion,
                                                        fileSizeLimit: controller.devices.referenceFileSizeLimit)
                                 } ?? .everything)
        let name = controller.devices.name(of: reference.device)
        let text = SongListCSV.make(snapshot: snapshot, marks: marks, player: name)

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        // A name chosen in QueueSync can have characters a file name can't.
        let safeName = FilenameSanitizer.sanitizeComponent(name, fallback: "Player",
                                                           maximumBytes: NameRules.defaultMaximumBytes)
        panel.nameFieldStringValue = "\(safeName) songs.csv"
        panel.message = "Songs on your \(PlayerWording.name(reference.device.profile(in: controller.devices.catalog))), and those chosen for the next sync."
        panel.directoryURL = ExportFolder.start()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        ExportFolder.remember(for: url)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
