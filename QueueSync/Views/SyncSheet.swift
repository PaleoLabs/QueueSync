//
//  SyncSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The sheet that walks through a sync: "Preparing…", then the preview of
//  what will change (with removal choices and safety warnings), then
//  progress with Cancel, then the result with the "update the library on
//  your player" reminder.
//
//  HOW IT FITS
//  Presented by `RootView` whenever `SyncCoordinator.phase` isn't idle.
//  Each phase has its own small view below.
//

import AppKit
import SwiftUI

/// Switches between the sync phases.
struct SyncSheet: View {

    let sync: SyncCoordinator
    let devices: DeviceMonitor

    var body: some View {
        VStack(spacing: 0) {
            // A player with several drives syncs each in turn
            // (docs/PLAYERS.md §7.1): which one this is.
            if let caption = sync.driveCaption {
                Label(caption, systemImage: "externaldrive")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 16)
            }
            phaseView
        }
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    private var phaseView: some View {
        Group {
            switch sync.phase {
            case .idle:
                EmptyView()
            case .runningScript(let name, let timing):
                // The planning steps' size, so the sheet doesn't resize
                // when the script is done (#232). Not a numbered step.
                PlanningStepLayout(step: nil) {
                    ReadingProgressView(title: "Running “\(name)”…")
                } buttons: {
                    HStack {
                        if timing == .before {
                            Button("Cancel") { sync.close() }
                                .help("Stop the sync. The script carries on.")
                        }
                        Button("Skip") { sync.skipScript() }
                            .help("Stop waiting for this script. It carries on.")
                    }
                }
            case .planning(let message):
                PlanningStepLayout(step: sync.planningStep) {
                    planningStatus(message)
                } buttons: {
                    Button("Cancel") { sync.close() }
                }
            case .preview:
                if let preview = sync.preview {
                    SyncPreviewView(preview: preview, sync: sync, devices: devices)
                }
            case .running:
                SyncProgressView(sync: sync)
            case .finished:
                if let report = sync.report, let profile = sync.preview?.profile ?? sync.profile {
                    SyncResultView(report: report, profile: profile,
                                   sync: sync, devices: devices)
                }
            case .scriptProblems:
                VStack(alignment: .leading, spacing: 14) {
                    Text("Already Up to Date").font(.title2.bold())
                    ScriptProblems(problems: sync.scriptProblems)
                    HStack {
                        Spacer()
                        Button("Done") { sync.close() }.keyboardShortcut(.defaultAction)
                    }
                }
                .padding(24)
                .frame(width: 440)
            case .failed(let message):
                VStack(alignment: .leading, spacing: 14) {
                    Label("Sync Stopped", systemImage: "xmark.octagon.fill")
                        .font(.title2.bold())
                        .foregroundStyle(.red)
                    Text(message).fixedSize(horizontal: false, vertical: true)
                    ScriptProblems(problems: sync.scriptProblems)
                    HStack {
                        Spacer()
                        Button("OK") { sync.close() }.keyboardShortcut(.defaultAction)
                    }
                }
                .padding(24)
                .frame(width: 440)
            }
        }
    }

    /// The step's ring (Music library, Photos library, card check), or a
    /// spinner where the read has no count (#232).
    @ViewBuilder
    private func planningStatus(_ message: String) -> some View {
        switch sync.planningStep?.kind {
        case .music:
            if let progress = sync.libraryReadProgress {
                ReadingProgressView(title: message, count: progress.countLine, fraction: progress.fraction)
            } else {
                ReadingProgressView(title: message)
            }
        case .photos:
            // As the Photos browser and a player page's Photos tab show it.
            PhotoReadProgressView(progress: sync.photoReadProgress)
        case .cardCheck:
            if let progress = sync.cardCheckProgress {
                ReadingProgressView(title: progress.title, count: progress.countLine, fraction: progress.fraction)
            } else {
                ReadingProgressView(title: message)
            }
        case .audiobooks, .podcasts, nil:
            ReadingProgressView(title: message)
        }
    }
}

/// Every step before Ready to Sync, and the scripts, at one fixed size
/// so the sheet never grows or shrinks between them (#232): "Step 2 of 4",
/// the ring or spinner, the status on two lines, then the buttons, always
/// in the same place.
private struct PlanningStepLayout<Status: View, Buttons: View>: View {

    /// `nil` for a script or between drives: the line stays, blank.
    let step: PlanningStep?
    let status: Status
    let buttons: Buttons

    init(step: PlanningStep?, @ViewBuilder status: () -> Status, @ViewBuilder buttons: () -> Buttons) {
        self.step = step
        self.status = status()
        self.buttons = buttons()
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(step?.text ?? "Step 1 of 1")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .opacity(step == nil ? 0 : 1)
                .accessibilityHidden(step == nil)
            ZStack(alignment: .top) {
                // The tallest step, a first Photos read with its note,
                // hidden, so every step takes its height.
                ReadingProgressView(title: PhotoReadProgress.title,
                                    count: PhotoReadProgress(done: 88_888, total: 88_888).countLine,
                                    fraction: 0, note: PhotoReadProgress.onceNote)
                    .hidden()
                    .accessibilityHidden(true)
                    .frame(maxWidth: .infinity)
                // Full width, so a title that wraps ("Checking songs on the
                // built-in memory…") stays centred (measured in a test app).
                status
                    .frame(maxWidth: .infinity)
            }
            .frame(width: Self.width - 2 * Self.sidePadding)
            buttons
        }
        .padding(.horizontal, Self.sidePadding)
        .padding(.vertical, 24)
        .frame(width: Self.width)
    }

    /// The sheet's width at every step.
    private static var width: CGFloat { 280 }
    private static var sidePadding: CGFloat { 20 }
}

/// What went wrong with the sync's scripts (#174), if anything. Never
/// stops the sync.
private struct ScriptProblems: View {

    let problems: [String]

