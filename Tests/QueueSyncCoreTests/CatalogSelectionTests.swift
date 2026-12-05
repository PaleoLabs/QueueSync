//
//  CatalogSelectionTests.swift
//  QueueSyncCoreTests
//
//  Choosing the built-in players from the bundled and a downloaded
//  catalog (#50, docs/PLAYERS.md §16.4): every rule, and the active
//  catalog the app reads.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Catalog selection")
struct CatalogSelectionTests {

    private static let q2 = BuiltInPlayers.shanlingQ2
    /// The R1 without its minimum app version, so the tests' "0.5" app
    /// takes it (the minimum has tests of its own).
    private static let r1: PlayerDefinition = {
        var player = BuiltInPlayers.hibyR1
        player.minimumAppVersion = nil
        return player
    }()
    private static let bundled = BuiltInPlayerCatalog.Contents(catalogVersion: 3, players: [q2, r1])

    private static func download(_ players: [PlayerDefinition], version: Int = 4) -> BuiltInPlayerCatalog.Contents {
        BuiltInPlayerCatalog.Contents(catalogVersion: version, players: players)
    }

    private static func choose(_ downloaded: BuiltInPlayerCatalog.Contents?, app: String = "0.5") -> CatalogSelection.Result {
        CatalogSelection.choose(bundled: bundled, downloaded: downloaded, appVersion: app)
    }

    /// The Q2 with a corrected name.
    private static var renamedQ2: PlayerDefinition {
        var player = q2
        player.identity.fullName = "Shanling Q2 (corrected)"
        return player
    }

    /// A player the bundled catalog doesn't have.
    private static var newPlayer: PlayerDefinition {
        var player = r1
        player.id = "maker.newplayer"
        player.identity.fullName = "New Player"
        return player
    }

    // MARK: - The download as a whole

    @Test("No download: the bundled players")
    func noDownload() {
        let result = Self.choose(nil)
        #expect(result.players == Self.bundled.players)
        #expect(result.verdict == .bundledOnly)
        #expect(result.catalogVersion == 3)
    }

    @Test("A download that isn't newer is ignored (rollback)", arguments: [1, 2, 3])
    func notNewer(version: Int) {
        let result = Self.choose(Self.download([Self.renamedQ2], version: version))
        #expect(result.players == Self.bundled.players)
        #expect(result.verdict == .downloadNotNewer)
        #expect(result.catalogVersion == 3)
    }

    @Test("A download in a newer format is ignored")
    func newerSchema() {
        var download = Self.download([Self.renamedQ2])
        download.schemaVersion = BuiltInPlayerCatalog.currentSchemaVersion + 1
        let result = Self.choose(download)
        #expect(result.players == Self.bundled.players)
        #expect(result.verdict == .downloadNewerSchema)
    }

    @Test("Schema 1 and 2 downloads are read; schema 3 is skipped as newer", arguments: [(1, true), (2, true), (3, false)])
    func schemaVersions(schema: Int, used: Bool) {
        var download = Self.download([Self.renamedQ2])
        download.schemaVersion = schema
        #expect(Self.choose(download).verdict == (used ? .downloadUsed : .downloadNewerSchema))
    }

    @Test("A newer download's entries replace the bundled ones with the same ID")
    func correctedEntry() {
        let result = Self.choose(Self.download([Self.renamedQ2, Self.r1]))
        #expect(result.verdict == .downloadUsed)
        #expect(result.catalogVersion == 4)
        #expect(result.players.map(\.identity.fullName) == ["Shanling Q2 (corrected)", Self.r1.identity.fullName])
        #expect(result.skipped.isEmpty)
    }

    // MARK: - Order

    @Test("The download's order, then bundled players it lacks")
    func order() {
        let result = Self.choose(Self.download([Self.newPlayer, Self.r1]))
        #expect(result.players.map(\.id) == [Self.newPlayer.id, Self.r1.id, Self.q2.id])
    }

    @Test("A bundled player the download lacks stays, from the bundle")
    func bundledOnlyKept() {
        let result = Self.choose(Self.download([Self.r1]))
        #expect(result.players.map(\.id) == [Self.r1.id, Self.q2.id])
        #expect(result.players.last == Self.q2)
    }

