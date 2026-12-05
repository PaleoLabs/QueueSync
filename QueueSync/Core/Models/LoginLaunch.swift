//
//  LoginLaunch.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Start in the menu bar only (#102): the rules for telling a launch at
//  login from one you started yourself, and for whether that launch shows
//  the window. No time-based guess: the login launch says what it is with
//  a launch argument.
//
//  HOW IT FITS
//  With the setting on, `LoginItem` (OpenAtLoginPrompt.swift) registers a
//  launch agent (`Config/com.emediadesigns.QueueSync.LoginItem.plist`)
//  instead of `SMAppService.mainApp`. At login launchd starts QueueSync
//  with `launchdArgument`. That copy is only a trampoline
//  (`QueueSyncApp.init`): it reopens QueueSync through Launch Services
//  with `openedAtLoginArgument`, then quits. The reopened copy starts in
//  the menu bar. The trampoline keeps the real copy out of launchd's job,
//  so unregistering the agent (turning the setting off) never quits the
//  running app, and the app starts the way any app does.
//
//  Registering the agent starts it at once (it runs at load). The
//  trampoline finds QueueSync already running then, and just quits.
//

import Foundation

/// How QueueSync was started, and whether it shows its window.
public enum LoginLaunch {

    /// Passed by the launch agent at login.
    public static let launchdArgument = "--login-item"

    /// Passed by the trampoline to the copy it opens.
    public static let openedAtLoginArgument = "--opened-at-login"

    /// The UserDefaults key for Settings › Start in the menu bar only.
    /// On by default.
    public static let menuBarOnlyKey = "startInMenuBarOnly"

    /// What this copy of QueueSync is for.
    public enum Role: Equatable, Sendable {
        /// Started by the launch agent: reopen QueueSync and quit.
        case trampoline
        /// Opened by the trampoline, at login.
        case openedAtLogin
        /// Opened any other way: Finder, Dock, Spotlight, Xcode, or
        /// `SMAppService.mainApp` at login.
        case ordinary
    }

    /// The role, from the launch arguments.
    ///
    /// - Parameter arguments: `CommandLine.arguments`.
    public static func role(arguments: [String]) -> Role {
        if arguments.contains(launchdArgument) { return .trampoline }
        if arguments.contains(openedAtLoginArgument) { return .openedAtLogin }
        return .ordinary
    }

    /// Whether this launch starts in the menu bar, with no window or Dock
    /// icon.
    ///
    /// - Parameters:
    ///   - role: From `role(arguments:)`.
    ///   - menuBarOnly: Settings › Start in the menu bar only.
    ///   - noticeAcknowledged: The first-launch notice was accepted. Until
    ///     then the window always shows.
    /// - Returns: `true` only for a login launch with the setting on, after
    ///   the first launch.
    public static func startsInMenuBar(role: Role, menuBarOnly: Bool, noticeAcknowledged: Bool) -> Bool {
        role == .openedAtLogin && menuBarOnly && noticeAcknowledged
    }

    /// Which login item to register.
    public enum Registration: Equatable, Sendable {
        /// `SMAppService.mainApp`: macOS opens QueueSync as usual.
        case mainApp
        /// The launch agent, which opens it with `launchdArgument`.
        case agent
    }

    /// The login item for the setting. Only one is ever registered.
    ///
    /// - Parameter menuBarOnly: Settings › Start in the menu bar only.
    public static func registration(menuBarOnly: Bool) -> Registration {
        menuBarOnly ? .agent : .mainApp
    }
}
