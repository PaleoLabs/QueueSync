//
//  SyncSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The sheet that walks through a sync: "Getting ready to sync…", then the preview of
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

    /// Measured height of the drive's name above the phase, with its padding.
    @State private var captionHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            // A player with several drives syncs each in turn
            // (docs/PLAYERS.md §7.1): which one this is.
            if let caption = sync.driveCaption {
                Label(caption, systemImage: "externaldrive")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 16)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { captionHeight = $0 }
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
                // when the script is done (#232).
                PlanningStepLayout {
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
                PlanningStepLayout {
                    PlanningStatusView(message: message, sync: sync)
                } buttons: {
                    Button("Cancel") { sync.close() }
                }
            case .preview:
                if let preview = sync.preview {
                    SyncPreviewView(preview: preview, sync: sync, devices: devices,
                                    heightAbove: sync.driveCaption == nil ? 0 : captionHeight)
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
                    ResultHeading(title: SyncPlan.nothingToSyncTitle(unreadSources: sync.results.unreadSources),
                                  playerName: sync.playerName)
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
                    ResultHeading(outcome: .stopped, playerName: sync.playerName)
                    Text(message).fixedSize(horizontal: false, vertical: true)
                    if let anchor = sync.failureHelpAnchor {
                        HelpLink("How to Fix This", anchor: anchor)
                            .font(.callout)
                    }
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
}

/// What the sheet says while a sync gets ready (#301): one calm message,
/// and a step's name, ring and count once that step has run for
/// `PlanningStepDisplay.delay`. The reads don't wait for any of it, and
/// Ready to Sync replaces this view as soon as it's ready.
private struct PlanningStatusView: View {

    /// The running step's title.
    let message: String
    let sync: SyncCoordinator

    @State private var display = PlanningStepDisplay()
    /// The Music read's last count, for the moment its step stays after it
    /// ended (the others' counts stay in `sync`).
    @State private var lastLibraryProgress: LibraryReadProgress?

    var body: some View {
        let step = display.step(during: sync.planningStep)
        status(of: step)
            .onChange(of: step) { _, step in display.drew(step) }
            .task(id: sync.planningStep) { await follow(sync.planningStep) }
            .onChange(of: sync.libraryReadProgress) { _, progress in
                if let progress { lastLibraryProgress = progress }
            }
    }

    /// Takes away the step before `step` once it's been up long enough,
    /// then names `step` once it has run for `delay`. SwiftUI cancels this
    /// when the next step starts or the sheet moves on; `show` checks the
    /// step again, in case the wait ends just then.
    private func follow(_ step: PlanningStep?) async {
        do {
            if let holdEnds = display.holdEnds(during: step) {
                try await Task.sleep(until: holdEnds, clock: .continuous)
                display.clear()
            }
            guard let step else { return }
            // Not a count left from the last drive's read.
            if step.kind == .music { lastLibraryProgress = sync.libraryReadProgress }
            try await Task.sleep(until: step.started + PlanningStepDisplay.delay, clock: .continuous)
            display.show(step, current: sync.planningStep)
        } catch {
            // Cancelled: the next step's own task takes over.
        }
    }

    /// The step's ring (Music library, Apple Books, Podcasts, Photos
    /// library, card check), or a spinner where the read has no count
    /// (#232, #235); the calm message when there's no step to name.
    @ViewBuilder
    private func status(of step: PlanningStep?) -> some View {
        switch step?.kind {
        case .music:
            // From `sync` while it runs, so an earlier read's count never shows.
            let progress = step == sync.planningStep ? sync.libraryReadProgress : lastLibraryProgress
            ReadingProgressView(title: SyncCoordinator.readingLibraryText, count: progress?.countLine,
                                fraction: progress?.fraction)
        case .photos:
            // As the Photos browser and a player page's Photos tab show it.
            PhotoReadProgressView(progress: sync.photoReadProgress)
        case .cardCheck:
            if let progress = sync.cardCheckProgress {
                ReadingProgressView(title: progress.title, count: progress.countLine, fraction: progress.fraction)
            } else {
                // While the card is walked: a climbing count under the
                // spinner, no ring (the total isn't known yet, #235). The
                // last step, so `message` is always its own.
                ReadingProgressView(title: message, count: sync.cardListingProgress?.countLine)
            }
        case .audiobooks:
            AudiobookReadProgressView(progress: sync.audiobookReadProgress)
        case .podcasts:
            PodcastReadProgressView(progress: sync.podcastReadProgress)
        case nil:
            ReadingProgressView(title: PlanningStep.calmMessage)
        }
    }
}

/// Every step before Ready to Sync, and the scripts, at one fixed size
/// so the sheet never grows or shrinks between them (#232): the ring or
/// spinner, the status on two lines, then the buttons, always in the same
/// place.
private struct PlanningStepLayout<Status: View, Buttons: View>: View {

    let status: Status
    let buttons: Buttons

    init(@ViewBuilder status: () -> Status, @ViewBuilder buttons: () -> Buttons) {
        self.status = status()
        self.buttons = buttons()
    }

    var body: some View {
        VStack(spacing: 14) {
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

private extension View {
    /// The border and light fill around a group that belongs together:
    /// Ready to Sync's choices and Sync Complete's steps.
    func calmBox() -> some View {
        background(.fill.quinary, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator.opacity(0.6)))
    }
}

// MARK: - Preview

/// Shows what a sync would do and lets the user apply it.
struct SyncPreviewView: View {

    let preview: SyncPreview
    let sync: SyncCoordinator
    let devices: DeviceMonitor
    /// What the sheet shows above this view: the drive's name, for a
    /// player with several drives.
    let heightAbove: CGFloat

    /// Measured heights of the header (counts included), and of the footer, so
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

    /// Why access to a library wasn't given, for an alert.
    @State private var accessProblem: String?

    private var plan: SyncPlan { preview.plan }

    /// The playlists whose file comes out the same, worked out again when a
    /// choice below frees a song's plain name, or says the playlists were
    /// imported; `nil` until then.
    @State private var unchangedPlaylists: Set<String>?

    /// The playlists the sync really adds or updates. When songs change
    /// too, the plan holds every playlist, also those whose file won't
    /// change (#273).
    private var shownPlaylistWrites: [PlannedPlaylist] {
        let unchanged = unchangedPlaylists ?? plan.playlistPlan.unchangedWrites
        return plan.playlistPlan.writes.filter { !unchanged.contains($0.playlist.id) }
    }

    private func updateUnchangedPlaylists() {
        unchangedPlaylists = PlaylistWriter.unchangedWrites(in: plan, manifest: preview.manifest,
                                                            profile: preview.profile, options: sync.options)
    }

    /// The player's short name, for sentences.
    private var player: String { preview.profile.playerShortName }
    /// The drive synced to, in sentences ("card") and titles ("Card").
    private var drive: String { PlayerWording.drive(preview.profile) }
    private var driveTitle: String { PlayerWording.driveTitle(preview.profile) }
    private var assessment: SafetyAssessment { preview.assessment(for: sync.options) }

    /// Card-only files set to "Delete from Card".
    private var cardOnlyDeletes: [CardOnlyItem] {
        plan.cardOnly.filter { sync.options.cardOnlyActions[$0.path] == .delete }
    }

    private var cardOnlyDeleteCount: Int { cardOnlyDeletes.count }

    /// Everything you no longer sync that's still on the card, all kinds
    /// together (songs, audiobooks, podcast episodes, photos). Removed
    /// without asking, as Finder does (#244).
    private var noLongerSyncedCount: Int {
        plan.removals.count + plan.audiobooks.booksToRemove + plan.podcasts.removals.count
            + plan.photos.removals.count
    }

    /// Album covers the sync takes off: covers turned off, covers of albums
    /// without artwork, and covers left alone in a folder whose songs are
    /// removed. Matches the counts table's Covers › Remove.
    private var coverRemoveCount: Int {
        plan.coverRemovals.count + (sync.options.applyRemovals ? plan.coversInEmptiedFolders.count : 0)
    }

    /// What Sync will take off the card: items you no longer sync, playlist
    /// files, album covers and card-only files set to Delete. Shown on the
    /// Sync button; the same total as the counts' Remove.
    private var removeCountOnSync: Int {
        (sync.options.applyRemovals ? noLongerSyncedCount : 0) + plan.playlistPlan.removals.count
            + coverRemoveCount + cardOnlyDeleteCount
    }

    /// Nothing to copy, rename, remove or decide.
    private var isUpToDate: Bool { preview.isUpToDate(for: sync.options) }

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
            // The header holds the counts, so they stay put with Details
            // open; the list gets what's left.
            header
                .padding(20)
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
        .onChange(of: plan.reclaimedNames(freed: plan.pathsFreed(by: sync.options)), updateUnchangedPlaylists)
        // Imported: a damaged one is taken out, not written again (#364).
        .onChange(of: sync.options.playlistsWereImported, updateUnchangedPlaylists)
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
        .alert("Couldn't Allow Access", isPresented: Binding(get: { accessProblem != nil },
                                                             set: { if !$0 { accessProblem = nil } })) {
            Button("OK") { accessProblem = nil }
        } message: {
            Text(accessProblem ?? "")
        }
        // Photos may have been turned on in System Settings meanwhile.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if plan.accessNeeded.contains(.photos) { autoSync.photosAccess.refresh() }
        }
    }

    /// Confirms permanent deletes of files QueueSync didn't put there, then
    /// applies. What QueueSync removes isn't asked about: this sheet has
    /// just shown it, and the button counts it.
    private func continueApplying(deletesConfirmed: Bool = false) {
        if cardOnlyDeleteCount > 0 && !deletesConfirmed {
            confirmingDeletes = true
        } else {
            sync.apply(devices: devices)
        }
    }

    // MARK: Header

    /// Title, the counts table, its notes, the storage line and what's
    /// already on the drive, the warnings (red blockers,
    /// then orange notes, one short line each), one group with what needs a
    /// choice, and the Details disclosure. It looks the same with Details
    /// open or closed. Another firmware's leftovers aren't mentioned here:
    /// the player's tab says so (#46).
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isUpToDate ? SyncPlan.nothingToSyncTitle(unreadSources: plan.unreadSources) : "Ready to Sync")
                .font(.title2.bold())

            if isUpToDate {
                Text(plan.summary(applyRemovals: false, on: drive))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                // Nothing to sync after bringing the choices over: there's
                // no Sync Complete to say it. Not when a library couldn't be
                // read: something in it may still need syncing.
                if plan.unreadSources.isEmpty, let uuid = sync.deviceUUID,
                   devices.cardsWithQ2SyncChoices.contains(uuid) {
                    DeleteQ2SyncNote(profile: preview.profile)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    totalsStrip
                    let notes = PreviewSummary.notes(for: plan)
                    if !notes.isEmpty { NotesStrip(items: notes).padding(.top, 2) }
                    let storage = PreviewSummary.storageLine(for: plan, projectedFreeBytes: assessment.projectedFreeBytes,
                                                             reserved: preview.profile.reservedFreeBytes,
                                                             on: drive)
                    Label(storage.text, systemImage: "sdcard")
                        .foregroundStyle(storage.doesNotFit ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                        .fixedSize(horizontal: false, vertical: true)
                    if let line = notCopiedSummary {
                        Text(line)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // Not for a card with a record, as after Forget (#297): what's
            // on it is known already.
            if preview.isFirstSync && !preview.manifest.hasContent && !isUpToDate {
                Label("First sync with this \(drive): files already there that match your library are recorded, not copied again.",
                      systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            warnings

            choices

            // The list's filter sits at the right of the Details row
            // (only while Details is open) rather than on a row of its own,
            // so the list gets that height. With no lists, there's no
            // Details: the counts are already above.
            if !hasNothingToList { HStack {
                Button {
                    withAnimation(.snappy) { showsDetails.toggle() }
                    if !showsDetails { selectedColumn = nil }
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
                // The accent colour, as macOS draws a clickable text
                // control, so it isn't missed among the grey lines above.
                .foregroundStyle(.tint)
                .help(showsDetails ? "Hide the lists" : "Show every change, song by song")
                Spacer()
                if showsDetails {
                    searchField
                }
            } }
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
            // Why Sync Now (#247) or an automatic sync (#382) stopped here.
            + sync.reviewReasons.map { ($0, "hand.raised.fill", Color.orange) }
            + plan.libraryStopLines(on: drive)
                .map { ($0, "exclamationmark.triangle.fill", Color.orange) }
            + sync.scriptProblems.map { ("\($0) The sync continues anyway.", "exclamationmark.triangle.fill", Color.orange) }
            // Those that only need access get a row with a button, below.
            + plan.unreadSources.filter { !plan.accessNeeded.map(\.noAccessNote).contains($0) }
                .map { ($0, "exclamationmark.triangle", Color.orange) }
            + preview.duplicates.map { ($0.text(player: player), "exclamationmark.triangle", Color.orange) }
        if !lines.isEmpty || !plan.accessNeeded.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Label(line.0, systemImage: line.1)
                        .foregroundStyle(line.2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(plan.accessNeeded) { accessRow($0) }
            }
        }
    }

    // MARK: Access to libraries

    /// A kind that's switched on but whose library QueueSync may not read,
    /// with the same Allow Access as its tab; green once it's given.
    @ViewBuilder
    private func accessRow(_ kind: ContentKind) -> some View {
        if hasAccess(to: kind) {
            Label("\(kind.title) can be synced now.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            HStack(alignment: .firstTextBaseline) {
                Label(kind.noAccessLine, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                // Once refused, only System Settings can change it.
                if kind == .photos && autoSync.photosAccess.status == .denied {
                    Button("Open System Settings…") { autoSync.photosAccess.openPrivacySettings() }
                } else {
                    Button("Allow Access…") { Task { await allowAccess(to: kind) } }
                }
            }
        }
    }

    private func hasAccess(to kind: ContentKind) -> Bool {
        switch kind {
        case .music: true
        case .audiobooks: autoSync.booksAccess.status == .allowed
        case .podcasts: autoSync.podcastsAccess.status == .allowed
        case .photos: if case .allowed = autoSync.photosAccess.status { true } else { false }
        }
    }

    private func allowAccess(to kind: ContentKind) async {
        switch kind {
        case .music: break
        case .audiobooks: accessProblem = await autoSync.audiobooks.allowAccess()
        case .podcasts: accessProblem = await autoSync.podcasts.allowAccess()
        case .photos: await autoSync.photos.allowAccess()
        }
    }

    /// `true` once a library was allowed: what's shown was worked out
    /// without it, so the only way on is to check again.
    private var needsCheckAgain: Bool { plan.accessNeeded.contains(where: hasAccess) }

    /// Starts over, as Cancel and then Sync would, always showing Ready to
    /// Sync. Nothing was copied yet.
    private func checkAgain() {
        sync.close()
        Task { await autoSync.startSync(automatic: false, review: true) }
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

    /// What needs a choice, as one calm group: the clean-up row (extra
    /// files on the card, one menu, the full choices behind Review…), then
    /// playlists waiting in the import folder (only with "only changed
    /// playlists" on). Shown only when there's something to decide. What
    /// you no longer sync isn't a choice: it's removed, as Finder does
    /// (#244).
    @ViewBuilder
    private var choices: some View {
        let hasCleanup = !plan.cardOnly.isEmpty
        if hasCleanup || asksAboutPlaylistImport {
            VStack(alignment: .leading, spacing: 0) {
                if hasCleanup { cleanupRow }
                if hasCleanup && asksAboutPlaylistImport { Divider().padding(.leading, 38) }
                if asksAboutPlaylistImport { playlistImportRow }
            }
            .calmBox()
        }
    }

    /// The clean-up row's three states for the menu.
    private enum CleanupSetting: Hashable { case leaveAll, deleteAll, custom }

    /// Leave All when nothing is removed, Delete All when everything is,
    /// Custom for anything else set behind Review….
    private var cleanupSetting: CleanupSetting {
        let groupChoices = cardOnlyGroups.map { sync.options.cardOnlyChoices.choice(for: $0) }
        if groupChoices.allSatisfy({ $0 == .all(.leave) }) { return .leaveAll }
        if groupChoices.allSatisfy({ $0 == .all(.delete) }) { return .deleteAll }
        return .custom
    }

    /// Sets every clean-up choice at once.
    private func applyCleanup(_ action: CardOnlyAction) {
        var choices = sync.options.cardOnlyChoices
        for group in cardOnlyGroups { choices.setChoice(.all(action), for: group, items: plan.cardOnly) }
        sync.options.setCardOnlyChoices(choices, items: plan.cardOnly)
    }

    /// e.g. "53 extra files".
    private var cleanupList: String {
        pluralized(plan.cardOnly.count, "extra file")
    }

    /// What the current choices take off the card, e.g. "Delete from the
    /// card: 3 extra files." `nil` when nothing is removed. Extra files may
    /// not be in your library, so it never says they stay there (#237).
    private var cleanupRemovalText: String? {
        guard cardOnlyDeleteCount > 0 else { return nil }
        return "Delete from the \(drive): \(pluralized(cardOnlyDeleteCount, "extra file"))."
    }

    /// Shows the clean-up choices.
    @State private var showsCleanup = false

    /// One sentence about the extra files on the card, red once any of them
    /// will be deleted, with Leave All / Delete All and Review… for each
    /// kind (#237). With only one kind there's nothing for Review… to add,
    /// so the row has that kind's own sentence and full menu instead.
    private var cleanupRow: some View {
        let removal = cleanupRemovalText
        let onlyGroup = cardOnlyGroups.count == 1 ? cardOnlyGroups.first : nil
        let summary = onlyGroup.map { $0.summary(count: plan.cardOnly.count, on: drive) }
            ?? "Clean up the \(drive): \(cleanupList)."
        return HStack {
            Image(systemName: "sdcard").foregroundStyle(.secondary).frame(width: 18)
            Text(removal ?? summary)
                .foregroundStyle(removal != nil ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            if let onlyGroup {
                cardOnlyGroupPicker(onlyGroup)
                    .help(onlyGroup.explanation)
            } else {
                cleanupMenuAndReview
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    /// The row's Leave All / Delete All menu and Review…, for two or more
    /// kinds of extra file.
    @ViewBuilder
    private var cleanupMenuAndReview: some View {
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
        .help("Leave every extra file on the \(drive), or delete them all. Review… chooses each kind.")
        Button("Review…") { showsCleanup = true }
            .popover(isPresented: $showsCleanup, arrowEdge: .bottom) { cleanupPopover }
    }

    /// Behind Review…: one pop-up per kind of extra file, in the app's own
    /// sentences.
    private var cleanupPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Clean up the \(drive)").font(.headline)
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

    /// Add, Update and Remove (indexes into `countColumns`): shown in every
    /// sync, even at zero.
    private static let alwaysShownColumns: Set<Int> = [0, 1, 3]

    /// Width of the kind's name at the start of each counts row; the
    /// header leaves the same space so its words sit over the icons.
    private static let countNameWidth: CGFloat = 92

    /// One kind of content in the counts: its name and a cell per column.
    private struct CountRowData {
        let title: String
        let cells: [CountCell]
    }

    /// The kinds with something to do, in the counts' order.
    private var countRows: [CountRowData] {
        let playlists = plan.playlistPlan
        let books = plan.audiobooks
        let podcasts = plan.podcasts
        let newPlaylists = playlists.writes.filter(\.isNew).count

        let songCells: [CountCell] = [
            .count(addCount), .count(plan.copies.count - addCount), .count(plan.moves.count),
            .count(plan.removals.count),
            .count(plan.skipped.count + plan.unplayable.count),
        ]
        let bookCells: [CountCell] = [
            .count(books.booksToAdd), .count(books.booksToUpdate), .notApplicable,
            .count(books.booksToRemove),
            .count(books.skipped.count + books.unplayable.count),
        ]
        let podcastCells: [CountCell] = [
            .count(podcasts.episodesToAdd), .count(podcasts.episodesToUpdate), .notApplicable,
            .count(podcasts.removals.count),
            .count(podcasts.skipped.count + podcasts.unplayable.count),
        ]
        let photos = plan.photos
        let photoCells: [CountCell] = [
            .count(photos.photosToAdd), .count(photos.photosToUpdate), .count(photos.folderRenames.count),
            .count(photos.removals.count),
            .notApplicable,
        ]
        let playlistCells: [CountCell] = [
            .count(newPlaylists), .count(shownPlaylistWrites.count - newPlaylists), .notApplicable,
            .count(playlists.removals.count), .count(playlists.overLimit.count),
        ]
        let coverUpdates = plan.coverWrites.filter(\.isUpdate).count
        let coverCells: [CountCell] = [
            .count(plan.coverWrites.count - coverUpdates), .count(coverUpdates), .notApplicable,
            .count(plan.coverRemovals.count + plan.coversInEmptiedFolders.count), .notApplicable,
        ]

        return [
            CountRowData(title: "Songs", cells: songCells),
            CountRowData(title: "Audiobooks", cells: bookCells),
            CountRowData(title: "Podcasts", cells: podcastCells),
            CountRowData(title: "Photos", cells: photoCells),
            CountRowData(title: "Playlists", cells: playlistCells),
            CountRowData(title: "Covers", cells: coverCells),
        ].filter { hasWork($0.cells) }
    }

    /// Add, Update and Remove always show, so the table keeps its shape
    /// and a small sync doesn't leave one lone column. Rename and Can't
    /// Sync, which are rare, show only when a shown row has one, so
    /// their arrival stands out. The shown columns share the width.
    private func shownColumns(_ rows: [CountRowData]) -> [Int] {
        Self.countColumns.indices.filter { index in
            Self.alwaysShownColumns.contains(index) || columnTotal(index, rows) > 0
        }
    }

    /// Every kind's count for one column, added up.
    private func columnTotal(_ index: Int, _ rows: [CountRowData]) -> Int {
        rows.reduce(0) { sum, row in
            if case .count(let n) = row.cells[index] { sum + n } else { sum }
        }
    }

    /// `true` if any cell has a number above zero.
    private func hasWork(_ cells: [CountCell]) -> Bool {
        cells.contains {
            switch $0 {
            case .count(let n): n > 0
            case .notApplicable: false
            }
        }
    }

    /// The counts table inside Details, under the totals strip: all five
    /// columns always, so its shape never changes; a header of words (the
    /// strip above has the icons); each cell an icon and a number, dimmed
    /// at zero, a dash where the action doesn't apply. No pills.
    private var classicCounts: some View {
        let rows = countRows
        let columns = Self.countColumns
        return VStack(alignment: .leading, spacing: 6) {
            if !rows.isEmpty {
                HStack(spacing: 8) {
                    Color.clear.frame(width: Self.countNameWidth, height: 1)
                    ForEach(columns.indices, id: \.self) { index in
                        Text(columns[index].title)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .font(.callout)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.bottom, -3)
                .accessibilityHidden(true)
            }
            ForEach(rows, id: \.title) { row in
                HStack(spacing: 8) {
                    Text(row.title)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .frame(width: Self.countNameWidth, alignment: .leading)
                    ForEach(columns.indices, id: \.self) { index in
                        classicCountCell(row.title, columns[index].title, row.cells[index],
                                         columns[index].symbol, columns[index].color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .font(.callout)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.title + ": " + columns.indices.map { spoken(columns[$0].title, row.cells[$0]) }
                    .joined(separator: ", "))
            }
        }
    }

    /// Icon and number; zero and dash dimmed.
    private func classicCountCell(_ kind: String, _ title: String, _ cell: CountCell,
                                  _ symbol: String, _ color: Color) -> some View {
        let value: String
        let dimmed: Bool
        switch cell {
        case .count(let n): (value, dimmed) = (n.formatted(), n == 0)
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

    // MARK: Totals strip

    /// The action picked on the totals strip (a `countColumns` index):
    /// Details shows only that action's sections. `nil` shows everything.
    /// A list that's never scrolled to a place can't land in the wrong one
    /// (a List guesses the height of rows it hasn't drawn).
    @State private var selectedColumn: Int?
    @State private var hoveredColumn: Int?

    /// Picks an action, or shows everything again when it's already
    /// picked; opens Details if needed.
    private func select(column: Int) {
        if selectedColumn == column {
            selectedColumn = nil
        } else {
            selectedColumn = column
            if !showsDetails { withAnimation(.snappy) { showsDetails = true } }
        }
    }

    /// `true` when a part of the list shows under the current pick: an
    /// action's own sections when it's picked, everything else (the extra
    /// files, notes, the table) only with nothing picked.
    private func shows(_ group: ListGroup) -> Bool {
        guard let selectedColumn else { return true }
        switch group {
        case .add: return selectedColumn == 0
        case .update: return selectedColumn == 1
        case .rename: return selectedColumn == 2
        case .remove: return selectedColumn == 3
        case .cantSync: return selectedColumn == 4
        case .extraFiles, .notes: return false
        }
    }

    /// "Show only what's removed", or "Show everything" when picked.
    private func selectHelp(_ column: Int) -> String {
        if selectedColumn == column { return "Show everything" }
        switch column {
        case 0: return "Show only what's added"
        case 1: return "Show only what's updated"
        case 2: return "Show only what's renamed"
        case 3: return "Show only what's removed"
        default: return "Show only what can't sync"
        }
    }

    /// The top of Ready to Sync: one big number per shown action, every
    /// kind added up,
    /// with a hairline between them. Zero is dimmed. A number above zero
    /// shows only that action in Details; clicked again, everything.
    private var totalsStrip: some View {
        let rows = countRows
        let shown = shownColumns(rows)
        return HStack(spacing: 0) {
            ForEach(Array(shown.enumerated()), id: \.element) { position, index in
                let column = Self.countColumns[index]
                let total = columnTotal(index, rows)
                if position > 0 { Divider().frame(height: 64) }
                Button { select(column: index) } label: { VStack(spacing: 4) {
                    Image(systemName: column.symbol)
                        .font(.title2)
                        .foregroundStyle(total == 0 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(column.color))
                    Text(total.formatted())
                        .font(.title2.bold())
                        .monospacedDigit()
                        .foregroundStyle(total == 0 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                    Text(column.title)
                        .font(.callout)
                        .foregroundStyle(total == 0 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 8)
                    .fill(selectedColumn == index ? AnyShapeStyle(column.color.opacity(0.15))
                          : hoveredColumn == index && total > 0 ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear)))
                .contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .disabled(total == 0 || hasNothingToList)
                .onHover { hoveredColumn = $0 ? index : (hoveredColumn == index ? nil : hoveredColumn) }
                .help(total > 0 ? selectHelp(index) : "")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(column.title) \(total.formatted())")
                .accessibilityAddTraits(total > 0 ? .isButton : [])
            }
        }
        .padding(.vertical, 4)
    }

    /// e.g. "Rename doesn't apply to audiobooks".
    private func helpText(_ kind: String, _ title: String, _ cell: CountCell) -> String {
        switch cell {
        case .count: ""
        case .notApplicable: "\(title) doesn't apply to \(kind.lowercased())"
        }
    }

    /// What VoiceOver reads for one cell, e.g. "Add 34", "Rename doesn't apply".
    private func spoken(_ title: String, _ cell: CountCell) -> String {
        switch cell {
        case .count(let n): "\(title) \(n.formatted())"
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
        if !plan.cardOnly.isEmpty { parts.append("\(pluralized(plan.cardOnly.count, "song")) only on the \(drive)") }
        let imported = sync.options.playlistsWereImported ? plan.playlistPlan.alreadyImported : 0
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
        return min(tallest - heightAbove, max(725, needed))
    }

    /// The list always has room for several rows.
    private static let minimumListHeight: CGFloat = 220

    // MARK: Details

    private var addCount: Int { plan.copies.lazy.filter(\.isAdd).count }

    /// A compact filter for the list (not the counts), at the right of the
    /// Details row.
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Filter list", text: $searchText)
                .textFieldStyle(.plain)
                .focused($isSearchFocused)
                .help("Filter the list by title, artist, album, show or path")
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
        var coverRemovals: [CoverRemovalRow]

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
            playlistWrites: shownPlaylistWrites.filter { matches($0.playlist.name, $0.nameOnDevice, $0.path) },
            playlistRemovals: playlists.removals.filter { matches($0.path) },
            skipped: plan.skipped.filter { matches($0, "") },
            unplayable: plan.unplayable.filter { matches($0.item, "") },
            adds: plan.copies.filter { $0.isAdd && matches($0.track, $0.destination) },
            updates: plan.copies.filter { !$0.isAdd && matches($0.track, $0.destination) },
            moves: plan.moves.filter { matches($0.track, $0.from) || matches($0.to) },
            adoptions: plan.adoptions.filter { matches($0.track, $0.path) },
            covers: plan.coverWrites.filter { matches($0.albumName, $0.path) },
            coverRemovals: CoverRemovalRow.rows(for: plan).filter { matches($0.path) })
    }

    /// Every planned change in a scrollable list, grouped by what happens
    /// (all the adds, then updates, renames, removals, can't sync, extra
    /// files on the card, notes), the totals strip's order. Every heading
    /// says what happens, then the kind ("Add Songs", "Remove Audiobooks",
    /// #244). All start open. A number picked on the strip shows only
    /// that action's sections (`selectedColumn`).
    private var details: some View {
        let lists = filteredLists()
        // Plain names freed by what the user chose to delete (issue #61):
        // switching a file between Keep and Delete switches the " (2)" here.
        let reclaimed = plan.reclaimedNames(freed: plan.pathsFreed(by: sync.options))
        return List {
            // The full counts table opens the list, under the totals strip
            // (hidden while filtering or with one action picked).
            if !isSearching && selectedColumn == nil {
                Section {
                    classicCounts
                        .padding(.vertical, 4)
                        .listRowSeparator(.hidden)
                }
            }
            // What's also chosen for another drive, named (the warning at
            // the top only counts it).
            if selectedColumn == nil && !isSearching { ForEach(preview.duplicates, id: \.driveName) { duplicate in
                let names = Self.duplicateNames(duplicate)
                if !names.isEmpty {
                    Section { note(names) } header: { plainHeader("Also on \(duplicate.driveName)") }
                }
            } }
            // Grouped by what happens, in the counts' order: every Add,
            // then every Update, Rename, Remove, Can't Sync, the extra
            // files on the card, then notes. Within a group, the kinds'
            // order: songs, audiobooks, podcasts, photos, playlists, covers.
            // Add
            if shows(.add) {
            collapsibleSection("add", "Add Songs", lists.adds, of: addCount, group: .add) { copy in
                // The reason: missing from the card.
                row(copy.track.title, detail: (reclaimed[copy.track.id] ?? copy.destination) + (copy.reason.map { " — \($0)" } ?? ""),
                    symbol: "plus.circle", color: .green,
                    converted: copy.conversion?.label(for: copy.track))
            }
            audiobookSections(.add)
            podcastSections(.add)
            photoSections(.add)
            playlistSections(.add, writes: lists.playlistWrites, removals: lists.playlistRemovals)
            collapsibleSection("covers", "Add Covers", lists.covers.filter { !$0.isUpdate }, of: plan.coverWrites.lazy.filter { !$0.isUpdate }.count,
                               group: .add) { cover in
                row(cover.albumName, detail: cover.path, symbol: "plus.circle", color: .green)
            }
            }
            // Update
            if shows(.update) {
            collapsibleSection("update", "Update Songs", lists.updates, of: plan.copies.count - addCount,
                               group: .update) { copy in
                row(copy.track.title, detail: "\(reclaimed[copy.track.id] ?? copy.destination) — \(copy.reason ?? "")",
                    symbol: "arrow.triangle.2.circlepath", color: .blue,
                    converted: copy.conversion?.label(for: copy.track))
            }
            audiobookSections(.update)
            podcastSections(.update)
            photoSections(.update)
            playlistSections(.update, writes: lists.playlistWrites, removals: lists.playlistRemovals)
            collapsibleSection("coverUpdates", "Update Covers", lists.covers.filter(\.isUpdate), of: plan.coverWrites.lazy.filter(\.isUpdate).count,
                               group: .update) { cover in
                row(cover.albumName, detail: cover.path, symbol: "arrow.triangle.2.circlepath", color: .blue)
            }
            }
            // Rename
            if shows(.rename) {
            collapsibleSection("rename", "Rename Songs", lists.moves, of: plan.moves.count, group: .rename) { move in
                row(move.track.title, detail: "\(move.from) → \(reclaimed[move.track.id] ?? move.to)",
                    symbol: "pencil.circle", color: .blue)
            }
            photoSections(.rename)
            }
            // Remove
            if shows(.remove) {
            removalSection(lists.removals)
            audiobookSections(.remove)
            podcastSections(.remove)
            photoSections(.remove)
            playlistSections(.remove, writes: lists.playlistWrites, removals: lists.playlistRemovals)
            collapsibleSection("coverRemovals", "Remove Covers", lists.coverRemovals, of: plan.coverRemovals.count + plan.coversInEmptiedFolders.count,
                               group: .remove) { removal in
                row((removal.path as NSString).deletingLastPathComponent,
                    detail: "\(removal.reason) · \(removal.path)",
                    symbol: "minus.circle", color: .red)
            }
            }
            // Can't Sync
            if shows(.cantSync) {
            collapsibleSection("skipped", "Songs That Can't Sync", lists.skipped, of: plan.skipped.count,
                               group: .cantSync) { track in
                let tooBig = plan.fileSizeLimit.whySkipped(track)
                row(track.title, detail: "\(track.displayArtist) · \(tooBig?.reason ?? track.unavailableReason)",
                    symbol: tooBig == nil ? track.availability.symbolName : FileSizeLimit.symbolName, color: .orange)
            }
            collapsibleSection("unplayable", "Songs the \(player) Can't Play", lists.unplayable, of: plan.unplayable.count,
                               group: .cantSync,
                               footer: plan.removals.contains { $0.reason == .cantPlay }
                                   ? "Copies already on the \(drive) are under Remove Songs." : nil) { skipped in
                row(skipped.item.title, detail: "\(skipped.item.displayArtist) · \(skipped.why.reason)",
                    symbol: CantPlay.symbolName, color: .orange)
            }
            audiobookSections(.cantSync)
            podcastSections(.cantSync)
            playlistSections(.cantSync, writes: lists.playlistWrites, removals: lists.playlistRemovals)
            }
            // Extra files on the card
            if shows(.extraFiles) {
            cardOnlySection(lists.cardOnly)
            }
            // Notes
            if shows(.notes) {
            collapsibleSection("adopt", "Already on \(driveTitle) — Newly Recorded", lists.adoptions, of: plan.adoptions.count,
                               group: .notes,
                               footer: plan.unchangedCount > 0
                                   ? "The other \(plan.unchangedCount.formatted()) were recorded before." : nil) { adoption in
                row(adoption.track.title, detail: adoption.path, symbol: "checkmark.circle", color: .secondary)
            }
            audiobookSections(.notes)
            podcastSections(.notes)
            photoSections(.notes)
            playlistSections(.notes, writes: lists.playlistWrites, removals: lists.playlistRemovals)
            }
        }
        .listStyle(.inset)
        // Over the list, not in it, so it's centred in the whole area.
        .overlay {
            if isSearching && !(selectedColumn.map { hasRows(column: $0, lists) } ?? hasAnyRows(lists)) {
                ContentUnavailableView.search(text: trimmedSearch)
            }
        }
        // A new pick starts a fresh list, at the top.
        .id(selectedColumn)
    }

    /// `true` if the picked action has anything to show under the filter.
    private func hasRows(column: Int, _ lists: FilteredLists) -> Bool {
        switch column {
        case 0:
            return !lists.adds.isEmpty || !bookAddRows.isEmpty || !podcastAddRows.isEmpty || !photoAddRows.isEmpty
                || lists.playlistWrites.contains(where: \.isNew) || lists.covers.contains { !$0.isUpdate }
        case 1:
            return !lists.updates.isEmpty || !bookUpdateRows.isEmpty || !podcastUpdateRows.isEmpty
                || !photoUpdateRows.isEmpty || lists.playlistWrites.contains { !$0.isNew }
                || lists.covers.contains(where: \.isUpdate)
        case 2:
            return !lists.moves.isEmpty || !photoRenameRows.isEmpty
        case 3:
            return !lists.removals.isEmpty || !bookRemovalShown.isEmpty || !podcastRemovalRows.isEmpty
                || !photoRemovalRows.isEmpty || !lists.playlistRemovals.isEmpty || !lists.coverRemovals.isEmpty
        default:
            return !lists.skipped.isEmpty || !lists.unplayable.isEmpty || !bookSkippedRows.isEmpty
                || !bookUnplayableRows.isEmpty || !podcastSkippedRows.isEmpty || !podcastUnplayableRows.isEmpty
                || !playlistOverLimitRows.isEmpty
        }
    }

    /// `true` if anything in the list matches the filter.
    private func hasAnyRows(_ lists: FilteredLists) -> Bool {
        (0..<Self.countColumns.count).contains { hasRows(column: $0, lists) }
            || !lists.cardOnly.isEmpty || !lists.adoptions.isEmpty
    }

    /// Which part of the grouped list a section belongs to, in list order.
    private enum ListGroup {
        case add, update, rename, remove, cantSync, extraFiles, notes

        /// The heading's color: green for anything added (playlists and
        /// covers too), blue for updates and renames, red for removals,
        /// gray for everything else (can't sync or play, extra files, notes).
        var headingColor: Color {
            switch self {
            case .add: .green
            case .update, .rename: .blue
            case .remove: .red
            case .cantSync, .extraFiles, .notes: .gray
            }
        }

        /// The heading's symbol: the counts' actions, all as filled circles.
        var headingSymbol: String {
            switch self {
            case .add: "plus.circle.fill"
            case .update: "arrow.triangle.2.circlepath.circle.fill"
            case .rename: "pencil.circle.fill"
            case .remove: "minus.circle.fill"
            case .cantSync: "exclamationmark.circle.fill"
            case .extraFiles, .notes: "info.circle.fill"
            }
        }
    }

    /// One row per book: a book's files share one row.
    private var bookAdds: [AudiobookCopy] { let updated = plan.audiobooks.updatedBookIDs; return bookCopies.filter { !updated.contains($0.bookID) } }
    private var bookUpdates: [AudiobookCopy] { let updated = plan.audiobooks.updatedBookIDs; return bookCopies.filter { updated.contains($0.bookID) } }
    /// How many `bookUpdates` has, without grouping and sorting the books.
    private var bookUpdateCount: Int { Set(plan.audiobooks.copies.lazy.map(\.bookID)).count - plan.audiobooks.booksToAdd }
    private var bookCopies: [AudiobookCopy] {
        Dictionary(grouping: plan.audiobooks.copies, by: \.bookID).values
            .compactMap(\.first).sorted { $0.bookTitle.localizedStandardCompare($1.bookTitle) == .orderedAscending }
    }
    private var bookRemovalRows: [AudiobookRemoval] {
        Dictionary(grouping: plan.audiobooks.bookRemovals, by: \.bookID).values
            .compactMap(\.first).sorted { $0.bookTitle.localizedStandardCompare($1.bookTitle) == .orderedAscending }
    }

    // The rows each kind shows, narrowed by the filter, like songs.
    private var bookAddRows: [AudiobookCopy] { bookAdds.filter { matches($0.bookTitle, $0.folder) } }
    private var bookUpdateRows: [AudiobookCopy] { bookUpdates.filter { matches($0.bookTitle, $0.folder) } }
    private var bookRemovalShown: [AudiobookRemoval] { bookRemovalRows.filter { matches($0.bookTitle, $0.path) } }
    private var bookSkippedRows: [Audiobook] { plan.audiobooks.skipped.filter { matches($0.title, $0.author) } }
    private var bookUnplayableRows: [Unplayable<Audiobook>] {
        plan.audiobooks.unplayable.filter { matches($0.item.title, $0.item.author) }
    }
    private var podcastAddRows: [PodcastCopy] {
        plan.podcasts.copies.filter { $0.isAdd && matches($0.showTitle, $0.title, $0.destination) }
    }
    private var podcastUpdateRows: [PodcastCopy] {
        plan.podcasts.copies.filter { !$0.isAdd && matches($0.showTitle, $0.title, $0.destination) }
    }
    private var podcastRemovalRows: [PodcastRemoval] {
        plan.podcasts.removals.filter { matches($0.showTitle, $0.title, $0.path) }
    }
    private var podcastSkippedRows: [PodcastEpisode] {
        plan.podcasts.skipped.filter { matches($0.showTitle, $0.title) }
    }
    private var podcastUnplayableRows: [Unplayable<PodcastEpisode>] {
        plan.podcasts.unplayable.filter { matches($0.item.showTitle, $0.item.title) }
    }
    private var photoAddRows: [PhotoCopy] {
        plan.photos.copies.filter { $0.isAdd && matches($0.destination, $0.albumTitle) }
    }
    private var photoUpdateRows: [PhotoCopy] {
        plan.photos.copies.filter { !$0.isAdd && matches($0.destination, $0.albumTitle) }
    }
    private var photoRenameRows: [PhotoAlbumRename] {
        plan.photos.folderRenames.filter { matches($0.title, $0.folder.from, $0.folder.to) }
    }
    private var photoRemovalRows: [PhotoRemoval] {
        plan.photos.removals.filter { matches($0.path, $0.albumTitle) }
    }
    private var playlistOverLimitRows: [Playlist] {
        plan.playlistPlan.overLimit.filter { matches($0.name) }
    }

    /// Audiobooks to add, update, remove or that can't be synced, one row
    /// per book, for one part of the grouped list.
    @ViewBuilder
    private func audiobookSections(_ group: ListGroup) -> some View {
        let books = plan.audiobooks
        switch group {
        case .add:
            collapsibleSection("audiobookCopies", "Add Audiobooks", bookAddRows, of: books.booksToAdd, group: .add,
                               footer: books.note) { copy in
                row(copy.bookTitle, detail: copy.folder, symbol: "plus.circle", color: .green)
            }
        case .update:
            collapsibleSection("audiobookUpdates", "Update Audiobooks", bookUpdateRows, of: bookUpdateCount, group: .update,
                               footer: bookAdds.isEmpty ? books.note : nil) { copy in
                row(copy.bookTitle, detail: copy.folder, symbol: "arrow.triangle.2.circlepath", color: .blue)
            }
        case .remove:
            collapsibleSection("audiobookRemovals", "Remove Audiobooks", bookRemovalShown, of: books.booksToRemove,
                               group: .remove) { removal in
                row(removal.bookTitle,
                    detail: "\(removal.reason.explanation(player: player)) · \((removal.path as NSString).deletingLastPathComponent)",
                    symbol: "minus.circle", color: .red)
            }
        case .cantSync:
            collapsibleSection("audiobookSkipped", "Audiobooks That Can't Sync", bookSkippedRows, of: books.skipped.count,
                               group: .cantSync) { book in
                let tooBig = plan.fileSizeLimit.whySkipped(book)
                row(book.title, detail: tooBig?.reason ?? book.availability.audiobookReason,
                    symbol: tooBig == nil ? book.availability.symbolName : FileSizeLimit.symbolName, color: .orange)
            }
            collapsibleSection("audiobookUnplayable", "Audiobooks the \(player) Can't Play", bookUnplayableRows, of: books.unplayable.count,
                               group: .cantSync,
                               footer: plan.audiobooks.removals.contains { $0.reason == .cantPlay }
                                   ? "Copies already on the \(drive) are under Remove Audiobooks." : nil) { skipped in
                row(skipped.item.title, detail: skipped.why.reason, symbol: CantPlay.symbolName, color: .orange)
            }
        case .rename, .extraFiles:
            EmptyView()
        case .notes:
            if !isSearching, bookCopies.isEmpty, let text = books.note {
                Section { note(text) } header: { plainHeader("Audiobooks") }
            }
        }
    }

    /// Podcast episodes to add, update, remove or that can't be synced, one
    /// row per episode, e.g. "The Daily — The Election", for one part of
    /// the grouped list.
    @ViewBuilder
    private func podcastSections(_ group: ListGroup) -> some View {
        let podcasts = plan.podcasts
        let adds = podcasts.copies.filter(\.isAdd)
        switch group {
        case .add:
            collapsibleSection("podcastCopies", "Add Podcast Episodes", podcastAddRows, of: podcasts.episodesToAdd,
                               group: .add,
                               footer: podcasts.note) { copy in
                row("\(copy.showTitle) — \(copy.title)", detail: copy.destination, symbol: "plus.circle", color: .green)
            }
        case .update:
            collapsibleSection("podcastUpdates", "Update Podcast Episodes", podcastUpdateRows, of: podcasts.episodesToUpdate,
                               group: .update, footer: adds.isEmpty ? podcasts.note : nil) { copy in
                row("\(copy.showTitle) — \(copy.title)", detail: copy.destination,
                    symbol: "arrow.triangle.2.circlepath", color: .blue)
            }
        case .remove:
            collapsibleSection("podcastRemovals", "Remove Podcast Episodes", podcastRemovalRows, of: podcasts.removals.count,
                               group: .remove) { removal in
                row("\(removal.showTitle) — \(removal.title)",
                    detail: "\(removal.reason.explanation(player: player)) · \(removal.path)",
                    symbol: "minus.circle", color: .red)
            }
        case .cantSync:
            collapsibleSection("podcastSkipped", "Podcast Episodes That Can't Sync", podcastSkippedRows, of: podcasts.skipped.count,
                               group: .cantSync) { episode in
                let tooBig = plan.fileSizeLimit.whySkipped(episode)
                let reason = episode.isEmptyFile ? TrackAvailability.emptyFileReason : tooBig?.reason ?? episode.unsyncableReason
                row(episode.title, detail: [episode.showTitle, reason].compactMap { $0 }.joined(separator: " · "),
                    symbol: tooBig != nil ? FileSizeLimit.symbolName : episode.isProtected ? "lock"
                        : episode.isEmptyFile ? episode.cantSyncSymbolName : "video", color: .orange)
            }
            collapsibleSection("podcastUnplayable", "Podcast Episodes the \(player) Can't Play", podcastUnplayableRows, of: podcasts.unplayable.count,
                               group: .cantSync,
                               footer: podcasts.unplayable.contains { lost in
                                   podcasts.removals.contains { $0.title == lost.item.title && $0.showTitle == lost.item.showTitle }
                               } ? "Copies already on the \(drive) are under Remove Podcast Episodes." : nil) { skipped in
                row(skipped.item.title, detail: "\(skipped.item.showTitle) · \(skipped.why.reason)",
                    symbol: CantPlay.symbolName, color: .orange)
            }
        case .rename, .extraFiles:
            EmptyView()
        case .notes:
            if !isSearching, podcasts.copies.isEmpty, let text = podcasts.note {
                Section { note(text) } header: { plainHeader("Podcasts") }
            }
        }
    }

    /// Photos to add, update or remove, one row per photo per folder, and
    /// albums whose folder gets a new name (copies: Rename Songs, #351); with
    /// the notes, the player's limits (photos per grid, albums) and any
    /// note.
    @ViewBuilder
    private func photoSections(_ group: ListGroup) -> some View {
        let photos = plan.photos
        switch group {
        case .cantSync:
            EmptyView()
        case .add:
            collapsibleSection("photoCopies", "Add Photos", photoAddRows, of: photos.photosToAdd, group: .add) { copy in
                row((copy.destination as NSString).lastPathComponent, detail: copy.albumTitle ?? "All Photos",
                    symbol: "plus.circle", color: .green)
            }
        case .update:
            collapsibleSection("photoUpdates", "Update Photos", photoUpdateRows, of: photos.photosToUpdate,
                               group: .update) { copy in
                row((copy.destination as NSString).lastPathComponent, detail: copy.albumTitle ?? "All Photos",
                    symbol: "arrow.triangle.2.circlepath", color: .blue)
            }
        case .rename:
            collapsibleSection("photoAlbumRenames", "Rename Photo Albums", photoRenameRows, of: photos.folderRenames.count,
                               group: .rename) { rename in
                row(rename.title, detail: "\(rename.folder.from) → \(rename.folder.to)",
                    symbol: "pencil.circle", color: .blue)
            }
        case .remove:
            collapsibleSection("photoRemovals", "Remove Photos", photoRemovalRows, of: photos.removals.count,
                               group: .remove) { removal in
                row((removal.path as NSString).lastPathComponent,
                    detail: "\(removal.reason.explanation(player: player)) · \(removal.path)",
                    symbol: "minus.circle", color: .red)
            }
        case .extraFiles:
            EmptyView()
        case .notes:
            let limits = photos.limitLines(profile: preview.profile)
            if !isSearching, !limits.isEmpty || photos.note != nil {
                Section {
                    ForEach(limits, id: \.self) { line in
                        Label(line, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    }
                    if let text = photos.note { note(text) }
                } header: { plainHeader("Photos") }
            }
        }
    }

    /// The songs to remove: what QueueSync put there and you no longer
    /// sync or deleted from Music, removed without asking, as Finder does
    /// (#244, #322).
    @ViewBuilder
    private func removalSection(_ removals: [RemoveOperation]) -> some View {
        if !removals.isEmpty {
            let expanded = isExpanded("remove")
            Section {
                collapsibleRows(removals, expanded: expanded) { removal in
                    row(removal.entry.title,
                        detail: "\(removal.reason.explanation(player: player)) · \(removal.entry.path)",
                        symbol: "minus.circle", color: .red)
                }
            } header: {
                sectionHeader("Remove Songs", shown: removals.count, total: plan.removals.count, group: .remove, expanded: expanded)
            }
        }
    }

    /// Music on the card QueueSync didn't put there, in two groups (not put
    /// there by QueueSync, already in your library). Each group has one
    /// choice; only "Choose Individually" shows a pop-up on each album and
    /// song.
    @ViewBuilder
    private func cardOnlySection(_ items: [CardOnlyItem]) -> some View {
        if !items.isEmpty {
            let expanded = isExpanded("cardOnly")
            Section {
                if expanded.wrappedValue {
                    Text(cardOnlyTally)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    ForEach(CardOnlyGroup.allCases) { group in
                        let all = plan.cardOnly.filter { CardOnlyGroup($0) == group }
                        let shown = items.filter { CardOnlyGroup($0) == group }
                        if !shown.isEmpty {
                            cardOnlyGroup(group, all: all, shown: shown)
                        }
                    }
                } else {
                    collapsibleRows(items, expanded: expanded) { _ in EmptyView() }
                }
            } header: {
                sectionHeader("On \(driveTitle) Only", shown: items.count, total: plan.cardOnly.count, group: .extraFiles,
                              expanded: expanded)
            }
        }
    }

    /// e.g. "64 leave · 3 delete".
    private var cardOnlyTally: AttributedString {
        var text = AttributedString("\((plan.cardOnly.count - cardOnlyDeleteCount).formatted()) leave · ")
        var deletes = AttributedString("\(cardOnlyDeleteCount.formatted()) delete")
        if cardOnlyDeleteCount > 0 { deletes.foregroundColor = .red }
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
                    Text(isSearching ? "\(group.title) (\(shown.count.formatted()) of \(all.count.formatted()))"
                                     : "\(group.title) (\(all.count.formatted()))")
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
            Text(group.explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(CardOnlyAlbum.group(shown)) { album in
                cardOnlyAlbum(album, individually: individually)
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
        return Picker(group.title, selection: Binding(
            get: { choice },
            set: { newChoice in
                var choices = sync.options.cardOnlyChoices
                choices.setChoice(newChoice, for: group, items: plan.cardOnly)
                sync.options.setCardOnlyChoices(choices, items: plan.cardOnly)
                if newChoice == .individually { withAnimation(.snappy) { showsDetails = true } }
            })) {
            ForEach(CardOnlyAction.allCases) { Text($0.allTitle(on: driveTitle)).tag(CardOnlyChoices.GroupChoice.all($0)) }
            Divider()
            Text("Choose Individually").tag(CardOnlyChoices.GroupChoice.individually)
        }
        .labelsHidden()
        .fixedSize()
        // VoiceOver says the choice it shows, as for an AppKit pop-up,
        // with the group as its description (#109).
        .accessibilityLabel(groupChoiceTitle(group))
        .accessibilityHint(group.title)
    }

    /// An album row (or a song row, for a lone song). Its songs show when
    /// it's opened, or while filtering.
    @ViewBuilder
    private func cardOnlyAlbum(_ album: CardOnlyAlbum, individually: Bool) -> some View {
        if album.items.count == 1, let item = album.items.first {
            cardOnlySong(item, title: item.displayName, individually: individually, indent: 16)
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
                if individually { albumPicker(album) }
            }
            .padding(.leading, 16)
            if open {
                ForEach(album.items) { item in
                    cardOnlySong(item, title: album.artist == nil ? item.displayName : (item.title ?? item.displayName),
                                 individually: individually, indent: 40)
                }
            }
        }
    }

    /// One song: title and size, plus its own pop-up when choosing
    /// individually. The path is in the tooltip and the right-click menu.
    private func cardOnlySong(_ item: CardOnlyItem, title: String,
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
                    ForEach(CardOnlyAction.allCases) { Text($0.title(on: driveTitle)).tag($0) }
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
    private func albumPicker(_ album: CardOnlyAlbum) -> some View {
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
            ForEach(CardOnlyAction.allCases) { Text($0.title(on: driveTitle)).tag(CardOnlyAction?.some($0)) }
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

    /// A section header that opens and closes its section, e.g. "Add Songs"
    /// with "9,214" at the right end or, while filtering, "12 of 9,214", then
    /// the arrow.
    private func sectionHeader(_ title: String, shown: Int, total: Int, group: ListGroup,
                               expanded: Binding<Bool>) -> some View {
        Button {
            withAnimation(.snappy) { expanded.wrappedValue.toggle() }
        } label: {
            band(group) {
                titleWithCount(title, shown: shown, total: total)
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(expanded.wrappedValue ? 90 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Every section is open while filtering. Not `disabled`, which
        // dims the heading over the results.
        .allowsHitTesting(!isSearching)
        .help(expanded.wrappedValue ? "Hide this list" : "Show this list")
    }

    /// A section header that doesn't open and close, so it has no arrow,
    /// e.g. "Photos", or "Playlists That Can't Sync" with its count.
    private func plainHeader(_ title: String, count: (shown: Int, total: Int)? = nil, group: ListGroup = .notes) -> some View {
        band(group) {
            if let count { titleWithCount(title, shown: count.shown, total: count.total) } else { Text(title) }
        }
    }

    /// The title dark, the count gray at the right end: "9,214", or
    /// "12 of 9,214" when the filter hides some.
    @ViewBuilder
    private func titleWithCount(_ title: String, shown: Int, total: Int) -> some View {
        Text(title)
        Spacer(minLength: 8)
        Text(shown == total ? total.formatted() : "\(shown.formatted()) of \(total.formatted())")
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .fixedSize()
    }

    /// A heading's dark title on a pale full-width bar in its group's color,
    /// after a solid symbol in that color, so each list stands out and what
    /// happens shows at a glance. Corners as the counts table's rows. Row
    /// icons keep their own colors. Measured in a throwaway app: the bar
    /// lines up with the rows and stays pinned while its section scrolls,
    /// and the rows under it show through no more than at a stronger tint
    /// (an opaque layer below it loses the color in dark mode).
    private func band<Content: View>(_ group: ListGroup, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 6) {
            Image(systemName: group.headingSymbol)
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, group.headingColor)
                .accessibilityHidden(true)
            content()
        }
        .font(.headline)
        .foregroundStyle(.primary)
        .padding(.vertical, 7)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(group.headingColor.opacity(0.09)))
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
    /// - Parameter total: how many `items` has without the filter, for
    ///   "12 of 9,214" (#414). Worked out only while filtering.
    @ViewBuilder
    private func collapsibleSection<Item: Identifiable, Row: View>(_ id: String, _ title: String, _ items: [Item],
                                                                    of total: @autoclosure () -> Int, group: ListGroup, footer: String? = nil,
                                                                    @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        if !items.isEmpty {
            let expanded = isExpanded(id)
            let total = isSearching ? total() : items.count
            Section {
                collapsibleRows(items, expanded: expanded, row: row)
                if let footer, expanded.wrappedValue { note(footer) }
            } header: {
                sectionHeader(title, shown: items.count, total: total, group: group, expanded: expanded)
            }
        }
    }

    /// One playlist to write: its name, and where it goes or the name it
    /// had to take on the player.
    private func playlistRow(_ planned: PlannedPlaylist) -> some View {
        row(planned.playlist.name,
            detail: planned.nameWasChanged ? "Saved as “\(planned.nameOnDevice)” (shortened or renamed for the \(player))"
                                           : planned.path,
            symbol: planned.isNew ? "plus.circle" : "arrow.triangle.2.circlepath",
            color: planned.isNew ? .green : .blue)
    }

    /// Playlist files to add, update and remove (#244), then the limits
    /// and notes about every playlist written, under a grey Playlists
    /// heading as audiobooks, podcasts and photos have. The heading shows
    /// only with something to say: a limit, other playlist files, or the
    /// player's import step (#241; not what's true of every sync).
    @ViewBuilder
    private func playlistSections(_ group: ListGroup, writes: [PlannedPlaylist], removals: [PlaylistRemoval]) -> some View {
        let playlists = plan.playlistPlan
        let imports = preview.profile.importsPlaylists
        switch group {
        case .add:
            collapsibleSection("playlistAdds", "Add Playlists", writes.filter(\.isNew), of: shownPlaylistWrites.lazy.filter(\.isNew).count,
                               group: .add) { playlistRow($0) }
        case .update:
            collapsibleSection("playlistUpdates", "Update Playlists", writes.filter { !$0.isNew }, of: shownPlaylistWrites.lazy.filter { !$0.isNew }.count,
                               group: .update) { playlistRow($0) }
        case .remove:
            collapsibleSection("playlistRemovals", "Remove Playlists", removals, of: playlists.removals.count,
                               group: .remove,
                               footer: preview.profile.importsPlaylists
                                   ? "Removing a playlist's file doesn't remove a playlist you already imported; delete that on the \(player)."
                                   : nil) { removal in
                row((removal.path as NSString).lastPathComponent,
                    detail: "\(removal.reason.explanation(player: player)) · \(removal.path)",
                    symbol: "minus.circle", color: .red)
            }
        case .cantSync:
            // Counted under Can't Sync in the counts.
            let overLimit = playlistOverLimitRows
            if !overLimit.isEmpty, let maximum = preview.profile.playlists?.maximumCount {
                Section {
                    Label("The \(player) holds up to \(maximum) playlists. \(playlists.overLimit.count == 1 ? "This one" : "These \(playlists.overLimit.count)") won't be written: "
                          + overLimit.map(\.name).joined(separator: ", "),
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                } header: {
                    plainHeader("Playlists That Can't Sync", count: (overLimit.count, playlists.overLimit.count), group: .cantSync)
                }
            }
        case .rename, .extraFiles:
            EmptyView()
        case .notes:
            playlistNotes(playlists, imports: imports)
        }
    }

    /// The grey Playlists section, only for a player that imports
    /// playlists and only with playlists written: other playlist files it
    /// will import too, and its import step.
    @ViewBuilder
    private func playlistNotes(_ playlists: PlaylistPlan, imports: Bool) -> some View {
        if imports && !shownPlaylistWrites.isEmpty && !isSearching {
            Section {
                if playlists.otherPlaylistFiles > 0 {
                    Label("The \(player) also imports \(playlists.otherPlaylistFiles) playlist files QueueSync didn't write.",
                          systemImage: "info.circle")
                        .foregroundStyle(.secondary)
                }
                note(preview.profile.playlistImportStep)
            } header: {
                plainHeader("Playlists")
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

    /// - Parameter converted: "Converted to AAC 256 kbps" or "Resampled" under the path,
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
            if needsCheckAgain {
                Button("Cancel") { sync.close() }
                    .keyboardShortcut(.cancelAction)
                Button("Check Again") { checkAgain() }
                    .keyboardShortcut(.defaultAction)
            } else if isUpToDate {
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
            if !isUpToDate && !needsCheckAgain {
                Button(removeCountOnSync > 0 ? "Sync and Remove \(removeCountOnSync.formatted())" : "Sync") {
                    continueApplying()
                }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!assessment.canApply || isUpToDate)
            }
        }
    }
}

/// The notes under the counts table that have no column (conversions blue,
/// like Update; songs to forget grey). Whole items wrap to the next line;
/// none is squeezed or cut.
private struct NotesStrip: View {
    let items: [PreviewSummary.Item]

    private static func color(_ role: PreviewSummary.Role) -> AnyShapeStyle {
        switch role {
        case .convert: AnyShapeStyle(.blue)
        case .forget: AnyShapeStyle(.secondary)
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

/// A cover Ready to Sync lists under Remove Covers, with why it goes.
private struct CoverRemovalRow: Identifiable {
    let path: CardPath
    /// e.g. "Nothing synced is left in its folder".
    let reason: String
    var id: CardPath { path }

    /// Covers turned off, not used by the player or without artwork, then covers whose folder the sync empties
    /// (`SyncPlan.coversInEmptiedFolders`), in path order.
    static func rows(for plan: SyncPlan) -> [CoverRemovalRow] {
        (plan.coverRemovals.map {
            CoverRemovalRow(path: $0, reason: plan.reasonForRemoving(cover: $0))
        }
            + plan.coversInEmptiedFolders.map { CoverRemovalRow(path: $0, reason: "Nothing synced is left in its folder") })
            .sorted { SortKey.compare($0.path, $1.path) }
    }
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
            // "About 45 minutes remaining · 38 MB/s" (#399).
            Text(sync.secondsRemaining.map { TimeRemainingEstimator.describe($0, bytesPerSecond: sync.copyingSpeed) }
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
                text += " · then \(fileSizeText(Int64(progress.totalBytes))) to copy"
            }
            return text
        }
        if progress.isRemovingCovers {
            return "Removing cover \(min(progress.coverRemovalsDone + 1, progress.coverRemovalsTotal).formatted()) of \(progress.coverRemovalsTotal.formatted())"
        }
        if progress.isAddingCovers {
            return "Cover \(min(progress.coversDone + 1, progress.coversTotal).formatted()) of \(progress.coversTotal.formatted())"
        }
        var parts: [String] = []
        if progress.totalBytes > 0 {
            let about = progress.totalBytesIsEstimate ? "about " : ""
            parts.append("\(fileSizeText(Int64(progress.bytesCopied))) of \(about)\(fileSizeText(Int64(progress.totalBytes)))")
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

/// Says Q2 Sync can go, once the card took over its choices: with both
/// apps installed, both would sync the card.
private struct DeleteQ2SyncNote: View {
    let profile: DeviceProfile

    var body: some View {
        Label("Your \(profile.playerShortName) now syncs with QueueSync, so you can delete Q2 Sync.", systemImage: "info.circle")
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Result

/// The top of every window saying how a sync ended: the title, then the
/// player's name on a line of its own. The player that synced, even if
/// another is showing by now or it's been ejected (#285).
private struct ResultHeading: View {
    let title: String
    var symbol: String?
    var color: Color = .primary
    let playerName: String?

    init(title: String, playerName: String?) {
        self.title = title
        self.playerName = playerName
    }

    init(outcome: SyncOutcome, playerName: String?) {
        title = outcome.title
        self.playerName = playerName
        switch outcome {
        case .complete: (symbol, color) = ("checkmark.circle.fill", .green)
        case .problems: (symbol, color) = ("exclamationmark.triangle.fill", .orange)
        case .stopped: (symbol, color) = ("xmark.octagon.fill", .red)
        case .cancelled: (symbol, color) = ("stop.circle.fill", .orange)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if let symbol { Label(title, systemImage: symbol) } else { Text(title) }
            }
            .font(.title2.bold())
            .foregroundStyle(color)
            if let playerName {
                Text(playerName)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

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
            ResultHeading(outcome: results.outcome, playerName: sync.playerName)

            if isSeveralDrives {
                // One line per drive.
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(results.drives, id: \.volumeUUID) { drive in
                        HStack(alignment: .firstTextBaseline) {
                            Text(drive.driveName ?? "")
                                .bold()
                            // Not "up to date" when a library couldn't be read (#267).
                            Text(drive.report.map { $0.summary(profile: profile, saysCantSync: saysCantSync) }
                                 ?? (drive.unreadSources.isEmpty ? "Already up to date" : "Nothing else to sync"))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                Text(report.summary(profile: profile, saysCantSync: saysCantSync))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let cardOnlyReviewLine {
                Label(cardOnlyReviewLine, systemImage: "info.circle")
                    .fixedSize(horizontal: false, vertical: true)
            }
            // What the sync left out, said after every sync (#259).
            ForEach(Array(results.unreadSources.enumerated()), id: \.offset) { _, line in
                Label(line, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(finishNotes.enumerated()), id: \.offset) { _, note in
                Label(note, systemImage: "info.circle")
                    .fixedSize(horizontal: false, vertical: true)
            }

            if succeeded && sync.suggestsDeletingQ2Sync { DeleteQ2SyncNote(profile: profile) }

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
                let steps = profile.postSyncSteps(connection: sync.connection,
                                                  includePlaylists: results.reports.contains { $0.playlistsToImport > 0 },
                                                  includeCovers: coversChanged,
                                                  includeSongs: results.reports.contains { $0.added + $0.updated + $0.moved > 0 },
                                                  hidesEveryday: sync.hidesEverydaySteps)
                if !steps.isEmpty {
                    // One box, so the checkbox is plainly about the steps
                    // only (#290). Copies: Ready to Sync's choices.
                    VStack(alignment: .leading, spacing: 10) {
                        NumberedSteps(steps: steps)
                        if !sync.hidesEverydaySteps, let uuid = sync.deviceUUID {
                            // From the next sync: the steps stay in this window.
                            Toggle("Don't show these steps again", isOn: Binding(
                                get: { devices.hidesSyncSteps(uuid: uuid) },
                                set: { devices.setHidesSyncSteps($0, uuid: uuid) }))
                                .help("Steps for playlists and covers still show when they're needed.")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .calmBox()
                }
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
                Button("Show Logs in Finder") { NSWorkspace.shared.activateFileViewerSelecting([log]) }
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
                    .help("Check every file QueueSync put on the \(PlayerWording.drive(profile)) and fix damaged ones")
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
    /// automatic sync, or one without Ready to Sync (#247): otherwise
    /// you've just seen them in the preview. Not once the card is gone,
    /// since Sync can't show them then.
    private var cardOnlyReviewLine: String? {
        guard succeeded, sync.finishedWithoutPreview, isCardConnected else { return nil }
        return results.cardOnlyReviewLine(on: isSeveralDrives ? "the \(PlayerWording.name(profile))"
                                                              : "the \(PlayerWording.drive(profile))",
                                          howToReview: SyncReviewSetting.howToReview)
    }

    /// What Ready to Sync would have warned about (#247): only after a
    /// sync without it, since otherwise you've just seen it.
    private var finishNotes: [String] {
        guard succeeded, sync.finishedWithoutPreview else { return [] }
        return results.notes
    }

    /// Whether the summary says what can't be synced: `finishNotes` does,
    /// when it shows (#281).
    private var saysCantSync: Bool { !(succeeded && sync.finishedWithoutPreview) }

    /// `true` if this sync added or removed music album covers, so Cover
    /// Flow needs refreshing on the player. Book and show covers don't (#114).
    private var coversChanged: Bool { results.reports.contains { $0.albumCoversChanged > 0 } || report.albumCoversChanged > 0 }
}

// Why Ready to Sync removes each item, one short line under it, worded
// the same way for every kind: what isn't chosen, what's off, what's
// gone from the Mac.

extension RemoveOperation.Reason {

    /// Why the review sheet will remove a song, in words.
    func explanation(player: String) -> String {
        switch self {
        case .notChosen: "Not chosen"
        case .unchecked: "Unchecked in Music"
        case .cantPlay: "The \(player) can't play its format"
        case .musicOff: "Music is off for this \(player)"
        case .notInLibrary: "No longer in Music"
        }
    }
}

extension PlaylistRemoval.Reason {

    /// Why the review sheet will remove a playlist, in words.
    func explanation(player: String) -> String {
        switch self {
        case .notChosen: "Not chosen"
        case .notInLibrary: "No longer in Music"
        case .musicOff: "Music is off for this \(player)"
        case .renamed: "Has a new name"
        case .overLimit: "Over the playlist limit"
        }
    }
}

extension AudiobookRemoval.Reason {

    /// Why the review sheet will remove a book, in words.
    func explanation(player: String) -> String {
        switch self {
        case .notChosen: "Not chosen"
        case .notInBooks: "No longer in Apple Books"
        case .cantPlay: "The \(player) can't play its format"
        case .audiobooksOff: "Audiobooks are off for this \(player)"
        }
    }
}

extension PodcastRemoval.Reason {

    /// Why the review sheet will remove an episode, in words.
    func explanation(player: String) -> String {
        switch self {
        case .notDownloaded: "No longer in Podcasts"
        case .notTicked: "Not chosen"
        case .autoCopyOff: "Not chosen, and Automatically copy is off"
        case .notCovered: "No longer covered by Automatically copy"
        case .podcastsOff: "Podcasts are off for this \(player)"
        }
    }
}

extension PhotoRemoval.Reason {

    /// Why the review sheet will remove a photo, in words.
    func explanation(player: String) -> String {
        switch self {
        case .photosOff: "Photos are off for this \(player)"
        case .notInLibrary: "No longer in Photos"
        case .notFavorite: "Not a favorite, and Only favorites is on"
        case .hidden: "Hidden in Photos"
        case .notInAlbum: "No longer in its album (or now in an album’s folder)"
        case .albumNotChosen: "Album not chosen"
        case .notRecent: "No longer within Automatically include photos from"
        }
    }
}
