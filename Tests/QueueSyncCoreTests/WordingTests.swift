//
//  WordingTests.swift
//  QueueSyncCoreTests
//
//  The app's text names the player from the profile, never the Q2 by
//  name (docs/PLAYERS.md §11): a guard over the sources, and checks that
//  players other than the Q2 never see "Q2" in the words built for them.
//

import Foundation
import Testing
@testable import QueueSyncCore

struct WordingTests {

    /// The app's source folder.
    static let sources = NoFirmwareChecksTests.sources

    /// `true` for files allowed to name a player: player definitions,
    /// firmware (install and update) code, the Pod data extension, and the
    /// saved-card migration.
    static func isExempt(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        return url.path.contains("/Core/Players/") || name.hasPrefix("Firmware") || name.hasPrefix("PodData")
            || name == "DeviceStore.swift"
    }

    /// A line of Swift with its `//` comment removed, keeping `//` inside
    /// a string ("https://…"). `inBlock` carries a `/* … */` comment from
    /// line to line.
    static func code(of line: String, inBlock: inout Bool) -> String {
        var code = ""
        var inString = false
        var characters = Array(line)[...]
        while let character = characters.first {
            if inBlock {
                if characters.starts(with: ["*", "/"]) { inBlock = false; characters = characters.dropFirst(2) }
                else { characters = characters.dropFirst() }
                continue
            }
            if inString {
                if character == "\\" { code.append(String(characters.prefix(2))); characters = characters.dropFirst(2); continue }
                if character == "\"" { inString = false }
            } else {
                if characters.starts(with: ["/", "/"]) { break }
                if characters.starts(with: ["/", "*"]) { inBlock = true; characters = characters.dropFirst(2); continue }
                if character == "\"" { inString = true }
            }
            code.append(character)
            characters = characters.dropFirst()
        }
        return code
    }

    @Test("Comments are left out, strings are kept")
    func stripsComments() {
        var inBlock = false
        #expect(Self.code(of: #"let a = 1 // the Q2"#, inBlock: &inBlock) == "let a = 1 ")
        #expect(Self.code(of: #"let u = "https://x" // Q2"#, inBlock: &inBlock) == #"let u = "https://x" "#)
        #expect(Self.code(of: #"let s = "a \"Q2\" b""#, inBlock: &inBlock) == #"let s = "a \"Q2\" b""#)
        #expect(Self.code(of: "let b = 2 /* Q2", inBlock: &inBlock) == "let b = 2 ")
        #expect(inBlock)
        #expect(Self.code(of: "still Q2 */ let c = 3", inBlock: &inBlock) == " let c = 3")
        #expect(!inBlock)
    }

