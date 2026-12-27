//
//  CardNamesTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Catches a built-in player whose folder names, hidden folder name or
//  playlist file type changed (#389). QueueSync finds what it put on a card
//  by path, so a card in use can't follow such a change (docs/PLAYERS.md §9,
//  "Renaming folders").
//
//  HOW IT WORKS
//  `Tests/CardNames.txt` records the names of every built-in player, firmware
//  and drive. The test compares it with the definitions. New entries can be
//  added with QUEUESYNC_ADD_CARD_NAMES=1; a changed or removed one is only
//  ever edited by hand. The names are those `PlayerListNews.hasMoved`
//  compares.
//

import Foundation
import Testing
@testable import QueueSyncCore

// MARK: - The recorded list

/// The names that decide where QueueSync's files are on a card.
private struct CardNames: Equatable {

    /// What a card is set up with: one line of the file.
    struct Setup: Hashable, Comparable {
        let player, firmware, drive: String

        static func < (a: Setup, b: Setup) -> Bool {
            (a.player, a.firmware, a.drive) < (b.player, b.firmware, b.drive)
        }
    }

    static let hiddenFolder = "hidden folder"
    static let playlistFolder = "playlists"
    static let playlistType = "playlist type"
    /// The labels, in the order they're written.
    static let labels = [hiddenFolder] + ContentKind.allCases.map(\.rawValue) + [playlistFolder, playlistType]
    /// Written for playlists at the top of the card (an empty folder name).
    static let topOfCard = "/"

    /// The names by label, for each setup. A feature the firmware doesn't
    /// have isn't there.
    var setups: [Setup: [String: String]] = [:]

    init(players: [PlayerDefinition]) {
        for player in players {
            for firmware in player.firmwares {
                for drive in player.storage.effectiveDrives {
                    guard let profile = player.profile(firmware: firmware.id, drive: drive.id) else { continue }
                    var names = [Self.hiddenFolder: profile.appStateFolderName]
                    for kind in ContentKind.allCases { names[kind.rawValue] = kind.folderName(in: profile) }
                    if let playlists = profile.playlists {
                        names[Self.playlistFolder] = playlists.folderName.isEmpty ? Self.topOfCard : playlists.folderName
                        names[Self.playlistType] = playlists.format.fileExtension
                    }
                    setups[Setup(player: player.id.rawValue, firmware: firmware.id.rawValue,
                                 drive: drive.id.rawValue)] = names
                }
            }
        }
    }

    struct BadLine: Error, CustomStringConvertible {
        let line: String
        var description: String { "Tests/CardNames.txt has a line that can't be read, or is there twice: \(line)" }
    }

    /// Reads the file: "player firmware drive | label: name | …", and
    /// comments starting with "#".
    init(text: String) throws {
        for line in Self.entryLines(text) {
            let parts = line.components(separatedBy: " | ")
            let ids = parts[0].split(separator: " ").map(String.init)
            guard ids.count == 3 else { throw BadLine(line: line) }
            var names: [String: String] = [:]
            for part in parts.dropFirst() {
                guard let colon = part.range(of: ": "), !part[colon.upperBound...].isEmpty else { throw BadLine(line: line) }
                let label = String(part[..<colon.lowerBound])
                guard Self.labels.contains(label), names[label] == nil else { throw BadLine(line: line) }
                names[label] = String(part[colon.upperBound...])
            }
            let setup = Setup(player: ids[0], firmware: ids[1], drive: ids[2])
            guard setups.updateValue(names, forKey: setup) == nil else { throw BadLine(line: line) }
        }
    }

