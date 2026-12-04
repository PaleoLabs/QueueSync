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
        #expect(InstallableFirmware.withUpdateCheck == [pod])
        #expect(!stock.source.summary.isEmpty && !pod.source.summary.isEmpty)
        #expect(stock.source.image.fileName == "update.tar")
        #expect(stock.source.image.model == "Shanling Q2")
        let image = FirmwareImageInfo(playerID: .shanlingQ2, firmwareID: .q2Stock, version: "1.36", size: 0)
        #expect(image.displayName == "Shanling (stock) V1.36")
        #expect(image.isStock)
    }

    @Test("Players without firmware install have nothing to install")
    func othersHaveNone() {
        #expect(InstallableFirmware.all(for: .hibyR1).isEmpty)
        #expect(InstallableFirmware.stock(for: .hibyR1) == nil)
        #expect(throws: FirmwareImageError.nothingToCheck) {
            try FirmwareImage.inspect(URL(filePath: "/nonexistent"), among: InstallableFirmware.all(for: .hibyR1))
        }
    }

    @Test("Each Q2 firmware's version style tells its files apart")
    func versionStyles() {
        #expect(FirmwareImage.classify(versionLine: "V1.36", among: .q2)?.0.id == .q2Stock)
        #expect(FirmwareImage.classify(versionLine: "V1890", among: .q2)?.0.id == .q2Pod)
        #expect(Set([InstallableFirmware].q2.map(\.source.image.versionStyle)).count == [InstallableFirmware].q2.count)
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
        let image = FirmwareSource.ImageCheck(fileName: "FIRMWARE.BIN", infoEntry: "info", model: "Acme Jukebox",
                                              versionStyle: .dotted, minSize: 512, maxSize: 1 << 20)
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
        #expect(words.switchLine == "Switch between Q2 Pod and Shanling's stock firmware, or update.")
        #expect(words.openPageTitle(for: .q2PodFirmware) == "Open Q2 Pod's Releases on GitHub")
        #expect(words.openPageTitle(for: .q2StockFirmware) == "Open Shanling's Download Page")
        #expect(words.installNote(stock: true).hasPrefix("QueueSync checks it's genuine Q2 stock firmware and copies it to the card as update.tar."))
        #expect(FirmwareWording(playerID: .shanlingQ2, running: .q2Stock).menuPath
                == "System Setting → System Update → TF card update")
    }

    @Test("Another player's firmware screens never say Q2 or Shanling")
    func otherPlayer() throws {
        let words = FirmwareWording(player: Self.jukebox, running: "plus")
        #expect(words.firmwares.count == 2)
        #expect(words.menuPath == "Menu → System → Install update" && words.updateCommand == "Install update")
        #expect(words.switchLine == "Switch between Jukebox Plus and Acme's stock firmware, or update.")
        #expect(FirmwareWording(player: Self.jukebox).menuPath == "Settings → Update from card")
        let text = [words.switchLine, words.stockFirmware, words.makersPage, words.openMakersPage,
                    words.saveStockReason(cardNote: ""), words.installNote(stock: true), words.installNote(stock: false)]
            + words.firmwares.map(words.openPageTitle(for:)) + words.installSteps(newFirmware: "Jukebox Plus")
        let pattern = try Regex("Q2|q2|Shanling|update\\.tar|TF card")
        #expect(text.allSatisfy { !$0.contains(pattern) }, "\(text)")
        #expect(text.contains { $0.contains("FIRMWARE.BIN") } && text.contains { $0.contains("Jukebox") })
    }

    @Test("Unknown players get plain words")
    func unknown() {
        let words = FirmwareWording(playerID: nil)
        #expect(words.player == "player" && words.firmwares.isEmpty && words.menuPath == "firmware update")
    }
}
