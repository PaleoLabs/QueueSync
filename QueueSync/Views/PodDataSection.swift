//
//  PodDataSection.swift
//  QueueSync › Views
//
//  PURPOSE
//  `PodDataSection` + `RestorePodDataSheet`: back up Q2 Pod's data on
//  the card (ratings, EQ presets…) to the Mac, and put it back. Extension
//  code (the `podData` extension), so it may name its firmware; the rest
//  of the app takes its words from `PodDataText`.
//
//  HOW IT FITS
//  The section sits in `DeviceGeneralView`; `RootView` presents the
//  sheet. State lives in `PodDataModel`.
//

import AppKit
import SwiftUI

/// The words the rest of the app uses for the Pod data backup: menus, the
/// busy reason, the backup folder panel.
enum PodDataText {
    static let backUpMenuTitle = "Back Up Q2 Pod Data"
    static let restoreMenuTitle = "Restore Q2 Pod Data…"
    static let busyReason = "Q2 Pod data is being backed up or restored"
    static let folderPanelMessage = "Choose a folder for Q2 Pod data backups."
}

/// The "Q2 Pod Data" part of the General tab, for a card whose player
/// has the `podData` extension.
struct PodDataSection: View {

    let model: PodDataModel
    let connected: ConnectedDevice
    let isBlocked: Bool

    var body: some View {
        Section {
            if model.filesOnCard.isEmpty {
                Text("No Q2 Pod data on this card yet.").foregroundStyle(.secondary)
            } else {
                let items = PodDataBackup.items.filter { item in
                    model.filesOnCard.contains { PodDataBackup.belongs($0.path, to: item) }
                }
                Text("On this card: " + items.map(\.label).joined(separator: ", ") + ".")
                    .fixedSize(horizontal: false, vertical: true)
            }
            LabeledContent("Backup folder") {
                HStack {
                    Text(model.backupFolder.displayName)
                        .foregroundStyle(model.backupFolder.folder == nil ? .orange : .secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(model.backupFolder.folder?.path ?? "")
                    Button("Show in Finder") {
                        guard let folder = model.backupFolder.folder else { return }
                        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(folder)
                    }
                    .disabled(model.backupFolder.folder == nil)
                    Button("Change…") { model.chooseBackupFolder() }
                        .disabled(model.isBusy)
                    if model.backupFolder.isCustom {
                        Button("Use Default") { model.useDefaultBackupFolder() }
                            .disabled(model.isBusy)
                            .help("Back up to Downloads › QueueSync Backups")
                    }
                }
            }
            if let problem = model.backupFolder.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            if let latest = model.backupsOfThisCard.first {
                LabeledContent("Last backup", value: latest.created.formatted(date: .abbreviated, time: .shortened))
            }
            if let status = model.status {
                Text(status).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            // Buttons only, like the rest of the General tab (#241).
            HStack {
                Spacer()
                Button("Back Up Now") { model.backUp() }
                    .disabled(model.filesOnCard.isEmpty || model.isBusy || isBlocked || connected.accessURL == nil
                              || model.backupFolder.folder == nil)
                    .help("Copy this data to the backup folder")
                Button("Restore…") { model.chooseBackup() }
                    .disabled(model.isBusy || isBlocked || connected.accessURL == nil)
                    .help("Put items from a backup back on the card")
            }
        } header: {
            Text("Q2 Pod Data").id(GeneralTabSection.podData)
        } footer: {
            Text("Backs up Q2 Pod's ratings, scrobbles and settings to your Mac.")
                .help("Everything Q2 Pod keeps on the card: ratings, scrobbles, radio and EQ settings, App Store sources and Rockbox settings, in case the card is lost or reformatted. The folder is Downloads › QueueSync Backups unless you change it, the same folder for every Q2. The Q2's own settings are stored inside the Q2, where a Mac can't reach them.")
        }
        .onAppear { model.refresh() }
    }
}

/// Choose what to put back on the card from a backup.
struct RestorePodDataSheet: View {

    let model: PodDataModel
    let backup: PodDataBackupInfo
    let deviceName: String

    @State private var selected: Set<CardPath> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Restore Q2 Pod Data").font(.title2.bold())
            Text("From the backup of “\(backup.deviceName)” made \(backup.created.formatted(date: .abbreviated, time: .shortened)), to “\(deviceName)”. The items you check replace what's on the card now.")
                .fixedSize(horizontal: false, vertical: true)
            ForEach(backup.items) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Toggle(item.label, isOn: Binding(
                        get: { selected.contains(item.path) },
                        set: { if $0 { selected.insert(item.path) } else { selected.remove(item.path) } }))
                    if let warning = item.restoreWarning {
                        Text(warning).font(.caption).foregroundStyle(.orange).padding(.leading, 20)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Cancel") { model.restoring = nil }.keyboardShortcut(.cancelAction)
                Button("Restore") { model.restore(items: selected) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selected.isEmpty || model.isBusy)
            }
        }
        .padding(24)
        .frame(width: 460)
        .onAppear { selected = Set(backup.items.filter(\.restoreByDefault).map(\.path)) }
    }
}
