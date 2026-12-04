//
//  FirmwareSourceDataTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  The Q2's firmware facts come from its definition's `firmwareSource`
//  (BuiltInPlayers.json), not from Swift constants (#50): both firmwares
//  have one, the firmware code reads it, and it survives a save and load.
//

import Foundation
import Testing
@testable import QueueSyncCore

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

    @Test("Both Q2 firmwares read their facts from the definition")
    func q2Facts() {
        #expect(FirmwareKind.stock.source.isStock)
        #expect(!FirmwareKind.q2Pod.source.isStock)
        #expect(FirmwareKind.stock.displayName == "Shanling (stock)")
        #expect(FirmwareSources.stockDownloadPage.absoluteString == "https://en.shanling.com/download/150")
        #expect(FirmwareSources.q2PodReleasesPage.absoluteString.hasPrefix("https://github.com/DiamondBond/q2-pod/"))
        #expect(FirmwareSources.recoveryHelpPage.host() == "github.com")
        #expect(FirmwareUpdateChecker.latestReleaseURL.absoluteString
                == "https://api.github.com/repos/DiamondBond/q2-pod/releases/latest")
        #expect(FirmwareImage.fileName == "update.tar")
        #expect(FirmwareImage.expectedModel == "Shanling Q2")
        #expect(FirmwareImageInfo(kind: .stock, version: "1.36", size: 0).displayName == "Shanling (stock) V1.36")
    }

    @Test("Each Q2 firmware's version style tells its files apart")
    func versionStyles() {
        #expect(FirmwareImage.classify(versionLine: "V1.36")?.0 == .stock)
        #expect(FirmwareImage.classify(versionLine: "V1890")?.0 == .q2Pod)
        #expect(Set(FirmwareKind.allCases.map { $0.source.image.versionStyle }).count == FirmwareKind.allCases.count)
    }

    @Test("A firmware source survives a save and load")
    func roundTrip() throws {
        let source = FirmwareKind.q2Pod.source
        let data = try JSONEncoder().encode(source)
        #expect(try JSONDecoder().decode(FirmwareSource.self, from: data) == source)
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
