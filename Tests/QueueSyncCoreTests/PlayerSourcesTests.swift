//
//  PlayerSourcesTests.swift
//  QueueSyncCoreTests
//
//  The built-in players' source files and family bases (#168,
//  Tools/PlayerSources): the committed BuiltInPlayers.json is exactly what
//  PlayerDefinitions/ makes (so a hand edit or a forgotten
//  `swift run make-players` fails here, and publish-catalog.sh, which runs
//  the tests, can't publish a stale file), and the merge rules behave as
//  documented.
//

import Foundation
import Testing
import PlayerSources

@Suite("Player sources and family bases")
struct PlayerSourcesTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // QueueSyncCoreTests
        .deletingLastPathComponent()   // Tests
        .deletingLastPathComponent()

    @Test("BuiltInPlayers.json is what PlayerDefinitions/ makes (run swift run make-players)")
    func committedFileIsGenerated() throws {
        let generated = try PlayerSources.generate(from: Self.root.appending(path: "PlayerDefinitions"))
        let committed = try Data(contentsOf: Self.root.appending(path: "QueueSync/Core/Players/BuiltInPlayers.json"))
        #expect(generated == committed)
    }

    // MARK: - Merge rules

    private func json(_ text: String) throws -> JSON {
        try JSON(data: Data(text.utf8))
    }

    @Test("Objects merge key by key, feature blocks included; lists replace whole")
    func keyByKey() throws {
        let base = try json(#"""
        { "baseFeatures": { "music": { "folderName": "Music", "playableFormats": ["mp3", "flac", "wav"] },
                            "playlists": { "fileType": "m3u" } },
          "storage": { "fileSystems": ["fat32", "exfat"] } }
        """#)
        let player = try json(#"""
        { "id": "a", "base": "b",
          "baseFeatures": { "music": { "playableFormats": ["mp3"] } },
          "storage": { "fileSystems": ["fat32"] } }
        """#)
        let merged = try PlayerSources.merge(base: base, player: player, id: "a")
        #expect(merged == (try json(#"""
        { "id": "a",
          "baseFeatures": { "music": { "folderName": "Music", "playableFormats": ["mp3"] },
                            "playlists": { "fileType": "m3u" } },
          "storage": { "fileSystems": ["fat32"] } }
        """#)))
    }

    @Test("null takes the base's value away; a null with nothing to take away is refused")
    func nullRemoves() throws {
        let base = try json(#"{ "about": "note", "recognition": { "usbSignatures": [1], "connectSteps": ["x"] } }"#)
        let merged = try PlayerSources.merge(
            base: base, player: try json(#"{ "id": "a", "recognition": { "usbSignatures": null } }"#), id: "a")
        #expect(merged == (try json(#"{ "id": "a", "recognition": { "connectSteps": ["x"] } }"#)))
        #expect(throws: PlayerSources.Problem.strayNull(player: "a", key: "recognition.missing")) {
            try PlayerSources.merge(
                base: base, player: try json(#"{ "id": "a", "recognition": { "missing": null } }"#), id: "a")
        }
    }

    @Test("Firmwares match by id; a player's own firmware comes after the base's")
    func firmwaresByID() throws {
        let base = try json(#"""
        { "firmwares": [ { "id": "stock", "name": "Stock", "extensions": [] },
                         { "id": "rockbox", "name": "Rockbox" } ] }
        """#)
        let player = try json(#"""
        { "id": "a", "firmwares": [ { "id": "custom", "name": "Custom" },
                                    { "id": "stock", "extensions": ["firmwareInstall"] } ] }
        """#)
        let merged = try PlayerSources.merge(base: base, player: player, id: "a")
        #expect(merged == (try json(#"""
        { "id": "a", "firmwares": [ { "id": "stock", "name": "Stock", "extensions": ["firmwareInstall"] },
                                    { "id": "rockbox", "name": "Rockbox" },
                                    { "id": "custom", "name": "Custom" } ] }
        """#)))
    }

    // MARK: - Whole catalogs

    /// A PlayerDefinitions-shaped folder with these files.
    private func folder(_ files: [String: String]) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "PlayerSourcesTests-\(UUID().uuidString)")
        for (path, text) in files {
            let file = url.appending(path: path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: file)
        }
        return url
    }

    private let head = #"{ "catalogVersion": 1, "schemaVersion": 2, "players": ["x.one", "x.two"] }"#
    private let base = #"""
    { "about": "Two players on one platform.",
      "storage": { "fileSystems": ["fat32"] },
      "recognition": { "connectSteps": ["Turn on your {shortName}.", "The {fullName} shows a drive."] } }
    """#

    @Test("Players on a base get its values and their own names in its text, in catalog.json's order")
    func wholeCatalog() throws {
        let url = try folder([
            "catalog.json": head,
            "bases/family.json": base,
            "players/x.one.json": #"{ "id": "x.one", "base": "family", "identity": { "shortName": "One", "fullName": "Maker One" } }"#,
            "players/x.two.json": #"{ "id": "x.two", "identity": { "shortName": "Two", "fullName": "Maker Two" } }"#,
        ])
        let catalog = try PlayerSources.catalog(from: url)
        #expect(catalog == (try json(#"""
        { "catalogVersion": 1, "schemaVersion": 2, "players": [
          { "id": "x.one", "identity": { "shortName": "One", "fullName": "Maker One" },
            "storage": { "fileSystems": ["fat32"] },
            "recognition": { "connectSteps": ["Turn on your One.", "The Maker One shows a drive."] } },
          { "id": "x.two", "identity": { "shortName": "Two", "fullName": "Maker Two" } } ] }
        """#)))
    }

    @Test("Mistakes in the sources are refused")
    func refusals() throws {
        let one = #"{ "id": "x.one", "identity": { "shortName": "One" } }"#
        let two = #"{ "id": "x.two", "identity": { "shortName": "Two" } }"#
        let cases: [([String: String], PlayerSources.Problem)] = [
            (["catalog.json": head, "players/x.one.json": one], .missingFile("x.two.json")),
            (["catalog.json": head, "players/x.one.json": one, "players/x.two.json": two,
              "players/x.three.json": #"{ "id": "x.three" }"#], .unlisted("x.three")),
            (["catalog.json": #"{ "players": ["x.one", "x.one"] }"#, "players/x.one.json": one], .listedTwice("x.one")),
            (["catalog.json": head, "players/x.one.json": two, "players/x.two.json": two],
             .idMismatch(file: "players/x.one.json", id: "x.two")),
            (["catalog.json": head, "players/x.one.json": #"{ "id": "x.one", "base": "nope" }"#, "players/x.two.json": two],
             .unknownBase(player: "x.one", base: "nope")),
            (["catalog.json": head, "bases/family.json": #"{ "base": "other" }"#,
              "players/x.one.json": #"{ "id": "x.one", "base": "family" }"#, "players/x.two.json": two],
             .baseNamesBase("family")),
            (["catalog.json": head, "players/x.one.json": #"{ "id": "x.one", "note": "Hi {name}" }"#, "players/x.two.json": two],
             .unfilledPlaceholder(player: "x.one", text: "Hi {name}")),
            (["catalog.json": head, "players/x.one.json": #"{ "id": "x.one", "note": null }"#, "players/x.two.json": two],
             .strayNull(player: "x.one", key: "a value")),
        ]
        for (files, problem) in cases {
            let url = try folder(files)
            #expect(throws: problem) { try PlayerSources.catalog(from: url) }
        }
    }

    @Test("make-players lists the players whose entries changed")
    func changedPlayers() throws {
        let old = try json(#"{ "players": [ { "id": "a", "v": 1 }, { "id": "b", "v": 1 }, { "id": "gone" } ] }"#)
        let new = try json(#"{ "players": [ { "id": "a", "v": 1 }, { "id": "b", "v": 2 }, { "id": "new" } ] }"#)
        #expect(PlayerSources.changedPlayers(old: old, new: new) == ["b", "new", "gone"])
    }
}
