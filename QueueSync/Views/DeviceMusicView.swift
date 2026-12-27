//
//  DeviceMusicView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The "Music" tab of the device page: "Sync music onto [player]", then
//  "All music" or tick individual artists, albums, genres and
//  playlists, like Finder's iPod sync. Under "All music" the
//  lists still show, every row ticked in grey (#249). A summary line shows
//  how many songs and bytes will sync and how many will be skipped
//  (cloud-only, protected, missing). Chosen songs outside the Music folder
//  get a line with Allow Access… (#284).
//
//  HOW IT FITS
//  Reads the library snapshot from `LibraryModel`, which the tab loads when
//  shown, with Music on or off (#274), if it hasn't been read. With no songs
//  to list, `LibraryNotReadView` takes the whole tab (#310). Changes are edits
//  through `DeviceMonitor.editSyncSettings`, saved only on Apply (see
//  `DeviceSyncBar`). `DeviceView` resolves the shown selection once and
//  passes it in, since the capacity bar below the tabs needs it too.
//

import SwiftUI

/// Choose what to sync to the player.
struct DeviceMusicView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor
    let library: LibraryModel

    /// The shown selection, resolved against the library by `DeviceView`.
    /// `nil` while the library hasn't been read.
    let resolved: ResolvedSelection?

    /// Which section's checkboxes are showing.
    @State private var section: BrowseCategory = .artists

    /// Text typed in the filter field.
    @State private var filterText = ""

    /// Controls the skipped-songs popover.
    @State private var showingSkipped = false

    /// Why the folder chosen with Allow Access… wasn't accepted, for an alert.
    @State private var accessProblem: String?

    /// Starts syncs the same way the menu bar does.
    @Environment(AutoSyncController.self) private var autoSync

    /// The shown selection: unapplied edits, or what's saved.
    private var selection: SyncSelection {
        devices.shownSyncSettings?.music ?? connected.device.effectiveSelection
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let snapshot = library.listedSnapshot, !snapshot.tracks.isEmpty, let resolved {
                header(snapshot: snapshot, resolved: resolved)
                content(snapshot: snapshot)
                    // Like Finder: music off dims everything below the box.
                    .disabled(!selection.isEnabled)
                Divider()
                summaryBar(resolved)
            } else {
                SyncMessagePage(warning: offWarning) {
                    LibraryNotReadView(library: library, devices: devices)
                }
            }
        }
        // Like the other tabs, but not again on every visit: a big library
        // takes a while, and Refresh Music and each sync re-read it.
        .task { if library.state != .loaded { await library.load() } }
        .alert("Couldn't Allow Access", isPresented: Binding(get: { accessProblem != nil },
                                                             set: { if !$0 { accessProblem = nil } })) {
            Button("OK") { accessProblem = nil }
        } message: {
            Text(accessProblem ?? "")
        }
    }

    // MARK: - Header

    /// "Sync music onto [player]", then entire library or selected items, like
    /// Finder, then a note.
    private func header(snapshot: LibrarySnapshot, resolved: ResolvedSelection) -> some View {
        SyncSectionHeader(
            title: "Sync music onto \(connected.device.name)",
            isEnabled: Binding(get: { selection.isEnabled },
                               set: { on in update { $0.isEnabled = on } }),
            choice: Binding(get: { selection.mode },
                            set: { mode in update { $0.mode = mode } }),
            options: [
                SyncChoiceOption(label: "All music", value: .entireLibrary),
                SyncChoiceOption(label: "Selected artists, albums, genres, and playlists", value: .selectedItems),
            ],
            // Music and playlists share this tab: either note shows (#180).
            featureNote: musicFeatureNote,
            featureNoteHelp: connected.profile.featureNoteDetails[.music]) {
            // "Sync only checked songs" (#89) is hidden: Apple's library
            // framework doesn't report Music's checkboxes (#217).
            headerNote(snapshot: snapshot, resolved: resolved)
        }
    }

    /// The player definition's notes for music and playlists, which share
    /// this tab (#180), or `nil` if it has none.
    private var musicFeatureNote: String? {
        let notes = [FeatureKey.music, .playlists].compactMap { connected.profile.featureNotes[$0] }
        return notes.isEmpty ? nil : notes.joined(separator: " ")
    }

    /// The note under the choices: a warning, else the standing line. Laid
    /// out at the longest note's size, so the list below doesn't jump when
    /// it changes.
    private func headerNote(snapshot: LibrarySnapshot, resolved: ResolvedSelection) -> some View {
        let warning: String? = if !selection.isEnabled {
            offWarning
        } else if library.health?.isHealthy == true,
                  let nothing = selection.nothingToSync(resolved, in: snapshot,
                                                        records: devices.cardManifest?.entries ?? [:]) {
            // Nothing to sync, with songs QueueSync put on the card: a sync
            // removes them, by the same rule on every tab. Ticks only for items
            // no longer in the library choose nothing (#175). On a new player nothing is chosen
            // yet either, but there's nothing to warn about: the standing
            // line shows (#241; the radio buttons say what to do). Not when
            // a sync would stop, as with the media folder missing (#309).
            PlayerWording.nothingToSyncNote(nothing, "songs")
        } else {
            nil
        }
        // Chosen songs outside the Music folder (#284). Comes before the
        // note above, as it has the fix.
        let needAccess = resolved.tracksNeedingAccess
        return ZStack(alignment: .topLeading) {
            // Holds the space of the longest notes so nothing moves.
            accessNote(needAccess.isEmpty ? snapshot.tracks : needAccess).hidden()
            ForEach([Self.offWarningText, PlayerWording.nothingToSyncNote(.cantSync, "songs")], id: \.self) {
                SyncSectionNote(text: $0, systemImage: "exclamationmark.triangle")
                    .hidden()
            }
            if !needAccess.isEmpty {
                accessNote(needAccess)
            } else if let warning {
                SyncSectionNote(text: warning, systemImage: "exclamationmark.triangle", color: .orange)
            } else {
                // The standing line, like the other player tabs' (#124).
                Text("Only songs in your Music library on this Mac are listed.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .help("QueueSync reads the Music library on this Mac. Songs that are only in iCloud are listed but aren't copied until you download them in Music; DRM-protected songs can't be copied.")
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The line about chosen songs QueueSync may not open yet, with the
    /// button that allows their drive or folder: the one with the most songs
    /// first. The line stays until each is allowed.
    private func accessNote(_ tracks: [Track]) -> some View {
        SyncSectionButtonNote(text: SongPlace.needsAccessNote(songs: tracks.count),
                              systemImage: "exclamationmark.triangle", color: .orange,
                              buttonTitle: "Allow Access…") {
            Task { accessProblem = await library.allowSongAccess(for: tracks) }
        }
    }

    /// The orange note with Music off, if the card holds songs QueueSync put
    /// there. Nothing happens until Apply and the next sync (#244).
    private var offWarning: String? {
        !selection.isEnabled && hasQueueSyncSongs ? Self.offWarningText : nil
    }

    private static let offWarningText = "Music is off. The next sync removes the songs and playlists QueueSync put on this card."

    // MARK: - Main content

    /// The section bar and the list. Under "All music" the list
    /// still shows, every row ticked in grey, like the Audiobooks tab under
    /// "All audiobooks" (#249).
    private func content(snapshot: LibrarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Worked out once per redraw, for the bar and the list.
            let byArtist = selection.albumsByArtist(in: snapshot)
            sectionPicker(ticks: isEntireLibrary ? nil : ticks(in: snapshot, byArtist: byArtist))
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            if section == .playlists, let note = PlayerWording.songsNotPlaylistNote(connected.profile),
               !section.groups(in: snapshot).isEmpty {
                SyncSectionNote(text: note, systemImage: "info.circle")
                    .font(.callout)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }
            // The line above the column header, like the other tabs'.
            Divider()
            checklist(snapshot: snapshot, byArtist: byArtist)
        }
    }

    /// The number ticked in each section. Albums counts the gray ticks too, as
    /// the Audiobooks tab's Books does.
    private func ticks(in snapshot: LibrarySnapshot, byArtist: Set<String>) -> SyncSelection.TickCounts {
        var ticks = selection.ticksInLibrary(snapshot)
        ticks.albums += byArtist.subtracting(selection.albumIDs).count
        return ticks
    }

    /// `true` under "All music": every row is synced, so the
    /// list shows them all ticked and can't be clicked.
    private var isEntireLibrary: Bool { selection.mode == .entireLibrary }

    // MARK: - Section picker and filter

    /// Segmented control for the four sections, plus a filter field.
    ///
    /// - Parameter ticks: The number ticked in each section, or `nil` for
    ///   plain titles (under "All music" the saved ticks aren't
    ///   used, so they aren't counted).
    private func sectionPicker(ticks: SyncSelection.TickCounts?) -> some View {
        HStack {
            Picker("Section", selection: $section) {
                ForEach(BrowseCategory.allCases) { category in
                    Text(sectionTitle(category, ticks: ticks)).tag(category)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Spacer()

            FilterTextField(text: $filterText, prompt: "Search \(section.rawValue)", field: .musicTab)
        }
        .onChange(of: section) { filterText = "" }
    }

    /// e.g. "Artists" or "Artists (3)" when some are ticked. Counts only
    /// ticks for items in the library, which have a row (#175).
    private func sectionTitle(_ category: BrowseCategory, ticks: SyncSelection.TickCounts?) -> String {
        guard let ticks else { return category.rawValue }
        let count: Int
        switch category {
        case .artists:   count = ticks.artists
        case .albums:    count = ticks.albums
        case .genres:    count = ticks.genres
        case .playlists: count = ticks.playlists
        }
        return count > 0 ? "\(category.rawValue) (\(count))" : category.rawValue
    }

    // MARK: - Checklist

    /// The checkbox list for the current section.
    @ViewBuilder
    private func checklist(snapshot: LibrarySnapshot, byArtist: Set<String>) -> some View {
        let rows = filteredRows(snapshot: snapshot)
        // Worked out once per redraw, not once per checkbox. Under "Entire
        // music library" every row is synced (every song, and every
        // playlist but folders, which have no row).
        // An album its artist brings is ticked and dimmed, like a book chosen
        // through its author (#317).
        let covered = section == .albums ? byArtist : []
        let ticked = isEntireLibrary ? Set(rows.map(\.id)) : tickedIDs(for: section).union(covered)
        if rows.isEmpty && filterText.trimmingCharacters(in: .whitespaces).isEmpty {
            // Nothing typed: the library has none, such as no playlists (#309).
            ContentUnavailableView("No \(section.rawValue)", systemImage: section.symbolName)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if rows.isEmpty {
            ContentUnavailableView.search(text: filterText)
                // Fill the list's space so the footer stays at the bottom (#120).
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // AppKit, not a SwiftUI `List`: plain reused rows however long
            // the list (see `ChecklistTableView`).
            ChecklistTableView(rows: rows.map { checklistRow($0, byArtist: covered.contains($0.id)) }, title: section.singularTitle, ticked: ticked,
                               columns: columns(for: section), isSortable: true,
                               isEnabled: selection.canChooseItems) { id, isOn, isForAll in
                // ⌘-click: every listed row takes this box's new state, as
                // in Finder's iPod sync, so items the filter hides are left
                // alone, and so are albums chosen through their artist.
                setTicked(isForAll ? rows.map(\.id).filter { !covered.contains($0) } : [id], isOn, in: section)
            }
            // Rebuilt per section: the sections have different columns.
            .id(section)
        }
    }

    /// The section's columns: an album's artist or a playlist's folder,
    /// then the song count.
    private func columns(for category: BrowseCategory) -> [ChecklistColumn] {
        switch category {
        case .albums:    [.text("detail", "Artist"), .count("Songs")]
        case .playlists: [.text("detail", "Folder"), .count("Songs")]
        case .artists, .genres: [.count("Songs")]
        }
    }

    /// A group as a checklist row: its name, its artist or folder (albums
    /// and playlists), and song count. An album chosen through its artist is
    /// dimmed.
    private func checklistRow(_ group: TrackGroup, byArtist: Bool) -> ChecklistRow {
        let count = group.trackIDs.count
        let hasDetail = section == .albums || section == .playlists
        return ChecklistRow(id: group.id, title: group.title,
                            columns: (hasDetail ? [group.subtitle ?? ""] : []) + [count.formatted()],
                            sortValues: ["count": Double(count)],
                            isEnabled: !byArtist,
                            toolTip: byArtist ? "\(group.title): chosen through its artist, \(group.subtitle ?? "")" : nil)
    }

    /// The current section's rows, filtered by the filter text.
    ///
    /// For playlists the group ID is `"playlist:<id>"`; we keep that
    /// format in the list and strip the prefix when saving.
    private func filteredRows(snapshot: LibrarySnapshot) -> [TrackGroup] {
        let rows = section.groups(in: snapshot).map { group -> TrackGroup in
            guard section == .playlists else { return group }
            // A playlist's folder goes in its Folder column.
            let playlistID = String(group.id.dropFirst("playlist:".count))
            let folderName = snapshot.playlists.first { $0.id == playlistID }?.parentID
                .flatMap { parent in snapshot.playlists.first { $0.id == parent }?.name }
            return TrackGroup(id: group.id, title: group.title, subtitle: folderName, trackIDs: group.trackIDs)
        }
        return rows.matching(filterText)
    }

    /// The saved IDs for a section, in the form the list rows use.
    private func tickedIDs(for category: BrowseCategory) -> Set<String> {
        switch category {
        case .artists:   return selection.artistIDs
        case .albums:    return selection.albumIDs
        case .genres:    return selection.genreIDs
        case .playlists: return Set(selection.playlistIDs.map { "playlist:\($0)" })
        }
    }

    /// Ticks or unticks rows and saves the selection once.
    ///
    /// - Parameters:
    ///   - rowIDs: The rows' group IDs (`"playlist:<id>"` for playlists).
    ///   - isOn: The new state.
    ///   - category: The section the rows are in.
    private func setTicked(_ rowIDs: [String], _ isOn: Bool, in category: BrowseCategory) {
        update { selection in
            switch category {
            case .artists:   selection.artistIDs.toggle(rowIDs, on: isOn)
            case .albums:    selection.albumIDs.toggle(rowIDs, on: isOn)
            case .genres:    selection.genreIDs.toggle(rowIDs, on: isOn)
            case .playlists:
                selection.playlistIDs.toggle(rowIDs.map { String($0.dropFirst("playlist:".count)) }, on: isOn)
            }
        }
    }

    /// `true` if the card holds songs QueueSync put there. Then an empty
    /// selection is a real choice (remove them all); otherwise there's
    /// nothing to sync yet.
    private var hasQueueSyncSongs: Bool { devices.cardHasQueueSyncSongs }

    /// Changes the shown selection. Saved only on Apply.
    ///
    /// - Parameter change: A closure that edits a copy of the selection.
    ///   `inout` lets the closure modify the copy in place.
    private func update(_ change: (inout SyncSelection) -> Void) {
        devices.editSyncSettings { change(&$0.music) }
    }

    // MARK: - Summary bar

    /// "1,234 songs · 8.2 GB · 32 skipped" plus Deselect All. The Sync,
    /// Revert and Apply buttons are in `DeviceSyncBar`, below the tabs.
    private func summaryBar(_ resolved: ResolvedSelection) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .foregroundStyle(.secondary)
            Text(resolved.tracksToSync.isEmpty ? PlayerWording.nothingChosen : pluralized(resolved.tracksToSync.count, "song"))
                .fontWeight(.medium)
            // Total playing time, e.g. "3d 4h" or "2h 35m".
            if resolved.totalDurationSeconds >= 60 {
                Text(Duration.seconds(resolved.totalDurationSeconds)
                        .formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2)))
                    .foregroundStyle(.secondary)
            }
            Text(resolved.tracksToSync.isEmpty ? "" : (resolved.isSizeEstimated ? "about " : "")
                 + Int64(resolved.cardBytes).formatted(ByteCountFormatStyle(style: .file)))
                .foregroundStyle(.secondary)
                .help(resolved.convertedBytes == nil
                      ? PlayerWording.sizeOnCardTip("songs")
                      : PlayerWording.sizeOnCardTip("songs") + " Converted songs count at their size on the card, or an estimate until they're copied; \(Int64(resolved.totalBytes).formatted(ByteCountFormatStyle(style: .file))) on your Mac.")
            // Not on a player that gets only their songs (#306).
            if !resolved.playlists.isEmpty, connected.profile.playlists != nil {
                Text(pluralized(resolved.playlists.count, "playlist")).foregroundStyle(.secondary)
            }

            if resolved.cantSyncCount > 0 {
                Button {
                    showingSkipped = true
                } label: {
                    Label("\(resolved.cantSyncCount.formatted()) can't be synced",
                          systemImage: "exclamationmark.circle")
                }
                .buttonStyle(.link)
                .popover(isPresented: $showingSkipped, arrowEdge: .top) {
                    SkippedSummaryView(resolved: resolved)
                }
            }

            if !resolved.uncheckedTracks.isEmpty {
                Text("\(resolved.uncheckedTracks.count.formatted()) unchecked in Music")
                    .foregroundStyle(.secondary)
                    .help("Left out because their checkbox is cleared in the Music app. Turn off Sync only checked songs to include them.")
            }

            Spacer()

            // Only ticks with a row count (#175); Deselect All still
            // clears the others too.
            if selection.canChooseItems,
               let snapshot = library.snapshot, selection.ticksInLibrary(snapshot).total > 0 {
                Button("Deselect All") {
                    // Clears the ticks only; the checkboxes above stay as they are.
                    update {
                        $0 = SyncSelection(isEnabled: $0.isEnabled, mode: .selectedItems,
                                           onlyChecked: $0.onlyChecked)
                    }
                }
                .help("Uncheck everything on this tab: artists, albums, genres and playlists. To uncheck only one list, ⌘-click a checkbox.")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

/// Popover explaining which selected songs can't be synced, and why.
struct SkippedSummaryView: View {

    let resolved: ResolvedSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Some selected songs can't be synced")
                .font(.headline)
            ForEach(TrackAvailability.allCases, id: \.self) { kind in
                if let count = resolved.skippedCounts[kind] {
                    if kind == .available, let tooBig = resolved.fileSizeLimit {
                        Label("\(tooBig.reason): \(count.formatted())", systemImage: FileSizeLimit.symbolName)
                            .foregroundStyle(.orange)
                    } else if kind == .noAccess {
                        // One line for each drive or folder.
                        ForEach(SongPlace.counts(of: resolved.tracksNeedingAccess), id: \.place) { group in
                            Label("\(group.place.needsAccessReason): \(group.count.formatted())", systemImage: kind.symbolName)
                                .foregroundStyle(kind.tint)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Label("\(kind.reportDescription): \(count.formatted())", systemImage: kind.symbolName)
                            .foregroundStyle(kind.tint)
                    }
                }
            }
            ForEach(resolved.unplayableCounts, id: \.reason) { group in
                Label("\(group.reason): \(group.count.formatted())", systemImage: CantPlay.symbolName)
                    .foregroundStyle(.orange)
            }
            if resolved.skippedCounts[.cloudOnly] != nil {
                Text("QueueSync never downloads songs from iCloud. To include cloud songs, download them in Music first.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !resolved.unplayableTracks.isEmpty {
                Text("Songs the player can't play aren't copied, and copies already on the card are removed at the next sync. The player's audio formats are in Settings › Custom Players.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding()
        .frame(width: 320)
    }
}

extension Set {
    /// Inserts or removes elements depending on `on`. Makes checkbox
    /// code read naturally: `ids.toggle(clicked, on: isChecked)`.
    mutating func toggle(_ elements: [Element], on: Bool) {
        if on { formUnion(elements) } else { subtract(elements) }
    }
}

/// The device page's last resolved selection and capacity estimate. Working
/// them out goes through every song in the library and on the card, so
/// they're kept until something they depend on changes. A class held in
/// `@State`: updating it doesn't redraw the view.
final class MusicTabCache {

    /// Everything the values depend on.
    struct Key: Equatable {
        var selection: SyncSelection
        var libraryLoad: Int
        var trackCount: Int
        var manifestSavedAt: Date?
        var manifestCount: Int?
        /// Still reading vs couldn't be read: both have no manifest (#173).
        var record: CapacityEstimate.Record
        /// Changes with the files missing from the card (#397).
        var cardListingID: Int
        var totalBytes: Int64
        var freeBytes: Int64
        var cardReadable: Bool
        var audiobooks: [Audiobook]?
        var audiobookSettings: AudiobookSelection?
        var podcasts: [PodcastShow]?
        var podcastSettings: PodcastSelection?
        /// `PhotoLibraryModel.loadCount`, not the library (big to compare).
        var photoLoad: Int?
        var photoSettings: PhotoSelection?
        /// The player's audio formats (a custom player's can change).
        var playableFormats: [AudioFormat]
        /// The General tab's conversion settings (#14, #118).
        var conversion: MusicConversion
        /// What the card's format can hold (#278).
        var fileSizeLimit: FileSizeLimit?
    }

    private var key: Key?
    private var stored: (ResolvedSelection, CapacityEstimate)?

    /// The kept values if `key` matches, else `make()`'s (then kept).
    func values(for key: Key, _ make: () -> (ResolvedSelection, CapacityEstimate))
        -> (ResolvedSelection, CapacityEstimate) {
        if key == self.key, let stored { return stored }
        let made = make()
        self.key = key
        stored = made
        return made
    }
}
