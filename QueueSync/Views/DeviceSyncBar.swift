//
//  DeviceSyncBar.swift
//  QueueSync › Views
//
//  PURPOSE
//  The bar at the bottom of the player's page, below every tab, like Finder's
//  iPod page: the capacity bar, and the buttons that act on the sync.
//
//      no unapplied edits   →  Sync
//      edits not applied    →  Revert  Apply
//      a sync under way     →  Stop
//
//  Revert puts the saved choices back. Apply saves the edits, then starts
//  a sync, as Sync does. Stop cancels the sync; applied choices stay saved.
//
//  Sync and Apply each have a menu with the remembered choice (#247,
//  `SyncReviewSetting`): Review & Sync (the start; the button reads
//  "Sync…" / "Apply…", since Ready to Sync opens) or Sync Now ("Sync" /
//  "Apply"). Picking one only changes the choice; the click syncs.
//  The one-time tip "Apply and Sync" (`SyncButtonTip`) points at
//  either, straight after the tabs' "Choose what to sync".
//
//  HOW IT FITS
//  Shown by `DeviceView`. Edits live in `DeviceMonitor.unappliedChanges`;
//  syncs start through `AutoSyncController.startSync`, as from the menus.
//

import SwiftUI

/// Capacity bar plus Sync / Revert / Apply / Stop.
struct DeviceSyncBar: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor

    /// What the card holds and what the shown choices would put on it.
    let estimate: CapacityEstimate

    /// Runs syncs (from the environment, set up in `QueueSyncApp`).
    @Environment(SyncCoordinator.self) private var sync

    /// Starts syncs the same way the menu bar does.
    @Environment(AutoSyncController.self) private var autoSync

    var body: some View {
        // Buttons line up with the bar itself, like Finder.
        HStack(alignment: .capacityBarCenter, spacing: 12) {
            CapacityBarView(estimate: estimate, drive: PlayerWording.drive(connected.profile))
            buttons
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: - Buttons

    /// The Sync button menu's remembered choice (#247): Review & Sync (the
    /// start) or Sync Now. One for every player.
    @AppStorage(SyncReviewSetting.key) private var reviewsFirst = true

    private var player: String { connected.profile.playerShortName }

    @ViewBuilder
    private var buttons: some View {
        if isSyncing {
            Button("Stop") { sync.cancel() }
                .help("Stop the sync. Your choices stay saved.")
        } else if devices.hasUnappliedChanges {
            Button("Revert") { devices.revertUnappliedChanges() }
                .help("Undo your changes")
            syncMenuButton(title: "Apply", help: applyHelp) {
                devices.applyUnappliedChanges()
                if canSync { startSync() }
            }
            .disabled(sync.phase != .idle)
        } else {
            syncMenuButton(title: "Sync", systemImage: "arrow.triangle.2.circlepath", help: syncHelp) {
                startSync()
            }
            .disabled(!canSync)
        }
    }

    /// Sync or Apply, with a menu that picks whether Ready to Sync shows
    /// first. "…" while it does, since a sheet opens (#247).
    private func syncMenuButton(title: String, systemImage: String? = nil, help: String,
                                action: @escaping () -> Void) -> some View {
        let title = reviewsFirst ? "\(title)…" : title
        return Menu {
            Picker("When You Sync", selection: $reviewsFirst) {
                Text(SyncReviewSetting.reviewTitle).tag(true)
                Text(SyncReviewSetting.syncNowTitle).tag(false)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            // The space: macOS draws this button's icon touching its title.
            if let systemImage { Label(" \(title)", systemImage: systemImage) } else { Text(title) }
        } primaryAction: {
            action()
        }
        .menuStyle(.button)
        .buttonStyle(.borderedProminent)
        .fixedSize()
        .help(help)
        // macOS builds this menu once and keeps its checkmark from then on,
        // so after choosing Sync Now it still ticked Review & Sync. A new
        // id rebuilds it on each change (throwaway test app, macOS 27).
        .id(reviewsFirst)
        .background(TipAnchor(tip: SyncButtonTip(player: player), isOffered: offersSyncTip,
                              after: ChooseContentTip(player: player), edge: .maxY))
    }

    /// Whether "Apply and Sync" may show: the card can be synced and
    /// nothing is in the way. It still waits for the tabs' tip.
    private var offersSyncTip: Bool {
        !isSyncing && connected.accessURL != nil
            && connected.profile.writeProblem(with: connected.volume) == nil
            && devices.cardRecordState != .fromQ2Sync && !autoSync.isShowingSheet
    }

    private var syncHelp: String {
        if devices.hasNothingToSync { return "Choose something to sync first" }
        return reviewsFirst ? "See what the sync will do, then copy it to the \(player)"
            : "Copy the changes to the \(player) now. Ready to Sync still opens if something needs you."
    }

    private var applyHelp: String {
        guard canSync else { return "Save your changes" }
        return reviewsFirst ? "Save your changes, then review the plan before syncing."
            : "Save your changes, then sync them to the \(player)"
    }

    // MARK: - State

    /// `true` from Sync (or Apply) until the copy ends: planning, the
    /// review sheet, and copying. Not while the result is showing.
    private var isSyncing: Bool {
        switch sync.phase {
        case .runningScript, .planning, .preview, .running: true
        case .idle, .finished, .scriptProblems, .failed: false
        }
    }

    /// `true` if a sync could start now with the shown choices.
    private var canSync: Bool {
        sync.phase == .idle && connected.accessURL != nil && !devices.hasNothingToSync
    }

    /// Starts a sync of the saved choices, with or without Ready to Sync
    /// first, as the menu's choice says (#247).
    private func startSync() {
        Task { await autoSync.startSync(automatic: false, review: reviewsFirst) }
    }
}
