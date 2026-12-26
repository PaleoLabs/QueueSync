//
//  DeviceAudiobooksView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The player's Audiobooks tab, like Finder's: "Sync audiobooks onto <player>",
//  then all audiobooks or only the ticked authors and books, from Apple
//  Books. Under "Selected", an Authors | Books bar and a search field sit
//  above the list, like the Music tab's Artists / Albums / Genres /
//  Playlists bar.
//
//  HOW IT FITS
//  Shown by `DeviceView`. Changes are edits until Apply (the Sync bar
//  below every tab), like the Music tab. Books come from
//  `AudiobookLibraryModel`; protected and not-downloaded books are listed
//  with the reason, and their tick boxes are dimmed.
//  Audiobooks need Q2 Pod (its Audiobooks row resumes books, has chapters
//  and keeps them out of music); on stock firmware the tab says so.
//

import SwiftUI

struct DeviceAudiobooksView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor

    @Environment(AutoSyncController.self) private var autoSync

    @State private var accessProblem: String?
    @State private var showingSkipped = false
    @State private var searchText = ""

    /// Which list shows under "Selected audiobooks".
    @State private var section: BookList = .authors

    /// The Authors | Books bar's choices.
    private enum BookList: String, CaseIterable, Identifiable {
        case authors = "Authors", books = "Books"
        var id: Self { self }
    }

    private var model: AudiobookLibraryModel { autoSync.audiobooks }

    private var settings: AudiobookSelection {
        devices.shownSyncSettings?.audiobooks ?? connected.device.effectiveAudiobooks
    }

    var body: some View {
        Group {
            if connected.profile.audiobooks == nil {
                KindNeedsFirmwareView(kind: .audiobooks, profile: connected.profile,
                                      leftover: devices.cardLeftovers.first { $0.kind == .audiobooks },
                                      driveRoot: connected.accessURL)
            } else {
                switch model.access.status {
                case .notAllowed:
                    allowView(message: "To list your audiobooks, allow QueueSync to read Apple Books' folder.")
                case .unavailable(let message):
                    allowView(message: message)
                case .allowed:
                    booksView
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
                Label("Audiobooks from Apple Books", systemImage: "book.closed")
            } description: {
                Text(message)
            } actions: {
                SyncMessageButtons(kind: .audiobooks, devices: devices) {
                    Button("Allow Access to Apple Books…") {
                        Task { accessProblem = await model.allowAccess() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    // MARK: - Books

    @ViewBuilder
    private var booksView: some View {
        switch model.state {
        case .idle, .loading:
            AudiobookReadProgressView(progress: model.readProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            SyncMessagePage(warning: offWarning) {
                ContentUnavailableView {
                    Label("Couldn't Read Apple Books", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    SyncMessageButtons(kind: .audiobooks, devices: devices) {
                        Button("Try Again") { Task { await model.load() } }
                    }
                }
            }
        case .loaded(let books) where books.isEmpty:
            // The note while the card still has books the next sync removes (#324).
            SyncMessagePage(warning: removalWarning(books)) {
                ContentUnavailableView {
                    Label("No Audiobooks in Apple Books", systemImage: "book.closed")
                } description: {
                    Text("Add DRM-free audiobooks (such as .m4b files) to Apple Books with File › Add to Library.")
                } actions: {
                    SyncMessageButtons(kind: .audiobooks, devices: devices) {
                        Button("Check Again") { Task { await model.load() } }
                    }
                }
            }
        case .loaded(let books):
            VStack(spacing: 0) {
                header(books)
                VStack(spacing: 0) {
                    HStack {
                        if !settings.includesAll {
                            sectionPicker(books)
                        }
                        Spacer()
                        FilterTextField(text: $searchText, prompt: "Search \(shownSection.rawValue)",
                                        field: .audiobooksTab)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                    Divider()
                    if shownSection == .authors {
                        authorsList(books)
                    } else {
                        booksList(books)
                    }
                }
                // Like Finder: audiobooks off dims everything below the box.
                .disabled(!settings.isEnabled)
                Divider()
                footer(books)
            }
            .onChange(of: section) { searchText = "" }
        }
    }

    /// The list that shows: the chosen one under "Selected", and the
    /// (dimmed) books under "All audiobooks".
    private var shownSection: BookList {
        settings.includesAll ? .books : section
    }

    /// The Authors | Books bar, with the number ticked in each, like the
    /// Music tab's section bar. Books counts every box the list shows
    /// ticked, including the grey ticks of books chosen through their
    /// author, as the Podcasts tab's Episodes does (#116), also with
    /// audiobooks off (#357). Authors counts only authors still in Apple
    /// Books (#175).
    private func sectionPicker(_ books: [Audiobook]) -> some View {
        let tickedBooks = settings.checkedBooks(in: books).count
        // Only authors with a book in Apple Books, which have a row (#175).
        let tickedAuthors = settings.authors.intersection(books.map(\.authorKey)).count
        return Picker("Section", selection: $section) {
            ForEach(BookList.allCases) { choice in
                let count = choice == .authors ? tickedAuthors : tickedBooks
                Text(count > 0 ? "\(choice.rawValue) (\(count))" : choice.rawValue).tag(choice)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }

    /// Each author with a tick box and their book count. Ticking one
    /// chooses every book by them, including books added later.
    @ViewBuilder
    private func authorsList(_ books: [Audiobook]) -> some View {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let shown = AudiobookAuthors.groups(for: books)
            .filter { query.isEmpty || $0.title.localizedStandardContains(query) }
        if shown.isEmpty {
            ContentUnavailableView.search(text: searchText)
                // Fill the list's space so the footer stays at the bottom (#120).
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ChecklistTableView(rows: shown.map {
                                   ChecklistRow(id: $0.id, title: $0.title, subtitle: nil,
                                                columns: [$0.trackIDs.count.formatted()],
                                                sortValues: ["count": Double($0.trackIDs.count)],
                                                // Unknown Author stays last, as in the Books browser.
                                                placeholderColumns: $0.id == AudiobookAuthors.idPrefix
                                                    ? [ChecklistTableView.Coordinator.nameColumn] : [])
                               },
                               title: "Author",
                               ticked: Set(shown.map(\.id).filter {
                                   settings.authors.contains(AudiobookAuthors.key(fromID: $0))
                               }),
                               columns: [.count("Books")],
                               isSortable: true,
                               isEnabled: settings.canChooseItems) { id, isOn, isForAll in
                // ⌘-click: every author shown takes this box's new state.
                let keys = Set((isForAll ? shown.map(\.id) : [id]).map(AudiobookAuthors.key(fromID:)))
                devices.editSyncSettings { $0.audiobooks.setTicked(isOn, authors: keys) }
            }
            // Rebuilt when the bar switches: the lists have different columns.
            .id(BookList.authors)
        }
    }

    /// Every book with a tick box, length, size and any problem. A book
    /// chosen through its ticked author is ticked and dimmed, like an
    /// episode the Podcasts tab's rule copies (#127).
    @ViewBuilder
    private func booksList(_ books: [Audiobook]) -> some View {
        let shown = filtered(books)
        let byAuthor = settings.includesAll ? [] : Set(shown.filter {
            $0.availability == .available && settings.authors.contains($0.authorKey)
        }.map(\.id))
        if shown.isEmpty {
            ContentUnavailableView.search(text: searchText)
                // Fill the list's space so the footer stays at the bottom (#120).
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // AppKit, not a SwiftUI `List`: the same checklist
            // as the player page's Music tab (see `ChecklistTableView`).
            ChecklistTableView(rows: shown.map { checklistRow($0, byAuthor: byAuthor.contains($0.id)) },
                               title: "Title",
                               ticked: Set(shown.filter(settings.isTicked).map(\.id)).union(byAuthor),
                               columns: [.text("author", "Author"),
                                         ChecklistColumn(id: "length", title: "Length", width: 70, maxWidth: 90),
                                         ChecklistColumn(id: "size", title: "Size", width: 70, maxWidth: 90)],
                               isSortable: true,
                               isEnabled: settings.canChooseItems,
                               // Books can have notes, so the column always shows (#250).
                               noteColumn: .words) { id, isOn, isForAll in
                // ⌘-click: every book shown takes this box's
                // new state, like the Music tab and Finder; books chosen
                // through their author stay as they are.
                let ids = isForAll ? Set(shown.map(\.id)).subtracting(byAuthor) : [id]
                devices.editSyncSettings { $0.audiobooks.setTicked(isOn, ids: ids, in: books) }
            }
            .id(BookList.books)
        }
    }

    /// "Sync audiobooks onto [player]", then all or selected, like Finder.
    private func header(_ books: [Audiobook]) -> some View {
        SyncSectionHeader(
            title: "Sync audiobooks onto \(connected.device.name)",
            isEnabled: Binding(get: { settings.isEnabled },
                               set: { on in devices.editSyncSettings { $0.audiobooks.isEnabled = on } }),
            choice: Binding(get: { settings.includesAll },
                            set: { all in devices.editSyncSettings { $0.audiobooks.includesAll = all } }),
            options: [
                SyncChoiceOption(label: "All audiobooks", value: true),
                SyncChoiceOption(label: "Selected audiobooks", value: false),
            ],
            featureNote: connected.profile.featureNotes[.audiobooks]) {
            if let warning = removalWarning(books) {
                SyncSectionNote(text: warning, systemImage: "exclamationmark.triangle", color: .orange)
            } else {
                Text("Only audiobooks downloaded to this Mac are listed.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .help("Apple Books doesn't list books that are only in iCloud. Download a book in Apple Books to sync it.")
            }
        }
    }

    /// The orange note with audiobooks off, if the card holds books QueueSync
    /// put there. A sync removes them without reading Apple Books (#312).
    private var offWarning: String? {
        !settings.isEnabled && hasQueueSyncBooks
            ? "Audiobooks are off. The next sync removes the books QueueSync put on this card." : nil
    }

    /// The orange note when the next sync removes every book QueueSync put on
    /// the card, by the same rule on every tab (`NothingToSync`), or `nil`.
    /// Not without a list, or one that can't be trusted: a sync leaves the card's
    /// alone then.
    private func removalWarning(_ books: [Audiobook]) -> String? {
        if let offWarning { return offWarning }
        guard !model.isListMissing, model.health?.isHealthy == true else { return nil }
        let formats = AudioOutputChooser(profile: connected.profile, fileSizeLimit: connected.fileSizeLimit)
        return settings.nothingToSync(in: books, formats: formats, records: devices.cardManifest?.audiobooks ?? [:])
            .map { PlayerWording.nothingToSyncNote($0, "books") }
    }

    /// `true` if the card holds audiobooks QueueSync copied there.
    private var hasQueueSyncBooks: Bool {
        !(devices.cardManifest?.audiobooks?.isEmpty ?? true)
    }

    /// The books matching the search text (title or author).
    private func filtered(_ books: [Audiobook]) -> [Audiobook] {
        AudiobookSearch.filter(books, matching: searchText)
    }

    /// A book as a checklist row: title, author, length, size, and why it
    /// can't be synced if it can't. One chosen through its author is dimmed.
    private func checklistRow(_ book: Audiobook, byAuthor: Bool) -> ChecklistRow {
        let length = book.durationSeconds >= 60
            ? Duration.seconds(book.durationSeconds)
                .formatted(.units(allowed: [.hours, .minutes], width: .narrow, maximumUnitCount: 2))
            : ""
        let size = Int64(book.totalSize).formatted(ByteCountFormatStyle(style: .file))
        let availability = book.availability
        var note: ChecklistRow.Note?
        if availability != .available {
            note = .init(icon: TableIcon(symbol: availability.symbolName, color: availability.nsTint,
                                         help: availability.audiobookExplanation),
                         text: availability.audiobookReason)
        } else if let limit = connected.fileSizeLimit, limit.refuses(book) {
            note = .init(icon: .tooBig(limit), text: limit.shortReason)
        } else if let rules = connected.profile.audiobooks, book.hasTooBigPart(for: rules) {
            note = .init(icon: TableIcon(symbol: "exclamationmark.triangle.fill", color: .systemOrange,
                                         help: "A file of this book is \(rules.maximumFileSizeText) or more. The \(connected.profile.playerShortName) can't play it; split the book into parts."),
                         text: "Too big to play")
        } else if let rules = connected.profile.audiobooks, book.hasLongPart(for: rules) {
            note = .init(icon: TableIcon(symbol: "exclamationmark.triangle", color: .systemOrange,
                                         help: "A file of this book is over about \(rules.longFileText). The \(connected.profile.playerShortName) may say it's too long to play; if it does, split it into parts."),
                         text: "May be too long")
        }
        return ChecklistRow(id: book.id, title: book.title,
                            columns: [book.displayAuthor, length, size],
                            sortValues: ["length": Double(book.durationSeconds), "size": Double(book.totalSize)],
                            placeholderColumns: book.authorKey.isEmpty ? ["author"] : [],
                            note: note,
                            isEnabled: availability == .available && !byAuthor,
                            toolTip: byAuthor ? "\(book.title): chosen through its author, \(book.displayAuthor)" : nil)
    }

    private func footer(_ books: [Audiobook]) -> some View {
        let limit = connected.fileSizeLimit
        let chosen = settings.books(from: books).filter { limit?.refuses($0) != true }
        // None with audiobooks off, as on the other tabs (#317).
        let skipped = books.filter {
            ($0.availability != .available || limit?.refuses($0) == true) && settings.isChosen($0)
        }
        let seconds = chosen.reduce(0) { $0 + $1.durationSeconds }
        let bytes = chosen.reduce(UInt64(0)) { $0 + $1.totalSize }
        return HStack(spacing: 12) {
            Image(systemName: "book.closed").foregroundStyle(.secondary)
            Text(chosen.isEmpty ? PlayerWording.nothingChosen : pluralized(chosen.count, "audiobook")).fontWeight(.medium)
            if seconds >= 60 {
                Text(Duration.seconds(seconds)
                        .formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2)))
                    .foregroundStyle(.secondary)
            }
            if !chosen.isEmpty {
                Text(Int64(bytes).formatted(ByteCountFormatStyle(style: .file))).foregroundStyle(.secondary)
                    .help(PlayerWording.sizeOnCardTip("audiobooks"))
            }
            if !skipped.isEmpty {
                Button {
                    showingSkipped = true
                } label: {
                    Label("\(skipped.count.formatted()) can't be synced", systemImage: "exclamationmark.circle")
                }
                .buttonStyle(.link)
                .popover(isPresented: $showingSkipped, arrowEdge: .top) {
                    SkippedAudiobooksView(books: skipped, fileSizeLimit: limit)
                }
            }
            Spacer()
            // Like the Music tab's (#128): only when a listed book or
            // author is ticked, not ticks for ones no longer in Apple
            // Books (#175). It still clears those too.
            let tickedListed = !settings.bookIDs.isDisjoint(with: books.map(\.id))
                || !settings.authors.isDisjoint(with: books.map(\.authorKey))
            if settings.isEnabled && !settings.includesAll && tickedListed {
                Button("Deselect All") {
                    devices.editSyncSettings {
                        $0.audiobooks.bookIDs = []
                        $0.audiobooks.authors = []
                    }
                }
                .help("Uncheck everything on this tab: authors and books. To uncheck only one list, ⌘-click a checkbox.")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

/// Popover listing chosen audiobooks that can't be synced, and why.
struct SkippedAudiobooksView: View {

    let books: [Audiobook]
    /// What the card's format can hold: why an available one is here (#278).
    let fileSizeLimit: FileSizeLimit?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Some audiobooks can't be synced").font(.headline)
            ForEach(books) { book in
                if let tooBig = fileSizeLimit.whySkipped(book) {
                    Label("\(book.title): \(tooBig.reason)", systemImage: FileSizeLimit.symbolName)
                        .foregroundStyle(.orange)
                } else {
                    Label("\(book.title): \(book.availability.audiobookReason)", systemImage: book.availability.symbolName)
                        .foregroundStyle(book.availability.tint)
                        .help(book.availability.audiobookExplanation)
                }
            }
            Text("Protected audiobooks, such as most from the Apple Books store, only play in Apple's apps.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
        .frame(width: 360)
    }
}

extension TrackAvailability {

    /// Why an audiobook can't be synced, in a few words.
    var audiobookReason: String {
        switch self {
        case .available:    return "Available"
        case .cloudOnly:    return "Not downloaded"
        case .drmProtected: return "Protected (DRM)"
        case .fileMissing:  return "Missing file"
        case .fileEmpty:    return Self.emptyFileReason
        case .noAccess:     return reportDescription // Never for a book: Books has its own access.
        case .unsupported:  return "Can't be read"
        }
    }

    /// A sentence for tooltips about an audiobook.
    var audiobookExplanation: String {
        switch self {
        case .available:
            return "Stored on this Mac and free to copy."
        case .cloudOnly:
            return "In Apple Books but not downloaded to this Mac. Download it in Apple Books to sync it."
        case .drmProtected:
            return "Protected (DRM), like most audiobooks bought in the Apple Books store. It only plays in Apple's apps, so it can't play on your player."
        case .fileMissing:
            return "Some of this book's files aren't on this Mac. Download it again in Apple Books."
        case .fileEmpty:
            return Self.emptyFileExplanation
        case .noAccess:
            return reportDescription
        case .unsupported:
            return "Its files couldn't be read as audio, or aren't in Apple Books' folder."
        }
    }
}
