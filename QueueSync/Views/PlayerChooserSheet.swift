//
//  PlayerChooserSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  Picking a player from a long list (#151). A choice shows as one line,
//  the chosen player and a Choose… button (`PlayerChooserField`); the
//  button opens a sheet with a search field and the players in sections:
//  Your Players first, then each maker's players, custom players, and the
//  catch-all players last (`PlayerCatalog.chooserSections`). A pop-up menu
//  stopped working once the catalog passed about 20 players.
//
//  HOW IT FITS
//  Used for "Your player:" on `ConnectPlayerView`, "Player:" in
//  `NewDeviceSheet` and "Start from:" on the custom player wizard's Start
//  From page, so all three match. A link under the list offers the other
//  way out where there is one: set up a new player (setup window) or start
//  from a blank player (wizard). It runs after the sheet has closed, so the
//  wizard's own sheet can open.
//
//  LOOK
//  A compact list: no lines between rows, small bold section headers, and
//  a line under Your Players so it reads apart from the makers' groups.
//  The wizard's Start From has no Your Players section (`yoursFirst`).
//

import SwiftUI

/// The chosen player and a Choose… button that opens `PlayerChooserSheet`.
struct PlayerChooserField: View {

    let label: String
    let devices: DeviceMonitor
    @Binding var selection: PlayerID?
    /// Shown while no player is chosen, e.g. "A Blank Player".
    var noneTitle = "None"
    /// The sheet's title and the line under it.
    var sheetTitle = "Choose Your Player"
    var sheetMessage = "Search, or pick your player from the list."
    /// The link under the list, and what it does once the sheet has closed.
    var otherTitle: String?
    var onOther: (() -> Void)?
    /// `false` lists the players set up under their makers instead of first.
    var yoursFirst = true

    @State private var showsChooser = false
    @State private var otherRequested = false

    private var player: PlayerDefinition? { selection.flatMap(devices.catalog.definition) }

    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 8) {
                if let player {
                    Label(player.identity.fullName, systemImage: player.identity.symbolName)
                } else {
                    Text(noneTitle).foregroundStyle(.secondary)
                }
                Button("Choose…") { showsChooser = true }
            }
        }
        .sheet(isPresented: $showsChooser, onDismiss: {
            if otherRequested {
                otherRequested = false
                onOther?()
            }
        }) {
            PlayerChooserSheet(devices: devices, title: sheetTitle, message: sheetMessage,
                               initial: selection, otherTitle: onOther == nil ? nil : otherTitle,
                               yoursFirst: yoursFirst,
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
    let onChoose: (PlayerID) -> Void
    let onOther: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var selection: PlayerID?
    @FocusState private var searchFocused: Bool

    private var sections: [PlayerChooserSection] {
        devices.catalog.chooserSections(setUp: Set(devices.setUpPlayers.map(\.id)), query: query,
                                        yoursFirst: yoursFirst)
    }

    private var shownIDs: [PlayerID] { sections.flatMap { $0.players.map(\.id) } }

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
                    Button(otherTitle) {
                        onOther()
                        dismiss()
                    }
                    .buttonStyle(.link)
                    .font(.callout)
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
            selection = initial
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
        if sections.isEmpty {
            VStack(spacing: 6) {
                Text("No Players Match").font(.headline)
                Text(otherTitle == nil ? "Try the maker's name, or part of the model." : "Try the maker's name, or use the link below.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                List(selection: $selection) {
                    ForEach(sections) { section in
                        Section {
                            ForEach(section.players) { player in
                                Label(player.identity.fullName, systemImage: player.identity.symbolName)
                                    .tag(player.id)
                                    .id(player.id)
                                    .listRowSeparator(.hidden)
                            }
                        } header: {
                            Text(section.title)
                                .font(.subheadline.bold())
                                .foregroundStyle(.secondary)
                        } footer: {
                            // Your Players, then a line before the makers.
                            if section.title == "Your Players", sections.count > 1 {
                                Divider().padding(.top, 6)
                            }
                        }
                        .listSectionSeparator(.hidden)
                    }
                }
                .listStyle(.inset)
                .environment(\.defaultMinListRowHeight, 22)
                .contextMenu(forSelectionType: PlayerID.self, menu: { _ in }, primaryAction: { ids in
                    choose(ids.first)
                })
                .onAppear {
                    if let initial { proxy.scrollTo(initial, anchor: .center) }
                }
            }
        }
    }

    private func choose(_ id: PlayerID?) {
        guard let id else { return }
        onChoose(id)
        dismiss()
    }
}
