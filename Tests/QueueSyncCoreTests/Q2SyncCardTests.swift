//
//  Q2SyncCardTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  A card that only has Q2 Sync's hidden folder is neither synced nor
//  changed, and never taken for a new card (#388): photos, playlists and
//  converted songs would end up on it twice.
//
//  WHAT ISN'T COVERED
//  The sync, Verify Card, setup and the player's page are in the app target.
//  They all read the record with `SyncManifest.load` or call
//  `Q2SyncCard.check`, tested here; `everyReadIsChecked` keeps it that way.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A card from Q2 Sync")
struct Q2SyncCardTests {

    /// Every player, as a Q2 may be set up as another or a custom one.
    static let profiles = SyncProfiles.all

    private static let record = #"{"entries":{},"playlistFiles":{}}"#

    private func addOldFolder(to card: TestCard, record: String? = Self.record) throws {
        let folder = card.root.appending(path: Q2SyncCard.folderName)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let record { try Data(record.utf8).write(to: folder.appending(path: "manifest.json")) }
    }

    /// Everything on the card, to see that nothing changed.
    private func contents(of card: TestCard) throws -> [String] {
        try FileManager.default.subpathsOfDirectory(atPath: card.root.path).sorted()
    }

    private func isFromQ2Sync(_ error: any Error) -> Bool {
        if case ManifestError.setUpByQ2Sync = error { true } else { false }
    }

    @Test("Only the old folder: not a new card, whatever is in it", arguments: profiles)
    func onlyOldFolder(profile: DeviceProfile) throws {
        for record in [Self.record, "damaged", nil] {
            let card = try TestCard(profile: profile); defer { card.cleanUp() }
            try addOldFolder(to: card, record: record)
            let before = try contents(of: card)
            #expect { try SyncManifest.load(from: card.fileSystem) } throws: { isFromQ2Sync($0) }
            #expect { try Q2SyncCard.check(cardRoot: card.root, profile: profile) } throws: { isFromQ2Sync($0) }
            #expect(try contents(of: card) == before)
        }
    }

    @Test("Both folders: QueueSync's counts, and the old one is left alone", arguments: profiles)
    func bothFolders(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("A/B/01 X.mp3"))
        try manifest.save(to: card.fileSystem)
        try addOldFolder(to: card)
        #expect(try SyncManifest.load(from: card.fileSystem).entries.count == 1)

        // Its record moved away because it was damaged: a new one is started.
        try FileManager.default.removeItem(at: card.root.appending(path: SyncManifest.path(for: profile)))
        #expect(try SyncManifest.load(from: card.fileSystem) == SyncManifest())