    @Test("A repeated ID counts once: the first")
    func duplicate() {
        let result = Self.choose(Self.download([Self.renamedQ2, Self.q2, Self.r1]))
        #expect(result.players.map(\.id) == [Self.q2.id, Self.r1.id])
        #expect(result.players.first == Self.renamedQ2)
        #expect(result.skipped == [.init(id: Self.q2.id, reason: .duplicate, usedBundled: false)])
    }

    // MARK: - Entries that can't be used

    @Test("An entry needing a newer app falls back to the bundled entry")
    func tooNewFallsBack() {
        var entry = Self.renamedQ2
        entry.minimumAppVersion = "0.9"
        let result = Self.choose(Self.download([entry, Self.r1]), app: "0.5")
        #expect(result.players == [Self.q2, Self.r1])
        #expect(result.skipped == [.init(id: Self.q2.id, reason: .needsNewerApp("0.9"), usedBundled: true)])
    }

    @Test("An entry is used once the app is at least its minimum version", arguments: ["0.9", "0.9.0", "0.10", "1.0"])
    func newEnoughApp(app: String) {
        var entry = Self.renamedQ2
        entry.minimumAppVersion = "0.9"
        let result = Self.choose(Self.download([entry]), app: app)
        #expect(result.players.first == entry)
        #expect(result.skipped.isEmpty)
    }

    @Test("With no readable app version, an entry with a minimum isn't used")
    func unreadableAppVersion() {
        var entry = Self.renamedQ2
        entry.minimumAppVersion = "0.1"
        let result = Self.choose(Self.download([entry]), app: "")
        #expect(result.players.first == Self.q2)
    }

    @Test("A new player needing a newer app is left out")
    func tooNewNewPlayer() {
        var entry = Self.newPlayer
        entry.minimumAppVersion = "9.0"
        let result = Self.choose(Self.download([entry]))
        #expect(!result.players.map(\.id).contains(entry.id))
        #expect(result.skipped == [.init(id: entry.id, reason: .needsNewerApp("9.0"), usedBundled: false)])
    }