    private static func entryLines(_ text: String) -> [String] {
        text.components(separatedBy: "\n").filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    /// The file's text with these entries, keeping the comments at its top.
    func text(keepingCommentsOf old: String) -> String {
        let comments = old.components(separatedBy: "\n").prefix { $0.isEmpty || $0.hasPrefix("#") }
        let entries = setups.sorted { $0.key < $1.key }.map { setup, names in
            (["\(setup.player) \(setup.firmware) \(setup.drive)"]
                + Self.labels.compactMap { label in names[label].map { "\(label): \($0)" } }).joined(separator: " | ")
        }
        return (comments + entries).joined(separator: "\n") + "\n"
    }

    // MARK: Comparing

    /// What's in `now` and not recorded here: harmless.
    func additions(in now: CardNames) -> [String] {
        now.setups.sorted { $0.key < $1.key }.flatMap { setup, names -> [String] in
            let title = "\(setup.player), firmware \(setup.firmware), drive \(setup.drive)"
            guard let recorded = setups[setup] else { return [title] }
            return Self.labels.filter { recorded[$0] == nil && names[$0] != nil }.map { "\(title): \($0)" }
        }
    }

    /// These entries plus `additions(in:)`. A recorded name is never
    /// replaced or dropped.
    func adding(from now: CardNames) -> CardNames {
        var result = self
        for (setup, names) in now.setups {
            result.setups[setup, default: [:]].merge(names) { recorded, _ in recorded }
        }
        return result
    }

    /// The recorded names that `now` changed or doesn't have anymore, a line
    /// each: these strand cards in use.
    func changes(in now: CardNames) -> [String] {
        let players = Set(now.setups.keys.map(\.player))
        let firmwares = Set(now.setups.keys.map { [$0.player, $0.firmware] })
        var lines: [String] = []
        for (setup, recorded) in setups.sorted(by: { $0.key < $1.key }) {
            guard let names = now.setups[setup] else {
                let gone = !players.contains(setup.player) ? "\(setup.player): the player is gone"
                    : !firmwares.contains([setup.player, setup.firmware]) ? "\(setup.player): firmware \(setup.firmware) is gone"
                    : "\(setup.player), firmware \(setup.firmware): drive \(setup.drive) is gone"
                if !lines.contains(gone) { lines.append(gone) }
                continue
            }
            for label in Self.labels {
                guard let was = recorded[label], names[label] != was else { continue }
                lines.append("\(setup.player), firmware \(setup.firmware), drive \(setup.drive): \(label) was "
                             + "\"\(was)\", now \(names[label].map { "\"\($0)\"" } ?? "gone")")
            }
        }
        return lines
    }
}

// MARK: - The tests

@Suite("Names on cards in use")
struct CardNamesTests {

