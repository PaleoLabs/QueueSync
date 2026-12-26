//
//  FirmwareSourceDataTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Firmware facts come from each firmware's `firmwareSource` in the player
//  definitions (BuiltInPlayers.json), not from Swift constants (#50):
//  every installable firmware has one, `InstallableFirmware` reads it, the
//  file checks and release feed use it, and saved images from before keep
//  loading.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// The Q2's installable firmwares, for tests.
extension Array where Element == InstallableFirmware {
    static var q2: [InstallableFirmware] { InstallableFirmware.all(for: .shanlingQ2) }
}

extension InstallableFirmware {
    static var q2StockFirmware: InstallableFirmware { InstallableFirmware(playerID: .shanlingQ2, firmwareID: .q2Stock)! }
    static var q2PodFirmware: InstallableFirmware { InstallableFirmware(playerID: .shanlingQ2, firmwareID: .q2Pod)! }
}

@Suite("Firmware sources in the player definition")
struct FirmwareSourceDataTests {

    @Test("Every built-in firmware that installs firmware files has a source, and only those")
    func sourcesWhereNeeded() {
        for player in BuiltInPlayers.all {
            for firmware in player.firmwares {
                #expect((firmware.firmwareSource != nil) == firmware.extensions.contains(.firmwareInstall),
                        "\(player.id) › \(firmware.id)")
            }
        }
    }

    @Test("The Q2's firmwares read their facts from the definition")
    func q2Facts() {
        let stock = InstallableFirmware.q2StockFirmware
        let pod = InstallableFirmware.q2PodFirmware
        #expect(stock.source.isStock && !pod.source.isStock)
        #expect(InstallableFirmware.stock(for: .shanlingQ2) == stock)
        #expect(stock.name == "Shanling (stock)")
        #expect(stock.source.downloadPage.absoluteString == "https://en.shanling.com/download/150")
        #expect(pod.source.downloadPage.absoluteString.hasPrefix("https://github.com/DiamondBond/q2-pod/"))
        #expect(pod.source.recoveryHelp?.host() == "github.com")
        #expect(pod.source.updateCheck?.latestReleaseAPI?.absoluteString
                == "https://api.github.com/repos/DiamondBond/q2-pod/releases/latest")
        #expect(InstallableFirmware.withUpdateNotices == [pod])
        #expect(InstallableFirmware.withUpdateNotices(in: [BuiltInPlayers.shanlingQ2]) == [pod])
        #expect(!stock.source.summary.isEmpty && !pod.source.summary.isEmpty)
        #expect(stock.source.image.fileName == "update.tar")
        #expect(stock.source.image.tar?.model == "Shanling Q2")
        let image = FirmwareImageInfo(playerID: .shanlingQ2, firmwareID: .q2Stock, version: "1.36", size: 0)
        #expect(image.displayName == "Shanling (stock) V1.36")
        #expect(image.isStock)
        // Shanling's versions change: no fixed file to download (#93).
        #expect(stock.source.directDownload == nil && pod.source.directDownload == nil)
    }

    @Test("A firmware with a release feed but no update-check extension gets no notices")
    func feedWithoutNotices() {
        var quiet = BuiltInPlayers.shanlingQ2
        quiet.id = "test.quiet-feed"
        for index in quiet.firmwares.indices where quiet.firmwares[index].firmwareSource?.updateCheck != nil {
            quiet.firmwares[index].extensions.remove(.firmwareUpdateCheck)
        }
        let notices = InstallableFirmware.withUpdateNotices(in: [quiet, BuiltInPlayers.shanlingQ2])
        #expect(notices.map(\.playerID) == [.shanlingQ2])
        #expect(notices == [InstallableFirmware.q2PodFirmware])
        // The quiet player's feed still counts for installs.
        #expect(quiet.firmwares.compactMap { InstallableFirmware(player: quiet, firmware: $0) }
            .contains { $0.source.updateCheck != nil })
    }

    @Test("Update notices watch only firmwares a saved card runs (#84)")
    func watchedByCards() {
        func card(_ firmware: FirmwareID, player: PlayerID = .shanlingQ2) -> KnownDevice {
            KnownDevice(volumeUUID: UUID().uuidString, name: "Q2", playerID: player, firmwareID: firmware,
                        bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
        }
        let players = [BuiltInPlayers.shanlingQ2]
        let pod = InstallableFirmware.q2PodFirmware
        #expect(InstallableFirmware.watched(by: [], in: players).isEmpty)
        #expect(InstallableFirmware.watched(by: [card(.q2Stock)], in: players).isEmpty)
        #expect(InstallableFirmware.watched(by: [card(.q2Pod)], in: players) == [pod])
        // Two cards on the same firmware: watched once.
        #expect(InstallableFirmware.watched(by: [card(.q2Pod), card(.q2Pod), card(.q2Stock)], in: players) == [pod])
        // The same firmware ID on another player isn't this one.
        #expect(InstallableFirmware.watched(by: [card(.q2Pod, player: .hibyR1)], in: players).isEmpty)
        #expect(pod.updateKey.description == "shanling.q2/q2pod")
    }

    @Test("Players without firmware install have nothing to install")
    func othersHaveNone() {
        #expect(InstallableFirmware.all(for: .iPodVideo).isEmpty)
        #expect(InstallableFirmware.stock(for: .iPodVideo) == nil)
        #expect(throws: FirmwareImageError.nothingToCheck) {
            try FirmwareImage.inspect(URL(filePath: "/nonexistent"), among: InstallableFirmware.all(for: .iPodVideo))
        }
    }

    @Test("The R1's firmwares install r1.upt: stock known by its checksum, Sonix from GitHub without notices")
    func r1Facts() throws {
        let firmwares = InstallableFirmware.all(for: .hibyR1)
        #expect(firmwares.map(\.id) == [.r1Stock, .r1Sonix])
        let stock = try #require(InstallableFirmware.stock(for: .hibyR1))
        let sonix = try #require(InstallableFirmware(playerID: .hibyR1, firmwareID: .r1Sonix))
        #expect(stock.name == "HiBy (stock)" && sonix.name == "Sonix")
        for firmware in firmwares {
            let ota = try #require(firmware.source.image.ota)
            #expect(ota.fileName == "r1.upt" && ota.compatibility == "hiby_r1")
            #expect(ota.partitions == .init(kernel: 5_242_880, rootfs: 47_185_920))
        }
        let r1Copy = URL(string: "https://github.com/mbodenham/hiby-r1-sdk/raw/main/1.6/r1.upt")
        #expect(stock.source.knownFiles == [.init(version: "1.6", size: 41_652_224, sha256: FirmwareSourceDataTests.stockSHA,
                                                  url: r1Copy)])
        // QueueSync downloads the stock copy itself (#93); the link shows the folder it comes from.
        #expect(stock.source.directDownload?.url == r1Copy)
        #expect(stock.source.downloadPage.absoluteString == "https://github.com/mbodenham/hiby-r1-sdk/tree/main/1.6")
        #expect(sonix.source.directDownload == nil)
        #expect(stock.source.downloadPageName == "a community copy on GitHub" && stock.source.updateCheck == nil)
        #expect(sonix.source.updateCheck == .init(kind: .githubRelease, repo: "Tartarus6/sonix-player", asset: "r1.upt"))
        #expect(sonix.source.knownFiles.isEmpty && !sonix.source.isStock)
        // Sonix updates itself over Wi-Fi: no update notices (decision C).
        #expect(!InstallableFirmware.withUpdateNotices.contains { $0.playerID == .hibyR1 })
        let image = FirmwareImageInfo(playerID: .hibyR1, firmwareID: .r1Stock, version: "1.6", size: 0)
        #expect(image.displayName == "HiBy (stock) 1.6" && image.isStock)

        let r1 = BuiltInPlayers.hibyR1
        #expect(r1.minimumAppVersion == "0.6")
        #expect(PlayerDefinitionChecker.problems(in: r1).isEmpty)
        for firmware in r1.firmwares {
            #expect(firmware.instructions.firmwareUpdateBattery == 30 && firmware.instructions.firmwareRecovery != nil)
            #expect(firmware.reservedItems.reservedRootNames.contains("r1.upt"))
        }
        #expect(try BuiltInPlayerCatalog.load().catalogVersion >= 3)
    }

    @Test("Each Q2 firmware's version style tells its files apart")
    func versionStyles() {
        #expect(FirmwareImage.classify(versionLine: "V1.36", among: .q2)?.0.id == .q2Stock)
        #expect(FirmwareImage.classify(versionLine: "V1890", among: .q2)?.0.id == .q2Pod)
        #expect(Set([InstallableFirmware].q2.map(\.source.image.tar?.versionStyle)).count == [InstallableFirmware].q2.count)
    }

    @Test("A firmware source survives a save and load")
    func roundTrip() throws {
        let source = InstallableFirmware.q2PodFirmware.source
        let data = try JSONEncoder().encode(source)
        #expect(try JSONDecoder().decode(FirmwareSource.self, from: data) == source)
    }

    @Test("A saved image from before keeps loading as the Q2's firmware")
    func legacyImage() throws {
        let old = #"{"kind":"q2Pod","version":"1.8.9","size":5}"#
        let image = try JSONDecoder().decode(FirmwareImageInfo.self, from: Data(old.utf8))
        #expect(image == FirmwareImageInfo(playerID: .shanlingQ2, firmwareID: .q2Pod, version: "1.8.9", size: 5))
        let stock = try JSONDecoder().decode(FirmwareImageInfo.self, from: Data(#"{"kind":"stock","version":"1.36","size":5}"#.utf8))
        #expect(stock.firmwareID == .q2Stock)
        let again = try JSONDecoder().decode(FirmwareImageInfo.self, from: JSONEncoder().encode(image))
        #expect(again == image)
    }

    @Test("The checker refuses an http link and a firmware install with no source")
    func checker() {
        var player = BuiltInPlayers.shanlingQ2
        player.firmwares[0].firmwareSource?.downloadPage = URL(string: "http://example.com")!
        player.firmwares[1].firmwareSource = nil
        let problems = PlayerDefinitionChecker.problems(in: player)
        #expect(problems.contains(.badFirmwareSource(player.firmwares[0].id)))
        #expect(problems.contains(.badFirmwareSource(player.firmwares[1].id)))
    }

    // MARK: HiBy OTA images and known files (#68)

    static let stockSHA = "9aada81995d8d2b2ed80d6cf292c62bc5f0f705e51e4f69c7e766ee67536ba60"

    static let otaImage = FirmwareSource.ImageCheck.hibyOTA(.init(
        fileName: "r1.upt", minSize: 20_000_000, maxSize: 60_000_000,
        partitions: .init(kernel: 5_242_880, rootfs: 47_185_920), compatibility: "hiby_r1"))

    /// The Q2 with HiBy-style sources: stock 1.6 known by its checksum.
    static var otaPlayer: PlayerDefinition {
        var player = BuiltInPlayers.shanlingQ2
        for index in player.firmwares.indices { player.firmwares[index].firmwareSource?.image = otaImage }
        player.firmwares[0].firmwareSource?.knownFiles = [.init(version: "1.6", size: 41_652_224, sha256: stockSHA)]
        player.firmwares[0].firmwareSource?.downloadPageName = "a community copy on GitHub"
        return player
    }

    @Test("An image with no format is a Shanling tar; a HiBy OTA image round-trips")
    func imageFormats() throws {
        let tar = #"{"fileName":"update.tar","infoEntry":"i","model":"M","versionStyle":"dotted","minSize":1,"maxSize":2}"#
        let decoded = try JSONDecoder().decode(FirmwareSource.ImageCheck.self, from: Data(tar.utf8))
        #expect(decoded.format == .shanlingTar && decoded.tar?.model == "M" && decoded.fileName == "update.tar")
        #expect(try String(decoding: JSONEncoder().encode(decoded), as: UTF8.self).contains("format") == false)

        var source = InstallableFirmware.q2StockFirmware.source
        source.image = Self.otaImage
        source.knownFiles = [.init(version: "1.6", size: 41_652_224, sha256: Self.stockSHA)]
        source.downloadPageName = "a community copy on GitHub"
        let data = try JSONEncoder().encode(source)
        #expect(String(decoding: data, as: UTF8.self).contains(#""format":"hibyOTA""#))
        let back = try JSONDecoder().decode(FirmwareSource.self, from: data)
        #expect(back == source)
        #expect(back.image.ota?.partitions.rootfs == 47_185_920 && back.image.minSize == 20_000_000)
    }

    @Test("Battery level and recovery line decode from the instructions")
    func newInstructions() throws {
        let json = #"{"firmwareUpdateBattery":30,"firmwareRecovery":"Hold play and power."}"#
        let steps = try JSONDecoder().decode(Instructions.self, from: Data(json.utf8))
        #expect(steps.firmwareUpdateBattery == 30 && steps.firmwareRecovery == "Hold play and power.")
        #expect(try JSONDecoder().decode(Instructions.self, from: JSONEncoder().encode(steps)) == steps)
    }

    @Test("A good HiBy OTA player passes the checker")
    func otaPasses() {
        #expect(PlayerDefinitionChecker.problems(in: Self.otaPlayer).isEmpty)
    }

    @Test("The checker refuses a bad HiBy OTA source", arguments: [
        "no kernel size", "empty compatibility", "stock with no known files", "short checksum",
        "upper-case checksum", "repeated version", "repeated checksum", "empty page name", "http download link",
    ])
    func otaRefusals(_ fault: String) {
        var player = Self.otaPlayer
        var source = player.firmwares[0].firmwareSource!
        var ota = source.image.ota!
        let file = source.knownFiles[0]
        switch fault {
        case "no kernel size": ota.partitions.kernel = 0
        case "empty compatibility": ota.compatibility = " "
        case "stock with no known files": source.knownFiles = []
        case "short checksum": source.knownFiles[0].sha256 = "9aad"
        case "upper-case checksum": source.knownFiles[0].sha256 = Self.stockSHA.uppercased()
        case "repeated version": source.knownFiles.append(.init(version: "1.6", size: 1, sha256: String(repeating: "a", count: 64)))
        case "repeated checksum": source.knownFiles.append(.init(version: "1.5", size: file.size, sha256: file.sha256))
        case "http download link": source.knownFiles[0].url = URL(string: "http://example.com/r1.upt")
        default: source.downloadPageName = ""
        }
        source.image = .hibyOTA(ota)
        player.firmwares[0].firmwareSource = source
        #expect(PlayerDefinitionChecker.problems(in: player) == [.badFirmwareSource(player.firmwares[0].id)])
    }

    @Test("The checker refuses one file known to two firmwares, and a battery level outside 1–100%")
    func sharedFileAndBattery() {
        var player = Self.otaPlayer
        let stockFiles = player.firmwares[0].firmwareSource!.knownFiles
        player.firmwares[1].firmwareSource?.knownFiles = stockFiles
        player.firmwares[0].instructions.firmwareUpdateBattery = 0
        player.firmwares[1].instructions.firmwareUpdateBattery = 30
        #expect(PlayerDefinitionChecker.problems(in: player)
                == [.badFirmwareUpdateBattery(player.firmwares[0].id), .sharedKnownFile(player.firmwares[1].id)])
    }
}

