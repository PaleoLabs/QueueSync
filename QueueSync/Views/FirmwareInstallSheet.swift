//
//  FirmwareInstallSheet.swift
//  QueueSync › Views
//
//  PURPOSE
//  The "Install Firmware" sheet, in three steps:
//    1. Choose Q2 Pod (the latest GitHub release) or Shanling stock (the
//       copy saved on the Mac, or a file you downloaded from Shanling).
//    2. Progress: downloading, checking, copying to the card.
//    3. What to do on the Q2: eject, TF card update, wait for the restart.
//  Before Q2 Pod with no stock copy saved, a "stock first" step offers to
//  get Shanling's file so there's a way back (it can be skipped, and
//  turned off for this Q2 with "Don't ask again"). This is where the way
//  back is offered, for every player (#94). Where QueueSync can download
//  the stock file itself (the R1, #93), the step and the stock tab offer
//  "Download HiBy's Firmware"; Choose Stock File… stays as the fallback.
//  The text names the player, maker, file and menu path from the
//  definition (`FirmwareWording`).
//  "Choose File…" (or dropping the zip / update.tar onto the sheet) always
//  works, with a link to the download page.
//
//  HOW IT FITS
//  Presented by `RootView` when `FirmwareInstaller.isPresentingSheet`.
//  Opened from the General tab and the Device menu.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (every build does; the switch
//  is there so firmware installs can be turned off).
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

#if FIRMWARE_INSTALL

/// Installs firmware onto a player's card.
struct FirmwareInstallSheet: View {

    let installer: FirmwareInstaller
    let devices: DeviceMonitor

    /// The stock-first step's "Don't ask again for this <player>" (applies on Skip).
    @State private var dontAskAgain = false