    @Test("An entry the checker refuses falls back to the bundled entry")
    func checkerFailureFallsBack() {
        var entry = Self.q2
        entry.identity.fullName = ""
        let result = Self.choose(Self.download([entry]))
        #expect(result.players.first == Self.q2)
        #expect(result.skipped == [.init(id: Self.q2.id, reason: .problems([.emptyName("player's name")]),
                                         usedBundled: true)])
    }

    @Test("A malformed minimum version is the checker's to refuse")
    func malformedMinimum() {
        var entry = Self.renamedQ2
        entry.minimumAppVersion = "soon"
        let result = Self.choose(Self.download([entry]))
        #expect(result.players.first == Self.q2)
        #expect(result.skipped.first?.reason == .problems([.badMinimumAppVersion("soon")]))
    }

    @Test("An unreadable entry falls back to the bundled entry, in its place")
    func unreadableEntry() {
        var download = Self.download([Self.newPlayer, Self.renamedQ2])
        download.unreadable = [.init(id: Self.r1.id, position: 1)]
        let result = Self.choose(download)
        #expect(result.verdict == .downloadUsed)
        #expect(result.players.map(\.id) == [Self.newPlayer.id, Self.r1.id, Self.q2.id])
        #expect(result.players[1] == Self.r1)
        #expect(result.players[2].identity.fullName == "Shanling Q2 (corrected)")
        #expect(result.skipped == [.init(id: Self.r1.id, reason: .unreadable, usedBundled: true)])
    }

    @Test("An unreadable new player, or one with no ID, is left out")
    func unreadableNewEntry() {
        var download = Self.download([Self.renamedQ2])
        download.unreadable = [.init(id: "maker.newplayer", position: 0), .init(id: nil, position: 1)]
        let result = Self.choose(download)
        #expect(result.players.map(\.id) == [Self.q2.id, Self.r1.id])
        #expect(result.skipped == [.init(id: "maker.newplayer", reason: .unreadable, usedBundled: false),
                                   .init(id: "", reason: .unreadable, usedBundled: false)])
    }

    @Test("An unreadable entry counts for a repeated ID")
    func unreadableDuplicate() {
        var download = Self.download([Self.renamedQ2])
        download.unreadable = [.init(id: Self.q2.id, position: 0)]
        let result = Self.choose(download)
        #expect(result.players == Self.bundled.players)
        #expect(result.skipped == [.init(id: Self.q2.id, reason: .unreadable, usedBundled: true),
                                   .init(id: Self.q2.id, reason: .duplicate, usedBundled: false)])
    }

    @Test("An entry not marked built-in isn't used")
    func notBuiltIn() {
        var entry = SamplePlayers.musicOnly
        entry.id = Self.q2.id
        let result = Self.choose(Self.download([entry]))
        #expect(result.players.first == Self.q2)
        #expect(result.skipped.first?.reason == .notBuiltIn)
    }

    // MARK: - Extensions

    @Test("A downloaded firmware keeps only the bundled firmware's extensions")
    func extensionsCut() throws {
        let every: Set<ExtensionID> = [.firmwareInstall, .firmwareUpdateCheck, .podDataBackup, .coverFlowRefresh]
        var entry = Self.renamedQ2
        for index in entry.firmwares.indices { entry.firmwares[index].extensions = every }
        let result = Self.choose(Self.download([entry]))
        let used = try #require(result.players.first)
        #expect(used.identity.fullName == "Shanling Q2 (corrected)")
        for firmware in used.firmwares {
            #expect(firmware.extensions == Self.q2.firmware(firmware.id)?.extensions, "\(firmware.id)")
        }
    }

    @Test("A new player, or a new firmware, gets no extensions")
    func newGetsNone() throws {
        var player = Self.newPlayer
        for index in player.firmwares.indices { player.firmwares[index].extensions = [.podDataBackup] }
        var q2 = Self.q2
        var extra = q2.firmwares[0]
        extra.id = "newfirmware"
        extra.name = "New Firmware"
        extra.extensions = [.podDataBackup, .coverFlowRefresh]
        extra.firmwareSource = nil
        q2.firmwares.append(extra)
        let result = Self.choose(Self.download([q2, player]))
        let usedPlayer = try #require(result.players.first { $0.id == player.id })
        #expect(usedPlayer.firmwares.allSatisfy { $0.extensions.isEmpty })
        let usedQ2 = try #require(result.players.first { $0.id == Self.q2.id })
        #expect(usedQ2.firmware("newfirmware")?.extensions == [])
    }

    // MARK: - Retired

    @Test("A retired player stays in the catalog for set-up cards, out of the menu")
    func retired() throws {
        var entry = Self.r1
        entry.retired = true
        let result = Self.choose(Self.download([Self.q2, entry]))
        let catalog = PlayerCatalog(players: result.players)
        #expect(catalog.profile(player: Self.r1.id, firmware: .r1Stock) != nil)
        #expect(catalog.splitForMenu(setUp: []).others.map(\.id) == [Self.q2.id])
        #expect(catalog.splitForMenu(setUp: [Self.r1.id]).yours.map(\.id) == [Self.r1.id])
    }

    // MARK: - The active catalog

    @Test("The active catalog starts bundled, and applying a download changes it")
    func activeCatalog() {
        let active = ActivePlayerCatalog(bundled: Self.bundled)
        #expect(active.players == Self.bundled.players)
        #expect(active.current.verdict == .bundledOnly)

        let result = active.apply(downloaded: Self.download([Self.renamedQ2, Self.newPlayer]), appVersion: "0.5")
        #expect(result.verdict == .downloadUsed)
        #expect(active.player(Self.q2.id)?.identity.fullName == "Shanling Q2 (corrected)")
        #expect(active.player(Self.newPlayer.id) != nil)

        active.apply(downloaded: nil, appVersion: "0.5")
        #expect(active.players == Self.bundled.players)
    }

    @Test("The shared active catalog is the bundled one until a download is applied")
    func sharedStartsBundled() {
        #expect(ActivePlayerCatalog.shared.players == BuiltInPlayers.all)
        #expect(ActivePlayerCatalog.shared.current.catalogVersion == BuiltInPlayers.bundled.catalogVersion)
    }

    @Test("A custom player can't take a downloaded player's ID")
    func customCantTakeDownloadedID() {
        let result = Self.choose(Self.download([Self.newPlayer]))
        var custom = SamplePlayers.musicOnly
        custom.id = Self.newPlayer.id
        let catalog = PlayerCatalog.withCustom([custom, SamplePlayers.musicOnly], builtIn: result.players)
        #expect(catalog.definition(Self.newPlayer.id)?.origin == .builtIn)
        #expect(catalog.customPlayers.map(\.id) == [SamplePlayers.musicOnly.id])
    }
}