// MARK: - The firmware screens' words

@Suite("Firmware screens name things from the definition")
struct FirmwareWordingTests {

    /// A built-in "Acme Jukebox" whose stock firmware and "Jukebox Plus"
    /// both install from the card as "FIRMWARE.BIN".
    static let jukebox: PlayerDefinition = {
        var player = WordingTests.twoFirmwares
        player.origin = .builtIn
        player.identity = PlayerIdentity(fullName: "Acme Jukebox", shortName: "Jukebox", maker: "Acme", symbolName: "music.note")
        let image = FirmwareSource.ImageCheck.shanlingTar(.init(fileName: "FIRMWARE.BIN", infoEntry: "info", model: "Acme Jukebox",
                                                                versionStyle: .dotted, minSize: 512, maxSize: 1 << 20))
        player.firmwares[0].name = "Acme (stock)"
        player.firmwares[0].firmwareSource = FirmwareSource(downloadPage: URL(string: "https://acme.example/fw")!,
                                                            isStock: true, image: image)
        player.firmwares[0].instructions.firmwareUpdateMenuPath = "Settings → Update from card"
        player.firmwares[1].name = "Jukebox Plus"
        player.firmwares[1].firmwareSource = FirmwareSource(
            downloadPage: URL(string: "https://github.com/acme/plus/releases")!,
            updateCheck: .init(kind: .githubRelease, repo: "acme/plus", asset: "FIRMWARE.BIN"), image: image)
        player.firmwares[1].instructions.firmwareUpdateMenuPath = "Menu → System → Install update"
        for index in player.firmwares.indices { player.firmwares[index].extensions.insert(.firmwareInstall) }
        return player
    }()

