//
//  PathGuardTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tries hard to trick the PathGuard: path traversal, symlinks, reserved
//  items, the wrong card, internal disks, protected folders. Every attempt
//  must be refused.
//
//  SAFETY
//  The "card" is a temporary folder; the guard is told (via an injected
//  volume reader) that it's a removable exFAT card. The "protected" Music
//  folder in these tests is also a temp folder (`fakeHomeMusic`), so the
//  real ~/Music is never touched, not even to look at it.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// A stand-in for ~/Music used by every guard in the tests.
let fakeHomeMusic = FileManager.default.temporaryDirectory.appending(path: "QueueSyncTests-FakeHomeMusic")

/// A temp folder pretending to be a player's card, plus a guard and file
/// system for it. The card follows `profile` (Q2 Pod unless a test says).
struct TestCard {
    let root: URL
    let profile: DeviceProfile
    let pathGuard: PathGuard
    var fileSystem: CardFileSystem { CardFileSystem(pathGuard: pathGuard) }

    static let uuid = "TEST-CARD-UUID"

    /// Creates the card with the profile's music folder. `volume` lets a
    /// test simulate other kinds of disk; by default it's a card in a file
    /// system the profile's player reads (exFAT, or FAT32 for a player
    /// that only reads FAT).
    init(profile: DeviceProfile = .q2Pod, volume: VolumeInfo? = nil, protected: [URL] = []) throws {
        let volume = volume ?? makeVolume(uuid: Self.uuid, readableBy: profile)
        root = try makeTempFolder()
        self.profile = profile
        try FileManager.default.createDirectory(at: root.appending(path: profile.musicFolderName),
                                                withIntermediateDirectories: true)
        pathGuard = try PathGuard(cardRoot: root, expectedVolumeUUID: Self.uuid, profile: profile,
                                  extraProtectedFolders: protected, homeMusicFolder: fakeHomeMusic,
                                  volumeInfo: { _ in volume })
    }

    /// `true` if the guard approves `path` for `operation`.
    func allows(_ path: CardPath, _ operation: PathGuard.Operation = .write) -> Bool {
        (try? pathGuard.check(path, for: operation)) != nil
    }

    func cleanUp() { try? FileManager.default.removeItem(at: root) }
}

@Suite("Path guard")
struct PathGuardTests {

    @Test("Normal paths in the app's folders are approved", arguments: SyncProfiles.all)
    func approved(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let url = try card.pathGuard.check(profile.music("Adele/25/01 Hello.m4a"), for: .write)
        #expect(url.path.hasSuffix("/" + profile.music("Adele/25/01 Hello.m4a")))
        _ = try card.pathGuard.check("\(profile.appStateFolderName)/manifest.json", for: .write)
        if profile.playlists != nil { _ = try card.pathGuard.check(profile.playlistFile("Mix"), for: .write) }
        _ = try card.pathGuard.check(profile.music("A/old.mp3"), for: .delete)
    }

