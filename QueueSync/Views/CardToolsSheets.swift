//
//  CardToolsSheets.swift
//  QueueSync › Views
//
//  PURPOSE
//  `VerifyCardSheet`: check every file QueueSync put on the card, then make
//  damaged or missing ones again. (The Pod data backup is in
//  `PodDataSection.swift`.)
//
//  HOW IT FITS
//  Presented by `RootView`. State lives in `CardVerifyModel`.
//

import AppKit
import SwiftUI

// MARK: - Verify Card

/// Verifies the card's files.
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
            case .checking: working(title: "Checking files…", cancel: "Stop")
            case .checked: checked
            case .repairing: working(title: "Fixing files…", cancel: "Stop")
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
        Text("Check the files on this \(drive) for damage.")
            .help("Reading the whole \(drive) can take a while over USB" + (isCard ? "; a card reader is faster." : "."))
            .fixedSize(horizontal: false, vertical: true)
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
            Text("\(progress.filesDone.formatted()) of \(progress.totalFiles.formatted()) files · "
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
                Label(result.headline, systemImage: result.isIncomplete ? "info.circle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(result.isIncomplete ? Color.secondary : .green).font(.headline)
            } else {
                Label(result.headline, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).font(.headline)
                List(result.problems) { problem in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(problem.title).lineLimit(1)
                        Text("\(explanation(problem)) · \(problem.path)")
                            .font(.caption).foregroundStyle(.secondary).truncationMode(.middle)
                            // On one line, the reason would be what's cut out.
                            .lineLimit(model.repair?.reasons[problem.file] == nil ? 1 : 2)
                            .help("\(explanation(problem)) · \(problem.path)")
                    }
                }
                .frame(height: 180)
            }
            notes(result)
            HStack {
                Spacer()
                if let count = model.repair?.fixable.count, count > 0 {
                    Button("Close") { model.close() }.keyboardShortcut(.cancelAction)
                    Button("Fix \(pluralized(count, "File"))") { model.fix() }.keyboardShortcut(.defaultAction)
                } else {
                    ejectButton
                    Button("Done") { model.close() }.keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    /// What's wrong with a file, and why it can't be fixed if it can't.
    private func explanation(_ problem: VerifyProblem) -> String {
        guard let reason = model.repair?.reasons[problem.file] else { return problem.explanation }
        return "\(problem.explanation), and can't be fixed: \(reason)"
    }

    /// How far a stopped check got, what was left alone, and what wasn't checked.
    @ViewBuilder
    private func notes(_ result: VerifyResult) -> some View {
        if let stopped = result.stoppedLine {
            Text(stopped).font(.callout).foregroundStyle(.secondary)
        }
        if let changed = result.changedLine(on: drive) {
            Text(changed)
                .help(result.changedOnCard.prefix(20).joined(separator: "\n"))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        if let title = result.notCheckedTitle {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                ForEach(result.notCheckedLines, id: \.self) { Text($0) }
            }
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var repaired: some View {
        if let report = model.repairReport {
            let fixable = model.repair?.fixable.count ?? 0
            let unfixable = (model.result?.problems.count ?? 0) - fixable
            let unfixed = report.unfixedLine(of: fixable, unfixable: unfixable, recheck: model.recheck, drive: drive)
            if let unfixed {
                Label(unfixed, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label("\(pluralized(model.fixedCount, "file")) fixed.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green).font(.headline)
                if let left = model.result?.unfixableLine(fixable: fixable) {
                    Text(left).font(.callout).foregroundStyle(.secondary)
                }
            }
            if model.fixedCount > 0 {
                Text("If files keep getting damaged, the \(drive) may be failing.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if let log = report.logURL {
                    Button("Show Logs in Finder") { NSWorkspace.shared.activateFileViewerSelecting([log]) }
                }
                Spacer()
                if unfixed == nil { ejectButton }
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
        if let anchor = model.failureHelpAnchor {
            HelpLink("How to Fix This", anchor: anchor)
                .font(.callout)
        }
        HStack {
            Spacer()
            Button("Close") { model.close() }.keyboardShortcut(.defaultAction)
        }
    }
}
