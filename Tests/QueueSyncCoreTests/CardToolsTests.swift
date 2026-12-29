//
//  CardToolsTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for backing up and restoring Q2 Pod's data, including the path
//  guard's narrow restore exception. Cards and backup folders are temp
//  folders. (Verify Card: VerifyCardTests.swift.)
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Q2 Pod data backup")
struct PodDataTests {

    /// Writes some Q2 Pod data onto a test card.
    func addPodData(to card: TestCard) throws {
        let root = card.root
        try Data("song\t5\n".utf8).write(to: root.appending(path: ".ratings.tsv"))
        try Data("#AUDIOSCROBBLER/1.1\n".utf8).write(to: root.appending(path: ".scrobbler.log"))
        try FileManager.default.createDirectory(at: root.appending(path: "EQ/Sets"), withIntermediateDirectories: true)
        try Data("Preamp: -3 dB".utf8).write(to: root.appending(path: "EQ/Bass.txt"))
        try Data("Filter 1".utf8).write(to: root.appending(path: "EQ/Sets/Mine.txt"))
        try FileManager.default.createDirectory(at: root.appending(path: "Radio"), withIntermediateDirectories: true)
        try Data("#EXTM3U\n".utf8).write(to: root.appending(path: "Radio/favourites.m3u"))
        // Not Q2 Pod data: must not be backed up.
        try Data("x".utf8).write(to: root.appending(path: "Radio/other.m3u"))
    }

