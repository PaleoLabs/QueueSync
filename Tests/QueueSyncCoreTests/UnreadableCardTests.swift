//
//  UnreadableCardTests.swift
//  QueueSyncCoreTests
//
//  A card that can't be read must stop the sync, never look like an empty
//  one (#153), while a new card, with none of QueueSync's folders, is fine.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A card that can't be read")
struct UnreadableCardTests {

    private func put(_ card: TestCard, _ path: CardPath) throws {
        let url = card.root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([1]).write(to: url)
    }

    /// Runs `body` while a card folder can't be opened.
    private func locked(_ card: TestCard, _ folder: CardPath, _ body: () throws -> Void) rethrows {
        let path = card.root.appending(path: folder).path
        chmod(path, 0)
        defer { chmod(path, 0o755) }
        try body()
    }

    private func checkWholeCard(_ card: TestCard) throws {
        var problems = CardReadProblems()
        _ = CardScanner.scan(folder: "", on: card.fileSystem, problems: &problems)
        try problems.check(profile: card.profile)
    }

    @Test("A record macOS won't let QueueSync read is an error, not \"no record yet\"", arguments: SyncProfiles.all)
    func recordRefused(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        var manifest = SyncManifest()
        manifest.entries["1"] = makeEntry(profile.music("A/B/01 X.mp3"))
        try manifest.save(to: card.fileSystem)
        try locked(card, profile.appStateFolderName) {
            #expect { try SyncManifest.load(from: card.fileSystem) } throws: {
                if case ManifestError.cannotRead = $0 { true } else { false }
            }
        }
        #expect(try SyncManifest.load(from: card.fileSystem).entries.count == 1)
    }

    @Test("A card that's gone has no readable record")
    func cardGone() throws {
        let card = try TestCard()
        card.cleanUp()
        #expect(throws: ManifestError.self) { try SyncManifest.load(from: card.fileSystem) }
    }

    @Test("A new card, with no record and none of QueueSync's folders, is fine", arguments: SyncProfiles.all)
    func newCard(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try FileManager.default.removeItem(at: card.root.appending(path: profile.musicFolderName))
        #expect(try SyncManifest.load(from: card.fileSystem) == SyncManifest())
        try checkWholeCard(card)
        var problems = CardReadProblems()
        for rule in profile.contentFolderRules {
            _ = CardFolderListing.scan(folderName: rule.folderName, on: card.fileSystem, problems: &problems)
        }
        _ = CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem, problems: &problems)
        #expect(problems.folders.isEmpty)
    }

    @Test("A music folder that can't be read stops the sync", arguments: SyncProfiles.all)
    func musicFolder(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        try put(card, profile.music("A/B/01 X.mp3"))
        try checkWholeCard(card)
        for folder in [profile.music("A"), profile.musicFolderName] {
            try locked(card, folder) {
                #expect { try checkWholeCard(card) } throws: { ($0 as? CardReadError)?.path == folder }
            }
        }
    }

    @Test("Book, show and photo folders that can't be read stop the sync",
          arguments: SyncProfiles.all.filter { !$0.contentFolderRules.isEmpty })
    func contentFolders(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        for rule in profile.contentFolderRules {
            let group = "\(rule.folderName)/Group"
            try put(card, "\(group)/file.mp3")
            for folder in [group, rule.folderName] {
                try locked(card, folder) {
                    var problems = CardReadProblems()
                    _ = CardFolderListing.scan(folderName: rule.folderName, on: card.fileSystem, problems: &problems)
                    #expect(throws: CardReadError.self) { try problems.check(profile: profile) }
                }
            }
        }
    }

    @Test("Folders QueueSync doesn't sync to never stop it", arguments: SyncProfiles.all)
    func otherFolders(profile: DeviceProfile) throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let reserved = try #require(profile.reservedItems.reservedRootNames.sorted()
            .first { name in !profile.contentFolderRules.contains { $0.folderName.lowercased() == name.lowercased() } })
        for folder in ["My Own Things", ".Trashes", reserved, profile.music(".hidden")] {
            try put(card, "\(folder)/x.mp3")
            try locked(card, folder) { try checkWholeCard(card) }
        }
    }
}
