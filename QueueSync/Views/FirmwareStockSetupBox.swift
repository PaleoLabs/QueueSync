//
//  FirmwareStockSetupBox.swift
//  QueueSync › Views
//
//  PURPOSE
//  The setup window's offer to save Shanling's stock firmware when a Q2 is
//  set up as running Q2 Pod with no stock copy on the Mac, so there's a
//  way back (Open Shanling's Download Page / Choose Stock File…). The file
//  is checked and kept on the Mac (`FirmwareInstaller.saveStock(file:)`);
//  nothing goes on the card.
//
//  HOW IT FITS
//  Shown inside `NewDeviceSheet`. The install sheet's stock-first step
//  asks the same thing before Q2 Pod goes on the card.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (the direct download); the
//  App Store build leaves it out.
//

import SwiftUI

#if FIRMWARE_INSTALL

/// Offers to save the maker's firmware for a player set up as running
/// another firmware it installs from the card (a Q2 running Q2 Pod).
struct FirmwareStockSetupBox: View {

    let installer: FirmwareInstaller

    /// The player being set up.
    let playerID: PlayerID

    /// The firmware it's being set up as running, e.g. "Q2 Pod".
    let firmwareName: String

    /// How this player's firmware things are named.
    private var words: FirmwareWording { FirmwareWording(playerID: playerID) }

    /// `true` if setting up a player with this profile should offer to save
    /// stock firmware: an installable firmware other than stock, on a
    /// player whose stock firmware QueueSync installs.
    static func shows(for profile: DeviceProfile) -> Bool {
        guard let firmware = InstallableFirmware(profile: profile) else { return false }
        return !firmware.source.isStock && InstallableFirmware.stock(for: profile.playerID) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let saved = installer.savedStock(for: playerID) {
                Label("\(saved.image.displayName) is saved on your Mac. You can go back to stock any time from Install Firmware….",
                      systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Save \(words.maker)'s Firmware Too?").font(.headline)
                Text(words.saveStockReason(cardNote: "Nothing goes on the card."))
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                if installer.isSavingStock {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Checking and saving…").foregroundStyle(.secondary)
                    }
                    .font(.callout)
                } else if let error = installer.stockSaveError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    if let page = words.stock?.source.downloadPage {
                        Link(words.openMakersPage, destination: page)
                    }
                    Spacer()
                    Button("Choose Stock File…") {
                        if let url = FirmwareInstallSheet.pickStockFile(words) { installer.saveStock(file: url, for: playerID) }
                    }
                    .disabled(installer.isSavingStock)
                }
                Text("Or do it later: installing \(firmwareName) asks again.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }
}

#endif