    @Test("Path traversal is refused", arguments: [
        "../outside.mp3", "Music/../../outside.mp3", "Music/./x.mp3", "/etc/passwd",
        "Music//x.mp3", "", "Music\\..\\x.mp3", "Music/A/..",
    ])
    func traversal(path: String) throws {
        let card = try TestCard(); defer { card.cleanUp() }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(path, for: .write) }
    }

    @Test("Absolute URLs outside the card are refused, including look-alike names")
    func outside() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let sibling = URL(filePath: card.root.path + "2/Music/x.mp3") // "/tmp/card2" vs "/tmp/card"
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(url: sibling, for: .write) }
        #expect(throws: PathGuard.Violation.self) {
            try card.pathGuard.check(url: URL(filePath: NSTemporaryDirectory()).appending(path: "x"), for: .write)
        }
    }

    @Test("A symlinked folder on the card pointing outside is refused", arguments: SyncProfiles.all)
    func symlinkFolder(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let outside = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: outside) }
        try FileManager.default.createSymbolicLink(at: card.root.appending(path: profile.music("Evil")),
                                                   withDestinationURL: outside)
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(profile.music("Evil/x.mp3"), for: .write) }
    }

    @Test("A symlinked file on the card pointing outside can't be deleted or overwritten", arguments: SyncProfiles.all)
    func symlinkFile(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let outside = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: outside) }
        let target = outside.appending(path: "precious.mp3")
        try Data("keep me".utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: card.root.appending(path: profile.music("link.mp3")),
                                                   withDestinationURL: target)
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(profile.music("link.mp3"), for: .delete) }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(profile.music("link.mp3"), for: .write) }
        #expect(try String(contentsOf: target, encoding: .utf8) == "keep me")
    }

    @Test("Each firmware's reserved items and hidden items are refused, even for user-confirmed deletes",
          arguments: SyncProfiles.all)
    func reservedEveryPlayer(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let paths = profile.reservedItems.reservedRootNames.sorted().map { "\($0)/x.mp3" }
            + [".rockbox/config.cfg", profile.music("._01 Hello.m4a"), profile.music(".DS_Store")]
        for path in paths {
            #expect(throws: PathGuard.Violation.self, "\(path)") { try card.pathGuard.check(path, for: .write) }
            #expect(throws: PathGuard.Violation.self, "\(path)") { try card.pathGuard.check(path, for: .deleteConfirmedByUser) }
        }
    }

    @Test("The Q2's reserved items are refused, even for user-confirmed deletes", arguments: [
        "update.tar", "update.bin", "Q2Pod/boot/boot-logo.jpg", "Podcasts/ep.mp3",
        "Music/Live/database.ignore", "EQ/x.txt",
    ])
    func reserved(path: String) throws {
        let card = try TestCard(); defer { card.cleanUp() }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(path, for: .write) }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(path, for: .deleteConfirmedByUser) }
    }

    @Test("Normal sync operations stay inside the app's folders", arguments: SyncProfiles.all)
    func managedAreas(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check("Old Rips/song.mp3", for: .write) }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check("Old Rips/song.mp3", for: .delete) }
        // …but a card-only file the user chose to delete is allowed.
        _ = try card.pathGuard.check("Old Rips/song.mp3", for: .deleteConfirmedByUser)
    }

    @Test("The card root and whole managed folders can't be deleted", arguments: SyncProfiles.all)
    func rootAndManagedFolders(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(url: card.root, for: .delete) }
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.check(profile.musicFolderName, for: .delete) }
        #expect(throws: PathGuard.Violation.self) {
            try card.pathGuard.check(url: card.root, for: .deleteConfirmedByUser)
        }
    }

    @Test("A different card with the same mount point is refused")
    func wrongUUID() throws {
        #expect(throws: PathGuard.Violation.self) {
            _ = try TestCard(volume: makeVolume(uuid: "SOMEONE-ELSES-CARD"))
        }
    }

    @Test("Internal, non-removable, startup and non-FAT disks are refused", arguments: [
        makeVolume(removable: false, ejectable: false, internalDisk: true, uuid: TestCard.uuid),
        makeVolume(removable: false, ejectable: false, uuid: TestCard.uuid),
        makeVolume(root: true, uuid: TestCard.uuid),
        makeVolume(uuid: TestCard.uuid, format: "APFS"),
    ])
    func badVolumes(volume: VolumeInfo) throws {
        #expect(throws: PathGuard.Violation.self) { _ = try TestCard(volume: volume) }
    }

    @Test("A read-only card is refused with the reason, not as the wrong card (#110)")
    func readOnlyCard() throws {
        #expect(throws: PathGuard.Violation.readOnlyVolume(DeviceProfile.readOnlyProblem)) {
            _ = try TestCard(volume: makeVolume(uuid: TestCard.uuid, readOnly: true))
        }
        #expect(PathGuard.Violation.readOnlyVolume(DeviceProfile.readOnlyProblem).errorDescription
                == DeviceProfile.readOnlyProblem)
    }

    @Test("The volume is re-checked on every call (card swapped mid-sync)")
    func recheck() throws {
        let root = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: root) }
        // A thread-safe flag the fake volume reader consults.
        final class Flag: @unchecked Sendable { var swapped = false }
        let flag = Flag()
        let pathGuard = try PathGuard(cardRoot: root, expectedVolumeUUID: TestCard.uuid, profile: .q2Pod,
                                      homeMusicFolder: fakeHomeMusic,
                                      volumeInfo: { _ in makeVolume(uuid: flag.swapped ? "OTHER" : TestCard.uuid) })
        _ = try pathGuard.check("Music/x.mp3", for: .write)
        flag.swapped = true
        #expect(throws: PathGuard.Violation.disconnected(drive: "card")) { try pathGuard.check("Music/x.mp3", for: .write) }
    }

    @Test("A pulled card is \"disconnected\", not \"a different drive\"")
    func pulledCard() throws {
        let root = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: root) }
        // Its path is gone: there's nothing to read.
        #expect(throws: PathGuard.Violation.disconnected(drive: "card")) {
            _ = try PathGuard(cardRoot: root, expectedVolumeUUID: TestCard.uuid, profile: .q2Pod,
                              homeMusicFolder: fakeHomeMusic, volumeInfo: { _ in nil })
        }
        // Or it answers for another disk. Only the confirmed card counts.
        let gone = PathGuard.isCard(TestCard.uuid, at: root) { _ in nil }
        let otherDisk = PathGuard.isCard(TestCard.uuid, at: root) { _ in makeVolume(uuid: "MACINTOSH-HD") }
        let there = PathGuard.isCard(TestCard.uuid, at: root) { _ in makeVolume(uuid: TestCard.uuid) }
        #expect(!gone && !otherDisk && there)
        #expect(PathGuard.Violation.disconnected(drive: "card").errorDescription == "The card was disconnected.")
        #expect(PathGuard.Violation.disconnected(drive: "iPod").errorDescription == "The iPod was disconnected.")
    }

    @Test("Protected Mac folders are refused even if they're on the card", arguments: SyncProfiles.all)
    func protectedFolders(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        // Pretend the Apple Music media folder lives at <card>/Music/Media.
        let media = card.root.appending(path: profile.music("Media"))
        try FileManager.default.createDirectory(at: media, withIntermediateDirectories: true)
        let guarded = try PathGuard(cardRoot: card.root, expectedVolumeUUID: TestCard.uuid, profile: profile,
                                    extraProtectedFolders: [media], homeMusicFolder: fakeHomeMusic,
                                    volumeInfo: { _ in makeVolume(uuid: TestCard.uuid, readableBy: profile) })
        #expect(throws: PathGuard.Violation.self) { try guarded.check(profile.music("Media/song.mp3"), for: .write) }
        #expect(throws: PathGuard.Violation.self) { try guarded.check(profile.music("Media"), for: .delete) }
        _ = try guarded.check(profile.music("Other/song.mp3"), for: .write)
    }

    @Test("A card root inside a protected folder is refused outright")
    func cardInsideProtected() throws {
        let folder = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: PathGuard.Violation.self) {
            _ = try PathGuard(cardRoot: folder, expectedVolumeUUID: TestCard.uuid, profile: .q2Pod,
                              extraProtectedFolders: [folder.deletingLastPathComponent()],
                              homeMusicFolder: fakeHomeMusic,
                              volumeInfo: { _ in makeVolume(uuid: TestCard.uuid) })
        }
    }

    @Test("The home Music folder is protected, and defaults to the real ~/Music")
    func homeMusicProtected() throws {
        // Uses a fake home Music folder that contains the card: refused.
        let fakeMusic = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: fakeMusic) }
        let inside = fakeMusic.appending(path: "Media")
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        #expect(throws: PathGuard.Violation.self) {
            _ = try PathGuard(cardRoot: inside, expectedVolumeUUID: TestCard.uuid, profile: .q2Pod,
                              homeMusicFolder: fakeMusic, volumeInfo: { _ in makeVolume(uuid: TestCard.uuid) })
        }
        // The default is the real ~/Music. Only the path string is checked;
        // nothing on disk is touched.
        #expect(PathGuard.defaultHomeMusicFolder.path == PathGuard.realHomeDirectory.path + "/Music")
        #expect(!PathGuard.defaultHomeMusicFolder.path.contains("/Containers/"))
    }
}

