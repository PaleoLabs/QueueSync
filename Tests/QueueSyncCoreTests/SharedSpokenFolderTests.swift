//
//  SharedSpokenFolderTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for audiobooks and podcasts in one folder (#184): the Innioasis
//  Y1 and Y2 keep your place only in `Audiobooks`, so podcasts go there
//  too. The checker allows that one shared folder, and the planners keep
//  book folders and show folders apart.
//
//  SAFETY
//  Uses temporary folders; never a real card.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Audiobooks and podcasts in one folder")
struct SharedSpokenFolderTests {

    private let profile = BuiltInPlayers.innioasisY1.profile(firmware: .y1Stock)!

    private func episode(_ id: String, showTitle: String) -> PodcastEpisode {
        PodcastEpisode(id: id, showID: "show-\(showTitle)", showTitle: showTitle, title: "Episode \(id)",
                       published: nil, fileURL: URL(filePath: "/tmp/podcasts/\(id).mp3"), fileSize: 10,
                       kind: .audio, playState: .unplayed, isProtected: false)
    }

    private func book(_ id: String, title: String, in mac: URL) throws -> Audiobook {
        let url = mac.appending(path: "\(id).m4b")
        try Data(repeating: 1, count: 10).write(to: url)
        let part = AudiobookPart(fileURL: url, trackNumber: 0, discNumber: 0, durationSeconds: 3600, fileSize: 10)
        return Audiobook(id: id, title: title, author: nil, durationSeconds: 3600, parts: [part], availability: .available)
    }

    private func bookRecord(_ folder: String) -> AudiobookRecord {
        AudiobookRecord(folder: folder, title: "Serial", files: [
            AudiobookFileRecord(path: "\(folder)/book.m4b", sourceSize: 10, cardSize: 10, syncedAt: .now),
        ])
    }

    private func episodeRecord(_ path: String) -> PodcastEpisodeRecord {
        PodcastEpisodeRecord(path: path, showID: "show-Serial", showTitle: "Serial", title: "Episode",
                             sourceSize: 10, cardSize: 10, syncedAt: .now)
    }

    @Test("The checker allows audiobooks and podcasts in one folder, nothing else")
    func checker() {
        #expect(SharedSpokenFolder.isShared(on: profile))
        #expect(PlayerDefinitionChecker.problems(in: BuiltInPlayers.innioasisY1).isEmpty)
        #expect(PlayerDefinitionChecker.problems(in: BuiltInPlayers.innioasisY2).isEmpty)
        var player = BuiltInPlayers.innioasisY1
        player.baseFeatures.photos?.folderName = "Audiobooks"
        #expect(PlayerDefinitionChecker.problems(in: player).contains(.folderClash("Audiobooks", .y1Stock)))
        #expect(!SharedSpokenFolder.isShared(on: BuiltInPlayers.iPodVideo.profile(firmware: .rockbox)!))
    }

    @Test("A new show never goes into a book's folder")
    func showAvoidsBook() throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        var manifest = SyncManifest()
        manifest.audiobooks = ["book-1": bookRecord("Audiobooks/Serial")]
        let plan = PodcastPlanner.plan(shows: [PodcastShow(id: "show-Serial", title: "Serial", author: nil,
                                                           episodes: [episode("1", showTitle: "Serial")])],
                                       selection: PodcastSelection(isEnabled: true), manifest: manifest,
                                       card: CardFolderListing.scan(folderName: "Audiobooks", on: card.fileSystem),
                                       folderName: "Audiobooks", nameBytes: 100,
                                       bookFolders: SharedSpokenFolder.bookFolders(in: manifest, plan: AudiobookPlan()))
        #expect(plan.copies.map(\.destination) == ["Audiobooks/Serial (2)/Episode 1.mp3"])
    }

    @Test("A new book never goes into, or adopts, a show's folder")
    func bookAvoidsShow() throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder()
        // The show's folder is on the card, holding a file the size of the book.
        let onCard = card.root.appending(path: "Audiobooks/Serial")
        try FileManager.default.createDirectory(at: onCard, withIntermediateDirectories: true)
        try Data(repeating: 1, count: 10).write(to: onCard.appending(path: "b1.m4b"))
        var manifest = SyncManifest()
        manifest.podcasts = ["1": episodeRecord("Audiobooks/Serial/Episode 1.mp3")]
        let plan = AudiobookPlanner.plan(books: [try book("b1", title: "Serial", in: mac)],
                                         selection: AudiobookSelection(isEnabled: true, includesAll: true),
                                         manifest: manifest,
                                         card: CardFolderListing.scan(folderName: "Audiobooks", on: card.fileSystem),
                                         folderName: "Audiobooks", nameBytes: 100,
                                         showFolders: SharedSpokenFolder.showFolders(in: manifest))
        #expect(plan.adoptions.isEmpty)
        #expect(plan.copies.map(\.destination) == ["Audiobooks/Serial (2)/b1.m4b"])
    }

    @Test("A show avoids a book copied in the same sync")
    func sameSync() throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder()
        let manifest = SyncManifest()
        let books = AudiobookPlanner.plan(books: [try book("b1", title: "Serial", in: mac)],
                                          selection: AudiobookSelection(isEnabled: true, includesAll: true),
                                          manifest: manifest, card: CardFolderListing(),
                                          folderName: "Audiobooks", nameBytes: 100)
        let shows = PodcastPlanner.plan(shows: [PodcastShow(id: "show-Serial", title: "Serial", author: nil,
                                                            episodes: [episode("1", showTitle: "Serial")])],
                                        selection: PodcastSelection(isEnabled: true), manifest: manifest,
                                        card: CardFolderListing(), folderName: "Audiobooks", nameBytes: 100,
                                        bookFolders: SharedSpokenFolder.bookFolders(in: manifest, plan: books))
        #expect(books.copies.map(\.folder) == ["Audiobooks/Serial"])
        #expect(shows.copies.map(\.destination) == ["Audiobooks/Serial (2)/Episode 1.mp3"])
    }
}