    @Test("No player's name in the app's code outside definitions and extensions")
    func noPlayerNames() throws {
        let pattern = try Regex("Q2|q2|Shanling")
        let files = try #require(FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" && !Self.isExempt($0) }
        #expect(files.count > 50, "Didn't find the app's sources at \(Self.sources.path)")
        var found: [String] = []
        for file in files {
            var inBlock = false
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
            for (number, line) in lines.enumerated() {
                if Self.code(of: line, inBlock: &inBlock).contains(pattern) {
                    found.append("\(file.lastPathComponent):\(number + 1): \(line.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
        #expect(found.isEmpty, "Name the player from the profile (PlayerWording):\n\(found.joined(separator: "\n"))")
    }

    @Test("Permission prompts in the project file name no player")
    func noPlayerNamesInPermissionPrompts() throws {
        let project = Self.sources.deletingLastPathComponent()
            .appending(path: "QueueSync.xcodeproj/project.xcproj")
        let lines = try String(contentsOf: project, encoding: .utf8).components(separatedBy: .newlines)
            .filter { $0.contains("UsageDescription") }
        #expect(lines.count >= 2, "Didn't find the permission prompts in \(project.path)")
        let pattern = try Regex("Q2|q2|Shanling")
        let found = lines.filter { $0.contains(pattern) }.map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(found.isEmpty, "macOS shows these for every player; say \"your music player\":\n\(found.joined(separator: "\n"))")
    }

    // MARK: - Words built for other players

    /// A player with two firmwares: "Basic" holds music only, "Plus" adds
    /// audiobooks, podcasts and photos. No reasons or links given.
    static let twoFirmwares: PlayerDefinition = {
        var player = SamplePlayers.musicOnly
        let full = SamplePlayers.full.baseFeatures
        player.firmwares = [
            FirmwareDefinition(id: "basic", name: "Basic", reservedItems: SamplePlayers.reserved),
            FirmwareDefinition(id: "plus", name: "Plus",
                               features: Features(audiobooks: full.audiobooks, podcasts: full.podcasts, photos: full.photos),
                               reservedItems: SamplePlayers.reserved),
        ]
        return player
    }()

    /// Every profile of the sample players.
    static var sampleProfiles: [DeviceProfile] {
        [SamplePlayers.musicOnly, SamplePlayers.full, twoFirmwares].flatMap { player in
            player.firmwares.compactMap { DeviceProfile(player: player, firmware: $0) }
        }
    }

    /// The sentences the app builds from a profile.
    static func sentences(for profile: DeviceProfile) -> [String] {
        var text = [PlayerWording.name(profile), PlayerWording.onPlayerTitle(profile), PlayerWording.titleName(profile),
                    profile.libraryScanStep, profile.playlistImportStep, profile.coversNote,
                    profile.versionLocationHint, profile.displayName(firmwareCount: 2)]
        for connection in [CardConnection.player(profile.playerID), .lookalikePlayers([profile.playerID]), .otherDrive, .unknown] {
            text += profile.postSyncSteps(connection: connection, includePlaylists: true, includeCovers: true)
            text.append(connection.ejectedMessage(playerName: profile.playerShortName))
            text.append(connection.syncingWarning(playerName: profile.playerShortName))
        }
        for kind in ContentKind.allCases where !kind.isSupported(by: profile) {
            text += [profile.needsFirmwareTitle(for: kind), profile.needsFirmwareExplanation(for: kind)]
        }
        return text
    }

    @Test("Other players' wording never says Q2 or Shanling")
    func samplePlayersWording() throws {
        let profiles = Self.sampleProfiles
        #expect(profiles.count == 4)
        for profile in profiles {
            for sentence in Self.sentences(for: profile) {
                #expect(!sentence.contains("Q2") && !sentence.contains("Shanling"), "\(profile.playerName): \(sentence)")
            }
        }
        let plain = try #require(DeviceProfile(player: SamplePlayers.musicOnly, firmware: SamplePlayers.musicOnly.firmwares[0]))
        #expect(PlayerWording.onPlayerTitle(plain) == "On Plain")
        #expect(PlayerWording.name(plain) == "Plain")
    }

    @Test("No player known: \"your player\", \"On Player\"")
    func noPlayer() {
        #expect(PlayerWording.name(nil) == "player")
        #expect(PlayerWording.onPlayerTitle(nil) == "On Player")
        #expect(PlayerWording.titleName(nil) == "Player")
    }

    @Test("A kind only another firmware holds names that firmware")
    func needsFirmware() throws {
        let player = Self.twoFirmwares
        let basic = try #require(DeviceProfile(player: player, firmware: player.firmwares[0]))
        #expect(basic.needsFirmwareTitle(for: .audiobooks) == "Audiobook Sync Needs Plus")
        #expect(basic.needsFirmwareExplanation(for: .photos)
                == "Basic doesn't hold photos, so QueueSync only syncs photos to a Plain running Plus.")
        #expect(basic.firmwareHowToGetURLs.isEmpty)

        // The Q2's own words come from its definition.
        #expect(DeviceProfile.stock.needsFirmwareTitle(for: .podcasts) == "Podcast Sync Needs Q2 Pod")
        #expect(DeviceProfile.stock.needsFirmwareExplanation(for: .photos).hasPrefix("Shanling's firmware has no photo viewer"))
        #expect(DeviceProfile.stock.firmwareHowToGetURLs["Q2 Pod"] != nil)
    }

    @Test("The checker refuses a reason for a kind the firmware holds, and a link that isn't https")
    func checkerReasonsAndLinks() {
        var player = Self.twoFirmwares
        player.firmwares[0].instructions.missingKindReasons = ["audiobooks": "Plus has the book shelf.", "music": "x",
                                                               "video": "Not yet."]
        player.firmwares[1].howToGetURL = URL(string: "http://example.com")
        let problems = PlayerDefinitionChecker.problems(in: player)
        #expect(!problems.contains(.badMissingKindReason("audiobooks", "basic")))
        #expect(problems.contains(.badMissingKindReason("music", "basic")))
        #expect(problems.contains(.badMissingKindReason("video", "basic")))
        #expect(problems.contains(.badHowToGetURL("plus")))
    }
}
