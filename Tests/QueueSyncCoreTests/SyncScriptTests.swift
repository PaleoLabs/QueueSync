//
//  SyncScriptTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  The user's own scripts (#174): which files count, when they run, what
//  they're told, what their errors say, and which syncs are followed by
//  After scripts. Running one needs the app's scripts folder, so that part
//  isn't tested here.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Sync scripts")
struct SyncScriptTests {

    private func script(_ name: String, executable: Bool = true) -> SyncScript {
        SyncScript(url: URL(filePath: "/scripts/\(name)"), isExecutable: executable)
    }

    // MARK: The folder

    @Test("Lists scripts in name order, and nothing else")
    func listing() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: UUID().uuidString)
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: folder) }
        func add(_ name: String, mode: Int = 0o644) throws {
            let path = folder.appending(path: name).path
            #expect(files.createFile(atPath: path, contents: Data()))
            try files.setAttributes([.posixPermissions: mode], ofItemAtPath: path)
        }
        try add("10 Last.sh", mode: 0o755)
        try add("2 Counts.applescript")
        try add("Compiled.scpt")
        try add("Not executable.sh")
        try add("no extension", mode: 0o755)
        try add("Read Me.txt")
        try add(".hidden.sh", mode: 0o755)
        try files.createDirectory(at: folder.appending(path: "Folder.sh"), withIntermediateDirectories: true)

        let found = try SyncScript.scripts(in: folder)
        #expect(found.map(\.fileName) == ["2 Counts.applescript", "10 Last.sh", "Compiled.scpt", "no extension", "Not executable.sh"])
        #expect(found.filter { !$0.canRun }.map(\.fileName) == ["Not executable.sh"])
        #expect(found.first?.name == "2 Counts")
    }

    @Test("A folder that can't be read is an error, not an empty list")
    func unreadable() {
        #expect(throws: (any Error).self) { try SyncScript.scripts(in: URL(filePath: "/no such folder")) }
    }

    @Test("A script that isn't executable isn't run, and says why")
    func notExecutable() async {
        let outcome = await ScriptRun(script: script("a.sh", executable: false), arguments: []).run(timeLimit: nil)
        #expect(outcome == .failed(SyncScript.notExecutableHelp))
    }

    // MARK: When they run

    @Test("Off until chosen, and saved")
    func choices() {
        var choices = ScriptChoices()
        #expect(choices[script("a.sh")] == .off)
        choices[script("a.sh")] = .before
        choices[script("b.sh")] = .after
        #expect(ScriptChoices(saved: choices.saved) == choices)
        choices[script("a.sh")] = .off
        #expect(choices.saved == ["b.sh": "after"])
    }

    @Test("Saved settings it doesn't know are Off")
    func unknownChoice() {
        #expect(ScriptChoices(saved: ["a.sh": "sometimes", "b.sh": "off"]) == ScriptChoices())
    }

    @Test("A deleted script's choice is forgotten")
    func deleted() {
        var choices = ScriptChoices(saved: ["a.sh": "before", "b.sh": "after"])
        choices.keepOnly([script("b.sh")])
        #expect(choices[script("a.sh")] == .off)
        #expect(choices[script("b.sh")] == .after)
    }

    @Test("Told when it's running, the player, and every drive's location")
    func arguments() {
        #expect(ScriptArguments.make(timing: .before, automatic: false, playerName: "My iPod", locations: ["/Volumes/IPOD"])
                == ["before", "manual", "My iPod", "/Volumes/IPOD"])
        #expect(ScriptArguments.make(timing: .after, automatic: true, playerName: "Clip+", locations: ["/Volumes/A", "/Volumes/B"])
                == ["after", "automatic", "Clip+", "/Volumes/A", "/Volumes/B"])
    }

    // MARK: What they say

    private func error(_ reason: String, domain: String = NSPOSIXErrorDomain, code: Int = 2) -> NSError {
        NSError(domain: domain, code: code, userInfo: [NSLocalizedFailureReasonErrorKey: reason])
    }

    @Test("A shell script's own words, or its status")
    func shellErrors() {
        let failed = error("Script task exited with status 3")
        #expect(ScriptErrorText.message(for: failed, standardError: "No player\n") == "No player")
        #expect(ScriptErrorText.message(for: failed, standardError: " \n") == "It stopped with error 3.")
    }

    @Test("An AppleScript's words, without its path and error number", arguments: [
        ("/Users/me/Counts.applescript:19:40: execution error: a problem, in words (500)\n", "a problem, in words"),
        ("/Users/me/Counts.scpt: execution error: Music got an error: File permission error. (-54)", "Music got an error: File permission error."),
        ("/Users/me/Ask.applescript:9:20: execution error: User canceled. (-128)", "It was cancelled."),
        ("Something else", "Something else"),
    ])
    func appleScriptErrors(reason: String, message: String) {
        #expect(ScriptErrorText.message(for: error(reason)) == message)
    }

    @Test("A file macOS can't open as a script")
    func badFormat() {
        let error = error("Wrong format", domain: NSCocoaErrorDomain, code: NSFileReadCorruptFileError)
        #expect(ScriptErrorText.message(for: error) == "macOS couldn't open it as a script.")
    }

    @Test("A very long message is cut")
    func longMessage() {
        let long = String(repeating: "x", count: 5000)
        #expect(ScriptErrorText.message(for: error("status"), standardError: long).count == 301)
    }

    @Test("Skipped and timed out say the script may still be running")
    func outcomes() {
        #expect(ScriptOutcome.finished.problem(scriptName: "A") == nil)
        #expect(ScriptOutcome.failed("No.").problem(scriptName: "A") == "“A” had a problem: No.")
        for outcome in [ScriptOutcome.skipped, .timedOut] {
            #expect(outcome.mayStillBeRunning)
            #expect(outcome.problem(scriptName: "A")?.contains("may still be running") == true)
        }
        #expect(!ScriptOutcome.finished.mayStillBeRunning && !ScriptOutcome.failed("").mayStillBeRunning)
    }

    // MARK: After scripts

    private func results(_ reports: [SyncReport?]) -> DriveSyncResults {
        DriveSyncResults(drives: reports.map {
            DriveSyncResult(volumeUUID: "A", driveName: nil, report: $0, cardOnlyCount: 0)
        })
    }

    @Test("A sync that ran to the end, or had nothing to do, counts; a stopped one doesn't")
    func ranToEnd() {
        var songFailed = SyncReport()
        songFailed.errors = ["a.mp3: couldn't be copied"]
        var cancelled = SyncReport()
        cancelled.wasCancelled = true
        var stopped = SyncReport()
        stopped.abortReason = "Disconnected"

        #expect(results([nil]).ranToEnd)
        #expect(results([SyncReport(), nil]).ranToEnd)
        #expect(results([songFailed]).ranToEnd)
        #expect(!results([SyncReport(), cancelled]).ranToEnd)
        #expect(!results([stopped]).ranToEnd)
        #expect(!results([]).ranToEnd)
    }
}
