//
//  CardToolsSheets.swift
//  QueueSync › Views
//
//  PURPOSE
//  `VerifyCardSheet`: check every song on the card against the Mac,
//  then re-copy damaged or missing ones. (The Pod data backup is in
//  `PodDataSection.swift`.)
//
//  HOW IT FITS
//  Presented by `RootView`. State lives in `CardVerifyModel`.
//

import AppKit
import SwiftUI

// MARK: - Verify Card

/// Verifies the card's songs.
struct VerifyCardSheet: View {

    let model: CardVerifyModel
    let devices: DeviceMonitor

    /// What the text calls the drive: "card", "built-in memory" or "iPod".
    private var drive: String { PlayerWording.drive(devices.connected?.profile) }
    private var isCard: Bool { PlayerWording.isCard(devices.connected?.profile) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.shield").font(.system(size: 32)).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Verify \(PlayerWording.driveTitle(devices.connected?.profile))").font(.title2.bold())
                    if let name = devices.connected?.device.name {
                        Text("“\(name)”").foregroundStyle(.secondary)
                    }
                }
            }
            switch model.phase {
            case .ready: ready
            case .checking: working(title: "Checking songs…", cancel: "Stop")
            case .checked: checked
            case .repairing: working(title: "Copying songs again…", cancel: "Stop")
            case .repaired: repaired
            case .failed(let message): failed(message)
            }
        }
        .padding(24)
        .frame(width: 520)
        .interactiveDismissDisabled(model.isBusy)
    }

    @ViewBuilder
    private var ready: some View {
        Text("Compares every song QueueSync copied with the one on your Mac, byte for byte, to find files the \(drive) has damaged.")
            .help(isCard ? "microSD cards can damage files without any warning; this finds them so they can be copied again."
                  : "Storage can damage files without any warning; this finds them so they can be copied again.")
            .fixedSize(horizontal: false, vertical: true)
        Label("Nothing is changed while checking. Reading the whole \(drive) can take a while over USB"
              + (isCard ? "; a card reader is faster." : ".") + " You can stop at any time.",
              systemImage: "info.circle")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        HStack {
            Spacer()
            Button("Cancel") { model.close() }.keyboardShortcut(.cancelAction)
            Button("Start Checking") { model.startCheck() }.keyboardShortcut(.defaultAction)
        }
    }

    @ViewBuilder
    private func working(title: String, cancel: String) -> some View {
        let progress = model.progress
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
            ProgressView(value: progress.fraction)
            Text(model.secondsRemaining.map(TimeRemainingEstimator.describe) ?? "Estimating time remaining…")
                .font(.callout).foregroundStyle(.secondary)
            Text(progress.current.isEmpty ? " " : progress.current).lineLimit(1).truncationMode(.middle)
            Text("\(progress.songsDone.formatted()) of \(progress.totalSongs.formatted()) songs · "
                 + "\(Int64(progress.bytesDone).formatted(.byteCount(style: .file))) of "
                 + "\(Int64(progress.totalBytes).formatted(.byteCount(style: .file)))")
                .font(.callout).foregroundStyle(.secondary).monospacedDigit()
        }
        HStack {
            Text("Keep the \(drive) connected.").font(.callout).foregroundStyle(.secondary)
            Spacer()
            Button(cancel) { model.cancel() }.keyboardShortcut(.cancelAction)
        }
    }

    @ViewBuilder
    private var checked: some View {
        if let result = model.result {
            if result.problems.isEmpty {
                Label(result.wasCancelled ? "Stopped. \(result.verified.formatted()) songs checked so far are fine."
                                          : "All \(result.verified.formatted()) songs checked are fine.\(result.verified == 0 ? " 😃" : "")",
                      systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green).font(.headline)
            } else {
                Label("\(pluralized(result.problems.count, "song")) \(result.problems.count == 1 ? "needs" : "need") copying again.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).font(.headline)
                List(result.problems) { problem in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(problem.title).lineLimit(1)
                        Text("\(problem.explanation(on: drive)) · \(problem.path)")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                }
                .frame(height: 180)
            }
            skippedNote(result)
            HStack {
                Spacer()
                if result.problems.isEmpty {
                    ejectButton
                    Button("Done") { model.close() }.keyboardShortcut(.defaultAction)
                } else {
                    Button("Close") { model.close() }.keyboardShortcut(.cancelAction)
                    Button("Copy \(pluralized(result.problems.count, "Song")) Again") { model.repair() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    @ViewBuilder
    private func skippedNote(_ result: VerifyResult) -> some View {
        let notes = [
            result.skippedChanged > 0 ? "\(result.skippedChanged.formatted()) changed on your Mac since copying (your next sync updates them)" : nil,
            result.skippedConverted > 0 ? "\(result.skippedConverted.formatted()) converted on the way, so they can't be compared with your Mac" : nil,
            result.skippedCovered > 0 ? "\(result.skippedCovered.formatted()) with a cover added, so they can't be compared with your Mac" : nil,
            result.skippedNoMacFile > 0 ? "\(result.skippedNoMacFile.formatted()) couldn't be compared because the song isn't on your Mac" : nil,
        ].compactMap { $0 } + result.skippedNoAccess.sorted { $0.key < $1.key }.map { reason, count in
            "\(count.formatted()) couldn't be compared because \(reason)"
        }
        if !notes.isEmpty {
            Text("Not checked: " + notes.joined(separator: "; ") + ".")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var repaired: some View {
        if let report = model.repairReport {
            if report.succeeded {
                Label("Copied \(pluralized(report.updated, "song")) again. \(report.updated == 1 ? "It's" : "They're") fine now.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green).font(.headline)
            } else {
                Label(report.abortReason ?? (report.wasCancelled ? "Stopped." : "\(pluralized(report.errors.count, "song")) couldn't be copied."),
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if report.updated > 0, model.result?.foundDamage == true {
                Text("If the same songs keep coming back damaged, the \(drive) may be failing. Consider replacing it.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if let log = report.logURL {
                    Button("Show Logs in Finder") { NSWorkspace.shared.activateFileViewerSelecting([log]) }
                }
                Spacer()
                if report.succeeded { ejectButton }
                Button("Done") { model.close() }.keyboardShortcut(.defaultAction)
            }
        }
    }

    /// Closes the sheet, then ejects the card, so it can be pulled right after a clean check.
    private var ejectButton: some View {
        Button("Eject") {
            model.close()
            Task { await devices.eject() }
        }
        .disabled(devices.connected == nil || devices.isEjecting)
        .help("Eject the \(drive)")
    }

    @ViewBuilder
    private func failed(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
        HStack {
            Spacer()
            Button("Close") { model.close() }.keyboardShortcut(.defaultAction)
        }
    }
}
