//
//  LoginLaunchTests.swift
//  QueueSyncCoreTests
//
//  Start in the menu bar only (#102): telling a login launch from an
//  ordinary one by its launch argument, and when it skips the window.
//

import Testing
@testable import QueueSyncCore

@Suite("Login launch")
struct LoginLaunchTests {

    @Test("The launch agent's argument makes a trampoline")
    func trampoline() {
        #expect(LoginLaunch.role(arguments: ["/QueueSync", "--login-item"]) == .trampoline)
    }

    @Test("The trampoline's argument marks a login launch")
    func openedAtLogin() {
        #expect(LoginLaunch.role(arguments: ["/QueueSync", "--opened-at-login"]) == .openedAtLogin)
    }

    @Test("No argument is an ordinary launch")
    func ordinary() {
        #expect(LoginLaunch.role(arguments: ["/QueueSync"]) == .ordinary)
        #expect(LoginLaunch.role(arguments: ["/QueueSync", "-NSDocumentRevisionsDebugMode", "YES"]) == .ordinary)
    }

    @Test("Only a login launch with the setting on, after the first launch, starts in the menu bar")
    func startsInMenuBar() {
        #expect(LoginLaunch.startsInMenuBar(role: .openedAtLogin, menuBarOnly: true, noticeAcknowledged: true))
        #expect(!LoginLaunch.startsInMenuBar(role: .openedAtLogin, menuBarOnly: false, noticeAcknowledged: true))
        #expect(!LoginLaunch.startsInMenuBar(role: .openedAtLogin, menuBarOnly: true, noticeAcknowledged: false))
        #expect(!LoginLaunch.startsInMenuBar(role: .ordinary, menuBarOnly: true, noticeAcknowledged: true))
        #expect(!LoginLaunch.startsInMenuBar(role: .trampoline, menuBarOnly: true, noticeAcknowledged: true))
    }

    @Test("The setting picks the login item: one or the other, never both")
    func registration() {
        #expect(LoginLaunch.registration(menuBarOnly: true) == .agent)
        #expect(LoginLaunch.registration(menuBarOnly: false) == .mainApp)
    }
}
