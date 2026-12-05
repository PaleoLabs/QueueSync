//
//  AutoSyncAnswersSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The Advanced… sheet on a player's General tab (#99): answers, chosen
//  in advance, to the questions an automatic sync would otherwise stop and
//  ask. Each starts on today's behaviour. Nothing is saved until Done.
//

import SwiftUI

/// Chooses a player's `AutoSyncAnswers`.
struct AutoSyncAnswersSheet: View {

    /// The player's name, e.g. "“IPOD”".
    let playerName: String
    /// The drive, as `PlayerWording.drive` says it ("card", "iPod").
    let drive: String
    /// Called with the new answers on Done.
    let save: (AutoSyncAnswers) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var answers: AutoSyncAnswers

    init(answers: AutoSyncAnswers, playerName: String, drive: String, save: @escaping (AutoSyncAnswers) -> Void) {
        _answers = State(initialValue: answers)
        self.playerName = playerName
        self.drive = drive
        self.save = save
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 32)).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("When an Automatic Sync Needs a Decision").font(.title2.bold())
                    Text(playerName).foregroundStyle(.secondary)
                }
            }
            Text("Choose an answer in advance, and an automatic sync goes ahead instead of stopping to ask. With other players waiting, a sync that stops goes to the back of the line.")
                .fixedSize(horizontal: false, vertical: true)

            Form {
                Section {
                    Picker("Items no longer chosen", selection: $answers.removals) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.Removals.ask)
                        Text("Keep Them").tag(AutoSyncAnswers.Removals.keep)
                        Text("Remove Them").tag(AutoSyncAnswers.Removals.remove)
                    }
                    .help("Songs, audiobooks, podcast episodes and photos you deselected.")
                    if answers.removals == .remove { warning("Removes them from the \(drive) without asking.") }

                    Picker("Songs no longer in your library", selection: $answers.orphans) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.Orphans.ask)
                        Text("Keep Them").tag(AutoSyncAnswers.Orphans.keep)
                        Text("Move to Mac").tag(AutoSyncAnswers.Orphans.moveToMac)
                        Text("Delete Them").tag(AutoSyncAnswers.Orphans.delete)
                    }
                    .help("Songs QueueSync put on the \(drive) that have since left your Music library. The \(drive) may have the only copy.")
                    if answers.orphans == .delete { warning("Deletes them without asking. The \(drive) may have the only copy.") }

                    Picker("Removing more than 20%", selection: $answers.largeRemovals) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.LargeRemovals.ask)
                        Text("Go Ahead").tag(AutoSyncAnswers.LargeRemovals.goAhead)
                    }
                    .disabled(!answers.removesAnything)
                    .help("Only when one of the answers removes something.")
                    if answers.largeRemovals == .goAhead && answers.removesAnything {
                        warning("Goes ahead even when most of the \(drive) would be removed.")
                    }
                }
                Section {
                    Picker("Music QueueSync didn't put there", selection: $answers.cardOnly) {
                        Text("Leave Them").tag(CardOnlyAction.leave)
                        Text("Move to Mac").tag(CardOnlyAction.moveToMac)
                        Text("Delete Them").tag(CardOnlyAction.delete)
                    }
                    .help("Music copied by hand or by another app, and extra copies of songs in your library. These never stop a sync.")
                    if answers.cardOnly == .delete { warning("Deletes them without asking.") }

                    Picker("First sync", selection: $answers.firstSync) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.FirstSync.ask)
                        Text("Sync Without Review").tag(AutoSyncAnswers.FirstSync.syncWithoutReview)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

            Label("These apply only to automatic syncs. A sync you start yourself still asks. Not enough space, or a library that looks wrong, always stops a sync.",
                  systemImage: "info.circle")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Use Defaults") { answers = AutoSyncAnswers() }
                    .disabled(answers.isDefault)
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Done") {
                    save(answers)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 560)
    }

    /// The warning under an answer that removes things.
    private func warning(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.callout).foregroundStyle(.orange)
    }
}
