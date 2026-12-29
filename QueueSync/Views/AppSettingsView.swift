//
//  AppSettingsView.swift
//  QueueSync › Views
//
//  PURPOSE
//  The app's Settings window (QueueSync › Settings…, or ⌘,), in three tabs:
//  - General: open QueueSync at login so auto-sync works without opening
//    the app yourself, the automatic check for new versions, the automatic
//    player list update, naming audiobooks by their files' tags (#147), and
//    bringing back messages you turned off.
//  - Players: forget players (Your Players: for one you sold or lost; a
//    connected one is ejected first, #251), and set up, edit and delete your own players
//    (Custom Players, also reached from Player › New Custom Player… and Edit
//    Players…), and import and export them as files (#18,
//    `CustomPlayerTransferSheets`).
//  - Scripts: when each of the user's own scripts runs (#174).
//  New settings go in the tab they belong to, or a new tab; no tab gets an
//  open-ended stack of sections (#122). The login toggle is the real
//  control; the only other place that offers it is `OpenAtLoginPrompt`,
//  under a player's Auto-Sync picker.
//
//  HOW IT FITS
//  Declared as the `Settings` scene in `QueueSyncApp`. Per-card settings
//  (firmware, "When This player Connects") live on that card's General tab.
//
//  LOGIN ITEMS (explained)
//  `SMAppService.mainApp` is Apple's API for "open this app at login". It
//  shows up in System Settings › General › Login Items, where you can
//  also turn it off. macOS may ask you to approve it there.
//

import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

/// The Settings window.
struct AppSettingsView: View {

    /// For forgetting drives marked "Ignore This Drive", and the user's
    /// own players.
    let devices: DeviceMonitor

    /// Whether anything is using a connected player, before Forget… ejects
    /// it (#251).
    let autoSync: AutoSyncController

    /// Player › New Custom Player… asks for the wizard through it.
    let navigation: AppNavigation

    /// The user's scripts, and when each runs.
    let scripts: SyncScriptsModel

    /// Read again when the audiobook tags setting changes.
    let audiobooks: AudiobookLibraryModel

    /// Whether audiobooks are named by their files' tags (#147).
    @AppStorage(AudiobookLibraryModel.fileTagsKey) private var usesAudiobookTags = false

    /// What the custom player wizard is open for.
    private enum WizardTarget: Identifiable {
        case new
        case edit(PlayerDefinition)

        var id: String {
            switch self {
            case .new: return "new"
            case .edit(let player): return player.id.rawValue
            }
        }
    }

    /// The custom player wizard, while it's open.
    @State private var wizard: WizardTarget?

    /// The player waiting for Delete to be confirmed.
    @State private var playerToDelete: PlayerDefinition?

    /// A problem deleting a player, if any.
    @State private var playersMessage: String?

    /// The players selected in the Players list (several for Export).
    @State private var selectedPlayerIDs: Set<PlayerID> = []

    /// The player a Shift-click selects from: the last one clicked.
    @State private var selectionAnchor: PlayerID?

    /// The players waiting in the Export sheet.
    @State private var playersToExport: ExportTarget?

    /// A read player file waiting in the Import sheet.
    @State private var importTarget: ImportTarget?

    /// Players for the Export sheet.
    private struct ExportTarget: Identifiable {
        let id = UUID()
        let players: [PlayerDefinition]
    }

    /// A read file for the Import sheet.
    private struct ImportTarget: Identifiable {
        let id = UUID()
        let plan: CustomPlayerImport
        let fileName: String
    }

    /// The card selected in the Cards list.
    @State private var selectedCardID: RememberedCard.ID?

    /// The card waiting for Forget to be confirmed.
    @State private var cardToForget: RememberedCard?

    /// The card being renamed, and what's typed for it (#409).
    @State private var cardToRename: RememberedCard?
    @State private var newName = ""

    /// The script waiting for its warning to be accepted before it's turned on.
    @State private var scriptToTurnOn: ScriptToTurnOn?

    /// A script, and when it was chosen to run.
    private struct ScriptToTurnOn {
        let script: SyncScript
        let timing: ScriptTiming
    }

    /// A problem forgetting a card, if any.
    @State private var cardsMessage: String?

