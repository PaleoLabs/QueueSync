//
//  AppLaunch.swift
//  QueueSync › App
//
//  PURPOSE
//  How this copy of QueueSync was started (#102), worked out once at
//  launch: the launch agent's trampoline, a login launch that starts in the
//  menu bar only, or an ordinary launch. The rules are in
//  `LoginLaunch` (Core); this applies them.
//
//  HOW IT FITS
//  `QueueSyncApp.init` calls `runTrampolineIfNeeded()` before creating
//  anything. The main window's scene reads `startsInMenuBar` to skip
//  opening at launch, and `AppDelegate` to hide the Dock icon.
//
//  THE TRAMPOLINE (explained)
//  The launch agent starts QueueSync through launchd, so that copy belongs
//  to launchd's job: unregistering the agent would quit it. Instead it
//  opens QueueSync again through Launch Services, as Finder would, with
//  `--opened-at-login`, then quits. If QueueSync is already running (the
//  agent runs as soon as it's registered), it only quits.
//

import AppKit

/// This launch's role, and what it means for the window.
@MainActor
enum AppLaunch {

    /// From the launch arguments.
    static let role = LoginLaunch.role(arguments: CommandLine.arguments)

    /// `true` for a login launch that starts with no window or Dock icon.
    static let startsInMenuBar = LoginLaunch.startsInMenuBar(
        role: role,
        menuBarOnly: LoginItem.startsInMenuBarOnly,
        noticeAcknowledged: UserDefaults.standard.bool(forKey: FirstLaunchNoticeView.acknowledgedKey))

    /// For the launch agent's copy: opens QueueSync for the login launch
    /// unless it's already running, then quits. Does nothing for any other
    /// launch.
    ///
    /// - Side effects: Never returns for the trampoline.
    static func runTrampolineIfNeeded() {
        guard role == .trampoline else { return }
        let me = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .filter { $0.processIdentifier != me }
        if others.isEmpty {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.arguments = [LoginLaunch.openedAtLoginArgument]
            configuration.activates = false
            configuration.addsToRecentItems = false
            // Launch Services would otherwise count this copy as the
            // running QueueSync and only activate it.
            configuration.createsNewApplicationInstance = true
            // The completion handler runs on another queue, so waiting here
            // doesn't block it.
            let opened = DispatchSemaphore(value: 0)
            NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
                opened.signal()
            }
            _ = opened.wait(timeout: .now() + 30)
        }
        exit(0)
    }
}