    var body: some View {
        ForEach(Array(problems.enumerated()), id: \.offset) { _, problem in
            Label(problem, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Preview

/// Shows what a sync would do and lets the user apply it.
struct SyncPreviewView: View {

    let preview: SyncPreview
    let sync: SyncCoordinator
    let devices: DeviceMonitor

    /// Shows the "remove more than 20%?" confirmation.
    @State private var confirmingLargeRemoval = false
    /// Measured heights of the header and counts, and of the footer, so
    /// the sheet can grow to keep the list a usable size.
    @State private var aboveListHeight: CGFloat = 0
    @State private var footerHeight: CGFloat = 0

    /// Shows the "permanently delete card-only files?" confirmation.
    @State private var confirmingDeletes = false

    /// Filters every list in the preview (title, artist, album or path).
    @State private var searchText = ""

    /// Whether the cursor is in the filter field.
    @FocusState private var isSearchFocused: Bool

    /// For Edit › Find.
    @Environment(AutoSyncController.self) private var autoSync

    /// Sections the user opened or closed, by section ID. Untouched
    /// sections are open (see `isExpanded`).
    @State private var expansion: [String: Bool] = [:]

    /// Counts and lists, closed by default; remembered between syncs.
    @AppStorage("syncPreviewShowsDetails") private var showsDetails = false

    /// Card-only albums the user opened, by `CardOnlyAlbum.id`.
    @State private var expandedAlbums: Set<String> = []

    private var plan: SyncPlan { preview.plan }

    /// The player's short name, for sentences.
    private var player: String { preview.profile.playerShortName }
    /// The drive synced to, in sentences ("card") and titles ("Card").
    private var drive: String { PlayerWording.drive(preview.profile) }
    private var driveTitle: String { PlayerWording.driveTitle(preview.profile) }
    private var assessment: SafetyAssessment { preview.assessment(for: sync.options) }

    /// Removal percentage for the user's current choices.
    private var removalPercent: Int {
        Int((plan.removalFraction(cardOnlyActions: sync.options.cardOnlyActions,
                                  includeRemovals: sync.options.applyRemovals) * 100).rounded())
    }

    /// Card-only files set to "Delete from Card".
    private var cardOnlyDeletes: [CardOnlyItem] {
        plan.cardOnly.filter { sync.options.cardOnlyActions[$0.path] == .delete }
    }

    private var cardOnlyDeleteCount: Int { cardOnlyDeletes.count }

    /// Everything you no longer sync that's still on the card, all kinds
    /// together (songs, audiobooks, podcast episodes, photos). One Remove choice
    /// covers them all.
    private var noLongerSyncedCount: Int {
        plan.removals.count + plan.audiobooks.booksToRemove + plan.podcasts.removals.count
            + plan.photos.removals.count
    }

    /// e.g. "47 songs, 2 audiobooks". Add new kinds of content here.
    private var noLongerSyncedList: String {
        var parts: [String] = []
        if !plan.removals.isEmpty { parts.append(pluralized(plan.removals.count, "song")) }
        if plan.audiobooks.booksToRemove > 0 { parts.append(pluralized(plan.audiobooks.booksToRemove, "audiobook")) }
        if !plan.podcasts.removals.isEmpty { parts.append(pluralized(plan.podcasts.removals.count, "podcast episode")) }
        if !plan.photos.removals.isEmpty { parts.append(pluralized(plan.photos.removals.count, "photo")) }
        return parts.joined(separator: ", ")
    }

    /// What Sync will take off the card with the current choices: items
    /// you no longer sync (if Remove is ticked) and card-only files set
    /// to Delete. Shown on the Sync button.
    private var removeCountOnSync: Int {
        (sync.options.applyRemovals ? noLongerSyncedCount : 0) + cardOnlyDeleteCount
    }

    /// `true` if the user chose any action other than Leave for card-only files.
    private var hasCardOnlyWork: Bool {
        plan.cardOnly.contains { (sync.options.cardOnlyActions[$0.path] ?? .leave) != .leave }
    }

    /// Nothing to copy, rename, remove or decide.
    private var isUpToDate: Bool { plan.isEmpty && !hasCardOnlyWork }

    /// Up to date with no lists worth showing (nothing skipped, nothing
    /// only on the card), so the list area shows a centred message.
    /// "Only changed playlists" is on and playlists from an earlier sync
    /// are still in the import folder: ask whether they were imported,
    /// since QueueSync can't tell. Unticked, they stay.
    private var asksAboutPlaylistImport: Bool {
        plan.playlistPlan.onlyChangedForImport && !plan.playlistPlan.reimportAll
            && plan.playlistPlan.waitingForImport > 0
    }

    private var hasNothingToList: Bool {
        plan.isEmpty && plan.cardOnly.isEmpty && plan.skipped.isEmpty && plan.unplayable.isEmpty
            && plan.audiobooks.skipped.isEmpty && plan.audiobooks.unplayable.isEmpty && plan.audiobooks.note == nil
            && plan.podcasts.skipped.isEmpty && plan.podcasts.unplayable.isEmpty && plan.podcasts.note == nil
            && plan.photos.note == nil && plan.photos.overLimit.isEmpty && plan.photos.tooManyAlbums == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(20)
                // With a list, the counts are its first rows and scroll
                // with it; without one they sit here.
                if showsDetails && hasNothingToList {
                    Divider()
                    counts
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { aboveListHeight = $0 }
            if showsDetails && !hasNothingToList {
                Divider()
                details
            }
            Divider()
            footer
                .padding(16)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footerHeight = $0 }
        }
        .frame(width: 660, height: showsDetails && !hasNothingToList ? detailsHeight : nil)
        // Grows downward otherwise; keep it centred like when it opened.
        .keepsSheetCentered()
        .readsSheetSpace { sheetSpace = $0 }
        // Edit › Find (⌘F) opens Details if needed and puts the cursor in
        // the filter.
        .onAppear { if !hasNothingToList { autoSync.navigation.filterAppeared(.syncPreview) } }
        .onDisappear { autoSync.navigation.filterDisappeared(.syncPreview) }
        .onChange(of: autoSync.navigation.findRequests) {
            guard !hasNothingToList else { return }
            withAnimation(.snappy) { showsDetails = true }
            Task {
                // A field that was just added can't take the cursor yet.
                try? await Task.sleep(for: .milliseconds(100))
                isSearchFocused = true
            }
        }
        .confirmationDialog("Permanently delete \(pluralized(cardOnlyDeleteCount, "file")) from the \(drive)?",
                            isPresented: $confirmingDeletes) {
            Button("Delete \(pluralized(cardOnlyDeleteCount, "File")) and Sync", role: .destructive) {
                continueApplying(deletesConfirmed: true)
            }
        } message: {
            Text(CardOnlyGroup.deleteWarning(for: cardOnlyDeletes))
        }
        .confirmationDialog(largeRemovalTitle, isPresented: $confirmingLargeRemoval) {
            Button("Remove and Sync", role: .destructive) {
                sync.options.largeRemovalConfirmed = true
                sync.apply(devices: devices)
            }
        } message: {
            Text("This is more than you usually change. Check the list above. You can turn off removing songs and sync just the additions instead.")
        }
    }

    private var largeRemovalTitle: String {
        "Remove \(removalPercent)% of the songs on “\(preview.deviceName)”?"
    }

    /// Runs the confirmations in order (deletes, then large removals),
    /// then applies.
    private func continueApplying(deletesConfirmed: Bool = false) {
        if cardOnlyDeleteCount > 0 && !deletesConfirmed {
            confirmingDeletes = true
        } else if assessment.needsLargeRemovalConfirmation && !sync.options.largeRemovalConfirmed {
            confirmingLargeRemoval = true
        } else {
            sync.apply(devices: devices)
        }
    }

    // MARK: Header

    /// Title, the counts strip and storage line, the warnings (red blockers,
    /// then orange notes, one short line each), one group with what needs a
    /// choice, and the Details disclosure. It looks the same with Details
    /// open or closed. Another firmware's leftovers aren't mentioned here:
    /// the player's tab says so (#46).
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isUpToDate ? "Already Up to Date" : "Ready to Sync")
                .font(.title2.bold())

            if isUpToDate {
                Text(plan.summary(applyRemovals: false, on: drive))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    let items = PreviewSummary.items(for: plan, on: drive)
                    if !items.isEmpty { CountsStrip(items: items) }
                    let storage = PreviewSummary.storageLine(for: plan, projectedFreeBytes: assessment.projectedFreeBytes,
                                                             on: drive)
                    Label(storage.text, systemImage: "sdcard")
                        .foregroundStyle(storage.doesNotFit ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if preview.isFirstSync && !isUpToDate {
                Label("First sync with this \(drive): from now on, QueueSync keeps track of what it puts there. "
                      + "Files already there that match your library are recorded, not copied again; others are left alone unless you choose otherwise.",
                      systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            warnings

            choices

            // The list's filter sits at the right of the Details row
            // (only while Details is open) rather than on a row of its own,
            // so the list gets that height.
            HStack {
                Button {
                    withAnimation(.snappy) { showsDetails.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.right")
                            .font(.caption.bold())
                            .rotationEffect(.degrees(showsDetails ? 90 : 0))
                        Text("Details")
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(showsDetails ? "Hide the counts and lists" : "Show every change, song by song")
                Spacer()
                if showsDetails && !hasNothingToList {
                    searchField
                }
            }
        }
    }

    /// What can't wait for Details, always listed above the choices: red
    /// blockers, then a line per before-sync script that went wrong, then
    /// anything also chosen for another of the player's drives
    /// (docs/PLAYERS.md §7.1: a warning, never a block; the names are a
    /// section of the list).
    @ViewBuilder
    private var warnings: some View {
        let lines = assessment.blockers.map { ($0, "xmark.octagon.fill", Color.red) }
            + sync.scriptProblems.map { ("\($0) The sync continues anyway.", "exclamationmark.triangle.fill", Color.orange) }
            + preview.duplicates.map { ($0.text(player: player), "exclamationmark.triangle", Color.orange) }
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Label(line.0, systemImage: line.1)
                        .foregroundStyle(line.2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// What a duplicate warning is about, e.g. "Albums: 25, Live.
    /// Playlists: Mix." At most 8 names a kind, then "and 3 more".
    static func duplicateNames(_ duplicate: SiblingDuplicates) -> String {
        func line(_ title: String, _ names: [String]) -> String? {
            guard !names.isEmpty else { return nil }
            var shown = names.prefix(8).joined(separator: ", ")
            if names.count > 8 { shown += " and \(names.count - 8) more" }
            return "\(title): \(shown)."
        }
        return [line("Albums", duplicate.albums), line("Playlists", duplicate.playlists),
                line("Audiobooks", duplicate.audiobooks)]
            .compactMap { $0 }.joined(separator: " ")
    }

    /// Card-only groups that have files, in their usual order.
    private var cardOnlyGroups: [CardOnlyGroup] {
        CardOnlyGroup.allCases.filter { group in plan.cardOnly.contains { CardOnlyGroup($0) == group } }
    }

    /// What needs a choice, as one calm group: the clean-up row (what you
    /// no longer sync and extra files on the card, one menu, the full
    /// choices behind Review…), then playlists waiting in the import
    /// folder (only with "only changed playlists" on). Shown only when
    /// there's something to decide.
    @ViewBuilder
    private var choices: some View {
        let hasCleanup = noLongerSyncedCount > 0 || !plan.cardOnly.isEmpty
        if hasCleanup || asksAboutPlaylistImport {
            VStack(alignment: .leading, spacing: 0) {
                if hasCleanup { cleanupRow }
                if hasCleanup && asksAboutPlaylistImport { Divider().padding(.leading, 38) }
                if asksAboutPlaylistImport { playlistImportRow }
            }
            .background(.fill.quinary, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator.opacity(0.6)))
        }
    }

    /// The clean-up row's three states for the menu.
    private enum CleanupSetting: Hashable { case leaveAll, deleteAll, custom }

    /// Leave All when nothing is removed, Delete All when everything is,
    /// Custom for anything else set behind Review….
    private var cleanupSetting: CleanupSetting {
        let groupChoices = cardOnlyGroups.map { sync.options.cardOnlyChoices.choice(for: $0) }
        let removing = noLongerSyncedCount > 0 && sync.options.applyRemovals
        let keeping = noLongerSyncedCount > 0 && !sync.options.applyRemovals
        if !removing && groupChoices.allSatisfy({ $0 == .all(.leave) }) { return .leaveAll }
        if !keeping && groupChoices.allSatisfy({ $0 == .all(.delete) }) { return .deleteAll }
        return .custom
    }

    /// Sets every clean-up choice at once.
    private func applyCleanup(_ action: CardOnlyAction) {
        sync.options.applyRemovals = action == .delete
        var choices = sync.options.cardOnlyChoices
        for group in cardOnlyGroups { choices.setChoice(.all(action), for: group, items: plan.cardOnly) }
        sync.options.setCardOnlyChoices(choices, items: plan.cardOnly)
    }

    /// e.g. "212 songs no longer synced, 53 extra files".
    private var cleanupList: String {
        var parts: [String] = []
        if noLongerSyncedCount > 0 { parts.append("\(noLongerSyncedList) no longer synced") }
        if !plan.cardOnly.isEmpty { parts.append(pluralized(plan.cardOnly.count, "extra file")) }
        return parts.joined(separator: ", ")
    }

    /// What the current choices take off the card, e.g. "Delete from the
    /// card: 212 songs no longer synced, 3 extra files. Items no longer
    /// synced stay in your library. Move to your Mac: 6 extra files." `nil`
    /// when nothing is removed.
    ///
    /// What you no longer sync stays in your library, and the line says so
    /// (#237). Extra files may not be in it, so with those deleted too the
    /// sentence names only what you no longer sync: it never suggests that
    /// something deleted has a copy in your library when it may not.
    private var cleanupRemovalText: String? {
        let removingUnsynced = noLongerSyncedCount > 0 && sync.options.applyRemovals
        var deleting: [String] = []
        if removingUnsynced { deleting.append("\(noLongerSyncedList) no longer synced") }
        if cardOnlyDeleteCount > 0 { deleting.append(pluralized(cardOnlyDeleteCount, "extra file")) }
        let moving = plan.cardOnly.filter { sync.options.cardOnlyActions[$0.path] == .moveToMac }.count
        var sentences: [String] = []
        if !deleting.isEmpty { sentences.append("Delete from the \(drive): \(deleting.joined(separator: ", ")).") }
        if removingUnsynced {
            if cardOnlyDeleteCount > 0 {
                sentences.append("Items no longer synced stay in your library.")
            } else {
                sentences.append(noLongerSyncedCount == 1 ? "It stays in your library." : "They stay in your library.")
            }
        }
        if moving > 0 { sentences.append("Move to your Mac: \(pluralized(moving, "extra file")).") }
        return sentences.isEmpty ? nil : sentences.joined(separator: " ")
    }

    /// Shows the clean-up choices.
    @State private var showsCleanup = false

    /// One sentence about what's on the card that you don't sync, red once
    /// any of it will be deleted, with Leave All / Delete All, and Review…
    /// when the card has extra files (#237). Without them, Review… would
    /// only repeat the menu: what you no longer sync has one choice.
    private var cleanupRow: some View {
        let removal = cleanupRemovalText
        return HStack {
            Image(systemName: "sdcard").foregroundStyle(.secondary).frame(width: 18)
            Text(removal ?? "Clean up the \(drive): \(cleanupList).")
                .foregroundStyle(cleanupRemovalDeletes ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Picker("Clean up", selection: Binding(
                get: { cleanupSetting },
                set: { setting in
                    switch setting {
                    case .leaveAll: applyCleanup(.leave)
                    case .deleteAll: applyCleanup(.delete)
                    case .custom: showsCleanup = true
                    }
                })) {
                Text("Leave All").tag(CleanupSetting.leaveAll)
                Text("Delete All").tag(CleanupSetting.deleteAll)
                if cleanupSetting == .custom { Text("Custom").tag(CleanupSetting.custom) }
            }
            .labelsHidden()
            .fixedSize()
            .help(plan.cardOnly.isEmpty
                  ? "Leave everything on the \(drive), or delete it all."
                  : "Leave everything on the \(drive), or delete it all. Review… chooses each kind.")
            if !plan.cardOnly.isEmpty {
                Button("Review…") { showsCleanup = true }
                    .popover(isPresented: $showsCleanup, arrowEdge: .bottom) { cleanupPopover }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    /// `true` once any clean-up choice deletes something (not only moves).
    private var cleanupRemovalDeletes: Bool {
        (noLongerSyncedCount > 0 && sync.options.applyRemovals) || cardOnlyDeleteCount > 0
    }

    /// Behind Review…: the Remove Them checkbox for what you no longer sync
    /// (#65, #63), then one pop-up per kind of extra file, in the app's own
    /// sentences.
    private var cleanupPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Clean up the \(drive)").font(.headline)
            if noLongerSyncedCount > 0 {
                let removing = sync.options.applyRemovals
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(noLongerSyncedCount == 1
                             ? "\(noLongerSyncedList) you no longer sync is still on the \(drive)."
                             : "\(noLongerSyncedList) you no longer sync are still on the \(drive).")
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Toggle(noLongerSyncedCount == 1 ? "Remove It" : "Remove Them",
                               isOn: Binding(get: { sync.options.applyRemovals },
                                             set: { sync.options.applyRemovals = $0 }))
                            .toggleStyle(.checkbox)
                            .fixedSize()
                    }
                    Group {
                        Text(removing
                             ? (noLongerSyncedCount == 1
                                ? "Will be deleted from the \(drive). It stays in your library."
                                : "Will be deleted from the \(drive). They stay in your library.")
                             : "Will stay on the \(drive) unless you tick \(noLongerSyncedCount == 1 ? "Remove It" : "Remove Them").")
                            .foregroundStyle(removing ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                        if assessment.needsLargeRemovalConfirmation {
                            Label("That's \(removalPercent)% of the songs on this \(drive). You'll be asked to confirm.",
                                  systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            if noLongerSyncedCount > 0 && !cardOnlyGroups.isEmpty { Divider() }
            ForEach(cardOnlyGroups) { group in
                HStack {
                    Text(group.summary(count: plan.cardOnly.filter { CardOnlyGroup($0) == group }.count, on: drive))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    cardOnlyGroupPicker(group)
                }
            }
        }
        .padding(16)
        .frame(width: 540)
    }

    /// Playlists from an earlier sync still waiting to be imported.
    private var playlistImportRow: some View {
        let waiting = plan.playlistPlan.waitingForImport
        return HStack {
            Image(systemName: "music.note.list").foregroundStyle(.secondary).frame(width: 18)
            Text(waiting == 1
                 ? "1 playlist from an earlier sync is still in the \(player)'s import folder."
                 : "\(waiting.formatted()) playlists from an earlier sync are still in the \(player)'s import folder.")
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Toggle("I imported them on the \(player)", isOn: Binding(
                get: { sync.options.playlistsWereImported },
                set: { sync.options.playlistsWereImported = $0 }))
                .toggleStyle(.checkbox)
                .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    /// One cell in a counts row: a number, or a dash when the action can't
    /// happen for that kind of content (e.g. renaming an album cover).
    private enum CountCell {
        case count(Int)
        /// Removals the user left off with Remove Them: the sync removes
        /// nothing, so the cell shows 0 (#78). The number is in the tooltip
        /// and in the line under the counts.
        case notRemoving(Int)
        case notApplicable
    }

    /// The five columns of the counts, in order.
    private static let countColumns: [(title: String, symbol: String, color: Color)] = [
        ("Add", "plus.circle.fill", .green),
        ("Update", "arrow.triangle.2.circlepath", .blue),
        ("Rename", "pencil.circle.fill", .purple),
        ("Remove", "minus.circle.fill", .red),
        ("Can't Sync", "exclamationmark.circle.fill", .orange),
    ]

    /// Width of the kind's name at the start of each counts row; the
    /// header leaves the same space so its words sit over the icons.
    private static let countNameWidth: CGFloat = 92

    /// The counts (#64, #78): a header row with the action names (Add,
    /// Update, Rename, Remove, Can't Sync), then one full-width grey row
    /// per kind of content that has something to do, each cell an icon and
    /// a number under its header. The counts say only what this sync will
    /// do: a zero is dimmed; a dash means the action doesn't apply. The
    /// sheet grows by one row per kind, never by action.
    private var counts: some View {
        let removing = sync.options.applyRemovals
        let playlists = plan.playlistPlan
        let books = plan.audiobooks
        let podcasts = plan.podcasts
        let newPlaylists = playlists.writes.filter(\.isNew).count

        let songCells: [CountCell] = [
            .count(addCount), .count(plan.copies.count - addCount), .count(plan.moves.count),
            removing || plan.removals.isEmpty ? .count(plan.removals.count) : .notRemoving(plan.removals.count),
            .count(plan.skipped.count + plan.unplayable.count),
        ]
        let bookCells: [CountCell] = [
            .count(books.booksToAdd), .count(books.booksToUpdate), .notApplicable,
            removing || books.booksToRemove == 0 ? .count(books.booksToRemove) : .notRemoving(books.booksToRemove),
            .count(books.skipped.count + books.unplayable.count),
        ]
        let podcastCells: [CountCell] = [
            .count(podcasts.episodesToAdd), .count(podcasts.episodesToUpdate), .notApplicable,
            removing || podcasts.removals.isEmpty ? .count(podcasts.removals.count) : .notRemoving(podcasts.removals.count),
            .count(podcasts.skipped.count + podcasts.unplayable.count),
        ]
        let photos = plan.photos
        let photoCells: [CountCell] = [
            .count(photos.photosToAdd), .count(photos.photosToUpdate), .notApplicable,
            removing || photos.removals.isEmpty ? .count(photos.removals.count) : .notRemoving(photos.removals.count),
            .notApplicable,
        ]
        let playlistCells: [CountCell] = [
            .count(newPlaylists), .count(playlists.writes.count - newPlaylists), .notApplicable,
            .count(playlists.removals.count), .count(playlists.overLimit.count),
        ]
        let coverUpdates = plan.coverWrites.filter(\.isUpdate).count
        let coverCells: [CountCell] = [
            .count(plan.coverWrites.count - coverUpdates), .count(coverUpdates), .notApplicable,
            .count(plan.coverRemovals.count), .notApplicable,
        ]

        return VStack(alignment: .leading, spacing: 6) {
            if [songCells, bookCells, podcastCells, photoCells, playlistCells, coverCells].contains(where: hasWork) { countHeader }
            if hasWork(songCells) { countRow("Songs", songCells) }
            if hasWork(bookCells) { countRow("Audiobooks", bookCells) }
            if hasWork(podcastCells) { countRow("Podcasts", podcastCells) }
            if hasWork(photoCells) { countRow("Photos", photoCells) }
            if hasWork(playlistCells) { countRow("Playlists", playlistCells) }
            if hasWork(coverCells) { countRow("Covers", coverCells) }
            // Sizes and free space are in the summary at the top, so
            // they're not repeated here.
            if let line = notCopiedSummary {
                Text(line)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
        }
    }

    /// `true` if any cell has a number above zero.
    private func hasWork(_ cells: [CountCell]) -> Bool {
        cells.contains {
            switch $0 {
            case .count(let n): n > 0
            case .notRemoving, .notApplicable: false
            }
        }
    }

    /// The action names, once, above the counts rows (#78). Same layout as
    /// a row (name slot, spacing, padding), so each word starts over its
    /// column's icon. It sits closer to the first row than the rows sit to
    /// each other, so it reads as part of them. VoiceOver skips it: each
    /// row reads its actions by name.
    private var countHeader: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: Self.countNameWidth, height: 1)
            ForEach(Self.countColumns.indices, id: \.self) { index in
                Text(Self.countColumns[index].title)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.callout)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, -3)
        .accessibilityHidden(true)
    }

    /// One kind of content across the sheet: its name, then the five
    /// columns, each the same width in every row.
    private func countRow(_ title: String, _ cells: [CountCell]) -> some View {
        let columns = Self.countColumns
        return HStack(spacing: 8) {
            Text(title)
                .fontWeight(.semibold)
                .lineLimit(1)
                .frame(width: Self.countNameWidth, alignment: .leading)
            ForEach(columns.indices, id: \.self) { index in
                countCell(title, columns[index].title, cells[index], columns[index].symbol, columns[index].color)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.callout)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + ": " + columns.indices.map { spoken(columns[$0].title, cells[$0]) }
            .joined(separator: ", "))
    }

    /// Icon and number. Zero and dash are dimmed; the action's name is in
    /// the header.
    private func countCell(_ kind: String, _ title: String, _ cell: CountCell,
                           _ symbol: String, _ color: Color) -> some View {
        let value: String
        let dimmed: Bool
        switch cell {
        case .count(let n): (value, dimmed) = (n.formatted(), n == 0)
        case .notRemoving: (value, dimmed) = (0.formatted(), true)
        case .notApplicable: (value, dimmed) = ("–", true)
        }
        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .foregroundStyle(dimmed ? AnyShapeStyle(.tertiary) : AnyShapeStyle(color))
            Text(value)
                .monospacedDigit()
                .fontWeight(dimmed ? .regular : .semibold)
                .foregroundStyle(dimmed ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .help(helpText(kind, title, cell))
    }

    /// e.g. "Rename doesn't apply to audiobooks".
    private func helpText(_ kind: String, _ title: String, _ cell: CountCell) -> String {
        switch cell {
        case .count: ""
        case .notRemoving(let n):
            "\(n.formatted()) you no longer sync stay on the \(drive) because Remove Them is off"
        case .notApplicable: "\(title) doesn't apply to \(kind.lowercased())"
        }
    }

    /// What VoiceOver reads for one cell, e.g. "Add 34", "Rename doesn't apply".
    private func spoken(_ title: String, _ cell: CountCell) -> String {
        switch cell {
        case .count(let n): "\(title) \(n.formatted())"
        case .notRemoving(let n): "\(title) 0, \(n.formatted()) kept"
        case .notApplicable: "\(title) doesn't apply"
        }
    }

    /// e.g. "Already on the card: 1,203 songs, 4 audiobooks · 12 songs only
    /// on the card". `nil` when there's nothing to say.
    private var notCopiedSummary: String? {
        let books = plan.audiobooks
        var onCard: [String] = []
        let songs = plan.unchangedCount + plan.adoptions.count
        if songs > 0 { onCard.append(pluralized(songs, "song")) }
        let unchangedBooks = books.unchangedBooks + books.adoptions.count
        if unchangedBooks > 0 { onCard.append(pluralized(unchangedBooks, "audiobook")) }
        let unchangedEpisodes = plan.podcasts.unchangedEpisodes + plan.podcasts.alreadyOnCard
        if unchangedEpisodes > 0 { onCard.append(pluralized(unchangedEpisodes, "podcast episode")) }
        if plan.photos.unchangedPhotos > 0 { onCard.append(pluralized(plan.photos.unchangedPhotos, "photo")) }
        var parts: [String] = []
        if !onCard.isEmpty { parts.append("Already on the \(drive): " + onCard.joined(separator: ", ")) }
        // Not removed because Remove Them is off (#78): the counts show 0.
        if !sync.options.applyRemovals && noLongerSyncedCount > 0 {
            let list = noLongerSyncedList.replacingOccurrences(of: ", ", with: " and ")
            parts.append("\(list) you no longer sync will stay")
        }
        if !plan.cardOnly.isEmpty { parts.append("\(pluralized(plan.cardOnly.count, "song")) only on the \(drive)") }
        let imported = sync.options.playlistsWereImported ? plan.playlistPlan.leavingImport.count : 0
        if imported > 0 { parts.append("\(pluralized(imported, "playlist")) already imported") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The tallest the sheet may be: the window it hangs from, less its
    /// toolbar and a margin (`readsSheetSpace`). macOS doesn't stop a sheet
    /// at its window: it grows to the screen's height.
    @State private var sheetSpace: CGFloat?

    /// Sheet height with Details open: 725 pt, or taller when the warnings
    /// and choices above the list would leave it less than
    /// `minimumListHeight` (issue #62); never taller than its window
    /// allows, so at the smallest window the list gets what's left.
    private var detailsHeight: CGFloat {
        let tallest = sheetSpace ?? max(600, (NSScreen.main?.visibleFrame.height ?? 900) - 140)
        let needed = aboveListHeight + footerHeight + 2 + Self.minimumListHeight
        return min(tallest, max(725, needed))
    }

    /// The list always has room for several rows.
    private static let minimumListHeight: CGFloat = 220

    // MARK: Details

    private var addCount: Int { plan.copies.lazy.filter { $0.kind == .add }.count }

    /// A compact filter for the list (not the counts), at the right of the
    /// Details row.
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Filter list", text: $searchText)
                .textFieldStyle(.plain)
                .focused($isSearchFocused)
                .help("Filter the list by song, artist, album or path")
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear the filter")
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .frame(width: 200)
        .background(RoundedRectangle(cornerRadius: 6).fill(.background))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
    }

    private var trimmedSearch: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isSearching: Bool { !trimmedSearch.isEmpty }

    /// `true` when the filter is empty or any field contains it.
    private func matches(_ fields: String?...) -> Bool {
        let query = trimmedSearch
        guard !query.isEmpty else { return true }
        return fields.contains { $0?.localizedStandardContains(query) == true }
    }

    private func matches(_ track: Track, _ path: String) -> Bool {
        matches(track.title, track.artist, track.albumArtist, track.album, path)
    }

    /// The plan's lists, narrowed by the filter.
    private struct FilteredLists {
        var removals: [RemoveOperation]
        var cardOnly: [CardOnlyItem]
        var playlistWrites: [PlannedPlaylist]
        var playlistRemovals: [PlaylistRemoval]
        var skipped: [Track]
        var unplayable: [Unplayable<Track>]
        var adds: [CopyOperation]
        var updates: [CopyOperation]
        var moves: [MoveOperation]
        var adoptions: [AdoptOperation]
        var covers: [CoverWrite]
        var coverRemovals: [CardPath]

        var isEmpty: Bool {
            removals.isEmpty && cardOnly.isEmpty && playlistWrites.isEmpty && playlistRemovals.isEmpty
                && skipped.isEmpty && unplayable.isEmpty && adds.isEmpty && updates.isEmpty && moves.isEmpty && adoptions.isEmpty
                && covers.isEmpty && coverRemovals.isEmpty
        }
    }

    private func filteredLists() -> FilteredLists {
        let playlists = plan.playlistPlan
        return FilteredLists(
            removals: plan.removals.filter { matches($0.entry.title, $0.entry.artist, $0.entry.album, $0.entry.path) },
            cardOnly: plan.cardOnly.filter { matches($0.title, $0.artist, $0.album, $0.path) },
            playlistWrites: playlists.writes.filter { matches($0.playlist.name, $0.nameOnDevice, $0.path) },
            playlistRemovals: playlists.removals.filter { matches($0.path) },
            skipped: plan.skipped.filter { matches($0, "") },
            unplayable: plan.unplayable.filter { matches($0.item, "") },
            adds: plan.copies.filter { $0.kind == .add && matches($0.track, $0.destination) },
            updates: plan.copies.filter { $0.kind == .update && matches($0.track, $0.destination) },
            moves: plan.moves.filter { matches($0.track, $0.from) || matches($0.to) },
            adoptions: plan.adoptions.filter { matches($0.track, $0.path) },
            covers: plan.coverWrites.filter { matches($0.albumName, $0.path) },
            coverRemovals: plan.coverRemovals.filter { matches($0) })
    }

    /// Every planned change, grouped, in a scrollable list. Sections that
    /// need a choice come first, then the rest in the order of the counts
    /// (songs, not copied, playlists, covers). All start open.
    private var details: some View {
        let lists = filteredLists()
        // Plain names freed by what the user chose to delete (issue #61):
        // switching a file between Keep and Delete switches the " (2)" here.
        let reclaimed = plan.reclaimedNames(freed: plan.pathsFreed(by: sync.options))
        return List {
            // The counts scroll with the list, so the list keeps the room
            // at the smallest window, and it stays lazy for big syncs.
            Section { counts.listRowSeparator(.hidden) }
            // What's also chosen for another drive, named (the warning at
            // the top only counts it).
            ForEach(preview.duplicates, id: \.driveName) { duplicate in
                let names = Self.duplicateNames(duplicate)
                if !names.isEmpty {
                    Section { note(names) } header: { plainHeader("Also on \(duplicate.driveName)") }
                }
            }
            // Sections that need a choice first, then the order of the counts.
            removalSection(lists.removals)
            cardOnlySection(lists.cardOnly)
            collapsibleSection("add", "Add", lists.adds, color: .green) { copy in
                row(copy.track.title, detail: reclaimed[copy.track.id] ?? copy.destination,
                    symbol: "plus.circle", color: .green,
                    converted: copy.conversion.map { "Converted to \($0.displayName)" })
            }
            collapsibleSection("update", "Update", lists.updates, color: .blue) { copy in
                row(copy.track.title, detail: "\(reclaimed[copy.track.id] ?? copy.destination) — \(copy.reason ?? "")",
                    symbol: "arrow.triangle.2.circlepath", color: .blue,
                    converted: copy.conversion.map { "Converted to \($0.displayName)" })
            }
            collapsibleSection("rename", "Rename", lists.moves, color: .blue) { move in
                row(move.track.title, detail: "\(move.from) → \(reclaimed[move.track.id] ?? move.to)",
                    symbol: "pencil.circle", color: .purple)
            }
            collapsibleSection("skipped", "Can't Sync", lists.skipped, color: .gray) { track in
                row("\(track.displayArtist) — \(track.title)", detail: track.unavailableReason,
                    symbol: track.availability.symbolName, color: .orange)
            }
            collapsibleSection("unplayable", "Can't Play on the \(player)", lists.unplayable, color: .gray,
                               footer: "Not copied. Copies already on the \(drive) are under Remove.") { skipped in
                row("\(skipped.item.displayArtist) — \(skipped.item.title)", detail: skipped.why.reason,
                    symbol: CantPlay.symbolName, color: .orange)
            }
            collapsibleSection("adopt", "Already on \(driveTitle) — Newly Recorded", lists.adoptions, color: .gray,
                               footer: "The \(drive) already had these songs; QueueSync now keeps track of them. Nothing is copied."
                                   + (plan.unchangedCount > 0 ? " The other \(plan.unchangedCount.formatted()) were recorded before." : "")) { adoption in
                row(adoption.track.title, detail: adoption.path, symbol: "checkmark.circle", color: .secondary)
            }
            playlistSection(writes: lists.playlistWrites, removals: lists.playlistRemovals)
            collapsibleSection("covers", "Covers", lists.covers, color: .green, footer: "From Apple Music's artwork, the pictures in your audiobooks' files and the Podcasts app's show artwork.") { cover in
                row(cover.albumName, detail: cover.path, symbol: "photo", color: .indigo)
            }
            audiobookSections
            podcastSections
            photoSections
            collapsibleSection("coverRemovals", "Remove Covers", lists.coverRemovals.map(CoverRemovalRow.init), color: .red,
                               footer: "Album covers are turned off in Settings.") { removal in
                row((removal.path as NSString).deletingLastPathComponent, detail: removal.path,
                    symbol: "minus.circle", color: .red)
            }
            if isSearching && lists.isEmpty {
                ContentUnavailableView.search(text: trimmedSearch)
            }
        }
        .listStyle(.inset)
    }

    /// Audiobooks to copy, remove or that can't be synced, one row per book.
    @ViewBuilder
    private var audiobookSections: some View {
        let books = plan.audiobooks
        let copies = Dictionary(grouping: books.copies, by: \.bookID).values
            .compactMap(\.first).sorted { $0.bookTitle.localizedStandardCompare($1.bookTitle) == .orderedAscending }
        let removals = Dictionary(grouping: books.bookRemovals, by: \.bookID).values
            .compactMap(\.first).sorted { $0.bookTitle.localizedStandardCompare($1.bookTitle) == .orderedAscending }
        collapsibleSection("audiobookCopies", "Copy Audiobooks", copies, color: .green,
                           footer: books.note) { copy in
            row(copy.bookTitle, detail: copy.folder, symbol: "book.closed", color: .green)
        }
        collapsibleSection("audiobookRemovals", "Remove Audiobooks", removals, color: .red,
                           footer: "Removed only if you tick Remove Them. Only audiobooks QueueSync copied are removed.") { removal in
            row(removal.bookTitle, detail: (removal.path as NSString).deletingLastPathComponent,
                symbol: "minus.circle", color: .red)
        }
        collapsibleSection("audiobookSkipped", "Audiobooks That Can't Sync", books.skipped, color: .gray) { book in
            row(book.title, detail: book.availability.audiobookReason,
                symbol: book.availability.symbolName, color: .orange)
        }
        collapsibleSection("audiobookUnplayable", "Audiobooks the \(player) Can't Play", books.unplayable, color: .gray,
                           footer: "Not copied. Copies already on the \(drive) are under Remove Audiobooks.") { skipped in
            row(skipped.item.title, detail: skipped.why.reason, symbol: CantPlay.symbolName, color: .orange)
        }
        if copies.isEmpty, let text = books.note {
            Section { note(text) } header: { plainHeader("Audiobooks") }
        }
    }

    /// Podcast episodes to copy, remove or that can't be synced, one row
    /// per episode, e.g. "The Daily — The Election".
    @ViewBuilder
    private var podcastSections: some View {
        let podcasts = plan.podcasts
        collapsibleSection("podcastCopies", "Copy Podcast Episodes", podcasts.copies, color: .green,
                           footer: podcasts.note) { copy in
            row("\(copy.showTitle) — \(copy.title)", detail: copy.destination,
                symbol: copy.kind == .add ? "plus.circle" : "arrow.triangle.2.circlepath", color: .green)
        }
        collapsibleSection("podcastRemovals", "Remove Podcast Episodes", podcasts.removals, color: .red,
                           footer: "Removed only if you tick Remove Them. Only episodes QueueSync copied are removed.") { removal in
            row("\(removal.showTitle) — \(removal.title)", detail: removal.reason.explanation(player: player),
                symbol: "minus.circle", color: .red)
        }
        collapsibleSection("podcastSkipped", "Podcast Episodes That Can't Sync", podcasts.skipped, color: .gray) { episode in
            row("\(episode.showTitle) — \(episode.title)", detail: episode.unsyncableReason ?? "",
                symbol: episode.isProtected ? "lock" : "video", color: .orange)
        }
        collapsibleSection("podcastUnplayable", "Podcast Episodes the \(player) Can't Play", podcasts.unplayable, color: .gray,
                           footer: "Not copied. Copies already on the \(drive) are under Remove Podcast Episodes.") { skipped in
            row("\(skipped.item.showTitle) — \(skipped.item.title)", detail: skipped.why.reason,
                symbol: CantPlay.symbolName, color: .orange)
        }
        if podcasts.copies.isEmpty, let text = podcasts.note {
            Section { note(text) } header: { plainHeader("Podcasts") }
        }
    }

    /// Photos to copy or remove, one row per photo per folder, then the
    /// player's limits (photos per grid, albums) and any note.
    @ViewBuilder
    private var photoSections: some View {
        let photos = plan.photos
        collapsibleSection("photoCopies", "Copy Photos", photos.copies, color: .green) { copy in
            row((copy.destination as NSString).lastPathComponent, detail: copy.albumTitle ?? "All Photos",
                symbol: copy.kind == .add ? "plus.circle" : "arrow.triangle.2.circlepath", color: .green)
        }
        collapsibleSection("photoRemovals", "Remove Photos", photos.removals, color: .red,
                           footer: "Removed only if you tick Remove Them. Only photos QueueSync copied are removed.") { removal in
            row((removal.path as NSString).lastPathComponent, detail: removal.reason.explanation(player: player),
                symbol: "minus.circle", color: .red)
        }
        let limits = photoLimitLines(photos)
        if !limits.isEmpty || photos.note != nil {
            Section {
                ForEach(limits, id: \.self) { line in
                    Label(line, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                if let text = photos.note { note(text) }
            } header: { plainHeader("Photos") }
        }
    }

    /// e.g. "Holiday has 812 photos: the player shows the first 500."
    private func photoLimitLines(_ photos: PhotoPlan) -> [String] {
        let profile = preview.profile
        let player = profile.playerShortName
        var lines: [String] = []
        if let most = profile.photos?.maximumPerAlbum {
            lines = photos.overLimit.map { warning in
                let place = warning.albumTitle.map { "“\($0)”" } ?? "All Photos"
                return "\(place) has \(warning.count.formatted()) photos: the \(player) shows only the first \(most). All are copied."
            }
        }
        if let albums = photos.tooManyAlbums, let most = profile.photos?.maximumAlbums {
            lines.append("\(albums.formatted()) albums: the \(player) lists only the first \(most).")
        }
        return lines
    }

    /// The songs to remove.
    @ViewBuilder
    private func removalSection(_ removals: [RemoveOperation]) -> some View {
        if !plan.removals.isEmpty {
            let expanded = isExpanded("remove")
            Section {
                // The one Remove Them checkbox (and the large-removal
                // warning) is in the box at the top; it isn't repeated here.
                collapsibleRows(removals, expanded: expanded) { removal in
                    row(removal.entry.title,
                        detail: removal.isUnchecked ? "Unchecked in Music · \(removal.entry.path)" : removal.entry.path,
                        symbol: "minus.circle", color: .red)
                }
                note("Removed only if you tick Remove Them. Removed songs are deleted from the \(drive); they're still in your library, so tick them again to put them back. Songs not put there by QueueSync are never removed here.")
            } header: {
                sectionHeader("Remove", shown: removals.count, total: plan.removals.count, color: .red, expanded: expanded)
            }
        }
    }

    /// Music on the card that isn't in the Mac selection, in three groups
    /// (on card only, not put there by QueueSync, already in
    /// your library). Each group has one choice; only "Choose Individually"
    /// shows a pop-up on each album and song.
    @ViewBuilder
    private func cardOnlySection(_ items: [CardOnlyItem]) -> some View {
        if !plan.cardOnly.isEmpty {
            let expanded = isExpanded("cardOnly")
            Section {
                if expanded.wrappedValue {
                    Text(cardOnlyTally)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    ForEach(CardOnlyGroup.allCases) { group in
                        let all = plan.cardOnly.filter { CardOnlyGroup($0) == group }
                        let shown = items.filter { CardOnlyGroup($0) == group }
                        if !all.isEmpty {
                            cardOnlyGroup(group, all: all, shown: shown)
                        }
                    }
                    note("Songs on the \(drive) that aren't part of what you sync. Nothing changes unless you choose. Move to Mac copies a song to Downloads › QueueSync Recovered, then removes it from the \(drive).")
                        .help("Move to Mac never touches your Music library: add the song to Music yourself. It's deleted from the \(drive) only once the copy is checked.")
                } else {
                    collapsibleRows(items, expanded: expanded) { _ in EmptyView() }
                }
            } header: {
                sectionHeader("On \(driveTitle) Only", shown: items.count, total: plan.cardOnly.count, color: .gray,
                              expanded: expanded)
            }
        }
    }

    /// e.g. "64 leave · 8 copy to Mac · 0 to card trash · 3 delete".
    private var cardOnlyTally: AttributedString {
        let actions = sync.options.cardOnlyActions
        func count(_ action: CardOnlyAction) -> Int {
            action == .leave ? plan.cardOnly.count - actions.count : actions.values.filter { $0 == action }.count
        }
        var text = AttributedString("\(count(.leave).formatted()) leave · \(count(.moveToMac).formatted()) move to Mac · ")
        var deletes = AttributedString("\(count(.delete).formatted()) delete")
        if count(.delete) > 0 { deletes.foregroundColor = .red }
        text.append(deletes)
        return text
    }

    /// One group: its title (left out when it's the only group, as the
    /// section says it already), a line about it, then its albums. Its
    /// choice is in the box at the top.
    @ViewBuilder
    private func cardOnlyGroup(_ group: CardOnlyGroup, all: [CardOnlyItem], shown: [CardOnlyItem]) -> some View {
        let individually = sync.options.cardOnlyChoices.choice(for: group) == .individually
        let single = cardOnlyGroups.count == 1
        let expanded = single ? .constant(true)
            : isExpanded("cardOnly.\(group.rawValue)")
        if !single {
            Button {
                withAnimation(.snappy) { expanded.wrappedValue.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .rotationEffect(.degrees(expanded.wrappedValue ? 90 : 0))
                    Text(isSearching ? "\(group.title(on: driveTitle)) (\(shown.count.formatted()) of \(all.count.formatted()))"
                                     : "\(group.title(on: driveTitle)) (\(all.count.formatted()))")
                        .bold()
                    Spacer()
                    Text(groupChoiceTitle(group))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isSearching)
        }
        if expanded.wrappedValue {
            Text(group.explanation(on: drive))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(CardOnlyAlbum.group(shown)) { album in
                cardOnlyAlbum(album, group: group, individually: individually)
            }
        }
    }

    /// e.g. "Leave All on Card" or "Choose Individually".
    private func groupChoiceTitle(_ group: CardOnlyGroup) -> String {
        switch sync.options.cardOnlyChoices.choice(for: group) {
        case .all(let action): return action.allTitle(on: driveTitle)
        case .individually: return "Choose Individually"
        }
    }

    /// A group's one choice. "Choose Individually" opens Details, where
    /// each album and song gets its own pop-up.
    private func cardOnlyGroupPicker(_ group: CardOnlyGroup) -> some View {
        let choice = sync.options.cardOnlyChoices.choice(for: group)
        return Picker(group.title(on: driveTitle), selection: Binding(
            get: { choice },
            set: { newChoice in
                var choices = sync.options.cardOnlyChoices
                choices.setChoice(newChoice, for: group, items: plan.cardOnly)
                sync.options.setCardOnlyChoices(choices, items: plan.cardOnly)
                if newChoice == .individually { withAnimation(.snappy) { showsDetails = true } }
            })) {
            ForEach(group.actions) { Text($0.allTitle(on: driveTitle)).tag(CardOnlyChoices.GroupChoice.all($0)) }
            Divider()
            Text("Choose Individually").tag(CardOnlyChoices.GroupChoice.individually)
        }
        .labelsHidden()
        .fixedSize()
        // VoiceOver says the choice it shows, as for an AppKit pop-up,
        // with the group as its description (#109).
        .accessibilityLabel(groupChoiceTitle(group))
        .accessibilityHint(group.title(on: driveTitle))
    }

    /// An album row (or a song row, for a lone song). Its songs show when
    /// it's opened, or while filtering.
    @ViewBuilder
    private func cardOnlyAlbum(_ album: CardOnlyAlbum, group: CardOnlyGroup, individually: Bool) -> some View {
        if album.items.count == 1, let item = album.items.first {
            cardOnlySong(item, title: item.displayName, group: group, individually: individually, indent: 16)
        } else {
            let open = isSearching || expandedAlbums.contains(album.id)
            HStack {
                Button {
                    withAnimation(.snappy) {
                        if expandedAlbums.contains(album.id) { expandedAlbums.remove(album.id) }
                        else { expandedAlbums.insert(album.id) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(open ? 90 : 0))
                        Text("\(album.displayName) · \(pluralized(album.items.count, "song"))")
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .foregroundStyle(individually ? .primary : .secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help((album.items[0].path as NSString).deletingLastPathComponent)
                Spacer()
                sizeText(album.size)
                if individually { albumPicker(album, group: group) }
            }
            .padding(.leading, 16)
            if open {
                ForEach(album.items) { item in
                    cardOnlySong(item, title: album.artist == nil ? item.displayName : (item.title ?? item.displayName),
                                 group: group, individually: individually, indent: 40)
                }
            }
        }
    }

    /// One song: title and size, plus its own pop-up when choosing
    /// individually. The path is in the tooltip and the right-click menu.
    private func cardOnlySong(_ item: CardOnlyItem, title: String, group: CardOnlyGroup,
                              individually: Bool, indent: CGFloat) -> some View {
        HStack {
            Text(title)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(individually ? .primary : .secondary)
            Spacer()
            sizeText(UInt64(item.size))
            if individually {
                Picker("Action", selection: Binding(
                    get: { sync.options.cardOnlyChoices.action(for: item) },
                    set: { action in
                        var choices = sync.options.cardOnlyChoices
                        choices.perFile[item.path] = action
                        sync.options.setCardOnlyChoices(choices, items: plan.cardOnly)
                    })) {
                    ForEach(group.actions) { Text($0.title(on: driveTitle)).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
        }
        .padding(.leading, indent)
        .help(item.path)
        .contextMenu {
            Button("Copy Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.path, forType: .string)
            }
        }
    }

    /// An album's pop-up: its songs' shared choice, or "Mixed".
    private func albumPicker(_ album: CardOnlyAlbum, group: CardOnlyGroup) -> some View {
        let choices = sync.options.cardOnlyChoices
        let actions = Set(album.items.map(choices.action(for:)))
        let current = actions.count == 1 ? actions.first : nil
        return Picker("Album action", selection: Binding<CardOnlyAction?>(
            get: { current },
            set: { action in
                guard let action else { return }
                var choices = sync.options.cardOnlyChoices
                for item in album.items { choices.perFile[item.path] = action }
                sync.options.setCardOnlyChoices(choices, items: plan.cardOnly)
            })) {
            if current == nil { Text("Mixed").tag(CardOnlyAction?.none) }
            ForEach(group.actions) { Text($0.title(on: driveTitle)).tag(CardOnlyAction?.some($0)) }
        }
        .labelsHidden()
        .fixedSize()
    }

    private func sizeText(_ size: UInt64) -> some View {
        Text(Int64(size).formatted(ByteCountFormatStyle(style: .file)))
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
    }

    // MARK: Collapsing

    /// Open/closed state for a section: open unless the user closed it
    /// (the lists are already behind Details, so long ones needn't start
    /// closed). While filtering, every section is open so matches show.
    private func isExpanded(_ id: String) -> Binding<Bool> {
        Binding(
            get: { isSearching || (expansion[id] ?? true) },
            set: { expansion[id] = $0 })
    }

    /// A section header that opens and closes its section, e.g. "Add (9,214)"
    /// or, while filtering, "Add (12 of 9,214)", on a band in `color`.
    private func sectionHeader(_ title: String, shown: Int, total: Int, color: Color,
                               expanded: Binding<Bool>) -> some View {
        let count = shown == total ? total.formatted() : "\(shown.formatted()) of \(total.formatted())"
        return Button {
            withAnimation(.snappy) { expanded.wrappedValue.toggle() }
        } label: {
            band(color) {
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .rotationEffect(.degrees(expanded.wrappedValue ? 90 : 0))
                titleWithCount(title, count)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSearching)
        .help(expanded.wrappedValue ? "Hide this list" : "Show this list")
    }

    /// A section header that doesn't open and close, e.g. "Photos" or
    /// "Playlists (12)", on a band in `color`.
    private func plainHeader(_ title: String, count: Int? = nil, color: Color = .gray) -> some View {
        band(color) {
            if let count { titleWithCount(title, count.formatted()) } else { Text(title) }
        }
    }

    /// "Remove Audiobooks (1)": the title dark, the count grey.
    private func titleWithCount(_ title: String, _ count: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
            Text("(\(count))").foregroundStyle(.secondary)
        }
    }

    /// A heading's dark title on a light band, full width, so each list
    /// stands out. Three colours only, by what happens: green for anything
    /// added or copied (playlists and covers too, new or changed), blue for
    /// updates and renames, red for removals; grey for everything else
    /// (can't sync or play, notes, choices). Row icons keep their own colours. Measured in a throwaway app: the band
    /// lines up with the rows and stays pinned while its section scrolls.
    private func band<Content: View>(_ color: Color, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 4, content: content)
            .font(.headline)
            .foregroundStyle(.primary)
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 5).fill(color.opacity(0.15)))
    }

    /// The item rows when open; a "Show all" link when closed.
    @ViewBuilder
    private func collapsibleRows<Item: Identifiable, Row: View>(_ items: [Item], expanded: Binding<Bool>,
                                                                 @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        if expanded.wrappedValue {
            ForEach(items) { row($0) }
        } else if !items.isEmpty {
            Button("Show all \(items.count.formatted())") {
                withAnimation(.snappy) { expanded.wrappedValue = true }
            }
            .buttonStyle(.link)
        }
    }

    /// A collapsible list section, shown only when it has items.
    @ViewBuilder
    private func collapsibleSection<Item: Identifiable, Row: View>(_ id: String, _ title: String, _ items: [Item],
                                                                    color: Color, footer: String? = nil,
                                                                    @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        if !items.isEmpty {
            let expanded = isExpanded(id)
            Section {
                collapsibleRows(items, expanded: expanded, row: row)
                if let footer, expanded.wrappedValue { note(footer) }
            } header: {
                sectionHeader(title, shown: items.count, total: items.count, color: color, expanded: expanded)
            }
        }
    }

    /// Playlist files to write and remove, with any limits or renames.
    @ViewBuilder
    private func playlistSection(writes: [PlannedPlaylist], removals: [PlaylistRemoval]) -> some View {
        let playlists = plan.playlistPlan
        if !playlists.writes.isEmpty || !playlists.overLimit.isEmpty {
            Section {
                ForEach(writes) { planned in
                    row(planned.playlist.name,
                        detail: planned.nameWasChanged ? "Saved as “\(planned.nameOnDevice)” (shortened or renamed for the \(player))"
                                                       : planned.path,
                        symbol: "music.note.list", color: .pink)
                }
                if !playlists.overLimit.isEmpty, let maximum = preview.profile.playlists?.maximumCount {
                    Label("The \(player) holds up to \(maximum) playlists. \(playlists.overLimit.count == 1 ? "This one" : "These \(playlists.overLimit.count)") won't be written: "
                          + playlists.overLimit.map(\.name).joined(separator: ", "),
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                let imports = preview.profile.importsPlaylists
                if playlists.otherPlaylistFiles > 0 {
                    Label("The playlist folder also has \(playlists.otherPlaylistFiles) playlist files QueueSync didn't write. "
                          + (imports ? "The \(player) imports those too, and they're left untouched." : "They're left untouched."),
                          systemImage: "info.circle")
                        .foregroundStyle(.secondary)
                }
                note((imports ? preview.profile.playlistImportStep + " " : "")
                     + "Songs that aren't on the \(drive) (for example, cloud-only songs) are left out of playlists.")
            } header: {
                plainHeader("Playlists", count: playlists.writes.count, color: .green)
            }
        }
        if !playlists.removals.isEmpty {
            Section {
                ForEach(removals) { removal in
                    row((removal.path as NSString).lastPathComponent,
                        detail: "No longer selected: its file is removed from the \(drive)",
                        symbol: "minus.circle", color: .red)
                }
                note("Playlists you no longer sync are removed either way. Their songs stay.")
                if preview.profile.importsPlaylists {
                    note("Removing a playlist's file doesn't remove a playlist you already imported; delete that on the \(player).")
                }
            } header: {
                plainHeader("Remove Playlists", count: playlists.removals.count, color: .red)
            }
        }
    }

    /// An explanation at the end of a section. A list row, not a section
    /// footer: macOS cuts footers off at one line.
    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// - Parameter converted: "Converted to AAC 256 kbps" under the path,
    ///   with the sidebar Music browser's ⟳ mark (#144); `nil` for none.
    private func row(_ title: String, detail: String, symbol: String, color: Color,
                     converted: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: symbol).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                if let converted {
                    Label(converted, systemImage: ConversionTarget.symbolName)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Spacer()
            if isUpToDate {
                // Nothing to apply: one button that closes, or goes on to
                // the player's next drive.
                if sync.hasNextDrive {
                    Button("Cancel") { sync.close() }
                        .keyboardShortcut(.cancelAction)
                }
                Button(sync.hasNextDrive ? "Next Drive" : "Done") { sync.finishUpToDateDrive() }
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Cancel") { sync.close() }
                    .keyboardShortcut(.cancelAction)
            }
            if !isUpToDate {
                Button(removeCountOnSync > 0 ? "Sync and Remove \(removeCountOnSync.formatted())" : "Sync") {
                    continueApplying()
                }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!assessment.canApply || (plan.isEmpty && !hasCardOnlyWork))
            }
        }
    }
}

/// The counts in miniature at the top of Ready to Sync, each icon in its
/// counts column's colour (#238): add green, update and convert blue,
/// rename purple, remove red, can't sync orange; already on the card and
/// to forget, which have no column, grey. Whole items wrap to the next
/// line; none is squeezed or cut.
private struct CountsStrip: View {
    let items: [PreviewSummary.Item]

    /// The counts rows' colours (`countColumns`), by kind of change.
    private static func color(_ role: PreviewSummary.Role) -> AnyShapeStyle {
        switch role {
        case .add: AnyShapeStyle(.green)
        case .update, .convert: AnyShapeStyle(.blue)
        case .rename: AnyShapeStyle(.purple)
        case .remove: AnyShapeStyle(.red)
        case .cantSync: AnyShapeStyle(.orange)
        case .record: AnyShapeStyle(.secondary)
        }
    }

    var body: some View {
        FlowLayout(spacing: 12, lineSpacing: 4) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 4) {
                    Image(systemName: item.symbol)
                        .foregroundStyle(Self.color(item.role))
                    Text(item.text)
                }
                .fixedSize()
            }
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}

/// Lays its views out left to right, starting a new line when the next one
/// doesn't fit.
private struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    private func lines(_ sizes: [CGSize], width: CGFloat) -> [[Int]] {
        var lines: [[Int]] = [[]]
        var x: CGFloat = 0
        for (index, size) in sizes.enumerated() {
            if x > 0 && x + size.width > width { lines.append([]); x = 0 }
            lines[lines.count - 1].append(index)
            x += size.width + spacing
        }
        return lines
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.width ?? .infinity
        let rows = lines(sizes, width: width)
        var height: CGFloat = 0
        var widest: CGFloat = 0
        for row in rows {
            let rowSizes = row.map { sizes[$0] }
            height += rowSizes.map(\.height).max() ?? 0
            let rowWidth: CGFloat = rowSizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(0, row.count - 1))
            widest = max(widest, rowWidth)
        }
        height += lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var y = bounds.minY
        for row in lines(sizes, width: bounds.width) {
            var x = bounds.minX
            let height = row.map { sizes[$0].height }.max() ?? 0
            for index in row {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += sizes[index].width + spacing
            }
            y += height + lineSpacing
        }
    }
}

/// A cover removal, made `Identifiable` for the preview list.
private struct CoverRemovalRow: Identifiable {
    let path: CardPath
    var id: CardPath { path }
}

// MARK: - Progress

/// Progress bar, current item and Cancel.
struct SyncProgressView: View {

    let sync: SyncCoordinator

    var body: some View {
        let progress = sync.progress
        VStack(alignment: .leading, spacing: 12) {
            // The album-cover step comes after the music and has its own
            // bar and estimate, so the bar doesn't sit full while it runs.
            Text(progress.isAddingCovers ? "Adding Covers…"
                 : progress.isRemovingCovers ? "Removing Covers…" : "Syncing…").font(.title2.bold())
            ProgressView(value: progress.fractionComplete)
            Text(sync.secondsRemaining.map(TimeRemainingEstimator.describe)
                 ?? (progress.totalBytes > 0 || progress.isAddingCovers || progress.isRemoving
                     || progress.isRemovingCovers
                     ? "Estimating time remaining…" : " "))
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(progress.currentItem.isEmpty ? "Starting…" : progress.currentItem)
                .lineLimit(1)
                .truncationMode(.middle)
            Text(detail(progress))
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            HStack {
                Text(sync.connection.worded(for: sync.profile).syncingWarning(playerName: PlayerWording.name(sync.profile)))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { sync.cancel() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(width: 460)
    }

    /// e.g. "1.2 GB of 8.4 GB · 120 of 431 items", "Removing 120 of 3,083
    /// · then 2.96 GB to copy" during the removal step, "Removing cover 12
    /// of 180" while covers are removed, or "Cover 120 of 950" during the
    /// album-cover step.
    private func detail(_ progress: SyncProgress) -> String {
        if progress.isRemoving {
            var text = "Removing \(min(progress.removalsDone + 1, progress.removalsTotal).formatted()) of \(progress.removalsTotal.formatted())"
            // The estimate above is for the removals only; say what follows.
            if progress.totalBytes > 0 {
                text += " · then \(Int64(progress.totalBytes).formatted(ByteCountFormatStyle(style: .file))) to copy"
            }
            return text
        }
        if progress.isRemovingCovers {
            return "Removing cover \(min(progress.coverRemovalsDone + 1, progress.coverRemovalsTotal).formatted()) of \(progress.coverRemovalsTotal.formatted())"
        }
        if progress.isAddingCovers {
            return "Cover \(min(progress.coversDone + 1, progress.coversTotal).formatted()) of \(progress.coversTotal.formatted())"
        }
        let style = ByteCountFormatStyle(style: .file)
        var parts: [String] = []
        if progress.totalBytes > 0 {
            let about = progress.totalBytesIsEstimate ? "about " : ""
            parts.append("\(Int64(progress.bytesCopied).formatted(style)) of \(about)\(Int64(progress.totalBytes).formatted(style))")
        }
        // Songs, books, episodes and photos, as the preview counts them
        // (#115); covers are named on their own below.
        if progress.itemsTotal > 0 {
            parts.append("\(progress.itemsDone.formatted()) of \(pluralized(progress.itemsTotal, "item"))")
        }
        // Covers come after the music; say so, as the estimate above is
        // for the music only until they start.
        if progress.coversTotal > 0 && progress.totalBytes > 0 {
            parts.append("then \(pluralized(progress.coversTotal, "cover"))")
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Result

/// The outcome and, after a successful sync, what to do next on the player.
struct SyncResultView: View {

    let report: SyncReport
    let profile: DeviceProfile
    let sync: SyncCoordinator
    let devices: DeviceMonitor

    /// For Verify Card.
    @Environment(AutoSyncController.self) private var autoSync

    /// Errors listed on screen; the rest are in the log.
    private static let maxErrorsShown = 100

    /// Every drive's result (docs/PLAYERS.md §7.1). `report` is the drive
    /// that stopped, else the last one synced.
    private var results: DriveSyncResults { sync.results }

    /// `true` if the player has more than one drive in this sync.
    private var isSeveralDrives: Bool { results.drives.count > 1 }

    /// `true` if every drive synced went through.
    private var succeeded: Bool { report.succeeded && results.succeeded }

    /// `true` if any drive got files before the sync stopped.
    private var copiedAnything: Bool {
        report.bytesCopied > 0 || results.drives.contains { ($0.report?.bytesCopied ?? 0) > 0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if succeeded {
                Label("Sync Complete", systemImage: "checkmark.circle.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.green)
            } else if report.wasCancelled {
                Label("Sync Cancelled", systemImage: "stop.circle.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.orange)
            } else {
                Label("Sync Finished with Problems", systemImage: "exclamationmark.triangle.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.orange)
            }

            if isSeveralDrives {
                // One line per drive.
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(results.drives, id: \.volumeUUID) { drive in
                        HStack(alignment: .firstTextBaseline) {
                            Text(drive.driveName ?? "")
                                .bold()
                            Text(drive.report.map { Self.summary(of: $0, profile: profile) } ?? "Already up to date")
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                Text(Self.summary(of: report, profile: profile))
            }

            if let cardOnlyReviewLine {
                Label(cardOnlyReviewLine, systemImage: "info.circle")
                    .fixedSize(horizontal: false, vertical: true)
            }

            ScriptProblems(problems: sync.scriptProblems)

            if let reason = report.abortReason {
                Label(reason, systemImage: "xmark.octagon.fill").foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !report.errors.isEmpty {
                // Capped and lazy: a failed sync of thousands of songs can
                // produce thousands of errors; the log has all of them.
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(report.errors.prefix(Self.maxErrorsShown).enumerated()), id: \.offset) {
                            Text($0.element).font(.caption)
                        }
                        if report.errors.count > Self.maxErrorsShown {
                            Text("and \((report.errors.count - Self.maxErrorsShown).formatted()) more — see the log")
                                .font(.caption.italic())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 120)
            }

            if succeeded {
                // Shown before ejecting, so they're seen however the card
                // is ejected.
                NumberedSteps(steps: profile.postSyncSteps(connection: sync.connection,
                                                           includePlaylists: results.reports.contains { $0.playlistsToImport > 0 },
                                                           includeCovers: coversChanged))
            } else if report.wasCancelled && report.errors.isEmpty && report.abortReason == nil {
                // A plain cancel: the title and summary say it all, unless
                // something was copied (#241).
                if copiedAnything {
                    Text("The next sync picks up from there.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(!isCardConnected
                     ? "Connect the \(PlayerWording.drive(profile)) and sync again to finish."
                     : "Fix the problems above and sync again.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let log = report.logURL {
                Button("Show Log in Finder") { NSWorkspace.shared.activateFileViewerSelecting([log]) }
                    .buttonStyle(.link)
                    .font(.callout)
            }

            HStack {
                if succeeded {
                    Button("Verify \(PlayerWording.driveTitle(profile))…") {
                        // The Verify Card sheet opens once this one closes
                        // (RootView shows it only while no sync sheet is up).
                        autoSync.verifier.present()
                        sync.close()
                    }
                    .disabled(!isCardConnected || sync.isEjecting)
                    .help("Compare every song on the \(PlayerWording.drive(profile)) with your Mac's copy and fix damaged ones")
                    Spacer()
                    Button("Done") { sync.close() }
                        .keyboardShortcut(.cancelAction)
                    // Off if the card was already ejected another way (the
                    // menu bar, a notification, Finder).
                    Button("Eject") { Task { await sync.ejectAfterSync(devices: devices) } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!isCardConnected || sync.isEjecting)
                } else {
                    Spacer()
                    Button("Done") { sync.close() }.keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    /// `true` while the card that was synced is still connected.
    private var isCardConnected: Bool {
        devices.connectedDrives.contains { $0.device.volumeUUID == sync.deviceUUID }
    }

    /// The files the notification asks you to review (#226). Only after an
    /// automatic sync: otherwise you've just seen them in the preview. Not
    /// once the card is gone, since Sync can't show them then.
    private var cardOnlyReviewLine: String? {
        guard succeeded, sync.finishedWithoutPreview, isCardConnected else { return nil }
        return results.cardOnlyReviewLine(on: isSeveralDrives ? "the \(PlayerWording.name(profile))"
                                                              : "the \(PlayerWording.drive(profile))")
    }

    /// `true` if this sync added or removed music album covers, so Cover
    /// Flow needs refreshing on the player. Book and show covers don't (#114).
    private var coversChanged: Bool { results.reports.contains { $0.albumCoversChanged > 0 } || report.albumCoversChanged > 0 }

    /// e.g. "12 songs added, 1 updated, 3 podcast episodes copied · 84.3 MB
    /// copied". Song counts of zero are left out (#114).
    private static func summary(of report: SyncReport, profile: DeviceProfile) -> String {
        var parts: [String] = []
        var noun = true
        for (count, verb) in [(report.added, "added"), (report.updated, "updated"),
                              (report.moved, "renamed"), (report.removed, "removed")] where count > 0 {
            // The first says "songs", the rest follow it: "12 songs added, 1 updated".
            parts.append(noun ? "\(pluralized(count, "song")) \(verb)" : "\(count.formatted()) \(verb)")
            noun = false
        }
        if report.adopted > 0 { parts.append("recorded \(report.adopted) already on the \(PlayerWording.drive(profile))") }
        if report.cardOnlyMovedToMac > 0 { parts.append("\(report.cardOnlyMovedToMac) moved to your Mac") }
        if report.cardOnlyRemoved > 0 {
            // "3 card-only files deleted"; "3 files only on the built-in memory deleted".
            parts.append(profile.driveRole != .card
                         ? "\(pluralized(report.cardOnlyRemoved, "file")) only on the \(PlayerWording.drive(profile)) deleted"
                         : "\(pluralized(report.cardOnlyRemoved, "card-only file")) deleted")
        }
        if report.playlistsWritten > 0 { parts.append("\(pluralized(report.playlistsWritten, "playlist")) written") }
        if report.playlistsRemoved > 0 { parts.append("\(pluralized(report.playlistsRemoved, "playlist")) removed") }
        if report.playlistsToImport > 0 {
            parts.append("\(pluralized(report.playlistsToImport, "playlist")) ready to import on the \(profile.playerShortName)")
        } else if report.playlistsTakenOut > 0 {
            parts.append("no playlists need importing")
        }
        if report.coversWritten > 0 { parts.append("\(pluralized(report.coversWritten, "cover")) added") }
        if report.audiobooksCopied > 0 { parts.append("\(pluralized(report.audiobooksCopied, "audiobook")) copied") }
        if report.audiobooksRemoved > 0 { parts.append("\(pluralized(report.audiobooksRemoved, "audiobook")) removed") }
        if report.podcastEpisodesCopied > 0 { parts.append("\(pluralized(report.podcastEpisodesCopied, "podcast episode")) copied") }
        if report.podcastEpisodesRemoved > 0 { parts.append("\(pluralized(report.podcastEpisodesRemoved, "podcast episode")) removed") }
        if !report.skippedPodcastEpisodes.isEmpty {
            parts.append("\(pluralized(report.skippedPodcastEpisodes.count, "podcast episode")) can't be synced (video or protected)")
        }
        let cantPlay = [(report.unplayableSongs, "song"), (report.unplayableAudiobooks, "audiobook"),
                        (report.unplayablePodcastEpisodes, "podcast episode")].filter { $0.0 > 0 }
        if !cantPlay.isEmpty {
            let what = cantPlay.map { pluralized($0.0, $0.1) }.joined(separator: " and ")
            parts.append("\(what) can't play on the \(profile.playerShortName) (\(report.unplayableFormatNames.joined(separator: ", ")))")
        }
        if report.photosCopied > 0 { parts.append("\(pluralized(report.photosCopied, "photo")) copied") }
        if report.photosRemoved > 0 { parts.append("\(pluralized(report.photosRemoved, "photo")) removed") }
        if report.photosNotRead > 0 {
            parts.append("\(pluralized(report.photosNotRead, "photo")) couldn't be read from Photos (tried again next sync)")
        }
        let copied = report.bytesCopied == 0
            ? "nothing copied"
            : "\(Int64(report.bytesCopied).formatted(ByteCountFormatStyle(style: .file))) copied"
        // Said once, not "Nothing changed · nothing copied" (#241).
        if parts.isEmpty {
            if report.bytesCopied > 0 { return copied.prefix(1).uppercased() + copied.dropFirst() }
            return report.succeeded ? "Already up to date" : "Nothing copied"
        }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst() + " · \(copied)"
    }
}

extension PodcastRemoval.Reason {

    /// Why the review sheet will remove an episode, in words.
    func explanation(player: String) -> String {
        switch self {
        case .notDownloaded: "No longer downloaded in Podcasts"
        case .notTicked: "Not ticked, and its show isn't chosen"
        case .autoCopyOff: "Not ticked, and Automatically copy is off"
        case .notCovered: "No longer covered by the Automatically copy rule"
        case .podcastsOff: "Podcasts are turned off for this \(player)"
        }
    }
}

extension PhotoRemoval.Reason {

    /// Why the review sheet will remove a photo, in words.
    func explanation(player: String) -> String {
        switch self {
        case .photosOff: "Photos are turned off for this \(player)"
        case .notInLibrary: "No longer in your Photos library"
        case .notFavorite: "Not a favorite, and “Only favorites” is on"
        case .hidden: "Hidden in Photos"
        case .notInAlbum: "No longer in its album (or now in an album’s folder)"
        case .albumNotChosen: "Its album isn't chosen any more"
        case .notRecent: "No longer within “Automatically include photos from”"
        }
    }
}
