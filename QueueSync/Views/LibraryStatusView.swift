//
//  LibraryStatusView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The status box at the bottom of the sidebar, one per selection: the Music
//  library (loading, error, song counts by availability, the "Mac looks
//  empty" safety check), Apple Books, Podcasts, Photos, or one line per
//  source on a player's General tab. Each opens with a header saying the
//  numbers are the Mac's ("Music on This Mac", "On This Mac"), never the player's.
//
//  HOW IT FITS
//  Displayed at the bottom of the sidebar by `RootView`, which picks the box.
//  Reads the library models; only Try Again makes one read its library.
//

import SwiftUI

/// Sidebar footer summarizing the library's state.
struct LibraryStatusView: View {

    /// The model to summarise.
    let library: LibraryModel

    var body: some View {
        SidebarStatusBox(title: "Music on This Mac") {
            if let problem = library.readProblem {
                SidebarReadProblem(kind: .music, problem: problem) { await library.load() }
            } else {
                switch library.state {
                case .idle:
                    Label(library.access.status == .notAllowed ? "Music not allowed yet" : "Music library not read yet",
                          systemImage: "circle.dashed")
                        .foregroundStyle(.secondary)
                case .loading:
                    // Once songs are listed, the ring and the count (#216, #232),
                    // like the sync sheet's.
                    SidebarReadingStatus(title: "Reading Music…",
                                         count: library.readProgress?.countLine,
                                         fraction: library.readProgress?.fraction)
                case .failed:
                    EmptyView() // A `readProblem`, shown above.
                case .loaded:
                    loadedSummary
                }
            }
        }
    }

    /// Counts and health once a snapshot exists.
    @ViewBuilder
    private var loadedSummary: some View {
        if let snapshot = library.snapshot {
            let counts = snapshot.availabilityCounts
            // Playlist folders aren't playlists: they're never synced, and
            // the player page's Music tab doesn't count them either (#105).
            let playlists = snapshot.playlists.count { $0.kind != .folder }
            Text("\(pluralized(snapshot.tracks.count, "song")) · \(pluralized(playlists, "playlist"))")
                .fontWeight(.medium)

            // Show every category that isn't zero, e.g. "Not downloaded: 12".
            ForEach(TrackAvailability.allCases, id: \.self) { kind in
                if let count = counts[kind], count > 0 {
                    HStack {
                        Image(systemName: kind.symbolName).foregroundStyle(kind.tint)
                        Text("\(kind.shortName): \(count.formatted())")
                    }
                    .help(kind.explanation)
                }
            }

            HealthLabel(health: library.health)

            ReadTimeLabel(duration: library.lastLoadDuration)
        }
    }
}

/// The box at the bottom of the sidebar: a header naming where its numbers
/// come from, then the content (#246). Every box shows the Mac's own
/// libraries, never what's on the player, so every header says "on This Mac".
private struct SidebarStatusBox<Content: View>: View {

    /// e.g. "Music on This Mac"; just "On This Mac" on a player's General tab.
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Styled like the sidebar's own section headers.
            Text(title)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 8))
    }
}

/// Why a library can't be read or trusted: a red icon, the first sentence, then the
/// rest under it. The text isn't red: small red text on the box's grey is
/// hard to read.
private struct SidebarFailure: View {

    let message: String
    var symbol = "exclamationmark.triangle.fill"