        // The old folder is off limits: not listed, not written, not deleted.
        #expect(profile.reservedItems.isReserved(components: [Q2SyncCard.folderName, "manifest.json"]))
        #expect(throws: PathGuard.Violation.self) {
            try card.fileSystem.pathGuard.check("\(Q2SyncCard.folderName)/manifest.json", for: .deleteConfirmedByUser)
        }
        var problems = CardReadProblems()
        let listed = CardScanner.scan(folder: "", on: card.fileSystem, problems: &problems)
        #expect(!listed.keys.contains { $0.hasPrefix(Q2SyncCard.folderName) })
    }

    @Test("Only QueueSync's folder, or neither: as before", arguments: profiles)
    func withoutOldFolder(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        #expect(try SyncManifest.load(from: card.fileSystem) == SyncManifest())
        try Q2SyncCard.check(cardRoot: card.root, profile: profile)
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("A/B/01 X.mp3"))
        try manifest.save(to: card.fileSystem)
        #expect(try SyncManifest.load(from: card.fileSystem).entries.count == 1)
        try Q2SyncCard.check(cardRoot: card.root, profile: profile)
    }

    @Test("A file with the old folder's name isn't the folder")
    func fileNotFolder() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        try Data([1]).write(to: card.root.appending(path: Q2SyncCard.folderName))
        #expect(try SyncManifest.load(from: card.fileSystem) == SyncManifest())
    }

    @Test("Can't tell whether the folder is there: an error, never \"not there\"")
    func cantTell() throws {
        let card = try TestCard()
        try addOldFolder(to: card)
        func isCannotRead(_ error: any Error) -> Bool {
            if case ManifestError.cannotRead = error { true } else { false }
        }
        // Without search permission on the card, `stat` fails with EACCES.
        chmod(card.root.path, 0)
        #expect { try Q2SyncCard.check(cardRoot: card.root, profile: card.profile) } throws: { isCannotRead($0) }
        #expect { try SyncManifest.load(from: card.fileSystem) } throws: { isCannotRead($0) }
        chmod(card.root.path, 0o755)
        // The card is gone.
        card.cleanUp()
        #expect { try Q2SyncCard.check(cardRoot: card.root, profile: card.profile) } throws: { isCannotRead($0) }
    }

    @Test("Nothing can add QueueSync's folder beside the old one, which would make it pass for a new card")
    func nothingIsWritten() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        try addOldFolder(to: card)
        let source = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: source) }
        try Data("x".utf8).write(to: source.appending(path: ".ratings.tsv"))
        let file = source.appending(path: ".ratings.tsv")
        let before = try contents(of: card)

        #expect { try card.fileSystem.copyFromMac(source: file, to: "Music/A/B/01 X.mp3") } throws: { isFromQ2Sync($0) }
        #expect { try card.fileSystem.writeAtomically(Data([1]), to: "Music/cover.jpg") } throws: { isFromQ2Sync($0) }
        var manifest = SyncManifest()
        #expect { try manifest.save(to: card.fileSystem) } throws: { isFromQ2Sync($0) }
        #expect { try card.fileSystem.restorePodData(from: source, files: [".ratings.tsv"]) } throws: { isFromQ2Sync($0) }
        #expect { try card.fileSystem.placeFirmwareUpdate(from: file, expectedSHA256: "") } throws: { isFromQ2Sync($0) }
        #expect(try contents(of: card) == before)
    }

    @Test("What people read, and the Help page it links to")
    func wording() throws {
        let error = ManifestError.setUpByQ2Sync(drive: "card")
        #expect(error.localizedDescription
                == "This card was set up by Q2 Sync. It needs to be erased before QueueSync can sync it.")
        #expect(error.helpAnchor == "coming-from-q2-sync")
        #expect(ManifestError.newerVersion("x", drive: "card").helpAnchor == nil)
        let guide = try String(contentsOf: NoFirmwareChecksTests.sources.deletingLastPathComponent()
            .appending(path: "docs/USER_GUIDE.md"), encoding: .utf8)
        #expect(guide.contains("\n## \(UserGuide.fromQ2SyncHeading)\n"))
    }

    @Test("No built-in player uses the old folder")
    func builtInPlayers() {
        for player in BuiltInPlayers.all {
            #expect(player.storage.stateFolderName == ".queuesync", "\(player.id.rawValue)")
            for firmware in player.firmwares {
                #expect(firmware.reservedItems.appOwnedHiddenNames == [".queuesync"], "\(player.id.rawValue)")
            }
        }
    }

    @Test("Every place that opens a card for a sync, a check or setup looks for the old folder")
    func everyReadIsChecked() throws {
        func code(_ path: String) throws -> String {
            try String(contentsOf: NoFirmwareChecksTests.sources.appending(path: path), encoding: .utf8)
        }
        // The page and capacity bar, every sync, and Verify Card read the record.
        for path in ["App/DeviceMonitor.swift", "App/SyncCoordinator.swift", "App/CardVerifyModel.swift"] {
            #expect(try code(path).contains("SyncManifest.load("), "\(path)")
        }
        // Setup, a sync before it reads the libraries, and firmware installs.
        for path in ["App/DeviceMonitor.swift", "App/SyncCoordinator.swift", "App/FirmwareInstaller.swift"] {
            #expect(try code(path).contains("Q2SyncCard.check("), "\(path)")
        }
        // Nothing else starts from an empty record.
        let files = try #require(FileManager.default.enumerator(at: NoFirmwareChecksTests.sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" && $0.path.contains("/App/") }
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("SyncManifest()"), "\(file.lastPathComponent)")
        }
    }
}
