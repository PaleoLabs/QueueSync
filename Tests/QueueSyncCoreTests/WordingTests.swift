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

    @Test("The orange notes read the same for every type (#311, #330)")
    func nothingToSyncNote() {
        for items in ["songs", "books", "episodes", "photos"] {
            #expect(PlayerWording.nothingToSyncNote(.notChosen, items)
                == "Nothing chosen: the next sync removes the \(items) QueueSync put on this card.")
            #expect(PlayerWording.nothingToSyncNote(.cantSync, items)
                == "Nothing chosen can be synced: the next sync removes the \(items) QueueSync put on this card.")
        }
    }

    /// The app's source folder.
    static let sources = NoFirmwareChecksTests.sources

    /// `true` for files allowed to name a player: player definitions, the
    /// Pod data extension, the saved-card migration, and reading Q2 Sync's
    /// settings. Firmware screens name things through `FirmwareWording`.
    static func isExempt(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        return url.path.contains("/Core/Players/") || name.hasPrefix("PodData") || name == "DeviceStore.swift"
            || name == "Q2SyncChoices.swift"
    }

    /// The line without the name of Q2 Sync, the app QueueSync replaces: it
    /// may be named anywhere, since it isn't a player. The Q2 itself, and Q2
    /// Sync's `.q2sync` folder, still count.
    static func withoutQ2Sync(_ code: String) -> String {
        code.replacing(/[Qq]2 ?Sync/, with: "")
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
                if Self.withoutQ2Sync(Self.code(of: line, inBlock: &inBlock)).contains(pattern) {
                    found.append("\(file.lastPathComponent):\(number + 1): \(line.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
        #expect(found.isEmpty, "Name the player from the profile (PlayerWording):\n\(found.joined(separator: "\n"))")
    }

    @Test("A library QueueSync may not read: what it says after a sync, and beside Allow Access…")
    func noAccessWording() {
        #expect(ContentKind.audiobooks.noAccessNote
                == "QueueSync can't read Apple Books, so audiobooks aren't synced. Allow access on the Audiobooks tab.")
        #expect(ContentKind.podcasts.noAccessNote
                == "QueueSync can't read the Podcasts app, so podcasts aren't synced. Allow access on the Podcasts tab.")
        #expect(ContentKind.photos.noAccessNote
                == "QueueSync can't read your Photos library, so photos aren't synced. Allow access on the Photos tab.")
        #expect(ContentKind.photos.noAccessLine == "Photos aren't synced: QueueSync can't read your Photos library.")
    }

    @Test("Naming the app Q2 Sync is fine; naming the Q2 is still caught")
    func q2SyncIsNotAPlayerName() throws {
        let pattern = try Regex("Q2|q2|Shanling")
        for fine in [#"Text("You can delete Q2 Sync.")"#, "q2SyncChoices = Q2SyncChoices.exist()"] {
            #expect(!Self.withoutQ2Sync(fine).contains(pattern), "\(fine)")
        }
        for caught in [#"Text("Eject your Q2")"#, #"Text("Your Q2 now syncs, so delete Q2 Sync.")"#, #"".q2sync""#,
                       "isQ2 = true"] {
            #expect(Self.withoutQ2Sync(caught).contains(pattern), "\(caught)")
        }
    }

    // MARK: - The drive synced to (docs/PLAYERS.md §7.1 "Wording")

    /// Files whose text about the drive synced to goes through
    /// `PlayerWording.drive` / `driveTitle`, so a Built-in drive is never
    /// called "the card".
    static let driveWordingFiles = ["Views/SyncSheet.swift", "Views/CapacityBarView.swift",
                                    "Core/SyncEngine/CardOnlyFiles.swift", "Views/CardToolsSheets.swift",
                                    "App/SyncCoordinator.swift", "App/AppCommands.swift",
                                    "Core/SyncEngine/CardVerifier.swift", "Core/SyncEngine/VerifyWording.swift",
                                    "Core/SyncEngine/CardRepair.swift", "App/CardVerifyModel.swift", "Core/SyncEngine/SyncPlanner.swift",
                                    "Core/SyncEngine/PathGuard.swift", "Core/SyncEngine/SyncManifest.swift",
                                    "Core/SyncEngine/SyncSafety.swift", "Core/SyncEngine/SpaceWhileCopying.swift",
                                    "Core/SyncEngine/AutoSyncPolicy.swift"]

    /// Strings in those files allowed to say "card": the result line for a
    /// card, and the card reader tip shown only for a card.
    static let cardAllowed: Set<String> = ["card-only file", "; a card reader is faster."]

    @Test("Text about the drive synced to never says \"card\" outright")
    func driveWording() throws {
        let literal = try Regex(#""((?:[^"\\]|\\.)*)""#)
        let word = try Regex(#"\b[Cc]ard\b"#)
        var found: [String] = []
        for path in Self.driveWordingFiles {
            let file = Self.sources.appending(path: path)
            var inBlock = false
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
            for (number, line) in lines.enumerated() {
                for match in Self.code(of: line, inBlock: &inBlock).matches(of: literal) {
                    let text = String(match.output[1].substring ?? "")
                    if text.contains(word) && !Self.cardAllowed.contains(text) {
                        found.append("\(path):\(number + 1): \(text)")
                    }
                }
            }
        }
        #expect(found.isEmpty, "Say the drive with PlayerWording.drive(_:):\n\(found.joined(separator: "\n"))")
    }

    @Test("A Built-in drive is \"the built-in memory\"; a card, and a one-drive player, \"the card\"")
    func driveWords() throws {
        let player = DriveTests.twoDrives
        let firmware = player.firmwares[0]
        let builtIn = try #require(DeviceProfile(player: player, firmware: firmware, drive: "internal"))
        let card = try #require(DeviceProfile(player: player, firmware: firmware, drive: "card"))
        #expect(PlayerWording.drive(builtIn) == "built-in memory")
        #expect(PlayerWording.driveTitle(builtIn) == "Built-in Memory")
        #expect(builtIn.playerHasManyDrives)
        #expect(PlayerWording.drive(card) == "card")
        #expect(PlayerWording.drive(DeviceProfile.stock) == "card")
        #expect(!DeviceProfile.stock.playerHasManyDrives)
        #expect(PlayerWording.drive(nil) == "card")
        #expect(CardOnlyAction.leave.allTitle(on: PlayerWording.driveTitle(builtIn)) == "Leave All on Built-in Memory")
        #expect(CardOnlyGroup.unmanaged.summary(count: 2, on: PlayerWording.drive(builtIn))
                == "2 songs on the built-in memory weren't put there by QueueSync.")
        #expect(PlayerWording.isCard(card) && PlayerWording.isCard(nil) && !PlayerWording.isCard(builtIn))
    }

    @Test("Setup names the user's own drive: a card, built-in memory, or the player itself (#223)")
    func yourDriveWords() throws {
        let y2 = BuiltInPlayers.innioasisY2
        #expect(PlayerWording.yourDrive(y2.profile(firmware: .y2Stock, drive: "internal")) == "your Y2's built-in memory")
        #expect(PlayerWording.yourDrive(y2.profile(firmware: .y2Stock, drive: .card)) == "your Y2's card")
        #expect(PlayerWording.yourDrive(.stock) == "your Q2's card")
        let iPod = BuiltInPlayers.iPodVideo
        #expect(PlayerWording.yourDrive(DeviceProfile(player: iPod, firmware: iPod.firmwares[0])) == "your iPod")
        #expect(PlayerWording.yourDrive(nil) == "your player's card")
        #expect(FirmwareImageError.wrongModel(found: "X", expected: "HiBy R1").errorDescription
                == "This firmware is for “X”, not the HiBy R1.")
    }

    @Test("The iPod's disk is \"the iPod\", and isn't worded as in a card reader")
    func iPodDiskWords() throws {
        let iPod = BuiltInPlayers.iPodVideo
        let profile = try #require(DeviceProfile(player: iPod, firmware: iPod.firmwares[0]))
        #expect(profile.driveRole == .disk)
        #expect(PlayerWording.drive(profile) == "iPod")
        #expect(PlayerWording.driveTitle(profile) == "iPod")
        #expect(!PlayerWording.isCard(profile))
        // Apple's disk mode comes in as `.otherDrive`; its words are a plain connection's.
        let diskMode = CardConnection.otherDrive.worded(for: profile)
        #expect(diskMode.label == "Connected")
        #expect(diskMode.ejectStep(playerName: "iPod") == "Eject, then unplug the iPod from your Mac.")
        #expect(profile.postSyncSteps(connection: .otherDrive, includePlaylists: false, includeCovers: false)[0]
                == "Eject, then unplug the iPod from your Mac.")
        // A card in a card reader keeps its words.
        #expect(CardConnection.otherDrive.worded(for: .stock) == .otherDrive)
        #expect(CardConnection.otherDrive.worded(for: nil) == .otherDrive)
    }

    @Test("The sync engine's messages say \"the iPod\" on an iPod")
    func syncEngineWords() throws {
        let iPod = BuiltInPlayers.iPodVideo
        let drive = PlayerWording.drive(try #require(DeviceProfile(player: iPod, firmware: iPod.firmwares[0])))
        var verified = VerifyResult()
        verified.changedOnCard = ["Music/a.mp3"]
        #expect(verified.changedLine(on: drive) == "1 file was changed on the iPod, so it was left alone.")
        #expect(SyncPlan().summary(applyRemovals: false, on: drive) == "Everything you chose is already on the iPod.")
        let full = SyncSafety.assess(plan: SyncPlan(), health: .healthy, isFirstSync: false,
                                     availableBytes: 0, reservedFreeBytes: 1_000_000, includeRemovals: false, on: drive)
        #expect(full.blockers.first?.hasPrefix("Your selection doesn't fit on the iPod.") == true)
        var first = SafetyAssessment()
        first.isFirstSync = true
        var plan = SyncPlan()
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: first, on: drive)
                == .needsReview(["This is the iPod's first sync, so it waits for you to review it."]))
        #expect(PathGuard.Violation.cardRootItself(drive: drive).errorDescription
                == "Refused to change the iPod's top folder itself.")
        #expect(ManifestError.newerVersion("x", drive: drive).errorDescription?
                    .contains("record of this iPod (x)") == true)
    }

    @Test("A drive's word: its own, as it is for titles unless it gives one, else its role's")
    func driveWordDefaults() {
        var drive = DriveDefinition(id: "disk", role: .disk, name: "Disk")
        #expect(drive.effectiveWord == "disk" && drive.effectiveTitleWord == "Disk")
        drive.word = "iPod"
        #expect(drive.effectiveWord == "iPod" && drive.effectiveTitleWord == "iPod")
        drive.word = "jukebox"
        drive.titleWord = "Jukebox"
        #expect(drive.effectiveWord == "jukebox" && drive.effectiveTitleWord == "Jukebox")
        #expect(DriveDefinition.defaultCard.effectiveWord == "card")
        #expect(DriveDefinition(id: "internal", role: .builtIn, name: "Built-in").effectiveTitleWord == "Built-in Memory")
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

    /// The kinds whose tab links to a firmware's page, with its name.
    private func linked(_ player: PlayerID, _ firmware: FirmwareID, appInstallsFirmware: Bool = true) throws -> [ContentKind: [String]] {
        let profile = try #require(PlayerCatalog.builtIn.profile(player: player, firmware: firmware))
        return Dictionary(uniqueKeysWithValues: ContentKind.allCases.filter { !$0.isSupported(by: profile) }.map {
            ($0, profile.firmwaresToGet(for: $0, appInstallsFirmware: appInstallsFirmware).map(\.name))
        }).filter { !$0.value.isEmpty }
    }

    @Test("A tab links to a firmware's page only where QueueSync can't install it (#394)")
    func firmwareLinks() throws {
        #expect(try linked(.hibyR3ProII, .hibyStock) == [.audiobooks: ["Sonix"], .podcasts: ["Sonix"]])
        #expect(try linked(.hifiWalkerH2, .h2Stock)
                == [.audiobooks: ["Rockbox"], .podcasts: ["Rockbox"], .photos: ["Rockbox"]])
        // QueueSync installs these; the Q2's has a page all the same.
        #expect(try linked(.shanlingQ2, .q2Stock).isEmpty)
        #expect(try linked(.hibyR1, .hibyStock).isEmpty)
    }

    @Test("A build that can't install firmware links every firmware with a page")
    func firmwareLinksWithoutInstalls() throws {
        #expect(try linked(.shanlingQ2, .q2Stock, appInstallsFirmware: false)
                == [.audiobooks: ["Q2 Pod"], .podcasts: ["Q2 Pod"], .photos: ["Q2 Pod"]])
        #expect(try linked(.hibyR3ProII, .hibyStock, appInstallsFirmware: false)
                == [.audiobooks: ["Sonix"], .podcasts: ["Sonix"]])
        #expect(try linked(.hifiWalkerH2, .h2Stock, appInstallsFirmware: false)
                == [.audiobooks: ["Rockbox"], .podcasts: ["Rockbox"], .photos: ["Rockbox"]])
        // The R1's Sonix has no page.
        #expect(try linked(.hibyR1, .hibyStock, appInstallsFirmware: false).isEmpty)
    }

    @Test("The link's title, page and the line under it")
    func firmwareLinkWords() throws {
        let r3 = try #require(PlayerCatalog.builtIn.profile(player: .hibyR3ProII, firmware: .hibyStock))
        let sonix = try #require(r3.firmwaresToGet(for: .podcasts).first)
        #expect(sonix.linkTitle == "How to Get Sonix")
        #expect(sonix.url.absoluteString == "https://github.com/Tartarus6/sonix-player#install")
        #expect(sonix.nextStep == "After you install it, choose Sonix under Firmware on the General tab.")

        let h2 = try #require(PlayerCatalog.builtIn.profile(player: .hifiWalkerH2, firmware: .h2Stock))
        let rockbox = try #require(h2.firmwaresToGet(for: .photos).first)
        #expect(rockbox.linkTitle == "How to Get Rockbox")
        #expect(rockbox.url.absoluteString == "https://www.rockbox.org/wiki/AIGOErosQK")
        #expect(rockbox.nextStep == "After you install it, choose Rockbox under Firmware on the General tab.")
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
