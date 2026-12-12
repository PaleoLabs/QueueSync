//
//  PlayerChooserSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  Picking a player from a long list (#151). A choice is one button that
//  shows it, like a pop-up menu: the chosen player, or e.g. "Choose a
//  Player" (`PlayerChooserField`). Clicking it opens a sheet with a search field and the players in sections:
//  Recognized Now first in the setup window (the players the drive matches),
//  then Your Players, each maker's players, custom players, and the
//  catch-all players last (`PlayerCatalog.chooserSections`). A pop-up menu
//  stopped working once the catalog passed about 20 players.
//
//  HOW IT FITS
//  Used for "Your player:" on `ConnectPlayerView`, "Player:" in
//  `NewDeviceSheet` and "Start from:" on the custom player wizard's Start
//  From page, so all three match. A button at the bottom left offers the
//  other way out where there is one: Set Up a Custom Player… (setup window),
//  shown again in the middle of the list when a search finds nothing. It runs
//  after the sheet has closed, so the wizard's own sheet can open. The
//  wizard's Start From instead lists "A Blank Player" as the first row,
//  under its own bar (`blankTitle`), so blank and a copy are one choice.
//
//  LOOK
//  `PlayerChooserTable`: compact rows under a shaded bar per section, the
//  bar pinned while its section scrolls. The wizard's Start From has no
//  Your Players section (`yoursFirst`).
//

import SwiftUI

/// The chosen player and a Choose… button that opens `PlayerChooserSheet`.
struct PlayerChooserField: View {

    let label: String
    let devices: DeviceMonitor
    @Binding var selection: PlayerID?
    /// Shown while no player is chosen, e.g. "Choose a Player".
    var noneTitle = "Choose a Player"
    /// A first row meaning no player, e.g. "A Blank Player" (the wizard's
    /// Start From); the button then shows it while none is chosen.
    var blankTitle: String?
    /// The sheet's title and the line under it.
    var sheetTitle = "Choose Your Player"
    var sheetMessage = "Search, or pick your player from the list."
    /// The button at the bottom left, and what it does once the sheet has closed.
    var otherTitle: String?
    var onOther: (() -> Void)?
    /// `false` lists the players set up under their makers instead of first.
    var yoursFirst = true
    /// The players the drive being set up matches, listed first under
    /// Recognized Now (setup window only).
    var recognized: [PlayerID] = []

    @State private var showsChooser = false
    @State private var otherRequested = false

    private var player: PlayerDefinition? { selection.flatMap(devices.catalog.definition) }

    var body: some View {
        LabeledContent(label) {
            Button { showsChooser = true } label: {
                HStack(spacing: 6) {
                    if let player {
                        Label(player.identity.fullName, systemImage: player.identity.symbolName)
                    } else {
                        Text(blankTitle ?? noneTitle)
                    }
                    Image(systemName: "chevron.up.chevron.down")
                        .imageScale(.small)
                        .foregroundStyle(.secondary)
                }
            }
            .help("Choose from the list of players")
        }
        .sheet(isPresented: $showsChooser, onDismiss: {
            if otherRequested {
                otherRequested = false
                onOther?()
            }
        }) {
            PlayerChooserSheet(devices: devices, title: sheetTitle, message: sheetMessage,
                               initial: selection, otherTitle: onOther == nil ? nil : otherTitle,
                               yoursFirst: yoursFirst, recognized: recognized, blankTitle: blankTitle,
                               onChoose: { selection = $0 },
                               onOther: { otherRequested = true })
        }
    }
}

/// The sheet: search field, sectioned list, Cancel and Choose.
struct PlayerChooserSheet: View {

    let devices: DeviceMonitor
    let title: String
    let message: String
    let initial: PlayerID?
    let otherTitle: String?
    var yoursFirst = true
    var recognized: [PlayerID] = []
    var blankTitle: String?
    /// The chosen player, or `nil` for the blank row.
    let onChoose: (PlayerID?) -> Void
    let onOther: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var selection: PlayerID?
    @FocusState private var searchFocused: Bool

    private var sections: [PlayerChooserSection] {
        devices.catalog.chooserSections(setUp: Set(devices.setUpPlayers.map(\.id)), recognized: recognized,
                                        query: query, yoursFirst: yoursFirst)
    }

    /// The blank row is listed while nothing is searched for.
    private var showsBlank: Bool { blankTitle != nil && PlayerCatalog.searchWords(query).isEmpty }

    private var shownIDs: [PlayerID] {
        (showsBlank ? [PlayerChooserTable.blankID] : []) + sections.flatMap { $0.players.map(\.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(message).font(.callout).foregroundStyle(.secondary)
                TextField("Search", text: $query, prompt: Text("Search makers and models"))
                    .textFieldStyle(.roundedBorder)
                    .focused($searchFocused)
                    .padding(.top, 6)
            }
            .padding([.horizontal, .top], 16)
            .padding(.bottom, 10)

            Divider()
            list
            Divider()

            HStack(spacing: 8) {
                if let otherTitle {
                    Button(otherTitle) { other() }
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Choose") { choose(selection) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selection.map { !shownIDs.contains($0) } ?? true)
            }
            .padding(16)
        }
        .frame(width: 460, height: 480)
        .onAppear {
            selection = initial ?? (blankTitle == nil ? nil : PlayerChooserTable.blankID)
            searchFocused = true
        }
        // A search that hides the selected player selects the first one
        // shown, so Return chooses it.
        .onChange(of: query) {
            if let selection, shownIDs.contains(selection) { return }
            selection = shownIDs.first
        }
    }

    @ViewBuilder
    private var list: some View {
        if shownIDs.isEmpty {
            VStack(spacing: 6) {
                Text(otherTitle == nil ? "No Players Match" : "Can't Find Yours?").font(.headline)
                Text(otherTitle == nil ? "Try the maker's name, or part of the model." : "Try the maker's name, or describe your player in a few short pages.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if let otherTitle {
                    Button(otherTitle) { other() }
                        .padding(.top, 6)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PlayerChooserTable(sections: sections, blankTitle: showsBlank ? blankTitle : nil,
                               selection: $selection) { choose($0) }
        }
    }

    /// The other way out: close, then let the caller open its sheet.
    private func other() {
        onOther()
        dismiss()
    }

    private func choose(_ id: PlayerID?) {
        guard let id else { return }
        onChoose(id == PlayerChooserTable.blankID ? nil : id)
        dismiss()
    }
}