    @Test("The Q2's words")
    func q2() {
        let words = FirmwareWording(playerID: .shanlingQ2, running: .q2Pod)
        #expect(words.player == "Q2" && words.maker == "Shanling" && words.fileName == "update.tar")
        #expect(words.menuPath == "System settings → System Update → TF card update")
        #expect(words.updateCommand == "TF card update")
        #expect(words.switchLine == "Install Q2 Pod or Shanling's stock firmware.")
        #expect(words.openPageTitle(for: .q2PodFirmware) == "Open Q2 Pod's Releases on GitHub")
        #expect(words.openPageTitle(for: .q2StockFirmware) == "Open Shanling's Download Page")
        #expect(words.installNote == "Once it's on the card, you install it on the Q2 itself.")
        #expect(words.chooseFileTip == "Use a firmware zip or update.tar you downloaded yourself. You can also drop it on this window.")
        #expect(words.stockSavedLine(version: "1.36") == "Shanling's stock firmware (V1.36) is saved on your Mac.")
        #expect(words.installSteps(newFirmware: "Q2 Pod").last
                == "Next time you connect the Q2, QueueSync will ask if the update finished, and switch its settings to Q2 Pod.")
        #expect(FirmwareWording(playerID: .shanlingQ2, running: .q2Stock).menuPath
                == "System Setting → System Update → TF card update")
    }

    @Test("Another player's firmware screens never say Q2 or Shanling")
    func otherPlayer() throws {
        let words = FirmwareWording(player: Self.jukebox, running: "plus")
        #expect(words.firmwares.count == 2)
        #expect(words.menuPath == "Menu → System → Install update" && words.updateCommand == "Install update")
        #expect(words.switchLine == "Install Jukebox Plus or Acme's stock firmware.")
        #expect(FirmwareWording(player: Self.jukebox).menuPath == "Settings → Update from card")
        let text = [words.switchLine, words.stockFirmware, words.makersPage, words.openMakersPage,
                    words.saveStockReason, words.downloadStockLine, words.installNote, words.chooseFileTip,
                    words.stockSavedLine(version: "2.0")]
            + words.firmwares.map(words.openPageTitle(for:)) + words.installSteps(newFirmware: "Jukebox Plus")
        let pattern = try Regex("Q2|q2|Shanling|update\\.tar|TF card")
        #expect(text.allSatisfy { !$0.contains(pattern) }, "\(text)")
        #expect(text.contains { $0.contains("FIRMWARE.BIN") } && text.contains { $0.contains("Jukebox") })
    }

    @Test("The R1's words: its menus, 30% battery, recovery, and the community copy of stock")
    func r1() throws {
        let sonix = FirmwareWording(playerID: .hibyR1, running: .r1Sonix)
        #expect(sonix.player == "R1" && sonix.maker == "HiBy" && sonix.fileName == "r1.upt")
        #expect(sonix.menuPath == "Settings → System → Update firmware → From SD card" && sonix.updateCommand == "From SD card")
        let stock = FirmwareWording(playerID: .hibyR1, running: .r1Stock)
        #expect(stock.menuPath == "System → Firmware update → TF card upgrade" && stock.updateCommand == "TF card upgrade")
        #expect(sonix.switchLine == "Install Sonix or HiBy's stock firmware.")

        let steps = sonix.installSteps(newFirmware: "HiBy (stock) 1.6")
        #expect(steps.first == "Charge the R1 to at least 30%.")
        #expect(sonix.recoveryLine == "If the R1 won't start afterwards: With the R1 off, hold play/pause and power to start the update from the card.")

        #expect(sonix.makersPage == "a community copy on GitHub")
        #expect(sonix.openMakersPage == "Open the Community Copy" && sonix.makersPageShort == "Community Copy")
        #expect(sonix.viewMakersPage == "View the Community Copy")
        let stockFirmware = try #require(sonix.stock)
        #expect(sonix.openPageTitle(for: stockFirmware) == "Open the Community Copy")
        #expect(sonix.openPageTitle(for: try #require(sonix.others.first)) == "Open Sonix's Releases on GitHub")
        #expect(sonix.downloadStockButton == "Download HiBy's Firmware")
        #expect(sonix.noStockSavedLine == "No stock firmware is saved on your Mac. To be able to go back to HiBy's firmware, click Install Firmware… and Download HiBy's Firmware.")
        // A no-break space keeps the number and its unit on one line (#375).
        let size = 41_652_224.formatted(.byteCount(style: .file)).replacing(" ", with: "\u{00A0}")
        #expect(sonix.stockDownloadSize == size && !size.contains(" "))
        #expect(sonix.downloadStockLine == "Click Download HiBy's Firmware (\(size)), or download it yourself and click Choose File…")
        // The page after a failed install has no download button to name (#374).
        let yourself = "You can download it yourself, then click Choose File…"
        #expect(sonix.manualLine(isStock: true, hasDownloadButton: true) == sonix.downloadStockLine)
        #expect(sonix.manualLine(isStock: true, hasDownloadButton: false) == yourself)
        #expect(sonix.manualLine(isStock: false, hasDownloadButton: false) == yourself)
        #expect(sonix.newerStockLine == nil)
        #expect(sonix.saveStockReason == "To go back to HiBy's firmware later, you need its file, and the community copy on GitHub may go away. QueueSync can download and check it now (\(size)).")
        #expect(sonix.stockSavedLine(version: "1.6") == "HiBy's stock firmware (1.6) is saved on your Mac.")

        let text = [sonix.switchLine, sonix.makersPage, sonix.saveStockReason, sonix.installNote,
                    sonix.chooseFileTip, sonix.downloadStockLine]
            + steps + [sonix.recoveryLine ?? ""]
        let pattern = try Regex("Q2|Shanling|update\\.tar|TF card update")
        #expect(text.allSatisfy { !$0.contains(pattern) }, "\(text)")
    }

    @Test("The Q2's words are unchanged where the R1's differ")
    func q2Unchanged() {
        let words = FirmwareWording(playerID: .shanlingQ2, running: .q2Pod)
        #expect(words.installSteps(newFirmware: "Q2 Pod").first == "Make sure the Q2 is well charged.")
        #expect(words.recoveryLine == nil && words.stockPageName == nil)
        #expect(words.stockDownload == nil && words.stockDownloadSize == nil)
        #expect(words.noStockSavedLine == "No stock firmware is saved on your Mac. To be able to go back to Shanling's firmware, download it from Shanling's page and choose it in Install Firmware…")
        #expect(words.makersPage == "Shanling's page" && words.makersPageShort == "Shanling's Page")
        #expect(words.viewMakersPage == "View Shanling's Download Page")
        #expect(words.newerStockLine == "For a newer version, download it from Shanling's page and click Choose File…")
        #expect(words.downloadStockLine == "Download the firmware zip from Shanling's page, then click Choose File… QueueSync checks it's genuine Q2 stock firmware.")
        #expect(words.manualLine(isStock: true, hasDownloadButton: false) == words.downloadStockLine)
        #expect(FirmwareImageError.implausibleSize(41_652_224, player: "Q2").errorDescription?
            .contains("(\(FirmwareWording.sizeText(41_652_224)))") == true)
        #expect(words.saveStockReason == "To go back to Shanling's firmware later, you need its file, and Shanling's page may remove it. Download it, then choose it here.")
    }

    @Test("Unknown players get plain words")
    func unknown() {
        let words = FirmwareWording(playerID: nil)
        #expect(words.player == "player" && words.firmwares.isEmpty && words.menuPath == "firmware update")
    }
}
