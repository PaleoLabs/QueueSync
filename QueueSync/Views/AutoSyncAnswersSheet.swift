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
                    answerPicker("Items no longer chosen", selection: $answers.removals, caption: removalsCaption) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.Removals.ask)
                        Text("Keep Them").tag(AutoSyncAnswers.Removals.keep)
                        Text("Remove Them").tag(AutoSyncAnswers.Removals.remove)
                    }
                    .help("Songs, audiobooks, podcast episodes and photos you deselected.")

                    answerPicker("Songs no longer in your library", selection: $answers.orphans, caption: orphansCaption) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.Orphans.ask)
                        Text("Keep Them").tag(AutoSyncAnswers.Orphans.keep)
                        Text("Move to Mac").tag(AutoSyncAnswers.Orphans.moveToMac)
                        Text("Delete Them").tag(AutoSyncAnswers.Orphans.delete)
                    }
                    .help("Songs QueueSync put on the \(drive) that have since left your Music library.")

                    answerPicker("Removing more than 20%", selection: $answers.largeRemovals, caption: largeRemovalsCaption) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.LargeRemovals.ask)
                        Text("Go Ahead").tag(AutoSyncAnswers.LargeRemovals.goAhead)
                    }
                    .disabled(!answers.removesAnything)
                }
                Section {
                    answerPicker("Music QueueSync didn't put there", selection: $answers.cardOnly, caption: cardOnlyCaption) {
                        Text("Leave Them").tag(CardOnlyAction.leave)
                        Text("Move to Mac").tag(CardOnlyAction.moveToMac)
                        Text("Delete Them").tag(CardOnlyAction.delete)
                    }
                    .help("Music copied by hand or by another app, and extra copies of songs in your library.")

                    answerPicker("First sync", selection: $answers.firstSync, caption: firstSyncCaption) {
                        Text("Stop and Ask").tag(AutoSyncAnswers.FirstSync.ask)
                        Text("Sync Without Review").tag(AutoSyncAnswers.FirstSync.syncWithoutReview)
                    }
                }
                Section {
                    answerPicker("When a sync finishes", selection: $answers.whenFinished, caption: whenFinishedCaption) {
                        Text("Leave It Connected").tag(AutoSyncAnswers.WhenFinished.stayConnected)
                        Text("Eject").tag(AutoSyncAnswers.WhenFinished.eject)
                    }
                    .help("Only after a clean finish: a sync that stops for review, fails, or leaves files on the \(drive) for you to look at keeps it connected.")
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
        .frame(width: 620)
    }

    // MARK: - Captions

    /// A line under each answer, always there so nothing moves when the
    /// answer changes. A warning when it removes things without asking.
    private struct Caption {
        let text: String
        var isWarning = false
    }

    private static let waits = Caption(text: "The sync waits for you to decide.")

    private var removalsCaption: Caption {
        switch answers.removals {
        case .ask: return Self.waits
        case .keep: return Caption(text: "They stay on the \(drive), and the sync goes ahead.")
        case .remove: return Caption(text: "Removes them from the \(drive) without asking.", isWarning: true)
        }
    }

    private var orphansCaption: Caption {
        switch answers.orphans {
        case .ask: return Self.waits
        case .keep: return Caption(text: "They stay on the \(drive), and the sync goes ahead.")
        case .moveToMac: return Caption(text: "Copies them to your Mac, then takes them off the \(drive).")
        case .delete: return Caption(text: "Deletes them. The \(drive) may have the only copy.", isWarning: true)
        }
    }

    private var largeRemovalsCaption: Caption {
        guard answers.removesAnything else { return Caption(text: "Only used when an answer above removes something.") }
        switch answers.largeRemovals {
        case .ask: return Caption(text: "The sync waits for you before removing that much.")
        case .goAhead: return Caption(text: "Goes ahead even when most of the \(drive) would be removed.", isWarning: true)
        }
    }

    private var cardOnlyCaption: Caption {
        switch answers.cardOnly {
        case .leave: return Caption(text: "They stay on the \(drive). These never stop a sync.")
        case .moveToMac: return Caption(text: "Copies them to your Mac, then takes them off the \(drive).")
        case .delete: return Caption(text: "Deletes them without asking.", isWarning: true)
        }
    }

    private var firstSyncCaption: Caption {
        switch answers.firstSync {
        case .ask: return Caption(text: "You review the \(drive)'s first sync yourself.")
        case .syncWithoutReview: return Caption(text: "The first sync goes ahead without the preview.")
        }
    }

    private var whenFinishedCaption: Caption {
        switch answers.whenFinished {
        case .stayConnected: return Caption(text: "It stays connected, ready to use or sync again.")
        case .eject: return Caption(text: "Ejects it when the sync finishes with nothing to look at, so you can unplug it. It counts down for \(AutoSyncController.ejectCountdownSeconds) seconds first: choose Stay Connected, or use QueueSync, to keep it connected.")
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