    @Test("Backs up exactly Q2 Pod's data, and restores what you tick")
    func backUpAndRestore() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let backups = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: backups) }
        try addPodData(to: card)

        let info = try PodDataBackup.backUp(cardRoot: card.root, deviceName: "My Q2", volumeUUID: TestCard.uuid,
                                            to: backups, protectedFolders: [fakeHomeMusic])
        #expect(info.files.map(\.path) == [".ratings.tsv", ".scrobbler.log", "EQ/Bass.txt", "EQ/Sets/Mine.txt",
                                           "Radio/favourites.m3u"])
        let folder = try #require(info.folder)
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "About this backup.txt").path))
        let read = try PodDataBackup.readBackup(at: folder)
        #expect(read.files == info.files && read.deviceName == "My Q2")
        #expect(PodDataBackup.existingBackups(in: backups).count == 1)
        #expect(Set(read.items.map(\.path)) == [".ratings.tsv", ".scrobbler.log", "EQ", "Radio/favourites.m3u"])

        // A fresh card: restore ratings and EQ only.
        let fresh = try TestCard(); defer { fresh.cleanUp() }
        let chosen = read.files.map(\.path).filter { $0 == ".ratings.tsv" || $0.hasPrefix("EQ/") }
        #expect(try fresh.fileSystem.restorePodData(from: folder, files: chosen) == 3)
        #expect(try Data(contentsOf: fresh.root.appending(path: ".ratings.tsv")) == Data("song\t5\n".utf8))
        #expect(try Data(contentsOf: fresh.root.appending(path: "EQ/Sets/Mine.txt")) == Data("Filter 1".utf8))
        #expect(!FileManager.default.fileExists(atPath: fresh.root.appending(path: ".scrobbler.log").path))
        // Restoring replaces what's there.
        try Data("newer".utf8).write(to: fresh.root.appending(path: ".ratings.tsv"))
        try fresh.fileSystem.restorePodData(from: folder, files: [".ratings.tsv"])
        #expect(try Data(contentsOf: fresh.root.appending(path: ".ratings.tsv")) == Data("song\t5\n".utf8))
    }

    @Test("An empty card has nothing to back up")
    func nothing() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let backups = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: backups) }
        #expect(throws: PodDataError.nothingToBackUp) {
            try PodDataBackup.backUp(cardRoot: card.root, deviceName: "Q2", volumeUUID: "X", to: backups,
                                     protectedFolders: [])
        }
    }

    @Test("Something that can't be read stops the backup, and nothing is backed up (#405)", arguments: [
        ("EQ", "EQ"), ("EQ/Sets", "EQ/Sets"), (".q2", ".q2/custom-sources.list"),
    ])
    func unreadable(folder: String, named: String) throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let backups = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: backups) }
        try addPodData(to: card)
        let sources = card.root.appending(path: ".q2/custom-sources.list")
        try FileManager.default.createDirectory(at: sources.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: sources)

        let locked = card.root.appending(path: folder).path
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked) }
        #expect {
            try PodDataBackup.backUp(cardRoot: card.root, deviceName: "Q2", volumeUUID: "X", to: backups,
                                     protectedFolders: [])
        } throws: { error in
            guard case PodDataError.cannotRead(let path, let reason) = error else { return false }
            return path == named && error.localizedDescription == "QueueSync couldn't read “\(named)” on the card, "
                + "so nothing was backed up. Eject the card, connect it again and try once more. (\(reason))"
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: backups.path).isEmpty)
    }

    @Test("An unreadable folder isn't \"nothing to back up\"")
    func unreadableOnly() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let backups = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: backups) }
        let eq = card.root.appending(path: "EQ")
        try FileManager.default.createDirectory(at: eq, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: eq.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: eq.path) }
        #expect {
            try PodDataBackup.backUp(cardRoot: card.root, deviceName: "Q2", volumeUUID: "X", to: backups,
                                     protectedFolders: [])
        } throws: { if case PodDataError.cannotRead("EQ", _) = $0 { true } else { false } }
    }

    @Test("What isn't on the card, links and macOS's own files don't stop a backup", arguments: ["none", "link", "file"])
    func notThere(eq: String) throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let backups = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: backups) }
        try Data("song\t5\n".utf8).write(to: card.root.appending(path: ".ratings.tsv"))
        let eqFolder = card.root.appending(path: "EQ")
        switch eq {
        case "link":
            try FileManager.default.createSymbolicLink(at: eqFolder, withDestinationURL: backups)
        case "file":
            try Data("x".utf8).write(to: eqFolder)
        default: break
        }
        let info = try PodDataBackup.backUp(cardRoot: card.root, deviceName: "Q2", volumeUUID: "X", to: backups,
                                            protectedFolders: [])
        #expect(info.files.map(\.path) == [".ratings.tsv"])
    }

    @Test("Links and macOS's own files inside EQ are skipped, readable or not")
    func skippedInsideEQ() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let backups = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: backups) }
        try addPodData(to: card)
        let eq = card.root.appending(path: "EQ")
        try FileManager.default.createSymbolicLink(at: eq.appending(path: "Gone"),
                                                   withDestinationURL: card.root.appending(path: "not there"))
        let hidden = eq.appending(path: "._Sets")
        try FileManager.default.createDirectory(at: hidden, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: hidden.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hidden.path) }
        let info = try PodDataBackup.backUp(cardRoot: card.root, deviceName: "Q2", volumeUUID: "X", to: backups,
                                            protectedFolders: [])
        #expect(info.files.map(\.path).filter { $0.hasPrefix("EQ/") } == ["EQ/Bass.txt", "EQ/Sets/Mine.txt"])
    }

    @Test("Backups are never written into a protected folder")
    func protectedDestination() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        try addPodData(to: card)
        let music = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: music) }
        #expect(throws: PodDataError.self) {
            try PodDataBackup.backUp(cardRoot: card.root, deviceName: "Q2", volumeUUID: "X",
                                     to: music.appending(path: "Backups"), protectedFolders: [music])
        }
    }

    @Test("The restore exception covers only Q2 Pod's data paths", arguments: [
        ("Music/A/B/song.mp3", false), (".ratings.tsv/x", false), ("EQ", false), ("../x", false),
        (".q2/sources.list", false), (".q2/apps/rockbox.tag", false), ("update.tar", false),
        (".ratings.tsv", true), ("EQ/Bass.txt", true), ("EQ/Sets/Mine.txt", true), (".q2/custom-sources.list", true),
        ("Radio/favourites.m3u", true), (".rockbox/config.cfg", true),
    ])
    func guardWrites(path: String, allowed: Bool) throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let approved = (try? card.pathGuard.checkPodDataPath(path, for: .write)) != nil
        #expect(approved == allowed)
    }

    @Test("Folders can be created only on the way to Q2 Pod's data")
    func guardFolders() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        for folder in ["EQ", "EQ/Sets", ".q2", "Radio", ".rockbox"] {
            #expect((try? card.pathGuard.checkPodDataPath(folder, for: .createDirectory)) != nil)
        }
        for folder in ["Music", ".q2/apps", "Podcasts", "Radio/Other"] {
            #expect((try? card.pathGuard.checkPodDataPath(folder, for: .createDirectory)) == nil)
        }
        #expect((try? card.pathGuard.checkPodDataPath(".ratings.tsv", for: .delete)) == nil)
    }

    @Test("A symlink can't redirect a restore")
    func guardSymlink() throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let elsewhere = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: elsewhere) }
        try FileManager.default.createSymbolicLink(at: card.root.appending(path: "EQ"), withDestinationURL: elsewhere)
        #expect((try? card.pathGuard.checkPodDataPath("EQ/Bass.txt", for: .write)) == nil)
    }
}
