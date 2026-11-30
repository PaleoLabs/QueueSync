//
//  FolderCoverEdgeCaseTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Guards "Covers: podcast show cover.jpg is written again on every sync"
//  (#101): a whole-card scan skips reserved root folders, and `Audiobooks/`
//  and `Podcasts/` are reserved roots on Q2 Pod, so it never sees an
//  up-to-date `cover.jpg` there. The sync checks the folders' own listings
//  (`CardFolderListing`, as the book and episode planners use) instead.
//
//  SAFETY
//  Uses temporary folders only; never a real card.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Folder covers: finding the cover on the card")
struct FolderCoverCardFilesTests {

    private func write(_ card: TestCard, _ path: String) throws {
        let url = card.root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([1, 2, 3]).write(to: url)
    }

    /// QueueSync's own, up-to-date cover in `folder`, as the manifest records it.
    private func ours(_ folder: String, key: String, _ profile: DeviceProfile) -> [String: SyncManifest.CoverEntry] {
        [CardLayout.caseKey("\(folder)/\(profile.albumCovers!.fileName)"): SyncManifest.CoverEntry(sourceKey: key, writtenAt: .now)]
    }

    /// A show's folder and a book's.
    private func folders(_ profile: DeviceProfile) -> [CardPath] {
        [profile.path(.podcasts, "Up First"), profile.path(.audiobooks, "Wool")]
    }

    @Test("Listing the folder itself finds an up-to-date cover, so none is written",
          arguments: SyncProfiles.withFolderCovers)
    func folderListing(profile: DeviceProfile) throws {
        let covers = try #require(profile.albumCovers)
        for folder in folders(profile) {
            let card = try TestCard(profile: profile); defer { card.cleanUp() }
            try write(card, "\(folder)/\(covers.fileName)")
            let top = String(folder.split(separator: "/")[0])
            let files = CardFolderListing.scan(folderName: top, on: card.fileSystem).files
            let write = AlbumCovers.write(in: folder, source: .imageFile(URL(filePath: "/x.heic")), sourceKey: "k",
                                          name: "Show", ours: ours(folder, key: "k", profile), cardFiles: files, covers: covers)
            #expect(write == nil, "\(folder)")
        }
    }

    @Test("The files the sync checks for covers include an up-to-date cover, so none is written",
          arguments: SyncProfiles.withFolderCovers)
    func syncCardFiles(profile: DeviceProfile) throws {
        let covers = try #require(profile.albumCovers)
        for folder in folders(profile) {
            let card = try TestCard(profile: profile); defer { card.cleanUp() }
            try write(card, "\(folder)/\(covers.fileName)")
            // As SyncCoordinator builds `spokenFiles`.
            let files = FolderCovers.cardFiles(
                audiobooks: CardFolderListing.scan(folderName: profile.audiobooks?.folderName, on: card.fileSystem),
                podcasts: CardFolderListing.scan(folderName: profile.podcasts?.folderName, on: card.fileSystem))
            let write = AlbumCovers.write(in: folder, source: .imageFile(URL(filePath: "/x.heic")), sourceKey: "k",
                                          name: "Show", ours: ours(folder, key: "k", profile), cardFiles: files, covers: covers)
            #expect(write == nil, "\(folder)")
        }
    }

    @Test("A changed cover counts as an update, a new one as an add (#113)", arguments: SyncProfiles.withFolderCovers)
    func updateOrAdd(profile: DeviceProfile) throws {
        let covers = try #require(profile.albumCovers)
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let folder = profile.path(.podcasts, "Up First")
        try write(card, "\(folder)/\(covers.fileName)")
        let files = CardFolderListing.scan(folderName: profile.podcasts?.folderName, on: card.fileSystem).files
        let changed = AlbumCovers.write(in: folder, source: .imageFile(URL(filePath: "/x.heic")), sourceKey: "new",
                                        name: "Show", ours: ours(folder, key: "old", profile), cardFiles: files, covers: covers)
        #expect(changed?.isUpdate == true)
        let fresh = AlbumCovers.write(in: profile.path(.podcasts, "Other"), source: .imageFile(URL(filePath: "/x.heic")),
                                      sourceKey: "k", name: "Show", ours: [:], cardFiles: files, covers: covers)
        #expect(fresh?.isUpdate == false)
    }
}
