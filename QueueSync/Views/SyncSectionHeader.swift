//
//  SyncSectionHeader.swift
//  QueueSync › Views
//
//  PURPOSE
//  The top of every content tab on the Q2's page, laid out like Finder's
//  iPod page: a "Sync … onto [Q2]" checkbox on its own line, then a
//  right-aligned "Sync:" label with the choices stacked under each other,
//  then an optional note, then the player definition's note for the
//  feature, if it has one (#180). Unticking the box dims the choices; each tab
//  dims its own list below too. Also the page a tab shows when a message
//  takes the list's place (`SyncMessagePage`), with its Turn Off button.
//
//  HOW IT FITS
//  Used by the Music and Audiobooks tabs, and meant for any later kind of
//  content (podcasts…), so every tab looks and behaves the same. The
//  bindings are edits through `DeviceMonitor.editSyncSettings`, saved
//  only on Apply.
//

import SwiftUI

/// One radio button under "Sync:".
struct SyncChoiceOption<Value: Hashable>: Identifiable {
    let label: String
    let value: Value
    var id: Value { value }
}

/// "Sync … onto [Q2]", then "Sync:" with stacked choices, then a note.
struct SyncSectionHeader<Value: Hashable, Note: View>: View {

    /// The checkbox's title, e.g. "Sync music onto User's Q2".
    let title: String

    /// The checkbox.
    @Binding var isEnabled: Bool

    /// The chosen radio button.
    @Binding var choice: Value

    /// The radio buttons, top to bottom.
    let options: [SyncChoiceOption<Value>]

    /// The player definition's note for this tab's feature
    /// (`DeviceProfile.featureNotes`), e.g. that playlists are untested on
    /// this player. Shown under `note`, whenever there is one.
    var featureNote: String? = nil

    /// The note's hover tip, for details that don't fit one line.
    var featureNoteHelp: String? = nil

    /// Shown under the choices (warnings, hints). Lay it out at a fixed
    /// place so the list below doesn't jump when it comes and goes.
    @ViewBuilder var note: () -> Note

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(title, isOn: $isEnabled)
                .toggleStyle(.checkbox)

            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 0) {
                GridRow {
                    Text("Sync:")
                        .gridColumnAlignment(.trailing)
                    Picker("Sync", selection: $choice) {
                        ForEach(options) { Text($0.label).tag($0.value) }
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                }
            }
            .padding(.leading, 22)
            .disabled(!isEnabled)

            note()
            if let featureNote {
                SyncSectionNote(text: featureNote, systemImage: "info.circle")
                    .font(.callout)
                    .help(featureNoteHelp ?? "")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

extension SyncSectionHeader where Note == EmptyView {

    /// A header with no note.
    init(title: String, isEnabled: Binding<Bool>, choice: Binding<Value>, options: [SyncChoiceOption<Value>]) {
        self.init(title: title, isEnabled: isEnabled, choice: choice, options: options) { EmptyView() }
    }
}

/// A one-line hint or warning under a `SyncSectionHeader`.
struct SyncSectionNote: View {

    let text: String
    let systemImage: String
    /// Orange for warnings, the accent colour for a first step.
    var color: Color = .secondary
    /// `false` in a `SyncSectionButtonNote`, whose button follows the text.
    var fillsWidth = true

    var body: some View {
        Label(text, systemImage: systemImage)
            .foregroundStyle(color)
            // Wraps to the width it's given. Not `fixedSize(vertical:)`:
            // that made the line ask for a huge minimum height when
            // measured narrow (#43).
            .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
    }
}

/// A `SyncSectionNote` with the button that fixes what it says, right after
/// the text: at the far edge it's hard to find and doesn't look related.
/// Narrow, the text wraps and the button stays beside it.
struct SyncSectionButtonNote: View {

    let text: String
    let systemImage: String
    var color: Color = .secondary
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            SyncSectionNote(text: text, systemImage: systemImage, color: color, fillsWidth: false)
            Button(buttonTitle, action: action)
                .controlSize(.small)
                .fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A message that takes the place of a tab's list: no access, a library that
/// couldn't be read, or an empty one. There's no "Sync … onto" checkbox above
/// it (#310), only the orange note when the next sync removes something.
struct SyncMessagePage<Message: View>: View {

    /// The orange note's text, or `nil` for none.
    let warning: String?
    @ViewBuilder let message: Message

    var body: some View {
        VStack(spacing: 0) {
            if let warning {
                SyncSectionNote(text: warning, systemImage: "exclamationmark.triangle", color: .orange)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            }
            message
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// A message's buttons on a player's tab, with a quiet "Turn Off Music" (or
/// Audiobooks…) below them while that kind is on, since the message hides its
/// checkbox (#310). It's the same edit as unchecking the box: nothing happens
/// until Apply, and Revert undoes it.
struct SyncMessageButtons<Buttons: View>: View {

    let kind: ContentKind
    /// The connected player's settings, or `nil` in the sidebar's browsers,
    /// which have no Turn Off button.
    let devices: DeviceMonitor?
    @ViewBuilder let buttons: Buttons

    var body: some View {
        if let devices, let settings = devices.shownSyncSettings, kind.choice(in: settings).isEnabled {
            // `ContentUnavailableView` puts its buttons side by side.
            VStack(spacing: 12) {
                // At their own width: squeezed, a long title is cut off.
                HStack { buttons }
                    .fixedSize()
                Button("Turn Off \(kind.title)") {
                    devices.editSyncSettings { $0.turnOff(kind) }
                }
                .buttonStyle(.borderless)
            }
        } else {
            buttons
        }
    }
}
