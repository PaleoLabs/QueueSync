//
//  AppSettingsView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The app's Settings window (QueueSync › Settings…, or ⌘,): open QueueSync
//  at login so auto-sync works without opening the app yourself, turn the
//  automatic check for new versions off or on, and bring back messages you
//  turned off. The login toggle is the real control; the
//  only other place that offers it is `OpenAtLoginPrompt`, under a player's
//  Auto-Sync picker.
//
//  HOW IT FITS
//  Declared as the `Settings` scene in `QueueSyncApp`. Per-card settings
//  (firmware, "When This player Connects") live on that card's General tab.
//
//  LOGIN ITEMS (explained)
//  `SMAppService.mainApp` is Apple's API for "open this app at login". It
//  shows up in System Settings › General › Login Items, where you can
//  also turn it off. macOS may ask you to approve it there.
//

import ServiceManagement
import SwiftUI

/// The Settings window.
struct AppSettingsView: View {

    /// For forgetting drives marked "Ignore This Drive".
    let devices: DeviceMonitor

    /// Whether closing the main window shows the menu bar tip. Turned off by
    /// the tip's "Don't show again"; "Show Menu Bar Tip Again" turns it back
    /// on. `@AppStorage` reads and writes UserDefaults and redraws the view
    /// when it changes.
    @AppStorage(DockIconController.closeNoticeKey) private var showCloseNotice = true

    #if UPDATE_CHECK
    /// Whether QueueSync looks for a newer version by itself.
    @AppStorage(AppUpdateModel.automaticKey) private var checksForUpdates = true
    #endif

    /// Whether QueueSync opens at login (read from macOS).
    @State private var opensAtLogin = LoginItem.isOn

    /// A problem changing the login item, if any.
    @State private var loginItemMessage: String?

    var body: some View {
        Form {
            Section {
                Toggle("Open QueueSync at login", isOn: Binding(
                    get: { opensAtLogin },
                    set: { setOpensAtLogin($0) }))
                if let loginItemMessage {
                    Text(loginItemMessage).font(.callout).foregroundStyle(.orange)
                    Button("Open Login Items Settings") { SMAppService.openSystemSettingsLoginItems() }
                }
            } footer: {
                Text("Keeps QueueSync in the menu bar, ready for your player.")
            }

            #if UPDATE_CHECK
            Section {
                Toggle("Check for new versions automatically", isOn: $checksForUpdates)
            } footer: {
                Text("Asks GitHub when QueueSync starts, then once a day. Nothing about you is sent.")
            }
            #endif

            // Bring back questions and tips you turned off.
            // Captions under the section, like the switches above.
            Section {
                Button("Show Menu Bar Tip Again") { showCloseNotice = true }
                    .disabled(showCloseNotice)
                Button("Ask Again About Ignored Drives") { devices.clearIgnoredDrives() }
            } header: {
                Text("Messages")
            } footer: {
                Text("Brings back the tip shown when you close the window, and the question asked when a drive you chose to ignore connects.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize()
    }

    /// Registers or unregisters the login item.
    private func setOpensAtLogin(_ enabled: Bool) {
        loginItemMessage = LoginItem.set(enabled)
        opensAtLogin = LoginItem.isOn
    }
}
