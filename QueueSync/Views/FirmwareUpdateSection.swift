//
//  FirmwareUpdateSection.swift
//  QueueSync › Views
//
//  PURPOSE
//  The "Firmware Updates" part of a player page's General tab, for a
//  player whose firmware QueueSync installs (the Q2 today). Its text names
//  the player and firmwares from the definition (`FirmwareWording`).
//    • Install Firmware… (e.g. Q2 Pod or stock), and the status of firmware
//      put on the card that the player hasn't installed yet.
//    • A firmware with a release feed (Q2 Pod): an optional check for new
//      releases (one switch for every player's firmware), your installed
//      version (typed in, as the card doesn't record it), the latest
//      release's notes (in a disclosure, closed at first; long notes show
//      12 lines, then Show More), a link,
//      Update…, and Dismiss.
//    • Stock: a link to the maker's page (QueueSync doesn't check it)
//      and where to see the installed version.
//    • Either way: the stock firmware saved on the Mac for going back, with
//      Show in Finder and Delete. With none saved, a warning, and "Ask
//      Again" if the stock-first question was turned off for this player.
//  Firmware is only downloaded when you click Install or Update.
//
//  HOW IT FITS
//  Shown inside `DeviceGeneralView`'s Form. Data from `FirmwareModel`;
//  per-device values saved through `DeviceMonitor`.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (every build does; the switch
//  is there so firmware installs can be turned off).
//

import AppKit
import SwiftUI

#if FIRMWARE_INSTALL