    /// Whether closing the main window shows the menu bar tip. Turned off by
    /// the tip's "Don't show again"; "Show Menu Bar Tip Again" turns it back
    /// on. `@AppStorage` reads and writes UserDefaults and redraws the view
    /// when it changes.
    @AppStorage(DockIconController.closeNoticeKey) private var showCloseNotice = true

    /// Whether the next launch shows the one-time tips again. Turned on by
    /// "Show Tips Again", and off by that launch (`BrowserTips.configure`).
    @AppStorage(BrowserTips.showAgainKey) private var showTipsAgain = false

    #if UPDATE_CHECK
    /// Whether QueueSync looks for a newer version by itself.
    @AppStorage(AppUpdateModel.automaticKey) private var checksForUpdates = true
    #endif

    #if CATALOG_UPDATE
    /// Downloads new player lists; says which list is in use.
    let catalogUpdates: CatalogUpdateModel

    /// Whether QueueSync updates its player list by itself.
    @AppStorage(CatalogUpdateModel.automaticKey) private var updatesPlayerList = true
    #endif

    #if CATALOG_UPDATE
    /// Which player list is in use, e.g. "List updated 4 December 2026."
    private var playerListStatus: String {
        guard let date = catalogUpdates.downloadedListDate else {
            return "Using the list that came with QueueSync."
        }
        return "List updated \(date.formatted(.dateTime.day().month(.wide).year()))."
    }
    #endif

    /// The Settings window's tabs.
    private enum Tab: Hashable { case general, players, scripts }

    /// The tab showing.
    @State private var tab = Tab.general

    /// Whether QueueSync opens at login (read from macOS).
    @State private var opensAtLogin = LoginItem.isOn

    /// A problem changing the login item, if any.
    @State private var loginItemMessage: String?

    var body: some View {
        // Toolbar tabs, like other Mac apps' Settings; each tab sizes to
        // its content.
        TabView(selection: $tab) {
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(Tab.general)
            playersTab
                .tabItem { Label("Players", systemImage: "headphones") }
                .tag(Tab.players)
            scriptsTab
                .tabItem { Label("Scripts", systemImage: "applescript") }
                .tag(Tab.scripts)
        }
        // Player › New Custom Player… and Edit Players…: show the Players tab.
        .onChange(of: navigation.playersTabRequested, initial: true) { _, requested in
            guard requested else { return }
            navigation.playersTabRequested = false
            tab = .players
        }
        // Player › New Custom Player…: open the wizard, whether Settings was
        // already open or has just opened.
        .onChange(of: navigation.newPlayerRequested, initial: true) { _, requested in
            guard requested else { return }
            navigation.newPlayerRequested = false
            if wizard == nil { wizard = .new }
        }
        .sheet(item: $wizard) { target in
            switch target {
            case .new: CustomPlayerWizard(devices: devices)
            case .edit(let player): CustomPlayerWizard(devices: devices, editing: player)
            }
        }
        .sheet(item: $playersToExport) { target in
            CustomPlayerExportSheet(players: target.players)
        }
        .sheet(item: $importTarget) { target in
            CustomPlayerImportSheet(plan: target.plan, fileName: target.fileName, devices: devices)
        }
        .confirmationDialog("Delete “\(playerToDelete?.identity.fullName ?? "")”?",
                            isPresented: Binding(get: { playerToDelete != nil },
                                                 set: { if !$0 { playerToDelete = nil } }),
                            presenting: playerToDelete) { player in
            Button("Delete", role: .destructive) { delete(player) }
        } message: { _ in
            Text("QueueSync forgets how to sync to this player.")
        }
        .alert("Rename “\(cardToRename?.name ?? "")”",
               isPresented: Binding(get: { cardToRename != nil },
                                    set: { if !$0 { cardToRename = nil } }),
               presenting: cardToRename) { card in
            TextField("Name", text: $newName, prompt: Text(card.standardName))
            Button("Rename") { rename(card) }
            Button("Cancel", role: .cancel) {}
        } message: { card in
            Text("Leave it empty to use “\(card.standardName)”.")
        }
        .confirmationDialog("Forget “\(cardToForget?.name ?? "")”?",
                            isPresented: Binding(get: { cardToForget != nil },
                                                 set: { if !$0 { cardToForget = nil } }),
                            presenting: cardToForget) { card in
            Button("Forget", role: .destructive) {
                if devices.isConnected(card) {
                    Task { await ejectThenForget(card) }
                } else {
                    forget(card)
                }
            }
        } message: { card in
            Text(devices.isConnected(card)
                 ? "QueueSync ejects it first, then forgets its settings. If it connects again, QueueSync asks to set it up."
                 : "QueueSync forgets its settings. If it connects again, QueueSync asks to set it up.")
        }
    }

