//
//  CustomPlayerWizard.swift
//  QueueSync › Views
//
//  PURPOSE
//  The custom player wizard: a few short pages that describe a player
//  QueueSync doesn't know, then save it (docs/PLAYERS.md §9). Also edits a
//  saved custom player.
//
//  HOW IT FITS
//  Opened from the setup sheet's "Other… (set up a new player)" and
//  "Other or modified firmware…" (a copy of that built-in player's first
//  firmware, then Start From's "Based on" choices, docs/PLAYERS.md §8.1),
//  and from Settings › Custom Players (New…,
//  Edit…). The pages edit a `CustomPlayerDraft`;
//  Review shows the checker's problems and, when editing a player a card
//  uses, what changes at the next sync (`CustomPlayerChanges`). Saving goes
//  through `DeviceMonitor.saveCustomPlayer`.
//
//  LOOK
//  Copies `NewDeviceSheet`: icon and title at the top, the page below,
//  buttons at the bottom right, 460 points wide.
//

import SwiftUI

/// Sets up a new custom player, or edits one.
struct CustomPlayerWizard: View {

    let devices: DeviceMonitor

    /// The saved player being edited, or `nil` for a new one.
    let editing: PlayerDefinition?

    /// The built-in player whose unlisted firmware this new player
    /// describes, or `nil`.
    let otherFirmwareOf: PlayerDefinition?

    /// Called with the player's ID once it's saved.
    let onSaved: (PlayerID) -> Void

    @Environment(\.dismiss) private var dismiss

    /// The wizard's answers.
    @State private var draft: CustomPlayerDraft

    /// The page shown.
    @State private var page = Page.name

    /// The player picked on Start From, or `nil` for a blank player.
    @State private var startPlayer: PlayerID?

    /// Which firmware of a built-in `startPlayer`.
    @State private var startFirmware: FirmwareID?

    /// For "Other or modified firmware…", while Start From shows that
    /// player: the "Based on" choice picked (a `BasedOnChoice` ID, #48).
    @State private var basedOnID = ""

    /// Why saving failed, if it did.
    @State private var saveError: String?

    /// Focuses the name field, selecting the suggested name.
    @FocusState private var nameFocused: Bool

    /// - Parameters:
    ///   - editing: A saved custom player to edit.
    ///   - otherFirmwareOf: For a new player, the built-in player running
    ///     firmware QueueSync doesn't list: the wizard starts from its first
    ///     firmware and suggests a name to type over.
    init(devices: DeviceMonitor, editing: PlayerDefinition? = nil, otherFirmwareOf: PlayerDefinition? = nil,
         onSaved: @escaping (PlayerID) -> Void = { _ in }) {
        self.devices = devices
        self.editing = editing
        self.otherFirmwareOf = editing == nil ? otherFirmwareOf : nil
        self.onSaved = onSaved
        let draft = if let editing {
            CustomPlayerDraft(editing: editing)
        } else if let otherFirmwareOf {
            CustomPlayerDraft(otherFirmwareOf: otherFirmwareOf, catalog: devices.catalog)
        } else {
            CustomPlayerDraft()
        }
        _draft = State(initialValue: draft)
        _startPlayer = State(initialValue: draft.startedFrom.player)
        _startFirmware = State(initialValue: draft.startedFrom.firmware)
        _basedOnID = State(initialValue: draft.startedFrom.id)
    }

    /// The wizard's pages.
    enum Page: Hashable {
        case name, start, features, formats, folders, playlists, screen, instructions, review
    }

    /// The pages for the answers so far: Start From only for a new player,
    /// Playlists and Screen only when those features are ticked.
    private var pages: [Page] {
        var pages: [Page] = [.name]
        if editing == nil { pages.append(.start) }
        pages += [.features, .formats, .folders]
        if draft.playlistsOn { pages.append(.playlists) }
        if draft.photosOn { pages.append(.screen) }
        pages += [.instructions, .review]
        return pages
    }

    private var pageIndex: Int { pages.firstIndex(of: page) ?? 0 }

    /// The saved cards that use the player being edited.
    private var cardsUsingPlayer: [String] {
        editing.map { devices.cardNames(using: $0.id) } ?? []
    }

    /// What the edit changes, while a card uses the player.
    private var changes: CustomPlayerChanges? {
        guard let editing, !cardsUsingPlayer.isEmpty else { return nil }
        return CustomPlayerChanges(old: editing, new: draft.definition)
    }

