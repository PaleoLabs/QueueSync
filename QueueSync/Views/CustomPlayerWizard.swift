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
//  Copies `NewDeviceSheet`: icon and the page's name at the top, the page
//  below, buttons at the bottom right. Each page is gray boxes with a
//  header and a note under each, like the device page's General tab
//  (#150). The sheet is a fixed 520 × 640 points so the buttons never
//  move: the page scrolls between the header and a hairline above the
//  buttons, and a page's mistakes show in a bordered problem box pinned
//  just above that hairline (#209).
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

    /// The wizard's pages (kept with the draft, which knows which page
    /// each mistake belongs to, #195).
    typealias Page = CustomPlayerDraft.Page

    /// The pages for the answers so far: Playlists, Song Paths and Screen
    /// only when those features are ticked. Start From is on the first page,
    /// for a new player only (#212). No page asks for the library step: a
    /// copied player keeps its own, a blank one gets the general line (#192).
    private var pages: [Page] {
        var pages: [Page] = [.name, .features, .formats, .folders]
        if draft.playlistsOn { pages += [.playlists, .songPaths] }
        if draft.photosOn { pages.append(.screen) }
        pages.append(.review)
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

    /// The sheet's height, the same on every page so the buttons stay put
    /// (#209). Tall enough for every page with every feature ticked (the
    /// tallest, Folders, measured 632); with the problem box showing, or on
    /// Review while a card uses the player, a tall page scrolls.
    private static let sheetHeight: CGFloat = 640

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: draft.symbolName)
                    .font(.system(size: 40))
                    .foregroundStyle(.tint)
                    .frame(width: 48)
                // The page's name stands out; the wizard's own title is
                // the small line (#191).
                VStack(alignment: .leading, spacing: 4) {
                    Text(pageTitle)
                        .font(.title2.bold())
                    Text("\(title) · Step \(pageIndex + 1) of \(pages.count)")
                        .foregroundStyle(.secondary)
                }
            }
            .padding([.top, .horizontal], 24)

            // The page scrolls between the header and the buttons (#209).
            // A new identity per page starts each one at the top. No scroll
            // bar flash: it never showed in this sheet, and at this height
            // a page scrolls mostly while the problem box is showing.
            pageContent
                .id(page)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // Why Continue or Save is greyed out (#195), or why saving
            // failed, pinned under the page beside the buttons: it never
            // scrolls away, and the page's fields never move, so typing
            // doesn't lose focus when it comes and goes (#209).
            if let problems = problemBox {
                problemBoxView(problems)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
            }

            Divider()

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
                        .disabled(!canContinue)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        // Wide enough for gray boxes, which sit inset in the sheet (#150).
        .frame(width: 520, height: Self.sheetHeight)
    }

    /// What the problem box above the buttons says.
    private struct ProblemBox {
        let header: String
        let lines: [String]
        /// Saving failed: red. Otherwise a mistake to fix: orange.
        let isError: Bool
        var color: Color { isError ? .red : .orange }
        var symbol: String { isError ? "xmark.octagon.fill" : "exclamationmark.triangle.fill" }
    }

    /// The problem box for this page, or `nil` when there's nothing to fix.
    /// Review lists every mistake (Before Saving); the other pages only
    /// their own (Before Continuing, #195). A failed save replaces both.
    private var problemBox: ProblemBox? {
        if page == .review, let saveError {
            return ProblemBox(header: "Couldn't Save", lines: [saveError], isError: true)
        }
        let lines = page == .review ? draft.problems + (changes?.refusals ?? []) : pageProblems
        guard !lines.isEmpty else { return nil }
        return ProblemBox(header: page == .review ? "Before Saving" : "Before Continuing",
                          lines: lines, isError: false)
    }

    /// The problem box: a header, then each problem, inside a tinted box
    /// with a border in the problem's colour.
    private func problemBoxView(_ box: ProblemBox) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(box.header)
                .font(.headline)
            ForEach(box.lines, id: \.self) { line in
                Label(line, systemImage: box.symbol)
                    .foregroundStyle(box.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(box.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(box.color, lineWidth: 1))
    }

    private var title: String {
        editing.map { "Edit “\($0.identity.fullName)”" } ?? "Set Up a Custom Player"
    }

    private var pageTitle: String {
        switch page {
        // Editing never shows Start From, so that page is just the name
        // and icon (#212).
        case .name: return editing == nil ? "Your Player" : "Name and Icon"
        case .features: return "Features"
        case .formats: return "Audio Formats"
        case .folders: return "Folders"
        case .playlists: return "Playlists"
        case .songPaths: return "Song Paths"
        case .screen: return "Screen"
        case .review: return "Review"
        }
    }

    /// The mistakes this page's answers cause (#195); none on Name, which
    /// just waits for both names, and on Review, which lists everything.
    private var pageProblems: [String] {
        page == .name || page == .review ? [] : draft.problems(on: page)
    }

    /// Continue waits until the page is right, so a mistake is fixed where
    /// it's made, not found on Review (#195).
    private var canContinue: Bool {
        page == .name ? hasNames : pageProblems.isEmpty
    }

    private var hasNames: Bool {
        !draft.fullName.trimmingCharacters(in: .whitespaces).isEmpty
            && !draft.shortName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    @ViewBuilder private var pageContent: some View {
        switch page {
        case .name: namePage
        case .features: featuresPage
        case .formats: formatsPage
        case .folders: foldersPage
        case .playlists: playlistsPage
        case .songPaths: songPathsPage
        case .screen: screenPage
        case .review: reviewPage
        }
    }

    // MARK: Pages

    /// Your Player (#212): for a new player, Start From first (the choice
    /// that fills in the pages after it; picking never changes the name or
    /// icon), then the name and icon. Editing shows just the name and icon.
    private var namePage: some View {
        boxedForm {
            if editing == nil { startSections }
            Section {
                textField("Name", text: $draft.fullName, prompt: "My Sony Walkman", width: 220)
                    .focused($nameFocused)
                textField("Short name", text: $draft.shortName, prompt: "Walkman", width: 220)
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if let otherFirmwareOf {
                        footnote("Name it after the firmware your \(otherFirmwareOf.identity.shortName) runs, such as “\(otherFirmwareOf.identity.fullName) (Rockbox)”.")
                    }
                    footnote("The short name is used in sentences, such as “Your \(otherFirmwareOf?.identity.shortName ?? "Walkman") is ready.”")
                }
            }
            Section {
                Picker("Icon", selection: $draft.symbolName) {
                    ForEach(CustomPlayerDraft.symbolNames, id: \.self) { name in
                        Image(systemName: name).tag(name)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            } header: {
                Text("Icon")
            }
        }
        .onAppear { if otherFirmwareOf != nil { nameFocused = true } }
        .onChange(of: startPlayer) {
            startFirmware = startPlayer.flatMap(devices.catalog.definition)?.firmwares.first?.id
            basedOnID = basedOnChoices.first?.id ?? ""
            applyStart()
        }
        .onChange(of: startFirmware) { applyStart() }
        .onChange(of: basedOnID) { applyStart() }
    }

    /// Start From, at the top of Your Player for a new player. Copies
    /// `NewDeviceSheet`: the player chooser (the catalog keeps growing),
    /// then a built-in player's firmwares as radio buttons. For "Other or
    /// modified firmware…", that player's radio buttons are the "Based on"
    /// choices instead (docs/PLAYERS.md §8.1).
    @ViewBuilder private var startSections: some View {
        Section {
            PlayerChooserField(label: "Start from", devices: devices, selection: $startPlayer,
                               blankTitle: "From Scratch",
                               blankButtonTitle: "Start from Scratch",
                               sheetTitle: "Start From",
                               sheetMessage: "Pick the player closest to yours to copy its answers, or start from scratch and answer each step yourself.",
                               yoursFirst: false)
        } footer: {
            footnote(startCaption)
        }
        if !basedOnChoices.isEmpty {
            Section {
                Picker("Based on", selection: $basedOnID) {
                    ForEach(basedOnChoices) { choice in
                        Text(choice.label).tag(choice.id)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            } header: {
                Text("Based On")
            } footer: {
                footnote("Most modified firmware keeps the folders and playlists of the firmware it's built on. Rockbox uses Rockbox's rules on this player. Not sure copies music only, so nothing else on the card is touched; you can tick more on the next pages.")
            }
        } else if let player = startPlayer.flatMap(devices.catalog.definition), player.origin == .builtIn {
            Section {
                Picker("Firmware", selection: $startFirmware) {
                    ForEach(player.firmwares) { firmware in
                        Text(firmware.name).tag(Optional(firmware.id))
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            } header: {
                Text("Firmware")
            }
        }
    }

    /// What Start From's choice does: an invitation to copy while blank,
    /// then what the chosen player's copy fills in and what it never does.
    private var startCaption: String {
        guard let player = startPlayer.flatMap(devices.catalog.definition) else {
            return "Save time: pick a player that works like yours, such as one from the same maker, and its answers fill in the steps that follow. You can change any of them. Or start from scratch and answer each step yourself."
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

    /// Two boxes: what the player syncs, then covers, which copies the
    /// device page's General tab Covers box (#150).
    private var featuresPage: some View {
        boxedForm {
            Section {
                Toggle("Music", isOn: .constant(true))
                    .disabled(true)
                Toggle("Playlists", isOn: $draft.playlistsOn)
                Toggle("Audiobooks", isOn: $draft.audiobooksOn)
                Toggle("Podcasts", isOn: $draft.podcastsOn)
                Toggle("Photos", isOn: $draft.photosOn)
            } header: {
                Text("Syncs")
            } footer: {
                footnote("This decides the tabs on its page. Audiobooks and podcasts need a player that remembers your place in them.")
            }
            Section {
                Toggle("Add covers", isOn: $draft.albumCoversOn)
                // Greyed instead of hidden, so the page doesn't move (#164).
                Picker("Read from", selection: $draft.coverStyle) {
                    Text("A picture file beside the songs").tag(AlbumCoverFeature.Style.folderImage)
                    Text("Art embedded in each song").tag(AlbumCoverFeature.Style.embedded)
                    Text("Both").tag(AlbumCoverFeature.Style.both)
                }
                .disabled(!draft.albumCoversOn)
            } header: {
                Text("Covers")
            } footer: {
                footnote("Most players read a cover.jpg beside the songs. Some show only art embedded in each song: QueueSync then adds the album's cover to the copies of songs that have none (AAC, MP3 and FLAC songs).")
            }
        }
    }

    /// Tick boxes, not switches: a list to tick through (#150).
    private var formatsPage: some View {
        boxedForm {
            Section {
                ForEach(AudioFormat.known, id: \.self) { format in
                    Toggle(format.longName, isOn: Binding(
                        get: { draft.playableFormats.contains(format) },
                        set: { draft.playableFormats.toggle([format], on: $0) }))
                        .toggleStyle(.checkbox)
                }
            } header: {
                Text("Media Formats")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    footnote("Songs, audiobooks and podcast episodes in other formats aren't copied, and the player's page lists them. Many low-cost players don't play Apple Lossless. Your library has no FLAC; tick it if the player plays FLAC, so songs it can't play can become FLAC.")
                    if changes != nil {
                        footnote("Unticking a format removes those files from the card at the next sync.")
                    }
                }
            }
        }
    }

    private var foldersPage: some View {
        boxedForm {
            Section {
                folderField("Music", text: $draft.musicFolder, locked: isLocked(.music))
                if draft.playlistsOn {
                    // A menu, not radio buttons squeezed into the row (#150).
                    // The label starts the sentence each choice finishes,
                    // as on Song Paths' "Paths start from".
                    Picker("Put playlists", selection: $draft.playlistPlace) {
                        Text("In their own folder").tag(CustomPlayerDraft.PlaylistPlace.folder)
                        Text("At the top of the card").tag(CustomPlayerDraft.PlaylistPlace.cardTop)
                        Text("In the music folder").tag(CustomPlayerDraft.PlaylistPlace.musicFolder)
                    }
                    .disabled(changes?.isPlaylistFolderLocked == true)
                    .help("Most players read a playlists folder. FiiO and Cayin read playlists only at the top of the card; Sony's Android Walkmans only in the music folder.")
                    // Greyed instead of hidden, so the page doesn't move
                    // (#164); in the music folder it shows that folder.
                    folderField("Playlists", text: draft.playlistPlace == .musicFolder
                                    ? .constant(draft.musicFolder) : $draft.playlistFolder,
                                locked: draft.playlistPlace != .folder || changes?.isPlaylistFolderLocked == true)
                }
                if draft.audiobooksOn {
                    folderField("Audiobooks", text: $draft.audiobookFolder, locked: isLocked(.audiobooks))
                }
                if draft.podcastsOn {
                    folderField("Podcasts", text: $draft.podcastFolder, locked: isLocked(.podcasts))
                }
                if draft.photosOn {
                    folderField("Photos", text: $draft.photoFolder, locked: isLocked(.photos))
                }
            } header: {
                Text("Folder Names on the Card")
            } footer: {
                footnote(changes != nil
                         ? "Folders can't be renamed while a card uses this player: QueueSync can't move what's already in them."
                         : "Folders at the top of the card. Music, Audiobooks and Podcasts match the folders Android players use.")
            }
            Section {
                Toggle("My player also has built-in storage", isOn: $draft.hasBuiltInStorage)
                    .disabled(changes?.isBuiltInStorageLocked == true && draft.hasBuiltInStorage)
            } header: {
                Text("Storage")
            } footer: {
                footnote("A player with built-in memory and a card shows up on the Mac as two disks. QueueSync syncs each as its own drive.")
            }
        }
    }

    /// The playlist files: their type, how the player loads them, and the
    /// rarely needed encoding choices. How songs are written in them is the
    /// next page, Song Paths, so neither page is too tall for a small
    /// laptop screen.
    private var playlistsPage: some View {
        boxedForm {
            Section {
                Picker("File type", selection: $draft.playlistType) {
                    ForEach(CustomPlayerDraft.playlistTypes, id: \.self) { Text(".\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(changes?.isPlaylistTypeLocked == true)
                Picker("On the player", selection: $draft.playlistLoading) {
                    Text("It finds them itself").tag(PlaylistFeature.Loading.direct)
                    Text("I import them").tag(PlaylistFeature.Loading.imported)
                }
            } header: {
                Text("Playlist Files")
            } footer: {
                footnote(changes?.isPlaylistTypeLocked == true
                         ? "The file type can't change while a card uses this player."
                         : "Most players read .m3u8. Choose .m3u if your player's manual names it.")
            }

            // Only the person knows the player's import step (#192). It's a
            // step in the list shown after a sync, so it reads as one.
            if draft.playlistLoading == .imported {
                Section {
                    TextField("Import step", text: $draft.playlistImport,
                              prompt: Text(defaultImportStep), axis: .vertical)
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(2...3)
                } header: {
                    Text("Reminder After Each Sync")
                } footer: {
                    footnote("What you do on your \(playerShortName) to load new playlists, such as “Open Playlists and choose Import.” QueueSync adds it to the steps it shows after each sync. Left empty, the step says what's shown in the box.")
                }
            }

            Section {
                Picker("Line endings", selection: $draft.lineEnding) {
                    Text("LF (Linux, Android, Mac)").tag(CustomPlayerDraft.LineEnding.lf)
                    Text("CRLF (Windows)").tag(CustomPlayerDraft.LineEnding.crlf)
                }
                Toggle("Byte-order mark (BOM)", isOn: $draft.includesByteOrderMark)
                    .help("Starts each playlist file with a byte-order mark.")
            } header: {
                Text("Rarely Needed")
            } footer: {
                footnote("Some players, such as HiBy's, read accented names correctly only with the mark.")
            }
        }
    }

    /// How a song is written in a playlist, then an Example box that
    /// shows it. The player's own names for the card and its built-in
    /// memory are asked only for "The player's name for the card", the one
    /// style that uses them; the drive letter only for its style.
    private var songPathsPage: some View {
        boxedForm {
            Section {
                // The label starts the sentence each choice finishes.
                Picker("Paths start from", selection: $draft.pathStyle) {
                    Text("The playlist's folder").tag(CustomPlayerDraft.PathStyle.relative)
                    Text("The top of the card").tag(CustomPlayerDraft.PathStyle.cardRoot)
                    Text("The player's name for the card").tag(CustomPlayerDraft.PathStyle.absolute)
                    Text("A drive letter").tag(CustomPlayerDraft.PathStyle.driveLetter)
                }
                if draft.pathStyle == .absolute {
                    textField("The player calls the card", text: $draft.mountPath, prompt: "/sdcard", width: 140)
                        .help("Where the player itself sees the card, such as /sdcard.")
                    if draft.hasBuiltInStorage {
                        textField("The player calls its built-in memory", text: $draft.builtInMountPath,
                                  prompt: "/internal", width: 140)
                            .help("Where the player itself sees its built-in memory, such as /internal.")
                    }
                }
                if draft.pathStyle == .driveLetter {
                    textField("Drive letter", text: $draft.driveLetter, prompt: "A", width: 44)
                }
                Toggle(String("Use backslashes (\\)"), isOn: Binding(
                    get: { draft.usesBackslashes || draft.pathStyle == .driveLetter },
                    set: { draft.usesBackslashes = $0 }))
                    .disabled(draft.pathStyle == .driveLetter)
                    .help(String("Writes \\ between folders, as Windows does. Paths with a drive letter always use it."))
            } header: {
                Text("Song Paths")
            } footer: {
                footnote("Most players read paths from the playlist's folder. Your player's manual or forum usually shows a playlist line to copy.")
            }

            Section {
                Text(playlistPlaceSentence)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let builtIn = draft.playlistBuiltInExample {
                    exampleLine(draft.playlistExample, label: "A song on the card")
                    exampleLine(builtIn, label: "A song in built-in memory")
                } else {
                    exampleLine(draft.playlistExample)
                }
            } header: {
                Text("Example")
            }
        }
    }

    /// The player's short name for notes, or "player" before one is typed.
    private var playerShortName: String {
        let name = draft.shortName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "player" : name
    }

    /// The step shown after a sync when the import box is left empty, as
    /// `DeviceProfile` words it, so the box's placeholder is the real
    /// default.
    private var defaultImportStep: String {
        "If your playlists don't appear, import them on your \(playerShortName)."
    }

    /// One song's line on Song Paths' Example box, with what it's for.
    private func exampleLine(_ line: String, label: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let label { Text(label) }
            Text(line)
                .font(.system(.callout, design: .monospaced))
                .textSelection(.enabled)
                .truncationMode(.middle)
                .lineLimit(2)
        }
    }

    private var screenPage: some View {
        boxedForm {
            Section {
                numberField("Width", value: $draft.screenWidth)
                numberField("Height", value: $draft.screenHeight)
            } header: {
                Text("Screen Size in Pixels")
            } footer: {
                footnote("From the player's spec sheet. Photos are copied at twice this size, so they stay sharp when zoomed.")
            }
        }
    }

    /// Boxed rows, one per answer, so nothing runs into the sheet's edge,
    /// plus what the old summary left out: formats, covers and built-in
    /// storage (#150). Two boxes, Player and Syncs, kept short for small
    /// laptop screens: the short name shares the name's row, and the
    /// playlist line is left to Song Paths' Example.
    private var reviewPage: some View {
        boxedForm {
            // Before Saving and a failed save show in the problem box above
            // the buttons (#209).
            Section {
                // The short name in brackets saves a row (#150).
                LabeledContent("Name", value: draft.shortName.trimmingCharacters(in: .whitespaces) == draft.fullName.trimmingCharacters(in: .whitespaces)
                               ? draft.fullName : "\(draft.fullName) (\(draft.shortName))")
                if editing == nil && draft.startedFrom != .blank {
                    LabeledContent("Copied from", value: draft.startedFrom.name)
                }
                LabeledContent("Built-in storage", value: draft.hasBuiltInStorage ? "Yes" : "No")
                LabeledContent("Audio formats", value: draft.playableFormats.sorted().map(\.displayName).joined(separator: ", "))
                if draft.photosOn {
                    LabeledContent("Screen", value: "\(draft.screenWidth) × \(draft.screenHeight)")
                }
            } header: {
                Text("Player")
            }

            Section {
                LabeledContent("Music", value: draft.musicFolder)
                if draft.playlistsOn {
                    LabeledContent("Playlists", value: reviewPlaylistPlace
                                   + " · .\(draft.playlistType)")
                }
                if draft.audiobooksOn { LabeledContent("Audiobooks", value: draft.audiobookFolder) }
                if draft.podcastsOn { LabeledContent("Podcasts", value: draft.podcastFolder) }
                if draft.photosOn { LabeledContent("Photos", value: draft.photoFolder) }
                if draft.albumCoversOn { LabeledContent("Covers", value: coverStyleName) }
            } header: {
                Text("Syncs")
            }

            if let changes, canSave {
                let lines = changes.list
                Section {
                    if lines.isEmpty {
                        Text("Nothing changes on the card.")
                    }
                    ForEach(lines, id: \.self) { line in
                        Label(line, systemImage: "arrow.triangle.2.circlepath")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    Text("At the Next Sync of \(ListFormatter.localizedString(byJoining: cardsUsingPlayer.map { "“\($0)”" }))")
                }
            }
        }
    }

    // MARK: Helpers

    /// Where covers go, in the Features page's words.
    private var coverStyleName: String {
        switch draft.coverStyle {
        case .folderImage: return "A picture file beside the songs"
        case .embedded: return "Art embedded in each song"
        case .both: return "Picture file and embedded"
        }
    }

    private func isLocked(_ kind: ContentKind) -> Bool {
        changes?.isFolderLocked(kind) == true
    }

    /// Song Paths' Example sentence for where playlists go.
    private var playlistPlaceSentence: String {
        switch draft.playlistPlace {
        case .folder:
            return "In a playlist in the “\(draft.playlistFolder.trimmingCharacters(in: .whitespaces))” folder, a song is written as:"
        case .cardTop:
            return "In a playlist at the top of the card, a song is written as:"
        case .musicFolder:
            return "In a playlist in the music folder, “\(draft.musicFolder.trimmingCharacters(in: .whitespaces))”, a song is written as:"
        }
    }

    /// Review's Playlists line: where they go.
    private var reviewPlaylistPlace: String {
        switch draft.playlistPlace {
        case .folder: return draft.playlistFolder
        case .cardTop: return "Top of the card"
        case .musicFolder: return "In \(draft.musicFolder)"
        }
    }

    /// A folder name in a bordered field, so it looks editable (#150).
    private func folderField(_ label: String, text: Binding<String>, locked: Bool) -> some View {
        LabeledContent(label) {
            TextField(label, text: text)
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .frame(width: 160)
                .disabled(locked)
        }
    }

    /// Typed text in a white bordered field, label on the left, so it's
    /// clear something is to be typed. Copies `folderField`.
    private func textField(_ label: String, text: Binding<String>, prompt: String, width: CGFloat) -> some View {
        LabeledContent(label) {
            TextField(label, text: text, prompt: Text(prompt))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .frame(width: width)
        }
    }

    /// A number in a white bordered field, like `textField`.
    private func numberField(_ label: String, value: Binding<Int>) -> some View {
        LabeledContent(label) {
            TextField(label, value: value, format: .number)
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .frame(width: 80)
        }
    }

    /// A page of gray boxes, like the device page's General tab. The form
    /// fills the room between the header and the buttons and scrolls when
    /// the page is taller (#209).
    /// A page's mistakes show in the problem box above the buttons, not in
    /// the form: a box added or removed inside the form rebuilds the rows
    /// below it, and a field being typed in loses focus (#209).
    private func boxedForm<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        Form {
            content()
        }
        .formStyle(.grouped)
    }

    /// A note under a gray box.
    private func footnote(_ text: String) -> some View {
        Text(text)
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