    /// General: login, the version check, the player list update, audiobook
    /// names and messages you turned off.
    private var generalTab: some View {
        Form {
            Section {
                Toggle("Open QueueSync at login", isOn: Binding(
                    get: { opensAtLogin },
                    set: { setOpensAtLogin($0) }))
                if let loginItemMessage {
                    Text(loginItemMessage).font(.callout).foregroundStyle(.orange)
                    Button("Open Login Items Settings") { SMAppService.openSystemSettingsLoginItems() }
                }
                #if UPDATE_CHECK
                Toggle("Check for new versions automatically", isOn: $checksForUpdates)
                    .help("Looks on GitHub when QueueSync starts, then once a day.")
                #endif
            }

            #if CATALOG_UPDATE
            Section {
                Toggle("Get support for new players automatically", isOn: $updatesPlayerList)
                    .help("Adds new players and corrections between app updates, from QueueSync's public list on GitHub. Looks when QueueSync starts, then once a day.")
            } footer: {
                Text(playerListStatus)
            }
            #endif

            // App-wide, not per player: the Books browser and every player
            // then show the same names.
            Section {
                Toggle("Use the tags in audiobook files", isOn: $usesAudiobookTags)
                    .onChange(of: usesAudiobookTags) { Task { await audiobooks.load() } }
                    .help("Shows the title and author saved in each book's file, instead of Apple Books' own.")
            } header: {
                Text("Audiobooks")
            } footer: {
                Text("If you sync by author, look over the authors you've checked after changing this.")
            }

            // Bring back questions and tips you turned off.
            Section {
                // Only saves the request, so it's safe with a sheet open or
                // before the welcome is accepted.
                Button("Show Tips Again") { showTipsAgain = true }
                    .disabled(showTipsAgain)
                    .help("Shows QueueSync's tips again after you quit and reopen the app.")
                Button("Show Menu Bar Tip Again") { showCloseNotice = true }
                    .disabled(showCloseNotice)
                    .help("Shows the tip about the menu bar the next time you close the window.")
                Button("Ask Again About Ignored Drives") { devices.clearIgnoredDrives() }
                    .help("Asks again what to do when a drive you ignored connects.")
            } header: {
                Text("Messages")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize()
    }

    /// Players: your players and custom players.
    private var playersTab: some View {
        Form {
            cardsSection

            playersSection
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize()
    }

    /// Scripts: the scripts in QueueSync's folder, each with when it runs.
    /// Adding and deleting them is done in Finder (see `SyncScriptsModel`).
    private var scriptsTab: some View {
        Form {
            Section {
                if scripts.scripts.isEmpty {
                    Text("No scripts yet.").foregroundStyle(.secondary)
                } else {
                    // A ScrollView, not a List: a List inside this grouped Form
                    // doesn't scroll, so a fifth script was cut off and its
                    // menu couldn't be reached (#210), as Your Players was (#201).
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(scripts.scripts) { script in
                                scriptRow(script)
                            }
                        }
                        .padding(4)
                    }
                    // The scroll bar shows, so a longer list looks scrollable (#208).
                    .scrollIndicators(.visible)
                    .frame(height: Self.listHeight(rows: scripts.scripts.count, rowHeight: Self.scriptRowHeight))
                    .background(.background, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
                }
                HStack {
                    Button("Open Scripts Folder") { scripts.openFolder() }
                        .help("Add a script by putting it in this folder. Delete it there to remove it.")
                    Spacer()
                }
            } header: {
                Text("Run Before or After a Sync")
            } footer: {
                Text("Scripts can change or delete your files. Only add ones you trust.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize()
        .confirmationDialog("Let “\(scriptToTurnOn?.script.name ?? "")” run with every sync?",
                            isPresented: Binding(get: { scriptToTurnOn != nil },
                                                 set: { if !$0 { scriptToTurnOn = nil } }),
                            presenting: scriptToTurnOn) { choice in
            Button("Turn On") { scripts.setTiming(choice.timing, of: choice.script) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("It runs outside QueueSync's protections, and can change or delete your files and Music library.")
        }
        .onAppear { scripts.reload() }
        // Back from adding or deleting one in Finder.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            scripts.reload()
        }
    }

    /// Sets when a script runs. Turning one on warns first; switching between
    /// Before and After, or turning it off, doesn't.
    private func choose(_ timing: ScriptTiming, for script: SyncScript) {
        if timing != .off, scripts.timing(of: script) == .off {
            scriptToTurnOn = ScriptToTurnOn(script: script, timing: timing)
        } else {
            scripts.setTiming(timing, of: script)
        }
    }

    /// A Scripts row's height: the name, the "not executable" line under it,
    /// and the menu beside them.
    private static let scriptRowHeight: CGFloat = 38

    /// One Scripts row: the script's name, a warning when it can't run, and
    /// its Off / Before sync / After sync menu.
    private func scriptRow(_ script: SyncScript) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(script.name)
                if !script.canRun {
                    Text("Not marked as executable")
                        .font(.caption).foregroundStyle(.orange)
                        .help(SyncScript.notExecutableHelp)
                }
            }
            .lineLimit(1)
            Spacer()
            Picker("Run “\(script.name)”", selection: Binding(
                get: { scripts.timing(of: script) },
                set: { choose($0, for: script) })) {
                ForEach(ScriptTiming.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
        .frame(maxWidth: .infinity, minHeight: Self.scriptRowHeight, maxHeight: Self.scriptRowHeight)
        .padding(.horizontal, 6)
        .help(script.fileName)
    }

    /// The scripts, players and cards lists show this many rows, then scroll, so
    /// Settings stays one size however many there are.
    private static let visibleRows = 4

    /// A list's height: its rows, up to `visibleRows`, and at least one.
    private static func listHeight(rows: Int, rowHeight: CGFloat) -> CGFloat {
        CGFloat(min(max(rows, 1), visibleRows)) * rowHeight + 8
    }

    /// The user's own players in a short scrolling list; New… and Import…,
    /// Export… for the selected players (all of them if none is selected),
    /// and Edit… and Delete for the selected one, under it (like System
    /// Settings' Login Items). Double-click edits. Delete is turned off,
    /// with the reason, while a card uses the player.
    private var playersSection: some View {
        Section {
            let players = devices.catalog.customPlayers
            if !players.isEmpty {
                // A ScrollView, not a List: a List inside this grouped Form
                // doesn't scroll, so a fifth player would be cut off (as Your
                // Players was, #201). Click selects, ⌘ and Shift add to it,
                // double-click edits.
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(players) { player in
                            customPlayerRow(player, selected: selectedPlayerIDs.contains(player.id))
                                .contentShape(Rectangle())
                                .onTapGesture { selectPlayer(player.id, in: players) }
                                .simultaneousGesture(TapGesture(count: 2).onEnded {
                                    selectedPlayerIDs = [player.id]
                                    selectionAnchor = player.id
                                    wizard = .edit(player)
                                })
                        }
                    }
                    .padding(4)
                }
                // The scroll bar shows, so a longer list looks scrollable (#208).
                .scrollIndicators(.visible)
                .frame(height: CGFloat(min(players.count, Self.visibleRows)) * Self.customPlayerRowHeight + 8)
                .background(.background, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
            }
            let chosen = players.filter { selectedPlayerIDs.contains($0.id) }
            let selected = chosen.count == 1 ? chosen.first : nil
            let cards = selected.map { devices.cardNames(using: $0.id) } ?? []
            HStack {
                // Short like the others, as the box's header names it; no title
                // is ever cut short (`fixedSize`, #193).
                Button("New…") { wizard = .new }
                    .fixedSize()
                    .help("Set up a custom player")
                Button("Import…") { chooseFileToImport() }
                    .fixedSize()
                    .help("Add players from a file exported by QueueSync")
                Spacer()
                Button("Export…") { playersToExport = ExportTarget(players: chosen.isEmpty ? players : chosen) }
                    .fixedSize()
                    .disabled(players.isEmpty)
                    .help((chosen.isEmpty ? "Save all your players to a file" : "Save the selected players to a file")
                          + ", as a backup or to send in so QueueSync can support them")
                Button("Edit…") { if let selected { wizard = .edit(selected) } }
                    .fixedSize()
                    .disabled(selected == nil)
                Button("Delete…") { playerToDelete = selected }
                    .fixedSize()
                    .disabled(selected == nil || !cards.isEmpty)
                    .help(selected == nil ? "Select one player to delete"
                          : cards.isEmpty ? "Delete this player"
                          : "\(ListFormatter.localizedString(byJoining: cards.map { "“\($0)”" })) \(cards.count == 1 ? "uses" : "use") this player. Forget \(cards.count == 1 ? "it" : "them") under Your Players to delete this player.")
            }
            if let playersMessage {
                Text(playersMessage).font(.callout).foregroundStyle(.orange)
            }
        } header: {
            Text("Custom Players")
        } footer: {
            Text("For a player QueueSync doesn't list.")
        }
    }

    /// Every remembered card in a short scrolling list, with Rename… and
    /// Forget… under it for the selected card: a player you sold or lost leaves Your
    /// Players this way. A connected one is ejected first (#251).
    private var cardsSection: some View {
        Section {
            let cards = devices.rememberedCards
            if cards.isEmpty {
                Text("No players set up yet.").foregroundStyle(.secondary)
            } else {
                // A ScrollView, not a List: a List inside this grouped Form
                // didn't scroll, so a fifth card was cut off and couldn't be
                // reached (#201). Click a row to select it.
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(cards) { card in
                            cardRow(card, selected: card.id == selectedCardID)
                                .contentShape(Rectangle())
                                .onTapGesture { selectedCardID = card.id }
                        }
                    }
                    .padding(4)
                }
                // The scroll bar shows, so a longer list looks scrollable (#208).
                .scrollIndicators(.visible)
                .frame(height: CGFloat(min(cards.count, Self.visibleRows)) * Self.cardRowHeight + 8)
                .background(.background, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
                let selected = cards.first { $0.id == selectedCardID }
                HStack {
                    Spacer()
                    Button("Rename…") {
                        newName = selected?.name ?? ""
                        cardToRename = selected
                    }
                        .fixedSize()
                        .disabled(selected == nil)
                        .help(selected == nil ? "Select a player to rename" : "Change this player's name in QueueSync")
                    Button("Forget…") { cardToForget = selected }
                        .fixedSize()
                        .disabled(selected == nil || devices.isEjecting)
                        .help(selected == nil ? "Select a player to forget" : "Forget this player and its settings")
                }
            }
            if let cardsMessage {
                Text(cardsMessage).font(.callout).foregroundStyle(.orange)
            }
        } header: {
            Text("Your Players")
        }
    }

    /// A Your Players row's height: two lines of text and their padding.
    private static let cardRowHeight: CGFloat = 40

    /// One Your Players row: the player's name, then its model and whether
    /// it's connected or when it last synced (#409), highlighted when
    /// selected.
    private func cardRow(_ card: RememberedCard, selected: Bool) -> some View {
        let player = devices.catalog.definition(card.playerID)
        return Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(card.name)
                Text("\(player?.identity.fullName ?? "A player this version doesn't know") · \(devices.state(of: card))")
                    .font(.caption)
                    .foregroundStyle(selected ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
            }
        } icon: {
            Image(systemName: player?.identity.symbolName ?? "externaldrive")
        }
        .foregroundStyle(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .lineLimit(1)
        .frame(maxWidth: .infinity, minHeight: Self.cardRowHeight, maxHeight: Self.cardRowHeight, alignment: .leading)
        .padding(.horizontal, 6)
        .background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear),
                    in: RoundedRectangle(cornerRadius: 4))
    }

    /// A Custom Players row's height: one line of text and its padding.
    private static let customPlayerRowHeight: CGFloat = 24

    /// One Custom Players row: the player's name, highlighted when selected.
    private func customPlayerRow(_ player: PlayerDefinition, selected: Bool) -> some View {
        Label(player.identity.fullName, systemImage: player.identity.symbolName)
            .foregroundStyle(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: Self.customPlayerRowHeight,
                   maxHeight: Self.customPlayerRowHeight, alignment: .leading)
            .padding(.horizontal, 6)
            .background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear),
                        in: RoundedRectangle(cornerRadius: 4))
    }

