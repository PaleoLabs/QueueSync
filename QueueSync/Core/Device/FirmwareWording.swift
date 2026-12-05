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
    /// The battery level the update needs, in percent, if the definition gives one.
    let battery: Int?
    /// What to do if the player won't start after an install, if the
    /// definition says.
    let recovery: String?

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
        // The running firmware's instructions, else the first that gives one.
        func fact<T>(_ key: KeyPath<Instructions, T?>) -> T? {
            running.flatMap { player.firmware($0)?.instructions[keyPath: key] }
                ?? player.firmwares.lazy.compactMap { $0.instructions[keyPath: key] }.first
        }
        let path = fact(\.firmwareUpdateMenuPath)
        battery = fact(\.firmwareUpdateBattery)
        recovery = fact(\.firmwareRecovery)
        updateCommand = path.flatMap { $0.components(separatedBy: "→").last?.trimmingCharacters(in: .whitespaces) }
            ?? "firmware update"
        menuPath = path ?? updateCommand
    }

    /// Words for a built-in player, or plain words if it isn't one or
    /// none is known.
    init(playerID: PlayerID?, running: FirmwareID? = nil) {
        if let playerID, let player = ActivePlayerCatalog.shared.player(playerID) {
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
        battery = nil
        recovery = nil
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

    /// Where the stock firmware is downloaded when it isn't the maker's
    /// page ("a community copy on GitHub"), from its `downloadPageName`.
    var stockPageName: String? { stock?.source.downloadPageName }

    /// "Shanling's page", or "a community copy on GitHub".
    var makersPage: String { stockPageName ?? "\(maker)'s page" }

    /// "Open Shanling's Download Page", or "Open the Community Copy".
    var openMakersPage: String { stockPageName == nil ? "Open \(maker)'s Download Page" : "Open the Community Copy" }

    /// A short link title: "Shanling's Page", or "Community Copy".
    var makersPageShort: String { stockPageName == nil ? "\(maker)'s Page" : "Community Copy" }

    /// "View Shanling's Download Page", or "View the Community Copy".
    var viewMakersPage: String { stockPageName == nil ? "View \(maker)'s Download Page" : "View the Community Copy" }

    /// Said of a stock file from a community copy: "It comes from a
    /// community copy, and QueueSync confirms it's legitimate before using it."
    var communityNote: String? {
        stockPageName == nil ? nil : "It comes from a community copy, and QueueSync confirms it's legitimate before using it."
    }

    /// Where new stock versions come from, for the General tab.
    var stockUpdatesLine: String {
        stockPageName == nil
            ? "\(maker) posts new stock firmware on its download page. QueueSync doesn't check it for you: download a newer version there, then use Install Firmware…"
            : "\(maker) doesn't offer its firmware for download, and QueueSync doesn't check for new stock versions. To go back to stock, use Install Firmware…"
    }

    /// How to get a newer stock file than the saved one, or `nil` when
    /// only a community copy of one version exists.
    var newerStockLine: String? {
        stockPageName == nil ? "For a newer version, download it from \(makersPage) and click Choose File…" : nil
    }

    /// The stock file QueueSync downloads itself, if the definition gives
    /// one (the R1's stock 1.6, #93).
    var stockDownload: FirmwareSource.KnownFile? { stock?.source.directDownload }

    /// "Download HiBy's Firmware": the one-click button.
    var downloadStockButton: String { "Download \(maker)'s Firmware" }

    /// "41.7 MB", the size of the file `downloadStockButton` fetches.
    var stockDownloadSize: String? { stockDownload.map { $0.size.formatted(.byteCount(style: .file)) } }

    /// The General tab's warning when no stock copy is saved.
    var noStockSavedLine: String {
        let start = "No stock firmware is saved on your Mac. To be able to go back to \(stockFirmware),"
        if stockDownload != nil { return "\(start) click Install Firmware… and \(downloadStockButton)." }
        return "\(start) download it from \(makersPage) and choose it in Install Firmware…"
    }

    /// How to fetch the stock file yourself.
    var downloadStockLine: String {
        if let size = stockDownloadSize {
            return "Click \(downloadStockButton) and QueueSync downloads \(fileName) (\(size)) from \(makersPage), confirms it's legitimate and keeps a copy on your Mac. Or download it yourself, then click Choose File… or drop it here."
        }
        if let communityNote {
            return "Download \(fileName) from \(makersPage), then click Choose File… or drop it here. \(communityNote)"
        }
        return "Download the firmware zip from \(makersPage), then click Choose File… or drop the zip or \(fileName) here. QueueSync checks it's genuine \(player) stock firmware."
    }

    /// "If the R1 won't start afterwards: …", when the definition says
    /// how to recover.
    var recoveryLine: String? { recovery.map { "If the \(player) won't start afterwards: \($0)" } }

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
        let source = stockPageName.map { "\($0) may go away" } ?? "\(makersPage) may change or remove it"
        if let size = stockDownloadSize {
            return "To go back to \(stockFirmware) later, you need its file. QueueSync can't copy it off the \(player), and \(source). QueueSync can download it now (\(size)) and keep a copy on your Mac. It comes from a community copy, and QueueSync confirms it's legitimate before saving it. \(cardNote)"
        }
        let check = stockPageName == nil
            ? ": QueueSync checks it and keeps a copy on your Mac."
            : ". It comes from a community copy: QueueSync confirms it's legitimate and keeps a copy on your Mac."
        return "To go back to \(stockFirmware) later, you need its file. QueueSync can't copy it off the \(player), and \(source). Download it and choose it here\(check) \(cardNote)"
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
            battery.map { "Charge the \(player) to at least \($0)%." } ?? "Make sure the \(player) is well charged.",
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
