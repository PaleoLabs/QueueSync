//
//  DevicePodcastsView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The player's Podcasts tab, like Finder's (#90): "Sync podcasts onto <player>",
//  "Automatically copy [rule] episodes of [all podcasts / selected
//  podcasts]", then a Shows | Episodes bar over one tick-box list, like
//  the Audiobooks tab's Authors | Books bar, with a search field.
//
//  HOW IT FITS
//  Shown by `DeviceView`. Changes are edits until Apply (the Sync bar
//  below every tab). Shows come from `PodcastLibraryModel`. Video and
//  protected episodes are listed dimmed with the reason. Episodes the rule
//  copies are ticked and dimmed; others can be ticked by hand (kept in
//  `PodcastSelection.episodeIDs`). Both lists are `ChecklistTableView`s.
//  The bar only shows when show ticks matter (selected podcasts, with
//  Automatically copy on); otherwise Episodes shows alone. QueueSync only
//  reads the Podcasts app, so episodes played on the player stay unplayed on
//  the Mac: the tab says so. Podcasts need Q2 Pod (its Library › Podcasts browses and
//  resumes them); on stock firmware the tab says so.
//

import SwiftUI

struct DevicePodcastsView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor

    @Environment(AutoSyncController.self) private var autoSync

    @State private var accessProblem: String?
    @State private var showingSkipped = false
    @State private var searchText = ""
    @State private var section: PodcastList = .shows

    /// The Shows | Episodes bar's sections.
    private enum PodcastList: String, CaseIterable, Identifiable {
        case shows = "Shows"
        case episodes = "Episodes"
        var id: Self { self }
    }

    private var model: PodcastLibraryModel { autoSync.podcasts }

    private var settings: PodcastSelection {
        devices.shownSyncSettings?.podcasts ?? connected.device.effectivePodcasts
    }

    var body: some View {
        Group {
            if connected.profile.podcasts == nil {
                KindNeedsFirmwareView(kind: .podcasts, profile: connected.profile,
                                      leftover: devices.cardLeftovers.first { $0.kind == .podcasts },
                                      driveRoot: connected.accessURL)
            } else {
                switch model.access.status {
                case .notAllowed:
                    allowView(message: "To list the episodes the Podcasts app has downloaded, allow QueueSync to read its folder.")
                case .unavailable(let message):
                    allowView(message: message)
                case .allowed:
                    showsView
                }
            }
        }
        // Fill the space below the tabs, so a message centers both ways;
        // lists fill it anyway (#162).
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await model.load() }
        .alert("Couldn't Allow Access", isPresented: Binding(get: { accessProblem != nil },
                                                             set: { if !$0 { accessProblem = nil } })) {
            Button("OK") { accessProblem = nil }
        } message: {
            Text(accessProblem ?? "")
        }
    }

    // MARK: - Access

    private func allowView(message: String) -> some View {
        SyncMessagePage(warning: offWarning) {
            ContentUnavailableView {
                Label("Podcasts from the Podcasts App", systemImage: "mic")
            } description: {
                Text(message)
            } actions: {
                SyncMessageButtons(kind: .podcasts, devices: devices) {
                    Button("Allow Access to Podcasts…") {
                        Task { accessProblem = await model.allowAccess() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    // MARK: - Shows

    @ViewBuilder
    private var showsView: some View {
        switch model.state {
        case .idle, .loading:
            PodcastReadProgressView(progress: model.readProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            SyncMessagePage(warning: offWarning) {
                ContentUnavailableView {
                    Label("Couldn't Read Podcasts", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    SyncMessageButtons(kind: .podcasts, devices: devices) {
                        Button("Try Again") { Task { await model.load() } }
                    }
                }
            }
        case .loaded(let shows) where shows.isEmpty:
            SyncMessagePage(warning: removalWarning(shows)) {
                ContentUnavailableView {
                    Label("No Episodes in Podcasts", systemImage: "mic")
                } description: {
                    Text("QueueSync syncs the episodes the Podcasts app has downloaded to this Mac. Download some episodes in the Podcasts app.")
                } actions: {
                    SyncMessageButtons(kind: .podcasts, devices: devices) {
                        Button("Check Again") { Task { await model.load() } }
                    }
                }
            }
        case .loaded(let shows):
            VStack(spacing: 0) {
                header(shows)
                VStack(spacing: 0) {
                    HStack {
                        if showsBar {
                            sectionPicker(shows)
                        }
                        Spacer()
                        FilterTextField(text: $searchText, prompt: "Search \(shownSection.rawValue)",
                                        field: .podcastsTab)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                    Divider()
                    if shownSection == .shows {
                        showsList(shows)
                    } else {
                        episodesList(shows)
                    }
                }
                // Like Finder: podcasts off dims everything below the box.
                .disabled(!settings.isEnabled)
                Divider()
                footer(shows)
            }
            .onChange(of: section) { searchText = "" }
        }
    }

    /// `true` when show ticks mean something: "selected podcasts" with
    /// Automatically copy on. Otherwise only Episodes shows, like the
    /// Audiobooks tab shows only Books under "All audiobooks".
    private var showsBar: Bool {
        settings.autoCopy && !settings.includesAll
    }

    /// The list that shows.
    private var shownSection: PodcastList {
        showsBar ? section : .episodes
    }

    /// The Shows | Episodes bar, with the number ticked in each, like the
    /// Audiobooks tab's Authors | Books bar. Episodes counts every box the
    /// list shows ticked: the rule's grey ticks and the hand ticks, so it
    /// agrees with the footer (#116); not ticks for episodes no longer
    /// downloaded. It stays with podcasts off, like the Books count (#357).
    private func sectionPicker(_ shows: [PodcastShow]) -> some View {
        let tickedEpisodes = settings.checkedIDs(in: shows).count
        let tickedShows = settings.showIDs.intersection(shows.map(\.id)).count
        return Picker("Section", selection: $section) {
            ForEach(PodcastList.allCases) { choice in
                let count = choice == .shows ? tickedShows : tickedEpisodes
                Text(count > 0 ? "\(choice.rawValue) (\(count))" : choice.rawValue).tag(choice)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }

    /// "Sync podcasts onto [player]", then Finder's "Automatically copy [rule]
    /// episodes of [all podcasts / selected podcasts]".
    private func header(_ shows: [PodcastShow]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Sync podcasts onto \(connected.device.name)", isOn: Binding(
                get: { settings.isEnabled },
                set: { on in devices.editSyncSettings { $0.podcasts.isEnabled = on } }))
                .toggleStyle(.checkbox)

            HStack(spacing: 6) {
                Toggle("Automatically copy", isOn: Binding(
                    get: { settings.autoCopy },
                    set: { on in devices.editSyncSettings { $0.podcasts.autoCopy = on } }))
                    .toggleStyle(.checkbox)
                    .help("Copies episodes by this rule, newest or oldest by release date. Episodes you choose by hand are copied too.")
                Picker("Episodes", selection: Binding(
                    get: { settings.rule },
                    set: { rule in devices.editSyncSettings { $0.podcasts.rule = rule } })) {
                    ForEach(Array(PodcastRule.menu.enumerated()), id: \.offset) { index, rule in
                        // Finder's menu: a line before unplayed and before new.
                        if index > 0 && rule.count == nil { Divider() }
                        Text(rule.title).tag(rule)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .help("Unplayed includes episodes you're partway through. New means not started.")
                Text("episodes of")
                Picker("Shows", selection: Binding(
                    get: { settings.includesAll },
                    set: { all in devices.editSyncSettings { $0.podcasts.includesAll = all } })) {
                    Text("all podcasts").tag(true)
                    Text("selected podcasts").tag(false)
                }
                .labelsHidden()
                .fixedSize()
            }
            .padding(.leading, 22)
            .disabled(!settings.isEnabled)

            if let warning = removalWarning(shows) {
                SyncSectionNote(text: warning, systemImage: "exclamationmark.triangle", color: .orange)
            } else {
                Text("Only episodes downloaded in the Podcasts app are listed.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help("Episodes you play on the \(connected.profile.playerShortName) aren't marked played on this Mac. Mark an episode played on this Mac or your iPhone: once the Podcasts app removes its download, the next sync can remove it from the \(connected.profile.playerShortName).")
            }
            // Like SyncSectionHeader's feature note (#180).
            if let note = connected.profile.featureNotes[.podcasts] {
                SyncSectionNote(text: note, systemImage: "info.circle")
                    .font(.callout)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    /// The orange note with podcasts off, if the card holds episodes QueueSync
    /// put there. A sync removes them without reading the Podcasts app (#312).
    private var offWarning: String? {
        !settings.isEnabled && hasQueueSyncEpisodes
            ? "Podcasts are off. The next sync removes the episodes QueueSync put on this card." : nil
    }

    /// The orange note when the next sync removes every episode QueueSync put on
    /// the card, by the same rule on every tab (`NothingToSync`), or `nil`.
    /// Not without a list, or one that can't be trusted: a sync leaves the card's
    /// alone then.
    private func removalWarning(_ shows: [PodcastShow]) -> String? {
        if let offWarning { return offWarning }
        guard model.health?.isHealthy == true else { return nil }
        let formats = AudioOutputChooser(profile: connected.profile, fileSizeLimit: connected.fileSizeLimit)
        return settings.nothingToSync(in: shows, formats: formats, records: devices.cardManifest?.podcasts ?? [:])
            .map { PlayerWording.nothingToSyncNote($0, "episodes") }
    }

    /// Each show with a tick box and its episode count. Ticking one lets
    /// the rule copy from it, including episodes downloaded later.
    @ViewBuilder
    private func showsList(_ shows: [PodcastShow]) -> some View {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        // By name with a leading "The" ignored, like the Episodes browser.
        let shown = shows.filter { query.isEmpty || $0.title.localizedStandardContains(query) }
            .sorted { SortKey.compare($0.title, $1.title) }
        if shown.isEmpty {
            ContentUnavailableView.search(text: searchText)
                // Fill the list's space so the footer stays at the bottom (#120).
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ChecklistTableView(
                rows: shown.map { show in
                    ChecklistRow(id: show.id, title: show.title, subtitle: nil,
                                 columns: [show.episodes.count.formatted()],
                                 sortValues: ["count": Double(show.episodes.count)],
                                 toolTip: show.author.map { "\(show.title), by \($0)" })
                },
                title: "Show",
                ticked: settings.showIDs.intersection(shown.map(\.id)),
                columns: [.count("Episodes")],
                isSortable: true,
                isEnabled: settings.canChooseItems) { id, isOn, isForAll in
                // ⌘-click: every show listed takes this box's new state.
                let ids = isForAll ? Set(shown.map(\.id)) : [id]
                devices.editSyncSettings { $0.podcasts.setTicked(isOn, ids: ids) }
            }
            // Rebuilt when the bar switches: the lists have different columns.
            .id(PodcastList.shows)
        }
    }

    /// Every episode with its show in a column, newest first across all
    /// shows (like the Books list's Author column; clicking the Show header
    /// groups them by show, newest first within each). Ones the rule copies
    /// are ticked and dimmed; the rest can be ticked by hand. Video
    /// and protected ones are dimmed with the reason.
    @ViewBuilder
    private func episodesList(_ shows: [PodcastShow]) -> some View {
        let shown = PodcastSearch.filter(shows, matching: searchText)
        if shown.isEmpty {
            ContentUnavailableView.search(text: searchText)
                // Fill the list's space so the footer stays at the bottom (#120).
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // The rule counts whole shows, not only episodes the search finds.
            // Its ticks stay with podcasts off, like the Books list's (#357).
            let ruleIDs = settings.ruleCheckedIDs(in: shows)
            let episodes = shown.flatMap(\.episodes)
                .sorted { ($0.published ?? .distantPast) > ($1.published ?? .distantPast) }
            let handTickable = episodes.filter { $0.canSync && !ruleIDs.contains($0.id) }.map(\.id)
            ChecklistTableView(
                rows: episodes.map { episodeRow($0, byRule: ruleIDs.contains($0.id)) },
                title: "Title",
                // The IDs the Episodes button counts, so the two agree: none for
                // an episode that can't be synced, like the Books list (#372).
                ticked: settings.checkedIDs(in: shows),
                columns: [.text("show", "Show"),
                          ChecklistColumn(id: "date", title: "Date", width: 105, minWidth: 95, maxWidth: 125),
                          ChecklistColumn(id: "length", title: "Length", width: 70, maxWidth: 90),
                          ChecklistColumn(id: "size", title: "Size", width: 70, maxWidth: 90)],
                isSortable: true,
                isEnabled: settings.canChooseItems,
                // Episodes can have notes, so the column always shows (#250).
                noteColumn: .words) { id, isOn, isForAll in
                // ⌘-click: every episode listed that can be ticked.
                let ids = isForAll ? Set(handTickable) : [id]
                devices.editSyncSettings { $0.podcasts.setTicked(isOn, episodes: ids) }
            }
            .id(PodcastList.episodes)
        }
    }

    private func episodeRow(_ episode: PodcastEpisode, byRule: Bool) -> ChecklistRow {
        let date = episode.published?.formatted(date: .abbreviated, time: .omitted) ?? ""
        let size = Int64(episode.fileSize).formatted(ByteCountFormatStyle(style: .file))
        var note: ChecklistRow.Note?
        if let reason = episode.unsyncableReason {
            note = .init(icon: TableIcon(symbol: episode.cantSyncSymbolName, color: .systemOrange,
                                         help: reason),
                         // Worded as the Music and Audiobooks tabs' (#250).
                         text: episode.isProtected ? TrackAvailability.drmProtected.reportDescription
                            : episode.isEmptyFile ? TrackAvailability.emptyFileReason : "Video")
        } else if let limit = connected.fileSizeLimit, limit.refuses(episode) {
            note = .init(icon: .tooBig(limit), text: limit.shortReason)
        } else if episode.playState == .played {
            note = .init(icon: TableIcon(symbol: "checkmark.circle", color: .secondaryLabelColor,
                                         help: "Played in the Podcasts app."),
                         text: "Played")
        } else if episode.playState == .inProgress {
            note = .init(icon: TableIcon(symbol: "circle.lefthalf.filled", color: .secondaryLabelColor,
                                         help: "Partway through in the Podcasts app."),
                         text: "In progress")
        }
        return ChecklistRow(id: episode.id, title: episode.title,
                            columns: [episode.showTitle, date, episode.lengthText, size],
                            sortValues: ["date": episode.published?.timeIntervalSinceReferenceDate ?? -.infinity,
                                         "length": episode.durationSeconds,
                                         "size": Double(episode.fileSize)],
                            note: note,
                            isEnabled: episode.canSync && !byRule,
                            toolTip: byRule ? "\(episode.title): chosen by the Automatically copy rule" : nil)
    }

    /// `true` if the card holds episodes QueueSync copied there.
    private var hasQueueSyncEpisodes: Bool {
        !(devices.cardManifest?.podcasts?.isEmpty ?? true)
    }

    private func footer(_ shows: [PodcastShow]) -> some View {
        let limit = connected.fileSizeLimit
        let picked = settings.episodes(from: shows)
        let chosen = picked.filter { limit?.refuses($0) != true }
        // Episodes in chosen shows that can't be copied (video, protected,
        // empty, or too big for the card).
        let skipped = settings.skipped(from: shows) + picked.filter { limit?.refuses($0) == true }
        let bytes = chosen.reduce(UInt64(0)) { $0 + $1.fileSize }
        // Like the Audiobooks tab's footer (#110).
        let seconds = chosen.reduce(0) { $0 + $1.durationSeconds }
        return HStack(spacing: 12) {
            Image(systemName: "mic").foregroundStyle(.secondary)
            Text(chosen.isEmpty ? PlayerWording.nothingChosen : pluralized(chosen.count, "podcast episode")).fontWeight(.medium)
            if seconds >= 60 {
                Text(Duration.seconds(seconds)
                        .formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2)))
                    .foregroundStyle(.secondary)
            }
            if !chosen.isEmpty {
                Text(Int64(bytes).formatted(ByteCountFormatStyle(style: .file))).foregroundStyle(.secondary)
                    .help(PlayerWording.sizeOnCardTip("podcast episodes"))
            }
            if !skipped.isEmpty {
                Button {
                    showingSkipped = true
                } label: {
                    Label("\(skipped.count.formatted()) can't be synced", systemImage: "exclamationmark.circle")
                }
                .buttonStyle(.link)
                .popover(isPresented: $showingSkipped, arrowEdge: .top) {
                    SkippedPodcastEpisodesView(episodes: skipped, fileSizeLimit: limit)
                }
            }
            Spacer()
            // Like the Music tab's (#128): the ticks the tab shows, so
            // shows ticked under "selected podcasts" stay while "all
            // podcasts" is on.
            // Only ticks with a row count: not shows or episodes no
            // longer downloaded (#175). It still clears those too.
            let clearsShows = !settings.includesAll && !settings.showIDs.isDisjoint(with: shows.map(\.id))
            let clearsEpisodes = !settings.episodeIDs.isDisjoint(with: shows.flatMap(\.episodes).map(\.id))
            if settings.isEnabled && (clearsShows || clearsEpisodes) {
                Button("Deselect All") {
                    devices.editSyncSettings {
                        if !$0.podcasts.includesAll { $0.podcasts.showIDs = [] }
                        $0.podcasts.episodeIDs = []
                    }
                }
                .help("Uncheck everything on this tab: shows and episodes. Episodes the Automatically copy rule picks stay. To uncheck only one list, ⌘-click a checkbox.")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

/// Popover listing downloaded episodes that can't be synced, and why.
struct SkippedPodcastEpisodesView: View {

    let episodes: [PodcastEpisode]
    /// What the card's format can hold: why one that could sync is here (#278).
    let fileSizeLimit: FileSizeLimit?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Some episodes can't be synced").font(.headline)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(episodes) { episode in
                        let tooBig = fileSizeLimit.whySkipped(episode)
                        Label("\(episode.showTitle): \(episode.title)"
                                + (episode.isEmptyFile ? ": \(TrackAvailability.emptyFileReason)" : tooBig.map { ": \($0.reason)" } ?? ""),
                              systemImage: tooBig == nil ? episode.cantSyncSymbolName : FileSizeLimit.symbolName)
                            .help(episode.unsyncableReason ?? "")
                    }
                }
            }
            .frame(maxHeight: 240)
            Text("Video podcasts aren't synced. Protected episodes, such as some from paid subscriptions, only play in Apple's apps.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
        .frame(width: 380)
    }
}
