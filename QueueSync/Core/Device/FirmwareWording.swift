//
//  FirmwareWording.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  The words the firmware screens (install sheet, General tab's Firmware
//  Updates, the setup window's stock box) use for one player, from its
//  definition: its short name and maker, the firmware file's name, the
//  menu path that installs it, and its firmwares' names (docs/PLAYERS.md
//  §5.6, §11). The screens build their sentences from these, so a new
//  player's firmware screens never show another player's words.
//

import Foundation

/// How the firmware screens name one player's firmware things.
struct FirmwareWording: Sendable {
    /// The player's short name, e.g. "Q2"; "player" if unknown.
    let player: String
    /// The player's maker, e.g. "Shanling", whose own firmware is the stock one.
    let maker: String
    /// The file the player's updater looks for, e.g. "update.tar".
    let fileName: String
    /// Where on the player its firmware update is started, e.g.
    /// "System Setting → System Update → TF card update".
    let menuPath: String
    /// The menu path's last item, e.g. "TF card update".
    let updateCommand: String
    /// The firmwares QueueSync installs on this player, in the definition's order.
    let firmwares: [InstallableFirmware]

    /// Words for a player.
    ///
    /// - Parameters:
    ///   - player: Its definition.
    ///   - running: The firmware it runs now, whose menu path is used;
    ///     else the first firmware that gives one.
    init(player: PlayerDefinition, running: FirmwareID? = nil) {
        self.player = player.identity.shortName
        maker = player.identity.maker
        firmwares = player.firmwares.compactMap { InstallableFirmware(player: player, firmware: $0) }
        fileName = firmwares.first?.source.image.fileName ?? "firmware file"
        let path = running.flatMap { player.firmware($0)?.instructions.firmwareUpdateMenuPath }
            ?? player.firmwares.lazy.compactMap(\.instructions.firmwareUpdateMenuPath).first
        updateCommand = path.flatMap { $0.components(separatedBy: "→").last?.trimmingCharacters(in: .whitespaces) }
            ?? "firmware update"
        menuPath = path ?? updateCommand
    }

    /// Words for a built-in player, or plain words if it isn't one or
    /// none is known.
    init(playerID: PlayerID?, running: FirmwareID? = nil) {
        if let playerID, let player = BuiltInPlayers.all.first(where: { $0.id == playerID }) {
            self.init(player: player, running: running)
        } else {
            self.init(player: PlayerWording.anyPlayer, maker: "the maker", fileName: "firmware file",
                      menuPath: "firmware update", updateCommand: "firmware update", firmwares: [])
        }
    }

    private init(player: String, maker: String, fileName: String, menuPath: String, updateCommand: String,
                 firmwares: [InstallableFirmware]) {
        self.player = player
        self.maker = maker
        self.fileName = fileName
        self.menuPath = menuPath
        self.updateCommand = updateCommand
        self.firmwares = firmwares
    }

    /// Words for the player a profile describes, using its firmware's menu path.
    init(profile: DeviceProfile) {
        self.init(playerID: profile.playerID, running: profile.firmwareID)
    }

    /// The stock firmware, if QueueSync installs it.
    var stock: InstallableFirmware? { firmwares.first { $0.source.isStock } }

    /// The firmwares that aren't stock, e.g. Q2 Pod.
    var others: [InstallableFirmware] { firmwares.filter { !$0.source.isStock } }

    // MARK: Phrases

    /// "Shanling's firmware".
    var stockFirmware: String { "\(maker)'s firmware" }

    /// "Shanling's page".
    var makersPage: String { "\(maker)'s page" }

    /// "Open Shanling's Download Page".
    var openMakersPage: String { "Open \(maker)'s Download Page" }

    /// "Switch between Q2 Pod and Shanling's stock firmware, or update."
    var switchLine: String {
        var names = others.map(\.name)
        if stock != nil { names.append("\(maker)'s stock firmware") }
        guard names.count > 1 else { return "Install or update \(names.first ?? "firmware")." }
        return "Switch between \(names.formatted(.list(type: .and))), or update."
    }

    /// The link to where a firmware is downloaded: "Open Shanling's
    /// Download Page", "Open Q2 Pod's Releases on GitHub".
    func openPageTitle(for firmware: InstallableFirmware) -> String {
        if firmware.source.isStock { return openMakersPage }
        if let check = firmware.source.updateCheck { return "Open \(firmware.name)'s Releases on \(check.kind.siteName)" }
        return "Open \(firmware.name)'s Download Page"
    }

    /// "QueueSync can't copy it off the Q2" and the rest of the reason to
    /// save the stock firmware, ending with what happens to the card.
    func saveStockReason(cardNote: String) -> String {
        "To go back to \(stockFirmware) later, you need its file. QueueSync can't copy it off the \(player), and \(makersPage) may change or remove it. Download it and choose it here: QueueSync checks it and keeps a copy on your Mac. \(cardNote)"
    }

    /// What the install sheet does with the chosen firmware.
    func installNote(stock isStock: Bool) -> String {
        let check = isStock
            ? "QueueSync checks it's genuine \(player) stock firmware"
            : "QueueSync downloads the firmware, checks it's genuine \(player) firmware,"
        return "\(check) and copies it to the card as \(fileName). Your \(player) then installs it when you choose \(updateCommand). Your music isn't touched."
    }

    /// The steps on the player after the firmware is on the card, after
    /// the eject step.
    func installSteps(newFirmware: String) -> [String] {
        [
            "Make sure the \(player) is well charged.",
            "On the \(player), choose \(menuPath), and confirm.",
            "Leave the card in and don't turn the \(player) off until it restarts by itself.",
            "Next time you connect the \(player), QueueSync will ask whether the update finished, and switch its settings to \(newFirmware).",
        ]
    }
}

extension FirmwareSource.UpdateCheck.Kind {
    /// The site the feed is on, e.g. "GitHub".
    var siteName: String {
        switch self {
        case .githubRelease: "GitHub"
        }
    }
}
