//
//  SyncScriptsModel.swift
//  QueueSync › App
//
//  PURPOSE
//  The scripts in QueueSync's scripts folder and when each one runs (#174),
//  for Settings › Scripts and for `SyncCoordinator`, which runs them.
//
//  THE FOLDER
//  `~/Library/Application Scripts/<bundle id>/`, the one place a sandboxed
//  app may run scripts from. QueueSync can read it but not change it, so
//  adding and deleting scripts is done in Finder, and when each runs is
//  kept in UserDefaults.
//

import AppKit
import Observation

/// The user's scripts and their Run settings.
@MainActor
@Observable
final class SyncScriptsModel {

    private static let choicesKey = "syncScripts"

    /// Every script in the folder, in the order they run.
    private(set) var scripts: [SyncScript] = []

    /// When each runs.
    private var choices: ScriptChoices {
        didSet { UserDefaults.standard.set(choices.saved, forKey: Self.choicesKey) }
    }

    init() {
        choices = ScriptChoices(saved: UserDefaults.standard.dictionary(forKey: Self.choicesKey) as? [String: String] ?? [:])
    }

    private var folder: URL? {
        try? FileManager.default.url(for: .applicationScriptsDirectory, in: .userDomainMask,
                                     appropriateFor: nil, create: true)
    }

    /// Reads the folder again, and forgets scripts deleted from it. Nothing
    /// is forgotten if the folder can't be read.
    func reload() {
        guard let folder, let found = try? SyncScript.scripts(in: folder) else {
            scripts = []
            return
        }
        scripts = found
        var kept = choices
        kept.keepOnly(found)
        if kept != choices { choices = kept }
    }

    /// The scripts that run at this point of a sync, in order.
    func scripts(running timing: ScriptTiming) -> [SyncScript] {
        scripts.filter { choices[$0] == timing }
    }

    func timing(of script: SyncScript) -> ScriptTiming { choices[script] }

    func setTiming(_ timing: ScriptTiming, of script: SyncScript) { choices[script] = timing }

    /// Shows the folder in Finder.
    func openFolder() {
        guard let folder else { return }
        NSWorkspace.shared.open(folder)
    }
}
