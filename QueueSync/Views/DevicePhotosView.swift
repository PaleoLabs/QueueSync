//
//  DevicePhotosView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The player's Photos tab, shaped like Finder's iPod Photos tab: "Sync photos
//  onto <player>", where from (the Photos library; a chosen folder comes
//  later), all photos and albums or only the ticked ones, "Only
//  favorites", "Automatically include photos from", and the albums list.
//
//  HOW IT FITS
//  Shown by `DeviceView`. Changes are edits until Apply (the Sync bar
//  below every tab). Albums come from `PhotoLibraryModel`, access from
//  `PhotosAccess`. The list (`ChecklistTableView`) is in the sidebar's
//  Photos browser order: Favorites, Recently Added, Hidden, then Media
//  Types and My Albums under headings (folders flattened, the folder
//  shown under the title). "All photos and albums" ticks your own albums
//  only, plus photos in no album (loose in Photos/, so All Photos on the
//  the player shows everything). PhotoKit can't read People or Recently Deleted.
//  Photos need Q2 Pod; on stock firmware the tab says so.
//

import AppKit
import SwiftUI

struct DevicePhotosView: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor

    @Environment(AutoSyncController.self) private var autoSync

    @State private var searchText = ""

    private var model: PhotoLibraryModel { autoSync.photos }
    private var access: PhotosAccess { autoSync.photosAccess }

    private var settings: PhotoSelection {
        devices.shownSyncSettings?.photos ?? connected.device.effectivePhotos
    }

    /// How photos are copied, and how many an album shows.
    private var photosNote: String {
        let player = connected.profile.playerShortName
        let note = "Photos are copied sized for the \(player)'s screen, without location data."
        guard let most = connected.profile.photos?.maximumPerAlbum else { return note }
        return note + " The \(player) shows up to \(most.formatted()) photos per album."
    }

    var body: some View {
        Group {
            if connected.profile.photos == nil {
                KindNeedsFirmwareView(kind: .photos, profile: connected.profile,
                                      leftover: devices.cardLeftovers.first { $0.kind == .photos },
                                      driveRoot: connected.accessURL)
            } else {
                switch access.status {
                case .notAllowed:
                    SyncMessagePage(warning: offWarning) {
                        ContentUnavailableView {
                            Label("Photos from Your Photos Library", systemImage: "photo.on.rectangle")
                        } description: {
                            Text("To list your albums, allow QueueSync to read your Photos library.")
                        } actions: {
                            SyncMessageButtons(kind: .photos, devices: devices) {
                                Button("Allow Access to Photos…") { Task { await model.allowAccess() } }
                                    .buttonStyle(.borderedProminent)
                            }
                        }
                    }
                case .denied:
                    SyncMessagePage(warning: offWarning) {
                        ContentUnavailableView {
                            Label("QueueSync Can't Read Your Photos", systemImage: "photo.on.rectangle")
                        } description: {
                            Text("Access to Photos was turned off. Turn on QueueSync in System Settings › Privacy & Security › Photos.")
                        } actions: {
                            SyncMessageButtons(kind: .photos, devices: devices) {
                                Button("Open Privacy Settings…") { access.openPrivacySettings() }
                                Button("Check Again") { Task { await model.load() } }
                            }
                        }
                    }
                case .allowed:
                    albumsView
                }
            }
        }
        // Fill the space below the tabs, so a message centers both ways;
        // lists fill it anyway (#162).
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await model.load() }
    }

    // MARK: - Albums

    @ViewBuilder
    private var albumsView: some View {
        switch model.state {
        case .idle, .loading:
            PhotoReadProgressView(progress: model.readProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            SyncMessagePage(warning: offWarning) {
                ContentUnavailableView {
                    Label("Couldn't Read Photos", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    SyncMessageButtons(kind: .photos, devices: devices) {
                        Button("Try Again") { Task { await model.load() } }
                    }
                }
            }
        case .loaded(let library) where library.isEmpty:
            // As in the sidebar's Photos browser (#309). With photos on there's
            // no orange note: a sync leaves the card's photos alone (#324).
            SyncMessagePage(warning: offWarning) {
                ContentUnavailableView {
                    Label("No Photos in Photos", systemImage: "photo.on.rectangle")
                } description: {
                    Text("Your Photos library has no photos QueueSync can read. Videos aren't synced.")
                } actions: {
                    SyncMessageButtons(kind: .photos, devices: devices) {
                        Button("Check Again") { Task { await model.load() } }
                    }
                }
            }
        case .loaded(let library):
            // Worked out once per redraw, for the note and the footer.
            let wanted = PhotoPlanner.wantedKeys(library: library, selection: settings)
            VStack(spacing: 0) {
                header(library, wanted: wanted)
                VStack(spacing: 0) {
                    // No title beside the search field: like Audiobooks
                    // and Podcasts without their bar, it rides alone (#249).
                    HStack {
                        Spacer()
                        FilterTextField(text: $searchText, prompt: "Search Albums", field: .photosTab)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                    Divider()
                    albumList(library)
                }
                // Like Finder: photos off dims everything below the box.
                .disabled(!settings.isEnabled)
                Divider()
                footer(library, wanted: wanted ?? [:])
            }
        }
    }

    /// "Sync photos onto [player]", source, all or selected, and the options.
    private func header(_ library: PhotoLibraryContents, wanted: [String: PhotoAsset]?) -> some View {
        SyncSectionHeader(
            title: "Sync photos onto \(connected.device.name)",
            isEnabled: Binding(get: { settings.isEnabled },
                               set: { on in devices.editSyncSettings { $0.photos.isEnabled = on } }),
            choice: Binding(get: { settings.includesAll },
                            set: { all in devices.editSyncSettings { $0.photos.includesAll = all } }),
            options: [
                SyncChoiceOption(label: "All photos and albums", value: true),
                SyncChoiceOption(label: "Selected albums", value: false),
            ],
            featureNote: connected.profile.featureNotes[.photos]) {
            VStack(alignment: .leading, spacing: 6) {
                if Self.showsSourceMenu {
                    HStack(spacing: 6) {
                        Text("Copy photos from:")
                        sourceMenu
                    }
                }
                Picker("Automatically include photos from:", selection: Binding(
                    get: { settings.recentWindow },
                    set: { window in devices.editSyncSettings { $0.photos.recentWindow = window } })) {
                    Text("No photos").tag(PhotoRecentWindow?.none)
                    Divider()
                    ForEach(PhotoRecentWindow.allCases, id: \.self) { window in
                        Text(window.title.prefix(1).uppercased() + window.title.dropFirst())
                            .tag(PhotoRecentWindow?.some(window))
                    }
                }
                .fixedSize()
                .disabled(settings.includesAll)
                .help("Under Selected albums, also copies photos taken in this period, loose in the Photos folder, unless an album you chose already has them.")
                Toggle("Only favorites", isOn: Binding(
                    get: { settings.onlyFavorites },
                    set: { on in devices.editSyncSettings { $0.photos.onlyFavorites = on } }))
                    .toggleStyle(.checkbox)
                    .help("Copies only photos marked as favorites, within the albums chosen.")
            }
            .padding(.leading, 22)
            .disabled(!settings.isEnabled)
            if let offWarning {
                SyncSectionNote(text: offWarning, systemImage: "exclamationmark.triangle", color: .orange)
            } else if hasQueueSyncPhotos && settings.choosesNothing(in: library, wanted: wanted)
                        && model.health?.isHealthy == true {
                // Like the Music tab's (#311). Not when a sync would leave
                // the card's photos alone.
                SyncSectionNote(text: PlayerWording.nothingChosenNote("photos"),
                                systemImage: "exclamationmark.triangle", color: .orange)
            } else if access.status == .allowed(limited: true) {
                HStack {
                    SyncSectionNote(text: "QueueSync can only see the photos you picked for it.",
                                    systemImage: "info.circle")
                    Button("Change…") { access.openPrivacySettings() }
                }
            } else {
                Text(photosNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help("People and Recently Deleted can't be read by other apps, so they aren't listed.")
            }
        }
    }

    /// The orange note with photos off, if the card holds photos QueueSync put
    /// there. A sync removes them without reading the Photos library.
    private var offWarning: String? {
        !settings.isEnabled && hasQueueSyncPhotos
            ? "Photos are off. The next sync removes the photos QueueSync put on this card." : nil
    }

    /// Hidden while the Photos library is the only source: a menu with one
    /// choice says nothing. Kept so a folder source can bring it back.
    private static let showsSourceMenu = false

    /// Where photos come from. Only the Photos library for now. A pop-up
    /// menu like Finder's: Photos with its app icon and a tick, then
    /// "Choose Folder…" (not yet available, so it can't be picked).
    private var sourceMenu: some View {
        Picker("Copy photos from:", selection: .constant(0)) {
            Label { Text("Photos") } icon: { Image(nsImage: Self.photosAppIcon) }
                .tag(0)
            Divider()
            Text("Choose Folder… (Coming Later)")
                .tag(1)
                .selectionDisabled()
        }
        .labelsHidden()
        .fixedSize()
        .help("Copying photos from a folder instead of your Photos library is planned for a later version.")
    }

    /// The Photos app's icon at menu size (a generic photo icon if Photos
    /// can't be found).
    private static let photosAppIcon: NSImage = {
        let icon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Photos")
            .map { NSWorkspace.shared.icon(forFile: $0.path) }
            ?? NSImage(systemSymbolName: "photo.on.rectangle", accessibilityDescription: nil)
            ?? NSImage()
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }()

    /// `true` if the card holds photos QueueSync copied there.
    private var hasQueueSyncPhotos: Bool {
        !(devices.cardManifest?.photos?.isEmpty ?? true)
    }

    private func albumList(_ library: PhotoLibraryContents) -> some View {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let shown = query.isEmpty ? library.albums : library.albums.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.folderPath.contains { $0.localizedCaseInsensitiveContains(query) }
        }
        // The sidebar's Photos browser order: Favorites, Recently Added and
        // Hidden, then Media Types and My Albums under headings.
        let ordered = PhotoBrowserCache.listOrder(shown)
        let mediaTypes = ordered.filter { $0.kind == .mediaType }.map(\.id)
        let user = ordered.filter { $0.kind == .user }.map(\.id)
        var headings: [String: String] = [:]
        if let first = mediaTypes.first { headings[first] = "Media Types" }
        if let first = user.first { headings[first] = "My Albums" }
        return Group {
            if shown.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView("No Albums", systemImage: "photo.on.rectangle",
                                           description: Text(settings.includesAll
                                                             ? "Every photo in your library is copied, loose in the Photos folder."
                                                             : "Make albums in Photos to choose what to copy."))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentUnavailableView.search(text: searchText)
                        // Fill the list's space so the footer stays at the bottom (#120).
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                // AppKit, not a SwiftUI `List`: the same checklist as the
                // player page's Music tab (see `ChecklistTableView`).
                ChecklistTableView(rows: ordered.map(checklistRow), title: "Album",
                                   ticked: Set(ordered.filter(settings.isTicked).map(\.id)),
                                   headings: headings,
                                   columns: [.count("Photos")],
                                   isEnabled: !settings.includesAll,
                                   // Only a per-album limit gives albums a note
                                   // (an icon); then the column always shows (#250).
                                   noteColumn: connected.profile.photos?.maximumPerAlbum == nil
                                       ? .whenNeeded : .icons) { id, isOn, isForAll in
                    // ⌘-click: every album shown under the same heading
                    // takes the box's new state (all shown above them).
                    let ids: Set<String>
                    if !isForAll {
                        ids = [id]
                    } else if mediaTypes.contains(id) {
                        ids = Set(mediaTypes)
                    } else if user.contains(id) {
                        ids = Set(user)
                    } else {
                        ids = Set(ordered.map(\.id))
                    }
                    devices.editSyncSettings { $0.photos.setTicked(isOn, ids: ids) }
                }
            }
        }
    }

    /// An album as a checklist row: its kind's icon, title, the Photos
    /// folder it's in, a warning past the player's photos per grid, and
    /// its count.
    private func checklistRow(_ album: PhotoAlbum) -> ChecklistRow {
        let count = album.assetIDs.count
        let most = connected.profile.photos?.maximumPerAlbum
        let note = most.map { count > $0 } == true
            ? ChecklistRow.Note(icon: TableIcon(symbol: "exclamationmark.triangle", color: .systemOrange,
                                                help: "The \(connected.profile.playerShortName) shows only the first \(most ?? 0) photos of an album. All are copied."))
            : nil
        return ChecklistRow(id: album.id, title: album.title,
                            subtitle: album.folderPath.isEmpty ? nil : album.folderPath.joined(separator: " › "),
                            symbol: album.kind.symbolName, symbolHelp: album.kind.kindName,
                            columns: [count.formatted()], note: note,
                            toolTip: album.kind == .hidden ? "Hidden photos are copied only when you choose this album." : nil)
    }

    private func footer(_ library: PhotoLibraryContents, wanted: [String: PhotoAsset]) -> some View {
        // Photos already on the card count at their real size, like the
        // capacity bar; only the ones still to copy are estimated (#107).
        let size = PhotoPlanner.cardBytes(of: wanted.keys, records: devices.cardManifest?.photos ?? [:],
                                          copyBytes: connected.profile.photos.map(PhotoPlanner.estimatedCopyBytes) ?? 0)
        let sizeText = Int64(size.bytes).formatted(ByteCountFormatStyle(style: .file))
        return HStack(spacing: 12) {
            Image(systemName: "photo").foregroundStyle(.secondary)
            Text(wanted.isEmpty ? PlayerWording.nothingChosen : pluralized(wanted.count, "photo")).fontWeight(.medium)
            Text(wanted.isEmpty ? "" : size.estimated > 0 ? "about " + sizeText : sizeText)
                .foregroundStyle(.secondary)
                .help(size.estimated > 0
                      ? "Photos on the card count at their size there. The size of the \(pluralized(size.estimated, "photo")) still to copy is estimated: the copies are made as they're written to the card."
                      : "What these photos take on the card.")
            // No library total: the footer is about the player, and the
            // sidebar's On This Mac box has the library's (#249).
            Spacer()
            // Like the Music tab's (#128): only when a listed album is
            // ticked, not albums no longer in Photos (#175).
            if settings.isEnabled && !settings.includesAll
                && !settings.albumIDs.isDisjoint(with: library.albums.map(\.id)) {
                Button("Deselect All") {
                    devices.editSyncSettings { $0.photos.albumIDs = [] }
                }
                .help("Uncheck every album on this tab. To uncheck only one group, ⌘-click a checkbox.")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }
}
