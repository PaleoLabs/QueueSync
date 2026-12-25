//
//  GoneFromMusicTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Songs deleted from Music, or replaced there by a better version, leave
//  the player without a question in every kind of sync (#322), with their
//  covers, and files QueueSync didn't put there stay.
//
//  SAFETY
//  Temporary folders only, for the Mac and the card. Never a real library.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Songs gone from Music")
struct GoneFromMusicTests {

    /// The options each kind of sync starts with, and its answers.
    enum Kind: CaseIterable, Sendable {
        case review, syncNow, automatic

        /// `nil` for Review & Sync, where clicking the button decides.
        var answers: AutoSyncAnswers? {
            switch self {
            case .review: nil
            case .syncNow: .withoutReview
            case .automatic: AutoSyncAnswers()
            }
        }

        func options(_ plan: SyncPlan) -> SyncOptions {
            answers?.options(cardOnly: plan.cardOnly) ?? .removingWhatsNoLongerSynced
        }
    }

    /// Plans all music as `SyncCoordinator.buildPlan` does.
    private func planned(_ library: [Track], _ card: TestCard) throws -> (plan: SyncPlan, manifest: SyncManifest) {
        let profile = card.profile
        let manifest = try SyncManifest.load(from: card.fileSystem)
        let chosen = SelectionResolver.resolve(
            SyncSelection(isEnabled: true, mode: .entireLibrary),
            in: LibrarySnapshot(tracks: library, playlists: [], mediaFolderURL: nil))
        var plan = SyncPlanner.plan(
            selection: chosen, allSelectedIDs: Set((chosen.tracksToSync + chosen.skippedTracks).map(\.id)),
            manifest: manifest, cardFiles: CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem),
            libraryIDs: Set(library.map(\.id)), layout: CardLayout(profile: profile),
            albumCovers: AlbumCovers.folderImageRules(profile.albumCovers, on: true))
        plan.cardOnly = CardOnlyFinder.find(allCardFiles: CardScanner.scan(folder: "", on: card.fileSystem),
                                            manifest: manifest, adoptedPaths: plan.adoptions.map(\.path), profile: profile)
        return (plan, manifest)
    }

    @Test("Deleted songs go with their album's cover, a replaced one keeps its plain name, and other files stay",
          arguments: SyncProfiles.all, Kind.allCases)
    func deletedAndReplaced(profile: DeviceProfile, kind: Kind) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        func song(_ id: String, title: String, album: String, number: Int, bytes: Int) throws -> Track {
            let url = mac.appending(path: "\(id).mp3")
            try Data(repeating: 4, count: bytes).write(to: url)
            var track = makeCopyableTrack(id: id, title: title, album: album, number: number, size: UInt64(bytes), fileURL: url)
            track.hasArtwork = true
            return track
        }
        let kept = try song("KEPT", title: "One", album: "Stays", number: 1, bytes: 300)
        let old = try song("OLD", title: "Two", album: "Stays", number: 2, bytes: 200)
        let deleted = try song("GONE", title: "One", album: "Goes", number: 1, bytes: 400)
        var executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let picture = makeImage(width: 32, height: 32)
        executor.artwork = FakeArtwork(images: ["KEPT": picture, "OLD": picture, "GONE": picture, "NEW": picture])
        let first = try planned([kept, old, deleted], card)
        #expect(await executor.run(plan: first.plan, manifest: first.manifest,
                                   options: .removingWhatsNoLongerSynced) { _ in }.succeeded)
        let byHand = profile.music("Artist/Stays/Mine.mp3")
        try putOnCard(card, byHand)

        // "Two" is the same song under a new ID, in a better version.
        let better = try song("NEW", title: "Two", album: "Stays", number: 2, bytes: 900)
        let second = try planned([kept, better], card)
        #expect(second.plan.removals.map(\.trackID).sorted() == ["GONE", "OLD"])
        #expect(second.plan.removals.allSatisfy { $0.reason == .notInLibrary })
        #expect(second.plan.cardOnly.map(\.path) == [byHand])
        if let answers = kind.answers {
            #expect(AutoSyncPolicy.decide(plan: second.plan, assessment: SafetyAssessment(), answers: answers,
                                          on: "card") == .apply)
        }
        let report = await executor.run(plan: second.plan, manifest: second.manifest,
                                        options: kind.options(second.plan)) { _ in }
        #expect(report.succeeded && report.removed == 2 && report.added == 1)

        let layout = CardLayout(profile: profile)
        let saved = try SyncManifest.load(from: card.fileSystem)
        #expect(saved.entries.mapValues(\.path) == ["KEPT": layout.preferredPath(for: kept),
                                                    "NEW": layout.preferredPath(for: better)])
        #expect(card.fileSystem.fileSize(at: layout.preferredPath(for: better)) == 900)
        let music = CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem).values.map(\.path)
        #expect(Set(music.filter { $0.hasSuffix(".mp3") }) == Set(saved.entries.values.map(\.path) + [byHand]))
        // One cover left: the deleted album's went with its song.
        #expect((saved.albumCovers ?? [:]).count == (profile.albumCovers?.writesFolderImage == true ? 1 : 0))
        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: profile.music("Artist/Goes")).path))

        // Verify Card has nothing left over to skip, and the next sync nothing to do.
        #expect(CardVerifier.verify(manifest: saved, tracks: ["KEPT": kept, "NEW": better],
                                    fileSystem: card.fileSystem).skippedNoMacFile == 0)
        #expect(try planned([kept, better], card).plan.isEmpty)
    }

    @Test("A converted song, and one with a cover added inside, go like any other", arguments: SyncProfiles.all)
    func convertedAndCovered(profile: DeviceProfile) {
        var manifest = SyncManifest()
        let paths = [profile.music("A/B/01 Converted.mp3"), profile.music("A/B/02 Covered.mp3")]
        manifest.entries["1"] = makeEntry(paths[0])
        manifest.entries["1"]?.outputFormat = .mp3
        manifest.entries["2"] = makeEntry(paths[1])
        manifest.entries["2"]?.embeddedCover = "2@0@300"
        let files = Dictionary(uniqueKeysWithValues: paths.map { (CardLayout.caseKey($0), CardFile(path: $0, size: 1_000)) })
        let plan = SyncPlanner.plan(selection: resolved([]), allSelectedIDs: [], manifest: manifest, cardFiles: files,
                                    libraryIDs: ["other"], layout: CardLayout(profile: profile))
        #expect(plan.removals.map(\.entry.path) == paths && plan.removals.allSatisfy { $0.reason == .notInLibrary })
    }

    @Test("The capacity bar and Ready to Sync agree on the space they free (#288)")
    func capacity() {
        var manifest = SyncManifest()
        manifest.entries["GONE"] = makeEntry("Music/Artist/Album/09 Gone.mp3", size: 5_000)
        let new = makeCopyableTrack(id: "NEW", title: "New", size: 4_000)
        let bar = CapacityEstimate.compute(totalBytes: 10_000, freeBytes: 1_000, manifest: manifest,
                                           selection: resolved([new]), reserve: 500)
        let plan = SyncPlanner.plan(
            selection: resolved([new]), allSelectedIDs: ["NEW"], manifest: manifest,
            cardFiles: ["music/artist/album/09 gone.mp3": CardFile(path: "Music/Artist/Album/09 Gone.mp3", size: 5_000)],
            libraryIDs: ["NEW"], layout: CardLayout(profile: .q2Pod))
        let assessment = SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: false, availableBytes: 1_000,
                                           reservedFreeBytes: 500, includeRemovals: true, on: "card")
        #expect(bar.fit == .fits && assessment.canApply)
        #expect(assessment.projectedFreeBytes == bar.freeAfterBytes + bar.deselectedMusicBytes)
    }
}