/// Firmware update settings and status for one player.
struct FirmwareUpdateSection: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor
    let firmware: FirmwareModel
    let installer: FirmwareInstaller

    /// Whether checking is on (saved in UserDefaults).
    @AppStorage(FirmwareModel.enabledKey) private var checkEnabled = false

    /// The version text being edited; saved when you press Return or leave the field.
    @State private var versionText = ""

    /// Whether the release notes are open. Starts closed each time.
    @State private var showsReleaseNotes = false

    /// Whether Show More is on. Goes back off when the notes close.
    @State private var showsAllReleaseNotes = false

    /// The notes' height as shown, and at full length: Show More appears
    /// only when they differ.
    @State private var releaseNotesShownHeight: CGFloat = 0
    @State private var releaseNotesFullHeight: CGFloat = 0

    /// Whether "Delete the saved stock firmware?" is showing.
    @State private var confirmsDeleteSavedStock = false

    /// How this player's firmware things are named.
    private var words: FirmwareWording { FirmwareWording(profile: connected.profile) }

    var body: some View {
        Section {
            installContent
            if connected.profile.extensions.contains(.firmwareUpdateCheck) {
                updateCheckContent
            } else {
                stockContent
            }
            savedStockContent
        } header: {
            Text("Firmware Updates").id(GeneralTabSection.firmwareUpdates)
        } footer: {
            Text("Downloaded only when you click Install or Update.")
                .help("Firmware is copied to the card for the \(words.player)'s \(words.updateCommand); your \(words.player) installs it when you start the update on the device.")
        }
        .onAppear { versionText = connected.device.installedFirmwareVersion ?? "" }
        // Follow changes made elsewhere (Mark as Installed, the "Did the
        // update finish?" question), unless it's the user's own typing.
        .onChange(of: connected.device.installedFirmwareVersion) { _, saved in
            let shown = versionText.trimmingCharacters(in: .whitespaces)
            if shown != (saved ?? "") { versionText = saved ?? "" }
        }
    }

    // MARK: Installing

    @ViewBuilder
    private var installContent: some View {
        if let pending = connected.device.pendingFirmwareInstall {
            VStack(alignment: .leading, spacing: 6) {
                Label("\(pending.image.displayName) is on the card, waiting for you to install it on the \(words.player): \(words.menuPath).",
                      systemImage: "clock.arrow.circlepath")
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Mark as Installed") {
                        installer.markPendingInstalled(removeFile: false)
                    }
                    .help("Switch this \(words.player)'s settings to \(pending.image.firmware?.name ?? "the new firmware")")
                    Button("Remove from Card") { installer.cancelPending() }
                }
            }
        }
        HStack {
            Text(words.switchLine)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Install Firmware…") { installer.present() }
                .disabled(connected.accessURL == nil || installer.isBusy)
        }
    }

    // MARK: A firmware with a release feed

    /// The checked firmware's name, e.g. "Q2 Pod".
    private var checkedName: String { connected.profile.firmwareName }

    @ViewBuilder
    private var updateCheckContent: some View {
        // One switch for every player's firmware (#84).
        Toggle("Check \(InstallableFirmware(profile: connected.profile)?.source.updateCheck?.kind.siteName ?? "online") for new firmware releases", isOn: $checkEnabled)
            .help("For every player on this Mac whose firmware QueueSync can check, \(checkedName) included")
            .onChange(of: checkEnabled) { _, on in
                if on { Task { await firmware.checkNow() } }
            }

        TextField("Installed version", text: $versionText, prompt: Text("e.g. 1.8.5 (optional)"))
            .onSubmit { devices.setInstalledFirmwareVersion(versionText) }
            .onChange(of: versionText) { _, text in
                // Save as soon as it parses, so the status updates live.
                if text.isEmpty || FirmwareVersion(text) != nil { devices.setInstalledFirmwareVersion(text) }
            }

        if checkEnabled || firmware.wasCheckedOnRequest {
            HStack {
                statusLabel
                Spacer()
                if firmware.isChecking {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Check Now") { Task { await firmware.checkNow() } }
                        .disabled(connected.device.knownFirmware == nil)
                }
            }
            if let error = firmware.errorMessage {
                Text(error).font(.callout).foregroundStyle(.orange)
            }
            if let latest = firmware.latest(for: connected.profile) {
                releaseDetails(latest)
            }
        }
    }

    // MARK: Stock firmware

    @ViewBuilder
    private var stockContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(words.stockUpdatesLine)
                .fixedSize(horizontal: false, vertical: true)
            // QueueSync can't see the installed version, so say where it is.
            Text("To see your version: \(connected.profile.versionLocationHint)")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let page = words.stock?.source.downloadPage {
                Link(words.viewMakersPage, destination: page)
            }
        }
    }

    // MARK: Saved stock firmware

    /// The stock firmware kept on the Mac for going back.
    @ViewBuilder
    private var savedStockContent: some View {
        if let saved = installer.savedStock(for: connected.profile.playerID) {
            HStack {
                Label("\(saved.image.displayName) is saved on your Mac for going back to stock.",
                      systemImage: "externaldrive.badge.checkmark")
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Show in Finder") {
                    if let url = installer.savedStockFileURL(for: connected.profile.playerID) {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }
                Button("Delete…") { confirmsDeleteSavedStock = true }
            }
            .confirmationDialog("Delete the saved stock firmware?", isPresented: $confirmsDeleteSavedStock) {
                Button("Delete", role: .destructive) { installer.deleteSavedStock(for: connected.profile.playerID) }
            } message: {
                Text("To go back to \(words.stockFirmware) later, you'll need to download it from \(words.makersPage) again.")
            }
        } else {
            Label(words.noStockSavedLine,
                  systemImage: "exclamationmark.triangle")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            // Turned off with "Don't ask again" in the stock-first step.
            if !connected.device.asksForStockFirmware {
                HStack {
                    Text("Installing \(otherNames) won't ask for \(words.stockFirmware) first on this \(words.player).")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Ask Again") { devices.setAsksForStockFirmware(true) }
                        .help("Ask for \(words.stockFirmware) before installing \(otherNames)")
                }
            }
        }
    }

    /// The firmwares that aren't stock, e.g. "Q2 Pod".
    private var otherNames: String {
        let names = words.others.map(\.name)
        return names.isEmpty ? "other firmware" : names.formatted(.list(type: .or))
    }

    // MARK: Release status

    /// One line summarizing the status.
    @ViewBuilder
    private var statusLabel: some View {
        let latestTag = firmware.latest(for: connected.profile)?.tag ?? ""
        switch firmware.status(for: connected.device, profile: connected.profile) {
        case .upToDate?:
            Label("You have the latest \(checkedName) (\(latestTag)).", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .updateAvailable?:
            Label("\(checkedName) \(latestTag) is available.", systemImage: "arrow.down.circle.fill")
                .foregroundStyle(.blue)
        case .newRelease?:
            Label("The latest \(checkedName) release is \(latestTag).", systemImage: "sparkles")
                .foregroundStyle(.blue)
        case .dismissed?:
            Label("Latest \(checkedName): \(latestTag) (dismissed).", systemImage: "checkmark.circle")
                .foregroundStyle(.secondary)
        case .onCard?:
            // Short: the pending row above says how to install it.
            Label("The latest \(checkedName) (\(latestTag)) is already on the card.",
                  systemImage: "clock.arrow.circlepath")
                .foregroundStyle(.secondary)
        case nil:
            Text("Not checked yet.").foregroundStyle(.secondary)
        }
    }

    /// The release's version and date, its notes in a disclosure that
    /// starts closed (they're long), then the link, Dismiss and Update.
    @ViewBuilder
    private func releaseDetails(_ release: FirmwareRelease) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(checkedName) \(release.tag)").font(.headline)
                if let date = release.publishedAt {
                    Text(date.formatted(date: .abbreviated, time: .omitted)).foregroundStyle(.secondary)
                }
            }
            // No scroll view of its own: open, the notes show their first
            // lines, and Show More opens the rest in place (#255).
            DisclosureGroup("Release Notes", isExpanded: $showsReleaseNotes) {
                releaseNotes(Self.markdown(release.notes))
                    .padding(.top, 4)
            }
            .onChange(of: showsReleaseNotes) { _, open in
                if !open { showsAllReleaseNotes = false }
            }
            HStack {
                Link("View Release on GitHub", destination: release.pageURL)
                Spacer()
                if firmware.status(for: connected.device, profile: connected.profile)?.shouldNotify == true {
                    Button("Dismiss") { devices.dismissFirmwareRelease(release.tag) }
                    Button("Update to \(release.tag)…") { installer.present(selecting: InstallableFirmware(profile: connected.profile)?.id) }
                        .disabled(connected.accessURL == nil || installer.isBusy)
                }
            }
        }
    }

    /// How many lines of release notes show before Show More.
    static let releaseNotesLineLimit = 12

    /// The notes, cut to `releaseNotesLineLimit` lines unless Show More is
    /// on. Show More appears only when the limit cuts something: a hidden
    /// full-height copy behind the text is measured against it.
    private func releaseNotes(_ notes: AttributedString) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(notes)
                .font(.callout)
                .lineLimit(showsAllReleaseNotes ? nil : Self.releaseNotesLineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { releaseNotesShownHeight = $0 }
                .background(alignment: .topLeading) {
                    Text(notes)
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { releaseNotesFullHeight = $0 }
                }
            if showsAllReleaseNotes || releaseNotesFullHeight > releaseNotesShownHeight + 1 {
                Button(showsAllReleaseNotes ? "Show Less" : "Show More") { showsAllReleaseNotes.toggle() }
                    .buttonStyle(.link)
            }
        }
    }

    /// Release notes as styled text; falls back to plain text.
    private static func markdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

#endif