@Suite("AppleDouble companions")
struct AppleDoubleTests {

    /// Writes a small file at a card path, creating folders.
    func write(_ card: TestCard, _ path: String, bytes: Int = 4_096) throws {
        let url = card.root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(count: bytes).write(to: url)
    }

    func exists(_ card: TestCard, _ path: String) -> Bool {
        FileManager.default.fileExists(atPath: card.root.appending(path: path).path)
    }

    @Test("The ._ companion of a managed song is removed; the song stays", arguments: SyncProfiles.all)
    func removesCompanion(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.music("A/B/01 Song.m4a"))
        try write(card, profile.music("A/B/._01 Song.m4a"))
        #expect(card.fileSystem.removeAppleDoubleCompanion(of: profile.music("A/B/01 Song.m4a")) == .removed)
        #expect(card.fileSystem.removeAppleDoubleCompanion(of: profile.music("A/B/01 Song.m4a")) == .none)
        #expect(!exists(card, profile.music("A/B/._01 Song.m4a")))
        #expect(exists(card, profile.music("A/B/01 Song.m4a")))
    }

    @Test("Companions outside QueueSync's folders or of reserved items are left alone", arguments: SyncProfiles.all)
    func refusesOthers(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, "Old Rips/x.mp3"); try write(card, "Old Rips/._x.mp3")
        #expect(card.fileSystem.removeAppleDoubleCompanion(of: "Old Rips/x.mp3") != .removed)
        #expect(exists(card, "Old Rips/._x.mp3"))
        // Some players (the Snowsky Echo Mini) reserve no root folder.
        guard let reserved = profile.reservedItems.reservedRootNames.sorted().first else { return }
        try write(card, "\(reserved)/ep.mp3"); try write(card, "\(reserved)/._ep.mp3")
        #expect(card.fileSystem.removeAppleDoubleCompanion(of: "\(reserved)/ep.mp3") != .removed)
        #expect(exists(card, "\(reserved)/._ep.mp3"))
    }

    @Test("Writing the manifest removes the ._ companion macOS made for it right away", arguments: SyncProfiles.all)
    func writeRemovesCompanion(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let path = SyncManifest.path(for: profile)
        let folder = (path as NSString).deletingLastPathComponent
        let companion = "\(folder)/._\((path as NSString).lastPathComponent)"
        try writeAppleDouble(card, companion)
        var manifest = SyncManifest()
        try manifest.save(to: card.fileSystem)
        #expect(exists(card, path), "\(path)")
        #expect(!exists(card, companion), "\(companion)")
    }

    @Test("Covers written as a group keep their ._ companions until the group is done (#287)", arguments: SyncProfiles.all)
    func groupRemovesCompanions(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let covers = ["B", "C"].map { profile.music("A/\($0)/cover.jpg") }
        let companions = ["B", "C"].map { profile.music("A/\($0)/._cover.jpg") }
        let other = profile.music("A/B/._01 Song.mp3")
        for path in companions + [other] { try writeAppleDouble(card, path) }
        var batch = CardFileSystem.CompanionBatch()
        for path in covers {
            try card.fileSystem.writeAtomically(Data("x".utf8), to: path, leavingCompanion: true)
            batch.add(path, on: card.fileSystem)
        }
        #expect(companions.allSatisfy { exists(card, $0) })
        batch.removeCompanions(on: card.fileSystem)
        #expect(!companions.contains { exists(card, $0) })
        #expect(covers.allSatisfy { exists(card, $0) })
        #expect(exists(card, other), "Only the group's own")
    }

    @Test("Oversized or symlinked companions are refused", arguments: SyncProfiles.all)
    func refusesSuspicious(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try write(card, profile.music("A/big.mp3"))
        try write(card, profile.music("A/._big.mp3"), bytes: 2 << 20)
        #expect(throws: PathGuard.Violation.self) { try card.pathGuard.checkAppleDoubleCompanion(of: profile.music("A/big.mp3")) }

        let outside = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: outside) }
        try Data("precious".utf8).write(to: outside.appending(path: "keep"))
        try write(card, profile.music("A/link.mp3"))
        try FileManager.default.createSymbolicLink(at: card.root.appending(path: profile.music("A/._link.mp3")),
                                                   withDestinationURL: outside.appending(path: "keep"))
        #expect(card.fileSystem.removeAppleDoubleCompanion(of: profile.music("A/link.mp3")) != .removed)
        #expect(FileManager.default.fileExists(atPath: outside.appending(path: "keep").path))
    }

    /// Writes a real-looking AppleDouble file (signature + padding).
    func writeAppleDouble(_ card: TestCard, _ path: String) throws {
        let url = card.root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(PathGuard.appleDoubleMagic + [UInt8](repeating: 0, count: 4_092)).write(to: url)
    }

    @Test("The sweep removes ._ files in the music and playlist folders, even for music QueueSync didn't write",
          arguments: SyncProfiles.all)
    func sweepRemovesStrays(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let playlists = profile.playlists.map { _ in profile.playlist("._Road Trip.\(profile.playlists!.format.fileExtension)") }
        try write(card, profile.music("Finder Copy/01 X.mp3"))
        try writeAppleDouble(card, profile.music("Finder Copy/._01 X.mp3"))
        try writeAppleDouble(card, profile.music("Gone/._02 Deleted.mp3"))      // its song is gone
        try writeAppleDouble(card, profile.music("._Finder Copy"))                // a folder's companion
        if let playlists { try writeAppleDouble(card, playlists) }

        let sweep = card.fileSystem.removeStrayAppleDoubleFiles()
        #expect(sweep.removed == (playlists == nil ? 3 : 4))
        #expect(sweep.failures.isEmpty)
        #expect(!exists(card, profile.music("Finder Copy/._01 X.mp3")))
        #expect(!exists(card, profile.music("Gone/._02 Deleted.mp3")))
        if let playlists { #expect(!exists(card, playlists)) }
        #expect(exists(card, profile.music("Finder Copy/01 X.mp3")))
    }

    @Test("The sweep removes ._ files in the audiobook, podcast and photo folders, and QueueSync's folders' own (#261)",
          arguments: SyncProfiles.all)
    func sweepCoversEveryFolder(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let content = Set(profile.contentFolderRules.map(\.folderName))
        var strays = [profile.musicFolderName, profile.appStateFolderName, profile.playlists?.folderName ?? ""]
            .filter { !$0.isEmpty }.map { "._\($0)" }
        var kept: [String] = []
        for folder in content {
            strays += ["._\(folder)", "\(folder)/._One", "\(folder)/One/._a.jpg", "\(folder)/Gone/._b.m4b"]
            kept += ["\(folder)/One/a.jpg", "\(folder)/own.txt"]
        }
        // Playlists in the music folder share its companion.
        strays = Array(Set(strays))
        for path in strays { try writeAppleDouble(card, path) }
        for path in kept { try write(card, path) }

        let sweep = card.fileSystem.removeStrayAppleDoubleFiles()
        #expect(sweep.failures.isEmpty)
        #expect(sweep.removed == strays.count)
        for path in strays { #expect(!exists(card, path), "\(path)") }
        for path in kept { #expect(exists(card, path), "\(path)") }
    }

    @Test("In those folders the sweep leaves hidden folders, deeper levels, big files and ones without the signature",
          arguments: SyncProfiles.all)
    func sweepLeavesOthersInContent(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let folders = Set(profile.contentFolderRules.map(\.folderName))
        var kept = ["._notes.txt", "._Old Rips", "._"]
        for path in kept { try writeAppleDouble(card, path) }
        for folder in folders {
            for path in ["\(folder)/.own/._x.jpg", "\(folder)/One/Two/._x.jpg"] {
                try writeAppleDouble(card, path)
                kept.append(path)
                #expect(throws: PathGuard.Violation.self) { try card.pathGuard.checkStrayAppleDouble(path) }
            }
            try write(card, "\(folder)/One/._not metadata.jpg")
            try write(card, "\(folder)/._big")
            try Data(PathGuard.appleDoubleMagic + [UInt8](repeating: 0, count: 2 << 20))
                .write(to: card.root.appending(path: "\(folder)/._big"))
            kept += ["\(folder)/One/._not metadata.jpg", "\(folder)/._big"]
        }
        let sweep = card.fileSystem.removeStrayAppleDoubleFiles()
        #expect(sweep.removed == 0)
        for path in kept { #expect(exists(card, path), "\(path)") }
    }

    @Test("A content folder the firmware doesn't use is left alone")
    func sweepLeavesUnusedKinds() throws {
        // Stock firmware has no audiobooks, podcasts or photos: Q2 Pod's stay.
        let card = try TestCard(profile: .stock); defer { card.cleanUp() }
        let folder = TestQ2.books.folderName
        try writeAppleDouble(card, "._\(folder)")
        try writeAppleDouble(card, "\(folder)/._One")
        #expect(card.fileSystem.removeStrayAppleDoubleFiles().removed == 0)
        #expect(exists(card, "._\(folder)") && exists(card, "\(folder)/._One"))
    }

    @Test("The sweep leaves ._ files outside its folders, in hidden folders, or without the AppleDouble signature",
          arguments: SyncProfiles.all)
    func sweepLeavesOthers(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try writeAppleDouble(card, "Old Rips/._x.mp3")
        try writeAppleDouble(card, profile.music(".hidden/._y.mp3"))
        try write(card, profile.music("A/._not metadata.mp3"))                    // no signature
        try writeAppleDouble(card, profile.music("A/._big.mp3"))
        try Data(PathGuard.appleDoubleMagic + [UInt8](repeating: 0, count: 2 << 20))
            .write(to: card.root.appending(path: profile.music("A/._big.mp3")))

        let sweep = card.fileSystem.removeStrayAppleDoubleFiles()
        #expect(sweep.removed == 0)
        for path in ["Old Rips/._x.mp3", profile.music(".hidden/._y.mp3"),
                     profile.music("A/._not metadata.mp3"), profile.music("A/._big.mp3")] {
            #expect(exists(card, path))
        }
    }

    @Test("Cleaning the temp folder removes its own ._ file, only if macOS made it (#362)", arguments: SyncProfiles.all)
    func tempFolderCompanion(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let companion = "\(profile.appStateFolderName)/._tmp"
        // With the temp folder there, and without.
        for hasFolder in [true, false] {
            let folder = card.root.appending(path: card.fileSystem.tempFolder)
            if hasFolder {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            } else {
                try FileManager.default.removeItem(at: folder)
            }
            try writeAppleDouble(card, companion)
            card.fileSystem.cleanTempFolder()
            #expect(!exists(card, companion), "\(hasFolder)")
        }
        try write(card, companion) // no signature
        card.fileSystem.cleanTempFolder()
        #expect(exists(card, companion))
    }

    @Test("The sweep never follows a symlinked ._ file off the card", arguments: SyncProfiles.all)
    func sweepRefusesSymlink(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let outside = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: outside) }
        let keep = outside.appending(path: "keep")
        try Data(PathGuard.appleDoubleMagic + [0, 0, 0, 0]).write(to: keep)
        try FileManager.default.createDirectory(at: card.root.appending(path: profile.music("A")), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: card.root.appending(path: profile.music("A/._link.mp3")),
                                                   withDestinationURL: keep)
        _ = card.fileSystem.removeStrayAppleDoubleFiles()
        #expect(FileManager.default.fileExists(atPath: keep.path))
    }

    @Test("Timestamps use 24-hour time with no colons")
    func timestamps() {
        var parts = DateComponents()
        (parts.year, parts.month, parts.day, parts.hour, parts.minute, parts.second) = (2026, 11, 15, 13, 19, 51)
        let date = Calendar.current.date(from: parts)!
        #expect(SyncLog.timestamp(date) == "2026-11-15 at 13.19.51")
    }
}

@Suite("Volume facts after unplugging")
struct VolumeReadTests {
    /// The path guard reads its card root's volume before every write, from
    /// one URL kept for the whole sync. A cached reading made an unplugged
    /// card still look connected, so writes were approved after it was gone
    /// (#100).
    @Test("A drive that's gone reads as gone, even through a URL read before")
    func readIsNotCached() throws {
        let folder = try makeTempFolder()
        #expect(VolumeInfo.read(at: folder) != nil)
        try FileManager.default.removeItem(at: folder)
        #expect(VolumeInfo.read(at: folder) == nil)
    }
}
