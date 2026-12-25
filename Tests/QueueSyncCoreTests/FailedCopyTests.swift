//
//  FailedCopyTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for what a copy that failed or was cancelled leaves behind and says
//  (#279): its message, the "copied" amount, and the folders made for it.
//
//  SAFETY
//  Temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Copies that fail")
struct FailedCopyTests {

    private struct Setup {
        let card: TestCard
        let mac: URL
        init(_ profile: DeviceProfile = .q2Pod) throws {
            card = try TestCard(profile: profile)
            mac = try makeTempFolder()
        }
        func cleanUp() {
            card.cleanUp()
            try? FileManager.default.removeItem(at: mac)
        }
        func file(_ name: String, bytes: Int = 1_000, readable: Bool = true) throws -> URL {
            let url = mac.appending(path: name)
            try Data(repeating: 1, count: bytes).write(to: url)
            if !readable { chmod(url.path, 0) }
            return url
        }
        func exists(_ path: CardPath) -> Bool { FileManager.default.fileExists(atPath: card.root.appending(path: path).path) }
        func run(_ plan: SyncPlan, _ manifest: SyncManifest = SyncManifest()) async -> SyncReport {
            await SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: mac.appending(path: "logs"))
                .run(plan: plan, manifest: manifest, options: SyncOptions()) { _ in }
        }
    }

    @Test("A file QueueSync may not read says so, the same for every kind, and nothing about saving", arguments: SyncProfiles.withFolderCovers)
    func notAllowed(profile: DeviceProfile) async throws {
        let setup = try Setup(profile); defer { setup.cleanUp() }
        let locked = try setup.file("locked.mp3", readable: false)
        var plan = SyncPlan()
        plan.copies = [CopyOperation(kind: .add, track: makeCopyableTrack(id: "A", title: "A", fileURL: locked),
                                     destination: profile.music("Artist/Album/01 A.mp3"), obsoletePath: nil, reason: nil)]
        plan.audiobooks.copies = [AudiobookCopy(kind: .add, bookID: "B", bookTitle: "B", folder: profile.path(.audiobooks, "B"),
                                                source: locked, sourceSize: 1_000, destination: profile.path(.audiobooks, "B/b.mp3"))]
        plan.podcasts.copies = [PodcastCopy(kind: .add, episodeID: "E", showID: "S", showTitle: "S", title: "E", source: locked,
                                            sourceSize: 1_000, destination: profile.path(.podcasts, "S/e.mp3"))]
        let report = await setup.run(plan)
        #expect(report.errors.count == 3)
        #expect(report.errors.allSatisfy { $0.hasSuffix(": QueueSync isn't allowed to read this file on your Mac.") }, "\(report.errors)")
        #expect(report.bytesCopied == 0)
        // The folders made for them are gone, the top ones stay.
        for folder in [profile.music("Artist"), profile.path(.audiobooks, "B"), profile.path(.podcasts, "S")] {
            #expect(!setup.exists(folder), "\(folder)")
        }
        #expect(setup.exists(profile.musicFolderName))
    }

    @Test("Other reasons keep macOS's words")
    func otherReasons() {
        let missing = CardFileError.reading(CocoaError(.fileNoSuchFile))
        guard case .sourceUnreadable = missing else { Issue.record("\(missing)"); return }
        #expect(missing.errorDescription?.hasPrefix("The file on your Mac couldn't be read: ") == true)
        #expect(CardFileError.reading(POSIXError(.EACCES)) == .sourceNotAllowed)
    }

    @Test("A converted song that can't be read: the same message, and no folders left")
    func converted() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let locked = try setup.file("locked.wav", readable: false)
        let track = makeCopyableTrack(id: "A", title: "A", fileURL: locked)
        await #expect(throws: CardFileError.sourceNotAllowed) {
            try await setup.card.fileSystem.convertFromMac(source: locked, to: "Music/Artist/Album/01 A.m4a",
                                                           target: ConversionTarget(format: .aac, bitrate: 192), tags: ConversionTags(track))
        }
        #expect(!setup.exists("Music/Artist"))
        // One that isn't audio fails while it's converted.
        let junk = try setup.file("junk.wav")
        await #expect(throws: (any Error).self) {
            try await setup.card.fileSystem.convertFromMac(source: junk, to: "Music/Artist/Album/01 A.m4a",
                                                           target: ConversionTarget(format: .aac, bitrate: 192), tags: ConversionTags(track))
        }
        #expect(!setup.exists("Music/Artist"))
    }

    @Test("Only folders the failed copy made are removed, and only empty ones")
    func onlyItsOwnFolders() throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let locked = try setup.file("locked.mp3", readable: false)
        let empty = setup.card.root.appending(path: "Music/Artist/Mine")
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        #expect(throws: CardFileError.sourceNotAllowed) {
            try setup.card.fileSystem.copyFromMac(source: locked, to: "Music/Artist/Album/01 A.mp3")
        }
        #expect(!setup.exists("Music/Artist/Album") && setup.exists("Music/Artist/Mine"))
        #expect(throws: CardFileError.sourceNotAllowed) {
            try setup.card.fileSystem.copyFromMac(source: locked, to: "Music/Artist/Mine/01 A.mp3")
        }
        #expect(setup.exists("Music/Artist/Mine"))
    }

    @Test("A cancelled copy leaves no folders and counts no bytes")
    func cancelled() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let source = try setup.file("a.mp3", bytes: 3 << 20)
        let fileSystem = setup.card.fileSystem
        let result = await Task {
            Result { try fileSystem.copyFromMac(source: source, to: "Music/Artist/Album/01 A.mp3") { _ in
                withUnsafeCurrentTask { $0?.cancel() }
            } }
        }.value
        #expect(throws: CancellationError.self) { try result.get() }
        #expect(!setup.exists("Music/Artist"))
    }

    @Test("Bytes of a copy that failed after writing them aren't counted as copied")
    func failedBytes() async throws {
        let setup = try Setup(); defer { setup.cleanUp() }
        let good = makeCopyableTrack(id: "G", title: "G", number: 2, size: 1_000, fileURL: try setup.file("g.mp3"))
        let bad = makeCopyableTrack(id: "B", title: "B", size: 5_000, fileURL: try setup.file("b.mp3", bytes: 5_000))
        // A folder where the song's own older copy was: the last step fails.
        let path = "Music/Artist/Album/01 B.mp3"
        try FileManager.default.createDirectory(at: setup.card.root.appending(path: path), withIntermediateDirectories: true)
        var manifest = SyncManifest()
        manifest.entries["B"] = makeEntry(path)
        var plan = SyncPlan()
        plan.copies = [CopyOperation(kind: .update, track: bad, destination: path, obsoletePath: nil, reason: nil),
                       CopyOperation(kind: .add, track: good, destination: "Music/Artist/Album/02 G.mp3", obsoletePath: nil, reason: nil)]
        let report = await setup.run(plan, manifest)
        #expect(report.errors.count == 1 && report.added == 1)
        #expect(report.bytesCopied == 1_000)
    }
}
