//
//  CustomPlayerTransferSheets.swift
//  QueueSync › Views
//
//  PURPOSE
//  The two sheets behind Settings › Custom Players' Import… and Export…
//  buttons (#18):
//  - Export: which players go in the file, an optional note on what was
//    tested (for a contribution), a link to how to submit, then a save
//    panel.
//  - Import: every player in the chosen file with what will happen to it
//    (added, already here, can't be imported and why), Replace or Keep
//    Both for one that clashes with a saved player, then Import.
//
//  HOW IT FITS
//  `AppSettingsView` presents them. The file format and every rule live in
//  `CustomPlayerTransfer.swift` (Core, tested); these only show and ask.
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The catalog repo's page on submitting a player (docs/PLAYERS.md §16.7).
private let submitPlayerURL = URL(string: "https://github.com/PaleoLabs/queuesync-players/blob/main/CONTRIBUTING.md")!

// MARK: - Export

/// Exports custom players to a file.
struct CustomPlayerExportSheet: View {

    /// The players to export.
    let players: [PlayerDefinition]

    @Environment(\.dismiss) private var dismiss

    /// The owner's note: firmware, what they tested, what worked.
    @State private var notes = ""

    /// A problem saving the file, if any.
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(players.count == 1 ? "Export “\(players[0].identity.fullName)”"
                 : "Export \(players.count) Players")
                .font(.headline)
            Text("Save \(players.count == 1 ? "this player" : "these players") to a file: to keep as a backup, to bring to another Mac, or to send in so QueueSync can support \(players.count == 1 ? "it" : "them") for everyone.")
                .fixedSize(horizontal: false, vertical: true)

            if players.count > 1 {
                Text(ListFormatter.localizedString(byJoining: players.map(\.identity.fullName)))
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Notes (optional)").font(.callout)
                TextEditor(text: $notes)
                    .font(.body)
                    .frame(height: 90)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(.separator))
                Text("For sending it in: the player's firmware version, what you tried (music, playlists, covers, audiobooks) and what worked.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Link("How to send in a player", destination: submitPlayerURL)
                .font(.callout)

            if let message {
                Text(message).font(.callout).foregroundStyle(.orange)
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Export…") { export() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    /// Asks where to save, then writes the file.
    private func export() {
        let file = CustomPlayerFile(players: players, notes: notes,
                                    appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = CustomPlayerFile.suggestedFileName(for: players)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try file.data().write(to: url, options: .atomic)
            dismiss()
        } catch {
            message = "Couldn't save the file: \(error.localizedDescription)"
        }
    }
}

// MARK: - Import

/// Shows what importing a file would do, and imports.
struct CustomPlayerImportSheet: View {

    /// What the file holds and what would happen to each player.
    let plan: CustomPlayerImport
    /// The file's name, for the title.
    let fileName: String
    /// Saves the chosen players.
    let devices: DeviceMonitor

    @Environment(\.dismiss) private var dismiss

    /// Replace or Keep Both, by item, for players that clash.
    @State private var choices: [Int: CustomPlayerImport.ClashChoice] = [:]

    /// A problem saving, if any.
    @State private var message: String?

    /// The players Import would save now.
    private var toSave: [PlayerDefinition] {
        plan.playersToSave(choices: choices,
                           allNames: devices.catalog.players.map(\.identity.fullName))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Import Players from “\(fileName)”").font(.headline)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(plan.items) { item in
                        row(item)
                        if item.id != plan.items.last?.id { Divider() }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }
            .frame(maxHeight: 280)
            .fixedSize(horizontal: false, vertical: true)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 6))

            if let notes = plan.notes {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notes in the file").font(.callout)
                    Text(notes).font(.callout).foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let message {
                Text(message).font(.callout).foregroundStyle(.orange)
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(toSave.count > 1 ? "Import \(toSave.count) Players" : "Import") { importPlayers() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(toSave.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
        .onAppear {
            // Clashes start on Keep Both: nothing saved is lost unless the
            // user picks Replace.
            for item in plan.items {
                if case .clash = item.outcome { choices[item.id] = .keepBoth }
            }
        }
    }

    /// One player: its name and what happens to it.
    @ViewBuilder
    private func row(_ item: CustomPlayerImport.Item) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(item.player.identity.fullName, systemImage: item.player.identity.symbolName)
            switch item.outcome {
            case .new:
                status("Will be added.", color: .secondary)
            case .alreadySaved:
                status("Already in your players, exactly like this.", color: .secondary)
            case .refused(let reasons):
                status("Can't be imported: \(reasons.joined(separator: " "))", color: .orange)
            case .clash(let saved, let canReplace):
                status("You already have this player\(saved.identity.fullName == item.player.identity.fullName ? "" : " as “\(saved.identity.fullName)”"), set up differently.",
                       color: .secondary)
                Picker("", selection: Binding(get: { choices[item.id] ?? .keepBoth },
                                              set: { choices[item.id] = $0 })) {
                    Text("Keep Both").tag(CustomPlayerImport.ClashChoice.keepBoth)
                    Text("Replace").tag(CustomPlayerImport.ClashChoice.replace)
                        .selectionDisabled(!canReplace)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                if !canReplace {
                    status("Replace isn't offered because a card uses this player: \(item.replaceRefusals.joined(separator: " "))",
                           color: .secondary)
                }
            }
        }
    }

    private func status(_ text: String, color: Color) -> some View {
        Text(text).font(.callout).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func importPlayers() {
        do {
            try devices.importCustomPlayers(toSave)
            dismiss()
        } catch {
            message = "Couldn't import: \(error.localizedDescription)"
        }
    }
}
