//
//  MenuBarContent.swift
//  QueueSync › Views
//
//  PURPOSE
//  The QueueSync menu in the menu bar: shows whether the player is connected
//  and any sync in progress, with Review & Sync… or Sync Now (the Sync
//  button's choice, #247), Eject (and Stay Connected while
//  an automatic sync counts down to ejecting), Pause Automatic Syncs, Open
//  QueueSync, Settings,
//  Help, About, Check for Updates and Quit, plus the new version when
//  there is one. (Check for Updates and the new version only in builds
//  that set UPDATE_CHECK, which every build does.)
//
//  HOW IT FITS
//  Declared as a `MenuBarExtra` scene in `QueueSyncApp`. Always shown.
//  Actions go through `AutoSyncController` and `DeviceMonitor`.
//

import SwiftUI

/// The menu shown from the menu bar icon.
struct MenuBarContent: View {

    let controller: AutoSyncController
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    /// The Sync button's remembered choice (#247): names Sync Now's item.
    @AppStorage(SyncReviewSetting.key) private var reviewsFirst = true

    var body: some View {
        let devices = controller.devices
        let sync = controller.sync

        if let connected = devices.connected {
            Text("“\(connected.device.name)” connected")
            if sync.phase == .running {
                Text("Syncing… \(Int(sync.progress.fractionComplete * 100))%")
            }
            Button(SyncReviewSetting.menuItemTitle(reviewsFirst: reviewsFirst)) {
                Task { await controller.startSync(automatic: false) }
            }
                .disabled(!controller.canStartCardOperation)
            if let seconds = controller.ejectCountdown {
                // A clean automatic sync is about to eject (#126).
                Text("Ejecting in \(seconds) seconds…")
                Button("Stay Connected") { controller.stayConnected() }
            }
            Button("Eject “\(connected.device.name)”") { Task { await controller.eject() } }
                .disabled(controller.isCardBusy || devices.isEjecting)
        } else {
            Text("No player connected")
        }

        Divider()
        // One switch for every player; each keeps its own setting (#127).
        Button(controller.isAutoSyncPaused ? "Resume Automatic Syncs" : "Pause Automatic Syncs") {
            controller.isAutoSyncPaused.toggle()
        }

        Divider()
        Button("Open QueueSync") { controller.showMainWindow() }
        Button("Settings…") {
            // Without a Dock icon, Settings would open out of sight.
            DockIconController.shared.openSettings { openSettings() }
        }
        .keyboardShortcut(",")
        Button("QueueSync Help") {
            DockIconController.shared.openHelp { openWindow(id: QueueSyncApp.helpWindowID) }
        }
        Button("About QueueSync") { AboutCommand.showAboutPanel() }
        #if UPDATE_CHECK
        if let release = controller.updates.available {
            Button("Get QueueSync \(release.version)…") { SupportActions.showLatestRelease() }
        }
        Button("Check for Updates…") { Task { await controller.updates.checkOnRequest() } }
            .disabled(controller.updates.isCheckingOnRequest)
        #endif
        Divider()
        Button("Quit QueueSync") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

/// The menu bar icon. It also hands SwiftUI's `openWindow` action to the
/// controller, so notifications can reopen the main window after it was
/// closed. (Only views can read `openWindow` from the environment.)
struct MenuBarLabel: View {

    let controller: AutoSyncController
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Group {
            // Sync arrows while a sync runs; otherwise the app icon's wave.
            if controller.sync.phase == .running {
                Image(systemName: "arrow.triangle.2.circlepath")
            } else {
                Image(nsImage: DockIconController.menuBarImage)
            }
        }
            .onAppear {
                controller.openMainWindow = { openWindow(id: QueueSyncApp.mainWindowID) }
            }
    }
}