    var body: some View {
        // The first sentence ends at the first full stop with text after it.
        let end = message.range(of: ". ")
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(.red)
            // No `fixedSize(vertical:)`: outside a scroll view it can make
            // the window ask for a huge minimum height (see
            // `CapacityBarView`). The box is already full width.
            VStack(alignment: .leading, spacing: 4) {
                Text(end.map { String(message[..<$0.lowerBound]) } ?? message)
                    .fontWeight(.medium)
                if let end {
                    Text(message[end.upperBound...])
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A library that can't be read, in one short line (#296): the box is
/// narrow. The full message is in the hover tip, and on the page beside it.
private struct SidebarReadProblem: View {

    let kind: ContentKind
    let problem: LibraryReadProblem
    /// Reads the library again.
    let retry: () async -> Void

    var body: some View {
        SidebarFailure(message: problem.boxText(for: kind))
            .help(problem.message)
        // With access off, reading again changes nothing until it's turned
        // on in System Settings; the page says where.
        if case .unreadable = problem {
            Button("Try Again") { Task { await retry() } }
                .controlSize(.small)
        }
    }
}

/// "OK to sync" in green, or the reason it can't be trusted. The
/// box's header already names the source (#246). Not "healthy": songs can
/// have missing files and still be fine to sync (#277).
private struct HealthLabel: View {

    let health: LibraryHealth?

    var body: some View {
        switch health {
        case .healthy?:
            Label("OK to sync", systemImage: "checkmark.shield")
                .foregroundStyle(.green)
        case .unsafe(let reason)?:
            SidebarFailure(message: reason, symbol: "xmark.shield")
        case nil:
            EmptyView()
        }
    }
}

/// "Read in 4s", the last line of every box (#317); nothing when the time
/// isn't known, as after a sync read the library itself.
private struct ReadTimeLabel: View {

    let duration: Duration?

    var body: some View {
        if let duration {
            Text(ReadTimeWording.text(duration))
                .foregroundStyle(.tertiary)
        }
    }
}

/// Sidebar footer for the Books browser: book count and size, and the
/// books that can't sync, by reason.
struct AudiobookStatusView: View {

    let model: AudiobookLibraryModel

    var body: some View {
        SidebarStatusBox(title: "Audiobooks on This Mac") {
            if let problem = model.readProblem {
                SidebarReadProblem(kind: .audiobooks, problem: problem) { await model.load() }
            } else if model.isReading {
                // Also while a list that's there is read again, like Music's (#317).
                // The ring and the count once books are listed (#235),
                // like Music's.
                SidebarReadingStatus(title: AudiobookReadProgress.title,
                                     count: model.readProgress?.countLine,
                                     fraction: model.readProgress?.fraction)
            } else {
                switch model.state {
                case .idle:
                    Label(model.source == nil ? "Apple Books not allowed yet" : "Apple Books not read yet",
                          systemImage: "circle.dashed")
                        .foregroundStyle(.secondary)
                case .loading, .failed:
                    EmptyView() // Reading, or a `readProblem`: shown above.
                case .loaded(let books):
                    let bytes = books.reduce(UInt64(0)) { $0 + $1.totalSize }
                    Text("\(pluralized(books.count, "audiobook")) · \(Int64(bytes).formatted(.byteCount(style: .file)))")
                        .fontWeight(.medium)
                    // Every reason a book can't sync that isn't zero.
                    ForEach(TrackAvailability.allCases.filter { $0 != .available }, id: \.self) { kind in
                        let count = books.count { $0.availability == kind }
                        if count > 0 {
                            HStack {
                                Image(systemName: kind.symbolName).foregroundStyle(kind.tint)
                                Text("\(kind.audiobookReason): \(count.formatted())")
                            }
                            .help(kind.audiobookExplanation)
                        }
                    }
                    HealthLabel(health: model.health)
                    ReadTimeLabel(duration: model.readDuration)
                }
            }
        }
    }
}

/// The sidebar's footer on Podcasts › Episodes: how many episodes are
/// downloaded, and how many can't sync and why.
struct PodcastStatusView: View {

    let model: PodcastLibraryModel

    var body: some View {
        SidebarStatusBox(title: "Podcasts on This Mac") {
            if let problem = model.readProblem {
                SidebarReadProblem(kind: .podcasts, problem: problem) { await model.load() }
            } else if model.isReading {
                // Also while a list that's there is read again, like Music's (#317).
                // The ring and the count once episode lengths are read
                // (#235), like Music's.
                SidebarReadingStatus(title: PodcastReadProgress.title,
                                     count: model.readProgress?.countLine,
                                     fraction: model.readProgress?.fraction)
            } else {
                switch model.state {
                case .idle:
                    Label(model.source == nil ? "Podcasts app not allowed yet" : "Podcasts app not read yet",
                          systemImage: "circle.dashed")
                        .foregroundStyle(.secondary)
                case .loading, .failed:
                    EmptyView() // Reading, or a `readProblem`: shown above.
                case .loaded(let shows):
                    let episodes = shows.flatMap(\.episodes)
                    let bytes = episodes.reduce(UInt64(0)) { $0 + $1.fileSize }
                    Text("\(pluralized(episodes.count, "podcast episode")) · \(Int64(bytes).formatted(.byteCount(style: .file)))")
                        .fontWeight(.medium)
                    Text(pluralized(shows.count, "show")).foregroundStyle(.secondary)
                    let video = episodes.count { $0.kind == .video && !$0.isProtected }
                    let protected = episodes.count(where: \.isProtected)
                    let empty = episodes.count(where: \.isEmptyFile)
                    if video > 0 {
                        Label("Video: \(video.formatted())", systemImage: "film")
                            .help("Video podcasts aren't synced.")
                    }
                    if protected > 0 {
                        Label("Protected: \(protected.formatted())", systemImage: "lock.fill")
                            .help("Protected episodes can't be copied.")
                    }
                    if empty > 0 {
                        Label("\(TrackAvailability.fileEmpty.shortName): \(empty.formatted())",
                              systemImage: TrackAvailability.fileEmpty.symbolName)
                            .help(TrackAvailability.emptyFileExplanation)
                    }
                    HealthLabel(health: model.health)
                    ReadTimeLabel(duration: model.readDuration)
                }
            }
        }
    }
}

/// The sidebar's footer on Photos › Albums: how many photos and albums
/// the Photos library has, and whether it could be read.
struct PhotoStatusView: View {

    let model: PhotoLibraryModel

    var body: some View {
        SidebarStatusBox(title: "Photos on This Mac") {
            if let problem = model.readProblem {
                SidebarReadProblem(kind: .photos, problem: problem) { await model.load() }
            } else if model.isReading {
                // Also while a list that's there is read again, like Music's (#317).
                SidebarReadingStatus(title: "Reading Photos…",
                                     count: model.readProgress?.countLine,
                                     fraction: model.readProgress?.fraction)
            } else {
                switch model.state {
                case .idle:
                    Label(model.source == nil ? "Photos not allowed yet" : "Photos not read yet",
                          systemImage: "circle.dashed")
                        .foregroundStyle(.secondary)
                case .loading, .failed:
                    EmptyView() // Reading, or a `readProblem`: shown above.
                case .loaded(let contents):
                    let albums = contents.albums.count { $0.kind == .user }
                    Text("\(pluralized(contents.assets.count, "photo")) · \(pluralized(albums, "album"))")
                        .fontWeight(.medium)
                    if case .allowed(limited: true) = model.access.status {
                        Label("Only the photos you picked", systemImage: "eye.slash")
                            .help("QueueSync can read only the photos you picked for it. Change this in System Settings › Privacy & Security › Photos.")
                    }
                    HealthLabel(health: model.health)
                    ReadTimeLabel(duration: model.readDuration)
                }
            }
        }
    }
}

/// The sidebar's footer on a player's General tab (its other tabs show that
/// kind's own box, #305): one line for each source this player syncs (Music,
/// Books, Podcasts, Photos), each with its own state and health.
/// Clicking a line shows that source's browser. It shows the sources'
/// state, not sync progress (the sync sheet shows that).
struct DeviceSourcesStatusView: View {

    /// The player whose sources are shown.
    let device: KnownDevice
    /// Its profile (which sources its player holds).
    let profile: DeviceProfile
    let library: LibraryModel
    let audiobooks: AudiobookLibraryModel
    let podcasts: PodcastLibraryModel
    let photos: PhotoLibraryModel
    let navigation: AppNavigation

    var body: some View {
        // The Mac's libraries, not what's on the player (#246).
        SidebarStatusBox(title: "On This Mac") {
            let settings = device.syncSettings
            // One line per kind that syncs on this card, in the registry's order.
            let syncing = ContentKind.allCases.filter { $0.syncs(settings, on: profile) }
            if syncing.isEmpty {
                Label("Nothing set to sync yet", systemImage: "circle.dashed")
                    .foregroundStyle(.secondary)
            }
            ForEach(syncing) { kind in
                switch kind {
                case .music: sourceLine(musicLine, to: .library(.artists))
                case .audiobooks: sourceLine(booksLine, to: .audiobooks)
                case .podcasts: sourceLine(podcastsLine, to: .podcasts)
                case .photos: sourceLine(photosLine, to: .photos)
                }
            }
        }
    }

    /// What one line says.
    private struct Line {
        var source: String
        var isReading = false
        /// The summary after the source name, e.g. "9,890 songs".
        var text: String
        var health: LibraryHealth?
        /// Why it can't be read, if it can't (Try Again is on the page).
        var problem: LibraryReadProblem?
        var readTime: Duration?

        /// Why it can't be trusted, if it can't.
        var unsafeReason: String? {
            if case .unsafe(let reason)? = health { return reason }
            return nil
        }
    }

    /// One clickable row: status icon, source name, count on the right.
    /// Health, read time and the full message of a library that can't be
    /// read are in the tooltip (#296). Why a library that was read can't be
    /// trusted shows underneath, as no page says it.
    private func sourceLine(_ line: Line, to item: SidebarItem) -> some View {
        Button {
            navigation.selection = item
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    statusIcon(line)
                        .frame(width: 14)
                    Text(line.source).fontWeight(.medium)
                    Spacer(minLength: 4)
                    Text(line.text)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let reason = line.unsafeReason {
                    // Not red, as in `SidebarFailure`: the line's icon is.
                    Text(reason)
                        .padding(.leading, 20)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(tooltip(line))
    }

    /// Spinner while reading, a green shield when it's OK to sync, red when
    /// something's wrong, a dashed circle before it's read.
    @ViewBuilder
    private func statusIcon(_ line: Line) -> some View {
        if line.isReading {
            ProgressView().controlSize(.mini)
        } else if line.problem != nil || line.unsafeReason != nil {
            Image(systemName: "xmark.shield").foregroundStyle(.red)
        } else if line.health == .healthy {
            Image(systemName: "checkmark.shield").foregroundStyle(.green)
        } else {
            Image(systemName: "circle.dashed").foregroundStyle(.secondary)
        }
    }

    /// e.g. "OK to sync. Read in 4s. Click to show Music."
    private func tooltip(_ line: Line) -> String {
        var parts: [String] = []
        if line.health == .healthy { parts.append("OK to sync.") }
        if let problem = line.problem { parts.append(problem.message) }
        if let readTime = line.readTime, !line.isReading {
            parts.append(ReadTimeWording.text(readTime) + ".")
        }
        parts.append("Click to show \(line.source).")
        return parts.joined(separator: " ")
    }

    private var musicLine: Line {
        var line = Line(source: "Music", text: "")
        if let problem = library.readProblem {
            line.text = problem.lineText
            line.problem = problem
            return line
        }
        switch library.state {
        case .idle:
            line.text = library.access.status == .notAllowed ? "not allowed yet" : "not read yet"
        case .loading:
            line.isReading = true
            line.text = library.snapshot.map { pluralized($0.tracks.count, "song") } ?? "reading…"
        case .failed:
            break // A `readProblem`.
        case .loaded:
            line.text = library.snapshot.map { pluralized($0.tracks.count, "song") } ?? ""
            line.health = library.health
            line.readTime = library.lastLoadDuration
        }
        return line
    }

    private var booksLine: Line {
        // "Audiobooks", as in the capacity bar beside it and the player page's
        // tab (#111); the count says "books", as Podcasts says "episodes".
        var line = Line(source: "Audiobooks", isReading: audiobooks.isReading, text: "")
        if let problem = audiobooks.readProblem {
            line.text = problem.lineText
            line.problem = problem
            return line
        }
        switch audiobooks.state {
        case .idle:
            line.text = audiobooks.source == nil ? "not allowed yet" : "not read yet"
        case .loading:
            line.text = "reading…"
        case .failed:
            break // A `readProblem`.
        case .loaded(let books):
            line.text = pluralized(books.count, "audiobook")
            line.health = audiobooks.health
            line.readTime = audiobooks.readDuration
        }
        return line
    }

    private var podcastsLine: Line {
        var line = Line(source: "Podcasts", isReading: podcasts.isReading, text: "")
        if let problem = podcasts.readProblem {
            line.text = problem.lineText
            line.problem = problem
            return line
        }
        switch podcasts.state {
        case .idle:
            line.text = podcasts.source == nil ? "not allowed yet" : "not read yet"
        case .loading:
            line.text = "reading…"
        case .failed:
            break // A `readProblem`.
        case .loaded(let shows):
            line.text = pluralized(shows.reduce(0) { $0 + $1.episodes.count }, "episode")
            line.health = podcasts.health
            line.readTime = podcasts.readDuration
        }
        return line
    }

    private var photosLine: Line {
        var line = Line(source: "Photos", isReading: photos.isReading, text: "")
        if let problem = photos.readProblem {
            line.text = problem.lineText
            line.problem = problem
            return line
        }
        switch photos.state {
        case .idle:
            line.text = photos.source == nil ? "not allowed yet" : "not read yet"
        case .loading:
            line.text = photos.readProgress.map { "reading… \($0.text)" } ?? "reading…"
        case .failed:
            break // A `readProblem`.
        case .loaded(let contents):
            line.text = pluralized(contents.assets.count, "photo")
            line.health = photos.health
            line.readTime = photos.readDuration
        }
        return line
    }
}

// MARK: - Why a library can't be read

// Music and Photos can be refused in System Settings. Apple Books and the
// Podcasts app can't: without access they're "not allowed yet".

private extension LibraryModel {
    /// Why Music can't be read, or `nil` if it can, or is being read (a
    /// refused library is tried again, see `load`).
    var readProblem: LibraryReadProblem? {
        if state == .loading { return nil }
        if access.status == .denied {
            // The state has no message before the first try.
            return .accessOff(message: LibraryError.accessRefused(underlying: "").localizedDescription)
        }
        if case .failed(let message) = state { return .unreadable(message: message) }
        return nil
    }
}

private extension AudiobookLibraryModel {
    /// Why Apple Books can't be read, if it can't.
    var readProblem: LibraryReadProblem? {
        return readError.map { .unreadable(message: $0) }
    }
}

private extension PodcastLibraryModel {
    /// Why the Podcasts app can't be read, if it can't.
    var readProblem: LibraryReadProblem? {
        return readError.map { .unreadable(message: $0) }
    }
}

private extension PhotoLibraryModel {
    /// Why Photos can't be read, if it can't. Refused, the state is `.idle`.
    var readProblem: LibraryReadProblem? {
        if access.status == .denied {
            return .accessOff(message: PhotoError.notAllowed.localizedDescription)
        }
        return readError.map { .unreadable(message: $0) }
    }
}

// MARK: - Presentation helpers for availability

extension TrackAvailability {

    /// A short label for lists, e.g. "Not downloaded".
    var shortName: String {
        switch self {
        case .available:    return "Files on this Mac"
        case .cloudOnly:    return "Not downloaded"
        case .drmProtected: return "Apple Music (protected)"
        case .fileMissing:  return "Missing file"
        case .fileEmpty:    return Self.emptyFileReason
        case .noAccess:     return "Needs access"
        case .unsupported:  return "Unsupported"
        }
    }

    /// A sentence for tooltips: what this kind means and whether it syncs.
    var explanation: String {
        switch self {
        case .available:
            return "Song files stored on this Mac. These are the songs QueueSync can copy to your player."
        case .cloudOnly:
            return "Your own songs that are in iCloud but not downloaded to this Mac. Download them in Music to sync them."
        case .drmProtected:
            return "Apple Music subscription songs (and old protected purchases). They're licensed for Apple's apps only, so they can't be copied to a player, even when downloaded."
        case .fileMissing:
            return "Music lists these songs, but their files aren't where it expects. Locate them in Music to sync them."
        case .fileEmpty:
            return Self.emptyFileExplanation
        case .noAccess:
            return "Outside your Music folder. QueueSync needs access to copy these songs: choose them for your player, then click Allow Access… on its Music tab."
        case .unsupported:
            return "Not an audio file your player can play."
        }
    }

    /// SF Symbol shown next to the label.
    var symbolName: String {
        switch self {
        case .available:    return "checkmark.circle.fill"
        case .cloudOnly:    return "icloud"
        case .drmProtected: return "lock.fill"
        case .fileMissing:  return "questionmark.folder"
        case .fileEmpty:    return "doc"
        case .noAccess:     return "hand.raised"
        case .unsupported:  return "nosign"
        }
    }

    /// Color for the symbol. The normal state is gray; color is kept
    /// for what needs attention.
    var tint: Color {
        switch self {
        case .available:    return .secondary
        case .cloudOnly:    return .blue
        case .drmProtected: return .orange
        case .fileMissing:  return .red
        case .fileEmpty:    return .red
        case .noAccess:     return .orange
        case .unsupported:  return .secondary
        }
    }

    /// `tint` for AppKit tables (`TableIcon`).
    var nsTint: NSColor {
        switch self {
        case .available:    return .secondaryLabelColor
        case .cloudOnly:    return .systemBlue
        case .drmProtected: return .systemOrange
        case .fileMissing:  return .systemRed
        case .fileEmpty:    return .systemRed
        case .noAccess:     return .systemOrange
        case .unsupported:  return .secondaryLabelColor
        }
    }
}

// MARK: - Shared wording and the "not read yet" placeholder

/// Words used wherever the Music library is read, so they stay consistent.
///
/// "Music library" means the library of the Music app on this Mac. It can
/// list Apple Music subscription songs and songs only in iCloud too, but
/// only song files stored on this Mac can be synced.
enum LibraryWording {

    /// Tooltip for Refresh Audiobooks.
    static let refreshAudiobooksHelp = "Re-read the audiobooks in Apple Books on this Mac. Only DRM-free audiobooks downloaded to this Mac can be copied to your player."

    /// Tooltip for Refresh Podcasts.
    static let refreshPodcastsHelp = "Re-read the episodes the Podcasts app has downloaded to this Mac. Only audio episodes that aren't protected can be copied to your player."

    /// Tooltip for Refresh Photos.
    static let refreshPhotosHelp = "Re-read the photos and albums in your Photos library."

    /// Tooltip for Refresh Music.
    static let refreshHelp = "Re-read the Music app's library on this Mac. Only song files stored on this Mac can be copied to your player, not Apple Music subscription songs."
}

/// Shown in place of the Music lists while there's no library to list
/// (`LibraryModel.listedSnapshot`), or it has no songs: Allow Access, how to
/// turn access on again, a spinner while reading, the error with Try Again, or
/// No Songs in Music.
struct LibraryNotReadView: View {

    /// The model being read.
    let library: LibraryModel

    /// On a player's Music tab, for its Turn Off Music button (#310); `nil`
    /// in the sidebar's browsers.
    var devices: DeviceMonitor?

    var body: some View {
        placeholder
            // Fill the space and center: in the Music tab's leading stack
            // it otherwise sits top left.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var placeholder: some View {
        // The access pages copy the Photos tab's and browser's.
        switch library.access.status {
        case .notAllowed:
            ContentUnavailableView {
                Label("Music from Your Music Library", systemImage: "music.note")
            } description: {
                Text("To list your music, allow QueueSync to read your Music library.")
            } actions: {
                SyncMessageButtons(kind: .music, devices: devices) {
                    Button("Allow Access to Music…") { Task { await library.allowAccess() } }
                        .buttonStyle(.borderedProminent)
                }
            }
        // Reading shows while Check Again tries.
        case .denied where library.state != .loading:
            ContentUnavailableView {
                Label("QueueSync Can't Read Your Music", systemImage: "music.note")
            } description: {
                Text("Turn on QueueSync in System Settings › Privacy & Security › Media & Apple Music.")
            } actions: {
                SyncMessageButtons(kind: .music, devices: devices) {
                    Button("Open System Settings…") { library.access.openPrivacySettings() }
                    Button("Check Again") { Task { await library.load() } }
                }
            }
        case .allowed, .denied:
            libraryMessage
        }
    }

    @ViewBuilder private var libraryMessage: some View {
        if case .failed(let message) = library.state {
            ContentUnavailableView {
                Label("Couldn't Read Music", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                SyncMessageButtons(kind: .music, devices: devices) {
                    Button("Try Again") { Task { await library.load() } }
                }
            }
        } else if library.listedSnapshot?.tracks.isEmpty == true {
            // Stays while Check Again reads.
            ContentUnavailableView {
                Label("No Songs in Music", systemImage: "music.note")
            } description: {
                Text("Add music in the Music app.")
            } actions: {
                SyncMessageButtons(kind: .music, devices: devices) {
                    Button("Check Again") { Task { await library.load() } }
                }
            }
        } else {
            // Like the other browsers' and tabs' (#317).
            ReadingProgressView(title: "Reading Music…", count: library.readProgress?.countLine,
                                fraction: library.readProgress?.fraction)
        }
    }
}
