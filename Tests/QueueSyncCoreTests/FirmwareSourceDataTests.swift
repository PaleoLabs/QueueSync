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