    /// Selects a custom player the way a Mac list does: a click selects only
    /// it, ⌘-click adds or removes it, Shift-click selects from the last
    /// player clicked to it.
    private func selectPlayer(_ id: PlayerID, in players: [PlayerDefinition]) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            if selectedPlayerIDs.contains(id) { selectedPlayerIDs.remove(id) } else { selectedPlayerIDs.insert(id) }
            selectionAnchor = id
        } else if flags.contains(.shift),
                  let anchor = selectionAnchor,
                  let from = players.firstIndex(where: { $0.id == anchor }),
                  let to = players.firstIndex(where: { $0.id == id }) {
            selectedPlayerIDs = Set(players[min(from, to)...max(from, to)].map(\.id))
        } else {
            selectedPlayerIDs = [id]
            selectionAnchor = id
        }
    }

    /// Saves the name typed for a player.
    private func rename(_ card: RememberedCard) {
        do {
            try devices.setName(newName, uuid: card.id)
            cardsMessage = nil
        } catch {
            cardsMessage = "Couldn't save the name: \(error.localizedDescription)"
        }
    }

    /// Forgets a card that isn't connected.
    private func forget(_ card: RememberedCard) {
        do {
            try devices.forget(card)
            cardsMessage = nil
        } catch {
            cardsMessage = "Couldn't forget the player: \(error.localizedDescription)"
        }
    }

    /// Ejects a connected player, every drive of it, then forgets it, so the
    /// result is the same as forgetting it unplugged (#251). Ejecting first
    /// means a failed eject changes nothing.
    ///
    /// - Side effects: Unmounts and ejects the player's drives. If something
    ///   is using the player, or the eject fails, nothing is forgotten and
    ///   the reason shows under the list.
    private func ejectThenForget(_ card: RememberedCard) async {
        // What `AutoSyncController.eject()` also waits for; checked now, as
        // a sync can start from the menu bar while the dialog is open (#202).
        guard !autoSync.isCardInUse(), autoSync.ejectCountdown == nil, !autoSync.isEjectingWhenDone else {
            cardsMessage = "QueueSync is still using “\(card.name)”. Wait for it to finish, then forget it."
            return
        }
        guard await devices.eject() else {
            // Shown here, in Settings, rather than in the main window's alert.
            cardsMessage = devices.errorMessage
            devices.errorMessage = nil
            return
        }
        forget(card)
    }

    /// Deletes a custom player.
    private func delete(_ player: PlayerDefinition) {
        do {
            try devices.deleteCustomPlayer(player.id)
            playersMessage = nil
        } catch {
            playersMessage = "Couldn't delete the player: \(error.localizedDescription)"
        }
    }

    /// Asks for a player file, reads it, and opens the Import sheet.
    private func chooseFileToImport() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a player file exported by QueueSync."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try CustomPlayerFile.read(Data(contentsOf: url))
            let plan = CustomPlayerImport.plan(file, saved: devices.catalog.customPlayers,
                                               inUse: devices.customPlayerIDsInUse)
            playersMessage = nil
            importTarget = ImportTarget(plan: plan, fileName: url.lastPathComponent)
        } catch let error as CustomPlayerFileError {
            playersMessage = error.localizedDescription
        } catch {
            playersMessage = "Couldn't read the file: \(error.localizedDescription)"
        }
    }

    /// Registers or unregisters the login item.
    private func setOpensAtLogin(_ enabled: Bool) {
        loginItemMessage = LoginItem.set(enabled)
        opensAtLogin = LoginItem.isOn
    }
}