    /// How this player's firmware things are named.
    private var words: FirmwareWording {
        if let profile = devices.connected?.profile { return FirmwareWording(profile: profile) }
        return FirmwareWording(playerID: installer.playerID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "cpu")
                    .font(.system(size: 32))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Install Firmware").font(.title2.bold())
                    if let connected = devices.connected {
                        Text("“\(connected.device.name)” runs \(connected.profile.firmwareName) now.")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            switch installer.step {
            case .choosing: choosing
            case .stockFirst: stockFirst
            case .working(let title, let fraction): working(title, fraction: fraction)
            case .placed(let image): placed(image)
            case .failed(let message): failed(message)
            }
        }
        .padding(24)
        .frame(width: 520)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first, !installer.isBusy, devices.connected != nil else { return false }
            if case .stockFirst = installer.step {
                installer.saveStock(file: url)
            } else {
                installer.install(file: url)
            }
            return true
        }
        .interactiveDismissDisabled(installer.isBusy)
    }

    // MARK: Step 1

    @ViewBuilder
    private var choosing: some View {
        Picker("Firmware", selection: Binding(get: { installer.targetID }, set: { installer.targetID = $0 })) {
            ForEach(installer.firmwares) { Text($0.name).tag(Optional($0.id)) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()

        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                offerSummary
                Text(installer.target?.source.summary ?? "")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(4)
        }

        Label(words.installNote(stock: targetIsStock),
              systemImage: "info.circle")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

        HStack {
            Button("Choose File…") { chooseFile() }
                .help("Use a firmware zip or \(words.fileName) you downloaded yourself")
            Spacer()
            Button("Cancel") { installer.close() }
                .keyboardShortcut(.cancelAction)
            Button(!targetIsStock ? "Download and Copy to Card" : "Copy to Card") {
                installer.installSelected()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!canInstall)
        }
    }

    /// The version line for the selected firmware.
    @ViewBuilder
    private var offerSummary: some View {
        if targetIsStock {
            stockSummary
        } else {
            switch installer.releaseOffer {
            case .ready(let offer):
                HStack {
                    Text(offer.displayName).font(.headline)
                    Spacer()
                    Link("Release Notes", destination: offer.infoPage)
                }
            case .unavailable(let message):
                VStack(alignment: .leading, spacing: 6) {
                    Label("Couldn't find the download. \(message)", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    manualHelp
                }
            case .loading:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Looking up the latest version…").foregroundStyle(.secondary)
                }
            }
        }
    }

    /// The saved stock copy, or how to get one.
    @ViewBuilder
    private var stockSummary: some View {
        if let saved = installer.savedStockForPlayer {
            HStack {
                Text(saved.image.displayName).font(.headline)
                Text("saved on your Mac \(saved.savedAt.formatted(date: .abbreviated, time: .omitted))")
                    .foregroundStyle(.secondary)
                Spacer()
                if let page = installer.stockFirmware?.source.downloadPage {
                    Link(words.makersPageShort, destination: page)
                }
            }
            if let newer = words.newerStockLine {
                Text(newer)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("No stock firmware saved on your Mac yet.").font(.headline)
                manualHelp
                if words.stockDownload != nil {
                    stockSaveStatus.font(.callout)
                    Button(words.downloadStockButton) { installer.downloadStock() }
                        .disabled(installer.isSavingStock)
                }
            }
        }
    }

    /// `true` when the stock firmware is picked.
    private var targetIsStock: Bool { installer.target?.source.isStock ?? false }

    private var canInstall: Bool {
        if targetIsStock {
            guard installer.savedStockForPlayer != nil else { return false }
        } else {
            guard case .ready(let offer) = installer.releaseOffer, offer.firmware == installer.target else { return false }
        }
        return devices.connected?.accessURL != nil
    }

    // MARK: Stock first

    @ViewBuilder
    private var stockFirst: some View {
        if let saved = installer.savedStockForPlayer {
            Label("\(saved.image.displayName) is saved on your Mac. You can go back to stock any time from Install Firmware…",
                  systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel") { installer.close() }
                    .keyboardShortcut(.cancelAction)
                Button(installer.target.map { "Continue to \($0.name)" } ?? "Continue") { installer.continueAfterStockFirst() }
                    .keyboardShortcut(.defaultAction)
            }
        } else {
            Text("First, Save \(words.maker)'s Firmware").font(.headline)
            Text(words.saveStockReason(cardNote: "Nothing goes on the card yet."))
                .fixedSize(horizontal: false, vertical: true)
            stockSaveStatus
            if let page = installer.stockFirmware?.source.downloadPage {
                Link(words.openMakersPage, destination: page)
            }
            Label("If you skip this, you may not be able to go back to \(words.stockFirmware).",
                  systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Don't ask again for this \(words.player)", isOn: $dontAskAgain)
                .help("Skip this step for this \(words.player) from now on. You can turn it back on in the \(words.player) page's General tab.")
            HStack {
                Button("Skip") { installer.continueAfterStockFirst(dontAskAgain: dontAskAgain) }
                    .help("Install \(installer.target?.name ?? "the firmware") without saving \(words.stockFirmware) first")
                    .disabled(installer.isSavingStock)
                Spacer()
                Button("Cancel") { installer.close() }
                    .keyboardShortcut(.cancelAction)
                if words.stockDownload != nil {
                    Button("Choose Stock File…") { chooseStockFile() }
                        .disabled(installer.isSavingStock)
                    Button(words.downloadStockButton) { installer.downloadStock() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(installer.isSavingStock)
                } else {
                    Button("Choose Stock File…") { chooseStockFile() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(installer.isSavingStock)
                }
            }
        }
    }

    /// Downloading, checking and saving the stock file, or what went wrong.
    @ViewBuilder
    private var stockSaveStatus: some View {
        if installer.isSavingStock {
            if let fraction = installer.stockDownloadFraction {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Downloading \(words.stockFirmware)…").foregroundStyle(.secondary)
                    ProgressView(value: fraction)
                }
            } else {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Checking and saving…").foregroundStyle(.secondary)
                }
            }
        } else if let error = installer.stockSaveError {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Step 2

    @ViewBuilder
    private func working(_ title: String, fraction: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
            if let fraction {
                ProgressView(value: fraction)
            } else {
                ProgressView().progressViewStyle(.linear)
            }
            Text("Keep the card connected.").font(.callout).foregroundStyle(.secondary)
        }
        HStack {
            Spacer()
            Button("Cancel") { installer.cancel() }
                .keyboardShortcut(.cancelAction)
        }
    }

    // MARK: Step 3

    @ViewBuilder
    private func placed(_ image: FirmwareImageInfo) -> some View {
        let connection = devices.connected?.connection ?? .unknown

        Label("\(image.displayName) is on the card, ready to install.", systemImage: "checkmark.circle.fill")
            .foregroundStyle(.green)
            .font(.headline)

        NumberedSteps(steps: [
            connection.ejectStep(playerName: words.player),
        ] + words.installSteps(newFirmware: image.firmware?.name ?? "the new firmware"))

        if let recovery = words.recoveryLine {
            Text(recovery)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let help = image.firmware?.source.recoveryHelp {
            Link("If the \(words.player) won't start up afterwards…", destination: help)
                .font(.callout)
        }

        HStack {
            Spacer()
            Button("Done") { installer.close() }
            Button("Eject Now") {
                installer.close()
                Task { await devices.eject() }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(devices.connected == nil || devices.isEjecting)
        }
    }

    // MARK: Failure

    @ViewBuilder
    private func failed(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
        Text("Nothing was put on the card.").font(.callout).foregroundStyle(.secondary)
        manualHelp
        HStack {
            Button("Choose File…") { chooseFile() }
            Spacer()
            Button("Close") { installer.close() }
                .keyboardShortcut(.cancelAction)
            Button("Try Again") { installer.startOver() }
                .keyboardShortcut(.defaultAction)
        }
    }

    /// How to fetch the file yourself.
    private var manualHelp: some View {
        let words = words
        let target = installer.target
        return VStack(alignment: .leading, spacing: 4) {
            Text(!targetIsStock
                 ? "You can download it yourself, then click Choose File… or drop the zip or \(words.fileName) here. QueueSync checks it the same way."
                 : words.downloadStockLine)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            if let target {
                Link(words.openPageTitle(for: target), destination: target.source.downloadPage)
                    .font(.callout)
            }
        }
    }

    /// Lets the user pick a firmware zip or update.tar.
    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.message = "Choose \(installer.target?.name ?? "the") firmware: the zip you downloaded, or \(words.fileName)."
        panel.prompt = "Use This File"
        panel.allowedContentTypes = Self.firmwareFileTypes(words)
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        installer.install(file: url)
    }

    /// Lets the user pick Shanling's zip or update.tar to save on the Mac.
    private func chooseStockFile() {
        guard let url = Self.pickStockFile(words) else { return }
        installer.saveStock(file: url)
    }

    /// The Open panel for the maker's zip or firmware file.
    static func pickStockFile(_ words: FirmwareWording) -> URL? {
        let panel = NSOpenPanel()
        panel.message = "Choose \(words.maker)'s stock firmware: the zip you downloaded, or \(words.fileName)."
        panel.prompt = "Save This Firmware"
        panel.allowedContentTypes = firmwareFileTypes(words)
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    /// A zip, or a file with the player's firmware file's extension
    /// ("tar", "upt").
    static func firmwareFileTypes(_ words: FirmwareWording) -> [UTType] {
        let fileExtension = (words.fileName as NSString).pathExtension
        let type = fileExtension.isEmpty ? .data : UTType(filenameExtension: fileExtension) ?? .data
        return [.zip, type]
    }
}

/// "Did the firmware update finish?", asked the next time the card
/// connects after firmware was put on it.
struct FirmwareFinishedSheet: View {

    let installer: FirmwareInstaller
    let devices: DeviceMonitor

    /// Whether to remove the leftover firmware file.
    @State private var removeFile = true

    var body: some View {
        if let connected = devices.connected, let pending = connected.device.pendingFirmwareInstall {
            let image = pending.image
            let fileSize = installer.firmwareFileOnCard()
            let words = FirmwareWording(profile: connected.profile)
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "cpu").font(.system(size: 32)).foregroundStyle(.tint)
                    Text("Did the Firmware Update Finish?").font(.title2.bold())
                }
                Text("QueueSync put \(image.displayName) on “\(connected.device.name)” on \(pending.placedAt.formatted(date: .abbreviated, time: .shortened)). If you ran \(words.updateCommand) and the \(words.player) restarted, it now runs \(image.displayName).")
                    .fixedSize(horizontal: false, vertical: true)
                Text("Not sure? \(image.firmware?.profile?.versionLocationHint ?? "")")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let fileSize {
                    Toggle("Remove \(words.fileName) from the card (\(Int64(fileSize).formatted(.byteCount(style: .file))))",
                           isOn: $removeFile)
                }
                HStack {
                    Button("Don't Install It", role: .destructive) { installer.answerPendingQuestion(.cancelUpdate) }
                        .help("Removes \(words.fileName) from the card and forgets about it")
                    Spacer()
                    Button("Not Yet") { installer.answerPendingQuestion(.notYet) }
                        .keyboardShortcut(.cancelAction)
                    Button("Yes, It's Updated") {
                        installer.answerPendingQuestion(.finished(removeFile: fileSize != nil && removeFile))
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
            .frame(width: 480)
        } else {
            // The card went away while asking.
            VStack(spacing: 12) {
                Text("The player was disconnected.")
                Button("OK") { installer.isAskingAboutPending = false }.keyboardShortcut(.defaultAction)
            }
            .padding(24)
        }
    }
}

#endif
