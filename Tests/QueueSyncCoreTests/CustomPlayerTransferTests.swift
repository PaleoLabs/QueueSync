//
//  CustomPlayerTransferTests.swift
//  QueueSyncCoreTests
//
//  Import and export of custom players (#18): the file format, refusing
//  files and players that aren't safe, clashes with saved players, and the
//  store saving an import in one write.
//

import Foundation
import Testing
@testable import QueueSyncCore

struct CustomPlayerTransferTests {

    static func plan(_ players: [PlayerDefinition], saved: [PlayerDefinition] = [],
                     inUse: Set<PlayerID> = []) -> CustomPlayerImport {
        CustomPlayerImport.plan(CustomPlayerFile(players: players), saved: saved, inUse: inUse)
    }

    // MARK: The file

    @Test("A file round-trips its players, notes and version, and keeps unknown fields")
    func roundTrip() throws {
        let file = CustomPlayerFile(players: SamplePlayers.all, notes: "  Firmware 1.2: music and playlists work.\n",
                                    appVersion: "1.4")
        let data = try file.data()
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("\"kind\" : \"queuesync.players\""))
        #expect(text.contains("\"formatVersion\" : 1"))

        let read = try CustomPlayerFile.read(data)
        #expect(read.players == SamplePlayers.all)
        #expect(read.notes == "Firmware 1.2: music and playlists work.", "Notes are trimmed")
        #expect(read.appVersion == "1.4")

        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["fromTheFuture"] = "kept"
        let again = try CustomPlayerFile.read(try CustomPlayerFile.read(
            JSONSerialization.data(withJSONObject: json)).data())
        #expect(again.unknownFields["fromTheFuture"] == .string("kept"))
    }

    @Test("Empty notes aren't written")
    func emptyNotes() throws {
        let text = String(decoding: try CustomPlayerFile(players: [SamplePlayers.minimal], notes: " \n").data(),
                          as: UTF8.self)
        #expect(!text.contains("notes"))
    }

    @Test("Other JSON, a damaged file, a newer format and an empty file are refused")
    func badFiles() {
        func error(_ text: String) -> CustomPlayerFileError? {
            do { _ = try CustomPlayerFile.read(Data(text.utf8)); return nil } catch {
                return error as? CustomPlayerFileError
            }
        }
        #expect(error(#"{"schemaVersion": 1, "players": []}"#) == .notPlayerFile)
        #expect(error("not json") == .unreadable)
        #expect(error(#"{"kind": "queuesync.players", "players": [{"id": 3}]}"#) == .unreadable)
        #expect(error(#"{"kind": "queuesync.players", "formatVersion": 2, "players": []}"#) == .newerVersion)
        #expect(error(#"{"kind": "queuesync.players", "formatVersion": 1, "players": []}"#) == .empty)
    }

    @Test("File names: the player's name for one, made safe; a general name for several")
    func fileNames() {
        #expect(CustomPlayerFile.suggestedFileName(for: [SamplePlayers.full]) == "Everything Player.json")
        var slashed = SamplePlayers.full
        slashed.identity.fullName = "AC/DC: Player"
        #expect(CustomPlayerFile.suggestedFileName(for: [slashed]) == "AC-DC- Player.json")
        #expect(CustomPlayerFile.suggestedFileName(for: SamplePlayers.all) == "QueueSync Players.json")
    }

    // MARK: Importing

    @Test("New players are added; ones saved exactly the same are skipped")
    func newAndSame() {
        let plan = Self.plan([SamplePlayers.minimal, SamplePlayers.full], saved: [SamplePlayers.full])
        #expect(plan.items.map(\.outcome) == [.new, .alreadySaved])
        #expect(plan.playersToSave(choices: [:], allNames: []) == [SamplePlayers.minimal])
    }

    @Test("Built-in players, players with problems and repeats are refused, with reasons")
    func refused() throws {
        let q2 = try #require(BuiltInPlayers.all.first)
        var unsafe = SamplePlayers.minimal
        unsafe.baseFeatures.music = MusicFeature(folderName: "Android")
        var faked = SamplePlayers.musicOnly
        faked.id = "shanling.q2"

        let plan = Self.plan([q2, unsafe, faked, SamplePlayers.full, SamplePlayers.full])
        func reasons(_ index: Int) -> [String] {
            if case .refused(let reasons) = plan.items[index].outcome { return reasons }
            return []
        }
        #expect(reasons(0).first?.contains("QueueSync's own players") == true)
        #expect(reasons(1).contains { $0.contains("Android") }, "\(reasons(1))")
        #expect(!reasons(2).isEmpty, "A custom player can't take a built-in ID")
        #expect(plan.items[3].outcome == .new)
        #expect(reasons(4) == ["It appears twice in this file."])
        #expect(plan.playersToSave(choices: [:], allNames: []) == [SamplePlayers.full])
    }

    @Test("A clash: Keep Both adds a copy with a new ID and a numbered name; Replace replaces")
    func clash() {
        var changed = SamplePlayers.full
        changed.baseFeatures.photos = nil
        let plan = Self.plan([changed], saved: [SamplePlayers.full])
        #expect(plan.items[0].outcome == .clash(saved: SamplePlayers.full, canReplace: true))

        #expect(plan.playersToSave(choices: [:], allNames: []).isEmpty, "No choice, nothing saved")
        #expect(plan.playersToSave(choices: [0: .replace], allNames: []) == [changed])

        let kept = plan.playersToSave(choices: [0: .keepBoth],
                                      allNames: ["Everything Player", "everything player 2"],
                                      makeID: { "custom.NEW" })
        #expect(kept.count == 1)
        #expect(kept[0].id == "custom.NEW")
        #expect(kept[0].identity.fullName == "Everything Player 3")
        #expect(kept[0].baseFeatures.photos == nil)
    }

    @Test("Replace isn't offered when a card uses the player and the file changes a locked folder")
    func lockedClash() {
        var renamed = SamplePlayers.full
        renamed.baseFeatures.music = MusicFeature(folderName: "Songs")
        let plan = Self.plan([renamed], saved: [SamplePlayers.full], inUse: [SamplePlayers.full.id])
        #expect(plan.items[0].outcome == .clash(saved: SamplePlayers.full, canReplace: false))
        #expect(plan.items[0].replaceRefusals.first?.hasPrefix("The music folder can't be renamed") == true)
        #expect(plan.playersToSave(choices: [0: .replace], allNames: []).isEmpty, "Replace is ignored")
        #expect(plan.playersToSave(choices: [0: .keepBoth], allNames: []).count == 1)

        let unused = Self.plan([renamed], saved: [SamplePlayers.full])
        #expect(unused.items[0].outcome == .clash(saved: SamplePlayers.full, canReplace: true))
    }

    @Test("The store saves an import in one write, or nothing if a player has problems")
    func storeSavesAll() throws {
        let folder = CustomPlayerTests.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = CustomPlayerStore(directory: folder)
        try store.save([SamplePlayers.minimal, SamplePlayers.full])
        #expect(CustomPlayerStore(directory: folder).players == [SamplePlayers.minimal, SamplePlayers.full])

        var unsafe = SamplePlayers.musicOnly
        unsafe.baseFeatures.music = MusicFeature(folderName: "")
        #expect(throws: CustomPlayerStoreError.self) { try store.save([SamplePlayers.musicOnly, unsafe]) }
        #expect(CustomPlayerStore(directory: folder).players.count == 2, "Nothing was saved")
    }
}
