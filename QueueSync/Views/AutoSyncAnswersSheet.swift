//
//  AutoSyncAnswersSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The Advanced… sheet on a player's General tab (#99): answers, chosen
//  in advance, for what automatic syncs do without asking. Each starts on
//  the careful one. Nothing is saved until Done.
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
                VStack(alignment: .leading, spacing: 4) {
                    Text("When an Automatic Sync Needs a Decision").font(.title2.bold())
                    Text(playerName).foregroundStyle(.secondary)
                }
            }
            Text("Choose what automatic syncs do without asking.")
                .fixedSize(horizontal: false, vertical: true)

            Form {
                Section {
                    answerPicker("Music QueueSync didn't put there", selection: $answers.cardOnly, caption: cardOnlyCaption) {
                        Text("Leave Them").tag(CardOnlyAction.leave)
                        Text("Delete Them").tag(CardOnlyAction.delete)
                    }
                    .help("Music copied by hand or by another app, and extra copies of songs in your library.")
                }
                Section {
                    answerPicker("When a sync finishes", selection: $answers.whenFinished, caption: whenFinishedCaption) {
                        Text("Leave It Connected").tag(AutoSyncAnswers.WhenFinished.stayConnected)
                        Text("Eject").tag(AutoSyncAnswers.WhenFinished.eject)
                    }
                    .help("Only after a clean finish: a sync that stops for review, fails, or leaves files on the \(drive) for you to look at keeps it connected. To keep the player connected, choose Stay Connected in the notification or use QueueSync.")
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

            Label("A first sync, too little space or a problem with a library always stops an automatic sync.",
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
        .frame(width: 620)
    }

    // MARK: - Captions

    /// A line under each answer, always there so nothing moves when the
    /// answer changes. A warning when it removes things without asking.
    private struct Caption {
        let text: String
        var isWarning = false
    }

    private var cardOnlyCaption: Caption {
        switch answers.cardOnly {
        case .leave: return Caption(text: "Copied by hand or by another app.")
        case .delete: return Caption(text: "Deletes them without asking.", isWarning: true)
        }
    }

    private var whenFinishedCaption: Caption {
        switch answers.whenFinished {
        case .stayConnected: return Caption(text: "You eject the player yourself when done.")
        case .eject: return Caption(text: "You get \(AutoSyncController.ejectCountdownSeconds) seconds to stop the eject.")
        }
    }

    /// A picker with its caption under the title.
    private func answerPicker<Value: Hashable, Choices: View>(_ title: String, selection: Binding<Value>, caption: Caption,
                                                                @ViewBuilder choices: () -> Choices) -> some View {
        Picker(selection: selection) {
            choices()
        } label: {
            Text(title)
            if caption.isWarning {
                Text("\(Image(systemName: "exclamationmark.triangle")) \(caption.text)").foregroundStyle(.orange)
            } else {
                Text(caption.text)
            }
        }
    }
}