    private static let file = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "CardNames.txt")

    @Test("No built-in player's folder names or playlist file type changed")
    func namesAreAsRecorded() throws {
        let text = try String(contentsOf: Self.file, encoding: .utf8)
        let recorded = try CardNames(text: text)
        let now = CardNames(players: BuiltInPlayers.all)

        let changes = recorded.changes(in: now)
        if !changes.isEmpty {
            Issue.record("""
                Names that cards in use depend on changed:
                  \(changes.joined(separator: "\n  "))

                QueueSync finds what it put on a card by path. With another folder name or playlist \
                file type, it can't change or remove the files already there; with another hidden \
                folder, the card looks new. A player or firmware that's gone leaves its cards \
                without support.

                Put the old name, player, firmware or drive back (a player that shouldn't be \
                offered anymore gets "retired", it's never deleted). If the change is meant, first \
                decide what happens to cards in use, then edit Tests/CardNames.txt by hand. See \
                docs/PLAYERS.md section 9, "Renaming folders".
                """)
        }

        let additions = recorded.additions(in: now)
        guard !additions.isEmpty else { return }
        if ProcessInfo.processInfo.environment["QUEUESYNC_ADD_CARD_NAMES"] == "1" {
            try recorded.adding(from: now).text(keepingCommentsOf: text)
                .write(to: Self.file, atomically: true, encoding: .utf8)
            return
        }
        Issue.record("""
            New, and not in Tests/CardNames.txt yet:
              \(additions.joined(separator: "\n  "))

            That's harmless: no card uses them yet. Add them with
                QUEUESYNC_ADD_CARD_NAMES=1 swift test --filter CardNames
            """)
    }

    // MARK: The check itself

    private static let q2 = BuiltInPlayers.shanlingQ2
    private static let clip = BuiltInPlayers.sansaClipPlus
    private static let recorded = CardNames(players: [q2, clip])

    /// The changes and additions found after `edit` of the Q2.
    private static func found(_ edit: (inout PlayerDefinition) -> Void) -> (changes: [String], additions: [String]) {
        var player = q2
        edit(&player)
        let now = CardNames(players: [player, clip])
        return (recorded.changes(in: now), recorded.additions(in: now))
    }

    @Test("Each changed name is found, with the old and the new one")
    func changedNames() {
        #expect(Self.found { _ in } == ([], []))
        #expect(Self.found { $0.storage.stateFolderName = ".other" } == ([
            "shanling.q2, firmware q2pod, drive card: hidden folder was \".queuesync\", now \".other\"",
            "shanling.q2, firmware stock, drive card: hidden folder was \".queuesync\", now \".other\"",
        ], []))
        let edits: [(String, (inout Features) -> Void)] = [
            ("music", { $0.music?.folderName = "Other" }),
            ("audiobooks", { $0.audiobooks?.folderName = "Other" }),
            ("podcasts", { $0.podcasts?.folderName = "Other" }),
            ("photos", { $0.photos?.folderName = "Other" }),
            ("playlists", { $0.playlists?.folderName = "Other" }),
            ("playlist type", { $0.playlists?.format.fileExtension = "Other" }),
        ]
        for (label, edit) in edits {
            let result = Self.found { player in
                edit(&player.baseFeatures)
                for index in player.firmwares.indices { edit(&player.firmwares[index].features) }
            }
            #expect(result.changes.contains { $0.contains("q2pod, drive card: \(label) was ") && $0.hasSuffix("now \"Other\"") })
            #expect(result.changes.allSatisfy { $0.contains(": \(label) was ") } && result.additions.isEmpty)
        }
    }

    @Test("A name, player, firmware or drive that's gone is found")
    func goneNames() {
        let noPhotos = Self.found { player in
            player.baseFeatures.photos = nil
            for index in player.firmwares.indices { player.firmwares[index].features.photos = nil }
        }
        #expect(noPhotos == (["shanling.q2, firmware q2pod, drive card: photos was \"Photos\", now gone"], []))
        #expect(Self.found { $0.firmwares.removeAll { $0.id == .q2Pod } } == (["shanling.q2: firmware q2pod is gone"], []))
        #expect(Self.recorded.changes(in: CardNames(players: [Self.q2])) == ["sandisk.clip-plus: the player is gone"])
        var clip = Self.clip
        clip.storage.drives.removeAll { $0.id == .builtIn }
        #expect(Self.recorded.changes(in: CardNames(players: [Self.q2, clip]))
                == ["sandisk.clip-plus, firmware rockbox: drive internal is gone"])
    }

    @Test("A retired player still counts")
    func retired() {
        #expect(Self.found { $0.retired = true } == ([], []))
    }

    @Test("New entries are only additions, and adding them keeps every recorded name")
    func additions() throws {
        let old = CardNames(players: [Self.q2])
        var player = Self.q2
        player.storage.stateFolderName = ".other"
        let stock = try #require(player.firmwares.firstIndex { $0.id == .q2Stock })
        player.firmwares[stock].features.photos = PhotoFeature(folderName: "Pictures", screenSize: PixelSize(width: 1, height: 1),
                                                               outputSize: PixelSize(width: 1, height: 1))
        let now = CardNames(players: [player, Self.clip])
        #expect(old.additions(in: now) == [
            "sandisk.clip-plus, firmware rockbox, drive card", "sandisk.clip-plus, firmware rockbox, drive internal",
            "shanling.q2, firmware stock, drive card: photos",
        ])
        let added = old.adding(from: now)
        #expect(added.additions(in: now).isEmpty)
        #expect(added.changes(in: now) == old.changes(in: now) && added.changes(in: now).count == 2)
    }

    @Test("The file reads back as written; a line that makes no sense or is there twice is refused")
    func fileFormat() throws {
        let all = CardNames(players: BuiltInPlayers.all)
        let text = all.text(keepingCommentsOf: "# About this file\n\nold line")
        #expect(text.hasPrefix("# About this file\n\n") && !text.contains("old line"))
        #expect(try CardNames(text: text) == all)
        #expect(throws: CardNames.BadLine.self) { try CardNames(text: "a b | music: Music") }
        #expect(throws: CardNames.BadLine.self) { try CardNames(text: "a b c | musik: Music") }
        #expect(throws: CardNames.BadLine.self) { try CardNames(text: "a b c | music: M\na b c | music: N") }
    }
}