    private var canSave: Bool {
        draft.problems.isEmpty && (changes?.refusals.isEmpty ?? true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: draft.symbolName)
                    .font(.system(size: 40))
                    .foregroundStyle(.tint)
                    .frame(width: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title2.bold())
                    Text("Step \(pageIndex + 1) of \(pages.count): \(pageTitle)")
                        .foregroundStyle(.secondary)
                }
            }

            pageContent
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if pageIndex > 0 {
                    Button("Back") { page = pages[pageIndex - 1] }
                }
                if page == .review {
                    Button("Save") { save() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canSave)
                } else {
                    Button("Continue") { page = pages[pageIndex + 1] }
                        .keyboardShortcut(.defaultAction)
                        .disabled(page == .name && !hasNames)
                }
            }
        }
        .padding(24)
        .frame(width: 460)
    }

    private var title: String {
        editing.map { "Edit “\($0.identity.fullName)”" } ?? "Set Up a Custom Player"
    }

    private var pageTitle: String {
        switch page {
        case .name: return "Name and Icon"
        case .start: return "Start From"
        case .features: return "Features"
        case .formats: return "Audio Formats"
        case .folders: return "Folders"
        case .playlists: return "Playlists"
        case .screen: return "Screen"
        case .instructions: return "Instructions"
        case .review: return "Review"
        }
    }

    private var hasNames: Bool {
        !draft.fullName.trimmingCharacters(in: .whitespaces).isEmpty
            && !draft.shortName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    @ViewBuilder private var pageContent: some View {
        switch page {
        case .name: namePage
        case .start: startPage
        case .features: featuresPage
        case .formats: formatsPage
        case .folders: foldersPage
        case .playlists: playlistsPage
        case .screen: screenPage
        case .instructions: instructionsPage
        case .review: reviewPage
        }
    }

    // MARK: Pages

    private var namePage: some View {
        Form {
            TextField("Name:", text: $draft.fullName, prompt: Text("My Sony Walkman"))
                .focused($nameFocused)
            TextField("Short name:", text: $draft.shortName, prompt: Text("Walkman"))
            Picker("Icon:", selection: $draft.symbolName) {
                ForEach(CustomPlayerDraft.symbolNames, id: \.self) { name in
                    Image(systemName: name).tag(name)
                }
            }
            .pickerStyle(.segmented)
            if let otherFirmwareOf {
                caption("Name it after the firmware your \(otherFirmwareOf.identity.shortName) runs, such as “\(otherFirmwareOf.identity.fullName) (Rockbox)”. Next, pick what your firmware is based on, so you only change what it does differently.")
            }
            caption("The short name is used in sentences, such as “Your \(otherFirmwareOf?.identity.shortName ?? "Walkman") is ready.”")
        }
        .onAppear { if otherFirmwareOf != nil { nameFocused = true } }
    }

    /// Copies `NewDeviceSheet`: the player chooser (the catalog keeps growing),
    /// then a built-in player's firmwares as radio buttons. For "Other or
    /// modified firmware…", that player's radio buttons are the "Based on"
    /// choices instead (docs/PLAYERS.md §8.1).
    private var startPage: some View {
        Form {
            PlayerChooserField(label: "Start from:", devices: devices, selection: $startPlayer,
                               blankTitle: "A Blank Player",
                               sheetTitle: "Start From",
                               sheetMessage: "Start blank, or choose the player that's closest to yours to copy.",
                               yoursFirst: false)
            .fixedSize()
            if !basedOnChoices.isEmpty {
                Picker("Based on:", selection: $basedOnID) {
                    ForEach(basedOnChoices) { choice in
                        Text(choice.label).tag(choice.id)
                    }
                }
                .pickerStyle(.radioGroup)
                caption("Most modified firmware keeps the folders and playlists of the firmware it's built on. Rockbox uses Rockbox's rules on this player. Not sure copies music only, so nothing else on the card is touched; you can tick more on the next pages.")
            } else if let player = startPlayer.flatMap(devices.catalog.definition), player.origin == .builtIn {
                Picker("Firmware:", selection: $startFirmware) {
                    ForEach(player.firmwares) { firmware in
                        Text(firmware.name).tag(Optional(firmware.id))
                    }
                }
                .pickerStyle(.radioGroup)
            }
            caption(startCaption)
        }
        .onChange(of: startPlayer) {
            startFirmware = startPlayer.flatMap(devices.catalog.definition)?.firmwares.first?.id
            basedOnID = basedOnChoices.first?.id ?? ""
            applyStart()
        }
        .onChange(of: startFirmware) { applyStart() }
        .onChange(of: basedOnID) { applyStart() }
    }

    /// What Start From's choice does: an invitation to copy while blank,
    /// then what the chosen player's copy fills in and what it never does.
    private var startCaption: String {
        guard let player = startPlayer.flatMap(devices.catalog.definition) else {
            return "Save time: pick a player that works like yours, such as one from the same maker, and its answers fill in the steps that follow. You can change any of them. Or keep a blank player and answer each step yourself."
        }
        let name = player.identity.fullName, short = player.identity.shortName
        return "The \(name)'s answers (folders, playlists, audio formats) fill in the steps that follow. Change whatever is different on your player. QueueSync won't treat your player as a \(short): it won't recognize it when connected, or offer things only the \(short) can do."
    }

    /// The "Based on" choices while Start From shows the player whose
    /// unlisted firmware this is; empty otherwise.
    private var basedOnChoices: [CustomPlayerDraft.BasedOnChoice] {
        guard let otherFirmwareOf, startPlayer == otherFirmwareOf.id else { return [] }
        return CustomPlayerDraft.basedOnChoices(for: otherFirmwareOf, in: devices.catalog)
    }

    /// Fills the answers from the player and firmware (or "Based on"
    /// choice) picked on Start From.
    private func applyStart() {
        let start = basedOnChoices.first { $0.id == basedOnID }?.start
            ?? CustomPlayerDraft.start(player: startPlayer, firmware: startFirmware, in: devices.catalog)
        guard start != draft.startedFrom else { return }
        draft.start(from: start, catalog: devices.catalog)
    }

    private var featuresPage: some View {
        Form {
            // Two labelled groups, each with its own note: what the player
            // syncs, then where it reads covers.
            LabeledContent("Syncs:") {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Music", isOn: .constant(true))
                        .disabled(true)
                    Toggle("Playlists", isOn: $draft.playlistsOn)
                    Toggle("Album covers", isOn: $draft.albumCoversOn)
                    Toggle("Audiobooks", isOn: $draft.audiobooksOn)
                    Toggle("Podcasts", isOn: $draft.podcastsOn)
                    Toggle("Photos", isOn: $draft.photosOn)
                }
            }
            caption("Tick what your player can show. This decides the tabs on its page. Audiobooks and podcasts need a player that remembers your place in them.")
            // Greyed instead of hidden, so the page doesn't move (#164).
            Picker("Covers:", selection: $draft.coverStyle) {
                Text("In a picture file beside the songs").tag(AlbumCoverFeature.Style.folderImage)
                Text("Inside each song file").tag(AlbumCoverFeature.Style.embedded)
                Text("Both").tag(AlbumCoverFeature.Style.both)
            }
            .pickerStyle(.radioGroup)
            .padding(.top, 12)
            .disabled(!draft.albumCoversOn)
            caption("Most players read a cover.jpg beside the songs. Some show only art stored inside each song: QueueSync then adds the album's cover to the copies of songs that have none (AAC, MP3 and FLAC songs).")
        }
    }

    private var formatsPage: some View {
        Form {
            ForEach(AudioFormat.known, id: \.self) { format in
                Toggle(format.longName, isOn: Binding(
                    get: { draft.playableFormats.contains(format) },
                    set: { draft.playableFormats.toggle([format], on: $0) }))
            }
            caption("Tick what your player plays. Songs, audiobooks and podcast episodes in other formats aren't copied, and the player's page lists them. Many low-cost players don't play Apple Lossless. Your library has no FLAC; tick it if the player plays FLAC, so songs it can't play can become FLAC.")
            if changes != nil {
                caption("Unticking a format removes those files from the card at the next sync.")
            }
        }
    }

    private var foldersPage: some View {
        Form {
            folderField("Music:", text: $draft.musicFolder, locked: isLocked(.music))
            if draft.playlistsOn {
                Picker("Playlists go:", selection: $draft.playlistPlace) {
                    Text("In a folder").tag(CustomPlayerDraft.PlaylistPlace.folder)
                    Text("At the top of the card").tag(CustomPlayerDraft.PlaylistPlace.cardTop)
                }
                .pickerStyle(.radioGroup)
                .disabled(changes?.isPlaylistFolderLocked == true)
                .help("Some players, such as FiiO and Cayin, read playlists only at the top of the card.")
                // Greyed instead of hidden, so the page doesn't move (#164).
                folderField("Playlists:", text: $draft.playlistFolder,
                            locked: draft.playlistPlace == .cardTop || changes?.isPlaylistFolderLocked == true)
            }
            if draft.audiobooksOn {
                folderField("Audiobooks:", text: $draft.audiobookFolder, locked: isLocked(.audiobooks))
            }
            if draft.podcastsOn {
                folderField("Podcasts:", text: $draft.podcastFolder, locked: isLocked(.podcasts))
            }
            if draft.photosOn {
                folderField("Photos:", text: $draft.photoFolder, locked: isLocked(.photos))
            }
            Toggle("My player also has built-in storage", isOn: $draft.hasBuiltInStorage)
                .disabled(changes?.isBuiltInStorageLocked == true && draft.hasBuiltInStorage)
                .help("A player with built-in memory and a card shows up on the Mac as two disks. QueueSync syncs each as its own drive.")
            if changes != nil {
                caption("Folders can't be renamed while a card uses this player: QueueSync can't move what's already in them.")
            } else {
                caption("Folders at the top of the card. Music, Audiobooks and Podcasts match the folders Android players use.")
            }
        }
    }

    /// Three groups, so the page reads by topic. Nothing on it is hidden by
    /// a choice: fields that don't apply are greyed, and the example always
    /// takes two lines, so the sheet never changes height (#164).
    private var playlistsPage: some View {
        Form {
            groupTitle("Playlist Files")
            Picker("File type:", selection: $draft.playlistType) {
                ForEach(CustomPlayerDraft.playlistTypes, id: \.self) { Text(".\($0)").tag($0) }
            }
            .pickerStyle(.segmented)
            .disabled(changes?.isPlaylistTypeLocked == true)
            Picker("On the player:", selection: $draft.playlistLoading) {
                Text("It finds playlists itself").tag(PlaylistFeature.Loading.direct)
                Text("I import them").tag(PlaylistFeature.Loading.imported)
            }

            groupTitle("Song Paths")
                .padding(.top, 10)
            Picker("Written as:", selection: $draft.pathStyle) {
                Text("From the playlist's folder").tag(CustomPlayerDraft.PathStyle.relative)
                Text("From the top of the card").tag(CustomPlayerDraft.PathStyle.cardRoot)
                Text("As the player sees the card").tag(CustomPlayerDraft.PathStyle.absolute)
                Text("With a drive letter").tag(CustomPlayerDraft.PathStyle.driveLetter)
            }
            // The drive letter takes the card path's place. Both rows are
            // built the same way, so they're exactly as tall.
            LabeledContent(draft.pathStyle == .driveLetter ? "Drive letter:" : "Card path:") {
                if draft.pathStyle == .driveLetter {
                    TextField("Drive letter:", text: $draft.driveLetter, prompt: Text("A"))
                        .labelsHidden()
                        .frame(width: 44)
                } else {
                    TextField("Card path:", text: $draft.mountPath, prompt: Text("/sdcard"))
                        .labelsHidden()
                        .disabled(draft.pathStyle != .absolute)
                        .help("Where the player itself sees the card, such as /sdcard.")
                }
            }
            if draft.hasBuiltInStorage {
                LabeledContent("Built-in path:") {
                    TextField("Built-in path:", text: $draft.builtInMountPath, prompt: Text("/internal"))
                        .labelsHidden()
                        .disabled(draft.pathStyle != .absolute)
                        .help("Where the player itself sees its built-in storage.")
                }
            }
            Toggle(String("Use backslashes (\\)"), isOn: Binding(
                get: { draft.usesBackslashes || draft.pathStyle == .driveLetter },
                set: { draft.usesBackslashes = $0 }))
                .disabled(draft.pathStyle == .driveLetter)
                .help(String("Writes \\ between folders, as Windows does. Paths with a drive letter always use it."))
            LabeledContent("Example:") {
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.playlistPlace == .cardTop
                         ? "In a playlist at the top of the card:"
                         : "In a playlist in the playlists folder:")
                        .foregroundStyle(.secondary)
                    Text(draft.playlistExample)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .truncationMode(.middle)
                        .lineLimit(2, reservesSpace: true)
                }
            }

            groupTitle("Rarely Needed")
                .padding(.top, 10)
            Picker("Line endings:", selection: $draft.lineEnding) {
                Text("LF (Linux, Android, Mac)").tag(CustomPlayerDraft.LineEnding.lf)
                Text("CRLF (Windows)").tag(CustomPlayerDraft.LineEnding.crlf)
            }
            Toggle("Start each file with a byte-order mark (BOM)", isOn: $draft.includesByteOrderMark)
                .help("Some players, such as HiBy's, read accented names correctly only with this mark at the start of the file.")
            caption(changes?.isPlaylistTypeLocked == true
                    ? "The file type can't change while a card uses this player."
                    : "Most players read .m3u8 files with paths from the playlist's folder. Your player's manual or forum usually shows a playlist line to copy.")
                .padding(.top, 10)
        }
    }

    private var screenPage: some View {
        Form {
            TextField("Width:", value: $draft.screenWidth, format: .number)
            TextField("Height:", value: $draft.screenHeight, format: .number)
            caption("In pixels, from the player's spec sheet. Photos are copied at twice this size, so they stay sharp when zoomed.")
        }
    }

    private var instructionsPage: some View {
        Form {
            TextField("Update the library:", text: $draft.libraryScan,
                      prompt: Text("Settings → Rescan library"), axis: .vertical)
                .lineLimit(2...4)
            if draft.playlistsOn && draft.playlistLoading == .imported {
                TextField("Import playlists:", text: $draft.playlistImport,
                          prompt: Text("Playlists → Import"), axis: .vertical)
                    .lineLimit(2...4)
            }
            caption("Optional. QueueSync shows these after a sync. Left empty, it shows a general line instead.")
        }
    }

    private var reviewPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            Form {
                LabeledContent("Name:", value: "\(draft.fullName) (“\(draft.shortName)”)")
                if editing == nil && draft.startedFrom != .blank {
                    LabeledContent("Copied from:", value: draft.startedFrom.name)
                }
                LabeledContent("Syncs:", value: featureSummary)
                LabeledContent("Folders:", value: folderSummary)
                if draft.playlistsOn {
                    LabeledContent("Playlists:", value: ".\(draft.playlistType), \(draft.playlistExample)")
                }
                if draft.photosOn {
                    LabeledContent("Screen:", value: "\(draft.screenWidth) × \(draft.screenHeight)")
                }
            }

            ForEach(draft.problems + (changes?.refusals ?? []), id: \.self) { problem in
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let changes, canSave {
                let lines = changes.list
                VStack(alignment: .leading, spacing: 6) {
                    Text("At the next sync of \(ListFormatter.localizedString(byJoining: cardsUsingPlayer.map { "“\($0)”" })):")
                        .font(.headline)
                    if lines.isEmpty {
                        Text("Nothing changes on the card.")
                    }
                    ForEach(lines, id: \.self) { line in
                        Label(line, systemImage: "arrow.triangle.2.circlepath")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .font(.callout)
            }

            if let saveError {
                Label(saveError, systemImage: "xmark.octagon.fill")
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Helpers

    private var featureSummary: String {
        var names = ["Music"]
        if draft.playlistsOn { names.append("Playlists") }
        if draft.albumCoversOn { names.append("Album covers") }
        if draft.audiobooksOn { names.append("Audiobooks") }
        if draft.podcastsOn { names.append("Podcasts") }
        if draft.photosOn { names.append("Photos") }
        return ListFormatter.localizedString(byJoining: names)
    }

    private var folderSummary: String {
        var names = [draft.musicFolder]
        if draft.playlistsOn {
            names.append(draft.playlistPlace == .cardTop ? "playlists at the top of the card" : draft.playlistFolder)
        }
        if draft.audiobooksOn { names.append(draft.audiobookFolder) }
        if draft.podcastsOn { names.append(draft.podcastFolder) }
        if draft.photosOn { names.append(draft.photoFolder) }
        return names.joined(separator: ", ")
    }

    private func isLocked(_ kind: ContentKind) -> Bool {
        changes?.isFolderLocked(kind) == true
    }

    private func folderField(_ label: String, text: Binding<String>, locked: Bool) -> some View {
        TextField(label, text: text)
            .disabled(locked)
    }

    /// A heading above a group of fields.
    private func groupTitle(_ title: String) -> some View {
        Text(title)
            .font(.headline)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Saves the player and closes the wizard.
    private func save() {
        let player = draft.definition
        do {
            try devices.saveCustomPlayer(player)
            onSaved(player.id)
            dismiss()
        } catch {
            saveError = "Couldn't save the player: \(error.localizedDescription)"
        }
    }
}

#Preview {
    CustomPlayerWizard(devices: DeviceMonitor())
}
