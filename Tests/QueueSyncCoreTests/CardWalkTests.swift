//
//  CardWalkTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  A reserved file or a link on the card doesn't hide the folder listed
//  after it (#404): macOS's `skipDescendants()` skips the next folder when
//  it's called for something that isn't one.
//
//  HOW IT WORKS
//  The order a card lists its files in matters. APFS sorts them its own way,
//  but exFAT keeps the order they were made in, so each test makes a small
//  exFAT disk image (`ExFATImage`) and first checks that order. If `hdiutil`
//  can't make or mount it (e.g. in a sandbox), the test is skipped.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("The walk over the card", .serialized)
struct CardWalkTests {

    /// What to put on the card, in this order.
    enum Item: Sendable {
        case file(String)
        case folder(String)
        case link(String, to: String)

        var path: String {
            switch self { case .file(let path), .folder(let path), .link(let path, _): path }
        }
    }

    struct Case: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let items: [Item]
        /// The files the walk should find.
        let found: Set<String>
    }

    private static let music: [Item] = [
        .folder("Music"), .folder("Music/A"), .file("Music/A/1.mp3"), .folder("Music/B"), .file("Music/B/2.mp3"),
    ]
    private static let songs: Set = ["Music/A/1.mp3", "Music/B/2.mp3"]

    static let cases: [Case] = [
        Case(testDescription: "update.tar right before Music", items: [.file("update.tar")] + music, found: songs),
        Case(testDescription: "battery-log.txt right before Music", items: [.file("battery-log.txt")] + music, found: songs),
        Case(testDescription: ".DS_Store right before Music", items: [.file(".DS_Store")] + music, found: songs),
        Case(testDescription: "a link to a folder right before Music",
             items: [.folder("Other"), .file("Other/3.mp3"), .link("Link", to: "Other")] + music,
             found: songs.union(["Other/3.mp3"])),
        Case(testDescription: "a link to nothing right before Music",
             items: [.link("Link", to: "Nowhere")] + music, found: songs),
        Case(testDescription: "an ordinary file between a reserved one and Music",
             items: [.file("update.tar"), .file("notes.txt")] + music, found: songs.union(["notes.txt"])),
        Case(testDescription: "a reserved file between Music and another folder",
             items: music + [.file("update.tar"), .folder("Other"), .file("Other/3.mp3")],
             found: songs.union(["Other/3.mp3"])),
        Case(testDescription: ".DS_Store first inside Music",
             items: [.folder("Music"), .file("Music/.DS_Store")] + music.dropFirst(), found: songs),
        Case(testDescription: ".DS_Store first inside an artist's folder",
             items: [.folder("Music"), .folder("Music/A"), .file("Music/A/.DS_Store"),
                     .folder("Music/A/Album"), .file("Music/A/Album/1.mp3")],
             found: ["Music/A/Album/1.mp3"]),
        Case(testDescription: "reserved folders, full and empty, before Music",
             items: [.folder("Podcasts"), .folder("Podcasts/Show"), .file("Podcasts/Show/e.mp3"), .folder(".Trashes")] + music,
             found: songs),
    ]

    /// Puts the items on the card, and checks that it lists them in that order.
    private func fill(_ card: ExFATImage, with items: [Item]) throws {
        // Made with the image; the items say where it goes in the order.
        try #require(rmdir(card.rawPath("Music")) == 0)
        for item in items {
            switch item {
            case .file(let path): card.makeFile(path)
            case .folder(let path): card.makeFolder(path)
            case .link(let path, let target): try #require(symlink(target, card.rawPath(path)) == 0)
            }
        }
        for folder in Set(items.map { ($0.path as NSString).deletingLastPathComponent }) {
            let expected = items.map(\.path).filter { ($0 as NSString).deletingLastPathComponent == folder }
                .map { ($0 as NSString).lastPathComponent }
            // macOS may add items of its own.
            let listed = CardFileSystem.rawEntries(of: card.rawPath(folder)).map(\.name).filter(expected.contains)
            try #require(listed == expected)
        }
    }

    @Test("Everything that isn't reserved is found, whatever is listed before it", arguments: cases)
    func finds(_ test: Case) throws {
        guard let card = try ExFATImage.make() else { return } // hdiutil can't run here.
        defer { card.cleanUp() }
        try fill(card, with: test.items)
        var problems = CardReadProblems()
        let found = CardScanner.scan(folder: "", on: card.fileSystem, problems: &problems)
        #expect(Set(found.values.map(\.path)) == test.found)
        #expect(problems.folders.isEmpty)
    }

    @Test("A synced card with update.tar before Music has nothing to copy")
    func plansNothing() async throws {
        guard let card = try ExFATImage.make() else { return }
        defer { card.cleanUp() }
        let mac = try makeTempFolder(), logs = try makeTempFolder()
        defer { for folder in [mac, logs] { try? FileManager.default.removeItem(at: folder) } }
        try fill(card, with: [.file("update.tar"), .folder("Music")])
        let profile = card.pathGuard.profile
        let tracks = try (1...3).map { id in
            let url = mac.appending(path: "\(id).mp3")
            try Data(repeating: UInt8(id), count: 100 + id).write(to: url)
            return makeCopyableTrack(id: "\(id)", title: "S\(id)", number: id, fileURL: url).withCurrentFileFacts()
        }
        func planned() throws -> SyncPlan {
            // As `SyncCoordinator` does: one listing of the whole card.
            let wholeCard = CardScanner.scan(folder: "", on: card.fileSystem)
            return SyncPlanner.plan(selection: resolved(tracks), allSelectedIDs: Set(tracks.map(\.id)),
                                    manifest: try SyncManifest.load(from: card.fileSystem),
                                    cardFiles: CardScanner.files(in: profile.musicFolderName, from: wholeCard),
                                    playlistFolderFiles: CardScanner.playlistFolderFiles(for: profile, from: wholeCard),
                                    layout: CardLayout(profile: profile))
        }
        let report = await SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
            .run(plan: try planned(), manifest: SyncManifest(), options: SyncOptions()) { _ in }
        #expect(report.succeeded && report.added == 3)
        let next = try planned()
        #expect(next.copies.isEmpty && next.isEmpty)
        #expect(next.unchangedCount == 3 && next.managedSongsOnCard == 3)
        // The firmware's file is as it was.
        #expect(try Data(contentsOf: card.mountPoint.appending(path: "update.tar")).count == 4)
    }
}
