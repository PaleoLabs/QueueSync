//
//  SyncScript.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The scripts people add to run before or after a sync (#174): which
//  files in the scripts folder are scripts, when each one runs, what each
//  is told, and what its errors say. QueueSync only runs them; what they
//  do is up to whoever added them.
//
//  HOW IT FITS
//  `SyncScriptsModel` (App) reads the folder and saves the choices,
//  `ScriptRun` runs one script, and `SyncCoordinator` decides when.
//

import Foundation

/// When a script runs.
enum ScriptTiming: String, CaseIterable, Sendable {
    /// Before the sync reads the library.
    case before
    /// After the copy, before any automatic eject.
    case after
    /// Never: every script starts this way.
    case off

    /// Its name in Settings' Run menu.
    var title: String {
        switch self {
        case .before: "Before sync"
        case .after: "After sync"
        case .off: "Off"
        }
    }
}

/// One script in the scripts folder.
struct SyncScript: Identifiable, Hashable, Sendable {

    let url: URL

    /// `true` if the file is marked as executable, which macOS needs to run
    /// anything but an AppleScript.
    let isExecutable: Bool

    var id: String { fileName }
    var fileName: String { url.lastPathComponent }

    /// Its name in lists and messages: the file name without its extension.
    var name: String { url.deletingPathExtension().lastPathComponent }

    /// `true` for an AppleScript, which runs a different way from others.
    var isAppleScript: Bool { Self.appleScriptExtensions.contains(url.pathExtension.lowercased()) }

    /// `true` if macOS can run it.
    var canRun: Bool { isAppleScript || isExecutable }

    /// What to do about a script that can't run.
    static let notExecutableHelp = "It isn't marked as executable. In Terminal, type “chmod +x ” (with the space), drag the script in, and press Return."

    private static let appleScriptExtensions: Set<String> = ["applescript", "scpt", "scptd"]

    /// Listed even when not marked as executable, so Settings can say why
    /// they don't run.
    private static let shellExtensions: Set<String> = ["sh", "command", "zsh", "bash", "py", "rb", "pl"]

    init(url: URL, isExecutable: Bool) {
        self.url = url
        self.isExecutable = isExecutable
    }

    /// `nil` if the file isn't a script.
    private init?(file: URL) {
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.resolvingSymlinksInPath().path)
        let isFile = attributes?[.type] as? FileAttributeType == .typeRegular
        let isScriptBundle = file.pathExtension.lowercased() == "scptd"
        guard isFile || isScriptBundle else { return nil }
        // From the file's mode, since the sandbox gives its own answer to
        // "may QueueSync execute this?".
        let mode = (attributes?[.posixPermissions] as? NSNumber)?.intValue ?? 0
        self.init(url: file, isExecutable: isFile && mode & 0o111 != 0)
        guard canRun || Self.shellExtensions.contains(file.pathExtension.lowercased()) else { return nil }
    }

    /// The scripts in a folder, in name order. Hidden files, folders and
    /// files that aren't scripts (a read-me, say) are left out.
    ///
    /// - Throws: If the folder can't be read.
    static func scripts(in folder: URL) throws -> [SyncScript] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil,
                                                    options: .skipsHiddenFiles)
            .compactMap { SyncScript(file: $0) }
            .sorted { $0.fileName.localizedStandardCompare($1.fileName) == .orderedAscending }
    }
}

/// When each script runs, by file name. A script not in it is Off.
struct ScriptChoices: Equatable, Sendable {

    private var timings: [String: ScriptTiming] = [:]

    init() {}

    /// From `saved`. Anything unknown is Off.
    init(saved: [String: String]) {
        timings = saved.compactMapValues(ScriptTiming.init(rawValue:)).filter { $0.value != .off }
    }

    /// As kept in UserDefaults.
    var saved: [String: String] { timings.mapValues(\.rawValue) }

    subscript(_ script: SyncScript) -> ScriptTiming {
        get { timings[script.fileName] ?? .off }
        set { timings[script.fileName] = newValue == .off ? nil : newValue }
    }

    /// Forgets scripts no longer in the folder, so a new one that takes a
    /// deleted one's name starts Off.
    mutating func keepOnly(_ scripts: [SyncScript]) {
        let names = Set(scripts.map(\.fileName))
        timings = timings.filter { names.contains($0.key) }
    }
}

/// What a script is told, in order.
enum ScriptArguments {

    /// - Parameters:
    ///   - timing: `before` or `after`.
    ///   - automatic: The sync started by itself, so nobody may be there.
    ///   - playerName: The player's name as QueueSync shows it, whichever of
    ///     its drives are connected (#409).
    ///   - locations: Where its drives are mounted ("/Volumes/IPOD").
    static func make(timing: ScriptTiming, automatic: Bool, playerName: String, locations: [String]) -> [String] {
        [timing.rawValue, automatic ? "automatic" : "manual", playerName] + locations
    }
}

/// How waiting for a script ended.
enum ScriptOutcome: Equatable, Sendable {
    case finished
    /// It failed, with what it said.
    case failed(String)
    /// You clicked Skip: QueueSync stopped waiting. The script may still
    /// be running.
    case skipped
    /// An automatic sync stopped waiting. It may still be running.
    case timedOut

    /// How long an automatic sync waits for each script.
    static let automaticTimeLimit = Duration.seconds(120)

    /// `true` if the script may still be running.
    var mayStillBeRunning: Bool { self == .skipped || self == .timedOut }

    /// What to tell the user, or `nil` if the script went through.
    func problem(scriptName: String) -> String? {
        switch self {
        case .finished: nil
        case .failed(let message): "“\(scriptName)” had a problem: \(message)"
        case .skipped: "“\(scriptName)” was skipped, but may still be running."
        case .timedOut: "“\(scriptName)” took more than 2 minutes, so QueueSync stopped waiting. It may still be running."
        }
    }
}

/// Turns macOS's script errors into words.
enum ScriptErrorText {

    /// The longest message shown; the rest is cut.
    private static let maximumLength = 300

    /// - Parameters:
    ///   - error: What macOS reported.
    ///   - standardError: What a shell script wrote to standard error.
    static func message(for error: any Error, standardError: String = "") -> String {
        let error = error as NSError
        let written = standardError.trimmingCharacters(in: .whitespacesAndNewlines)
        if !written.isEmpty { return shortened(written) }
        if error.domain == NSCocoaErrorDomain, error.code == NSFileReadCorruptFileError {
            return "macOS couldn't open it as a script."
        }
        let reason = error.localizedFailureReason ?? error.localizedDescription
        if let status = reason.wholeMatch(of: /Script task exited with status (\d+)\.?/) {
            return "It stopped with error \(status.1)."
        }
        return shortened(appleScriptMessage(in: reason) ?? reason.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The words in an AppleScript error, without the script's path before
    /// them and the error number after:
    /// "/path/x.applescript:19:40: execution error: The words (500)".
    private static func appleScriptMessage(in reason: String) -> String? {
        guard let start = reason.firstRange(of: #/: (?:execution|script|syntax) error: /#) else { return nil }
        let rest = reason[start.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        // -128: Cancel was clicked in the script's own window.
        if rest.hasSuffix("(-128)") { return "It was cancelled." }
        return rest.replacing(/\s*\(-?\d+\)$/, with: "")
    }

    private static func shortened(_ text: String) -> String {
        text.count > maximumLength ? text.prefix(maximumLength) + "…" : text
    }
}
