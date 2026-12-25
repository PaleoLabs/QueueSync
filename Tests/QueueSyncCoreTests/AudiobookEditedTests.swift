//
//  AudiobookEditedTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  An audiobook edited on the Mac after it was synced is copied again, once,
//  though its size is the same; its cover is made again with it (#269).
//  Real files in temp folders; never Apple Books' own.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Audiobooks edited after a sync")
struct AudiobookEditedTests {

    /// The book as Apple Books' reader gives it: its file's size and date now.
    static func book(_ url: URL) throws -> Audiobook {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let part = AudiobookPart(fileURL: url, trackNumber: 0, discNumber: 0, durationSeconds: 60,
                                 fileSize: (attributes[.size] as! NSNumber).uint64Value,
                                 modified: attributes[.modificationDate] as? Date)
        return Audiobook(id: "B", title: "Book", author: "Writer", durationSeconds: 60, parts: [part],
                         availability: .available, artworkFileURL: url)
    }

    static func write(_ url: URL, fill: UInt8, modified: Date) throws {
        try Data(repeating: fill, count: 5_000).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
    }

    static func plan(_ book: Audiobook, _ card: TestCard) throws -> AudiobookPlan {
        AudiobookPlanner.plan(books: [book], selection: AudiobookSelection(isEnabled: true, includesAll: true),
                              manifest: try SyncManifest.load(from: card.fileSystem),
                              card: AudiobookCardListing.scan(on: card.fileSystem),
                              folderName: card.profile.audiobooks!.folderName,
                              nameBytes: card.profile.nameRules.maximumBytes)
    }

    static func sync(_ audiobooks: AudiobookPlan, _ card: TestCard) async throws {
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        var plan = SyncPlan()
        plan.audiobooks = audiobooks
        let report = await SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
            .run(plan: plan, manifest: try SyncManifest.load(from: card.fileSystem), options: SyncOptions()) { _ in }
        #expect(report.succeeded)
    }

    @Test("Edited at the same size: copied again once, then left alone")
    func editedOnce() async throws {
        let card = try TestCard(); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let url = mac.appending(path: "book.m4b")
        try Self.write(url, fill: 1, modified: .now.addingTimeInterval(-86_400))
        try await Self.sync(Self.plan(Self.book(url), card), card)
        #expect(try Self.plan(Self.book(url), card).copies.isEmpty)

        // The card's record from yesterday, the edit a minute ago.
        var manifest = try SyncManifest.load(from: card.fileSystem)
        manifest.audiobooks!["B"]!.files[0].syncedAt = .now.addingTimeInterval(-3_600)
        try manifest.save(to: card.fileSystem)
        try Self.write(url, fill: 2, modified: .now.addingTimeInterval(-60))
        let edited = try Self.plan(Self.book(url), card)
        #expect(edited.copies.map(\.kind) == [.update] && edited.removals.isEmpty)
        #expect(edited.bytesFreedByUpdates == 5_000) // The old file goes (#337).

        try await Self.sync(edited, card)
        let copy = card.root.appending(path: edited.copies[0].destination)
        #expect(try Data(contentsOf: copy) == Data(contentsOf: url))
        // Every sync after that: nothing to do.
        #expect(try Self.plan(Self.book(url), card).copies.isEmpty)
    }

    @Test("Only another size, or a change after the copy, counts")
    func whatCounts() {
        let synced = Date(timeIntervalSince1970: 1_700_000_000), now = synced.addingTimeInterval(86_400)
        let record = AudiobookFileRecord(path: "Audiobooks/B/b.m4b", sourceSize: 10, cardSize: 10, syncedAt: synced)
        func changed(size: UInt64 = 10, _ modified: Date?) -> Bool {
            let part = AudiobookPart(fileURL: URL(filePath: "/b.m4b"), trackNumber: 0, discNumber: 0,
                                     durationSeconds: 1, fileSize: size, modified: modified)
            return AudiobookPlanner.sourceChanged(part, since: record, now: now)
        }
        #expect(!changed(synced.addingTimeInterval(-3_600)))
        #expect(!changed(synced.addingTimeInterval(0.5)))
        #expect(!changed(nil))
        #expect(changed(synced.addingTimeInterval(60)))
        #expect(changed(size: 11, synced.addingTimeInterval(-3_600)))
        // A date still to come would be copied at every sync.
        #expect(!changed(now.addingTimeInterval(3_600)))
    }

    @Test("The cover is made again with an edited file, and only then", arguments: SyncProfiles.withFolderCovers)
    func cover(profile: DeviceProfile) throws {
        let covers = try #require(profile.albumCovers)
        let url = URL(filePath: "/tmp/books/b.m4b")
        let part = AudiobookPart(fileURL: url, trackNumber: 0, discNumber: 0, durationSeconds: 1, fileSize: 10)
        let book = Audiobook(id: "B", title: "Book", author: nil, durationSeconds: 1, parts: [part],
                             availability: .available, artworkFileURL: url)
        let folder = profile.path(.audiobooks, "Book")
        var manifest = SyncManifest()
        manifest.audiobooks = ["B": AudiobookRecord(folder: folder, title: "Book", files: [])]
        func plan(_ audiobooks: AudiobookPlan, _ files: [CardPath]) -> [CoverWrite] {
            FolderCovers.plan(books: [book], audiobooks: audiobooks, shows: nil, podcasts: PodcastPlan(), manifest: manifest,
                              cardFiles: Dictionary(uniqueKeysWithValues: files.map { (CardLayout.caseKey($0), CardFile(path: $0, size: 10)) }),
                              covers: covers)
        }
        let first = try #require(plan(AudiobookPlan(), []).first)
        manifest.albumCovers = [first.path: .init(sourceKey: first.sourceKey, writtenAt: .now)]
        #expect(plan(AudiobookPlan(), [first.path]).isEmpty)

        var edited = AudiobookPlan()
        edited.copies = [AudiobookCopy(kind: .update, bookID: "B", bookTitle: "Book", folder: folder, source: url,
                                       sourceSize: 10, destination: "\(folder)/b.m4b")]
        #expect(plan(edited, [first.path]).map(\.isUpdate) == [true])
        // Your own picture in the folder still stays.
        manifest.albumCovers = nil
        #expect(plan(edited, ["\(folder)/\(covers.folderArtworkNames[0])"]).isEmpty)
    }
}
