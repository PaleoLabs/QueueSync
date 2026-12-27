//
//  Q2SyncImport.swift
//  QueueSync › App
//
//  PURPOSE
//  Asks once for permission to read Q2 Sync's settings and reads a card's
//  choices from them (`Q2SyncChoices`). The folder is inside Q2 Sync's own
//  container, which the sandbox can't read until the user allows it in an
//  Open panel, as with Apple Books (`BooksAccess`). Nothing is remembered:
//  the choices are read once.
//
//  HOW IT FITS
//  Called by the setup sheet's **Import My Selections from Q2 Sync…**
//  button.
//

import AppKit
import Foundation

/// The one-time read of Q2 Sync's choices.
@MainActor
enum Q2SyncImport {

    /// How it went.
    enum Outcome {
        case choices(DeviceSyncSettings)
        /// Q2 Sync doesn't know this card: which of its cards to take them from.
        case several([Q2SyncChoices.SavedCard])
        /// The Open panel was cancelled.
        case cancelled
        /// One sentence saying why there are no choices to use.
        case problem(String)
    }

    /// Asks for Q2 Sync's folder in an Open panel and reads the card's choices.
    ///
    /// - Parameter cardUUID: The volume UUID of the card being set up.
    static func ask(cardUUID: String) -> Outcome {
        let expected = Q2SyncChoices.folder
        let panel = NSOpenPanel()
        panel.message = "To import your selections, allow QueueSync to read Q2 Sync's settings folder. It's already selected: click Allow Access. QueueSync only reads it."
        panel.prompt = "Allow Access"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.directoryURL = expected
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }

        let picked = PathGuard.realPath(url.path) ?? url.standardizedFileURL.path
        let wanted = PathGuard.realPath(expected.path) ?? expected.standardizedFileURL.path
        guard picked == wanted else {
            return .problem("That isn't Q2 Sync's settings folder. Try again and choose the “Q2 Sync” folder it opens at.")
        }
        do {
            switch try Q2SyncChoices.find(cardUUID: cardUUID, in: url) {
            case .choices(let choices): return .choices(choices)
            case .several(let cards): return .several(cards)
            case .none: return .problem("Q2 Sync has no selections saved for this card.")
            }
        } catch {
            return .problem("Q2 Sync's selections couldn't be read. (\(error.localizedDescription))")
        }
    }
}
