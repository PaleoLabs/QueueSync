//
//  OpenAtLoginPrompt.swift
//  QueueSync › Views
//
//  PURPOSE
//  Opening QueueSync at login: the one place it's offered besides the app's
//  Settings window. `LoginItem` wraps Apple's `SMAppService` for both:
//  `.mainApp`, or a launch agent while Start in the menu bar only is on
//  (#102). `OpenAtLoginPrompt` is a single line under a player's Auto-Sync
//  picker, shown only while auto-sync is on and QueueSync doesn't open at
//  login. That's the moment it matters: auto-sync only works while the app
//  is running. Once you turn it on there, Start in the menu bar only
//  (`MenuBarOnlyToggle`) shows in its place. Onboarding and Sync Complete
//  never ask.
//
//  HOW IT FITS
//  `DeviceGeneralView` (DeviceView.swift) shows the prompt; the toggle in
//  `AppSettingsView` stays the real control and uses `LoginItem` too.
//

import ServiceManagement
import SwiftUI

/// Opens QueueSync at login, through macOS's Login Items.
///
/// Two login items, and only one is registered at a time
/// (`LoginLaunch.registration`): `SMAppService.mainApp` opens QueueSync as
/// usual; with Start in the menu bar only on (#102), a launch agent opens
/// it so it knows it's a login launch (see LoginLaunch.swift).
enum LoginItem {

    /// The launch agent, in Contents/Library/LaunchAgents (copied there by
    /// Scripts/copy-login-agent.sh).
    private static var agent: SMAppService { .agent(plistName: "com.emediadesigns.QueueSync.LoginItem.plist") }

    /// The service for a registration.
    private static func service(_ registration: LoginLaunch.Registration) -> SMAppService {
        switch registration {
        case .mainApp: .mainApp
        case .agent: agent
        }
    }

    /// Both login items.
    private static let registrations: [LoginLaunch.Registration] = [.mainApp, .agent]

    /// Both services, for checking whichever is registered.
    private static var services: [SMAppService] { registrations.map(service) }

    /// `true` if QueueSync opens at login.
    static var isOn: Bool { services.contains { $0.status == .enabled } }

    /// Settings › Start in the menu bar only. On by default.
    static var startsInMenuBarOnly: Bool {
        UserDefaults.standard.register(defaults: [LoginLaunch.menuBarOnlyKey: true])
        return UserDefaults.standard.bool(forKey: LoginLaunch.menuBarOnlyKey)
    }

    /// Turns opening at login on or off.
    ///
    /// - Parameter enabled: The new setting.
    /// - Returns: A note for the user if macOS wants approval or refused,
    ///   else `nil`.
    /// - Side effects: Registers the login item for Start in the menu bar
    ///   only and removes the other, or removes both.
    @discardableResult
    static func set(_ enabled: Bool) -> String? {
        let wantedRegistration = LoginLaunch.registration(menuBarOnly: startsInMenuBarOnly)
        let wanted = service(wantedRegistration)
        do {
            for registration in registrations where registration != wantedRegistration || !enabled {
                let other = service(registration)
                if other.status == .enabled || other.status == .requiresApproval { try other.unregister() }
            }
            if enabled, wanted.status != .enabled { try wanted.register() }
            return enabled && wanted.status == .requiresApproval
                ? "Approve QueueSync in System Settings › General › Login Items." : nil
        } catch {
            return "Couldn't change this: \(error.localizedDescription)"
        }
    }

    /// Changes Start in the menu bar only, and moves the login item to
    /// match while QueueSync opens at login.
    ///
    /// - Parameter on: The new setting.
    /// - Returns: A note for the user, as `set(_:)`.
    @discardableResult
    static func setStartsInMenuBarOnly(_ on: Bool) -> String? {
        UserDefaults.standard.set(on, forKey: LoginLaunch.menuBarOnlyKey)
        let registered = services.contains { $0.status == .enabled || $0.status == .requiresApproval }
        return registered ? set(true) : nil
    }
}

/// Settings › Start in the menu bar only, with its caption. Shown under
/// Open at Login in Settings, and in `OpenAtLoginPrompt` once you've
/// turned Open at Login on there.
struct MenuBarOnlyToggle: View {

    /// Whether QueueSync opens at login: the toggle is off-limits until it does.
    let opensAtLogin: Bool

    /// A note if macOS wants approval or refused.
    @Binding var message: String?

    @State private var isOn = LoginItem.startsInMenuBarOnly

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Start in the menu bar only", isOn: Binding(
                get: { isOn },
                set: { newValue in
                    isOn = newValue
                    message = LoginItem.setStartsInMenuBarOnly(newValue)
                }))
            Text("QueueSync waits in the menu bar and syncs your player when you plug it in. Click its menu bar icon to open the window.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .disabled(!opensAtLogin)
    }
}

/// "QueueSync needs to be running to notice your player. [Open at Login]",
/// shown while it doesn't open at login.
struct OpenAtLoginPrompt: View {

    /// Read from macOS when shown, and after the button.
    @State private var isOn = LoginItem.isOn

    /// A note if macOS wants approval or refused.
    @State private var message: String?

    /// Open at Login was just turned on here: Start in the menu bar only
    /// shows in the prompt's place until you leave the page.
    @State private var turnedOnHere = false

    var body: some View {
        Group {
            if turnedOnHere, isOn, message == nil {
                MenuBarOnlyToggle(opensAtLogin: true, message: $message)
            } else if let message {
                VStack(alignment: .leading, spacing: 6) {
                    Label(message, systemImage: "info.circle")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open Login Items Settings") { SMAppService.openSystemSettingsLoginItems() }
                }
            } else if !isOn {
                HStack {
                    Label("QueueSync needs to be running to notice your player.", systemImage: "power")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Open at Login") {
                        message = LoginItem.set(true)
                        isOn = LoginItem.isOn
                        turnedOnHere = true
                    }
                }
            }
        }
        .font(.callout)
        .onAppear { isOn = LoginItem.isOn }
    }
}
