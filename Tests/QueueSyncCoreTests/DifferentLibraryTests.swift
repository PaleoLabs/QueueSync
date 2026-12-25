//
//  DifferentLibraryTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the stop when most of the songs QueueSync put on the player
//  aren't in the current Music library (#322).
//
//  SAFETY
//  In-memory data and temp folders only.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A different Music library")
struct DifferentLibraryTests {

    /// Every answer chosen so that nothing else stops an automatic sync.
    var goAhead: AutoSyncAnswers {
        var answers = AutoSyncAnswers()
        answers.orphans = .keep; answers.largeRemovals = .goAhead; answers.firstSync = .syncWithoutReview
        return answers
    }

    func track(_ id: Int, prefix: String = "S", unchecked: Bool = false) -> Track {
        var track = makeCopyableTrack(id: "\(prefix)\(id)", title: "Song \(id)", number: id)
        if unchecked { track.isUnchecked = true }
        return track
    }

    /// A card where QueueSync put `count` songs, S1, S2…
    func syncedCard(_ profile: DeviceProfile, _ count: Int) -> SyncManifest {
        var manifest = SyncManifest()
        let layout = CardLayout(profile: profile)
        for id in 1...count {
            let song = track(id)
            manifest.entries[song.id] = makeEntry(layout.preferredPath(for: song))
        }
        return manifest
    }

    func keyed(_ files: [CardFile]) -> [String: CardFile] {
        Dictionary(files.map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Plans as `SyncCoordinator.buildPlan` does, up to the card-only music.
    func plan(_ profile: DeviceProfile, library: [Track], manifest: SyncManifest,
              notOnCard: Set<PersistentID> = [], extraFiles: [CardPath] = [],
              selection: SyncSelection? = nil) -> SyncPlan {
        var selection = selection ?? SyncSelection()
        if selection == SyncSelection() { selection.mode = .entireLibrary }
        let snapshot = LibrarySnapshot(tracks: library, playlists: [], mediaFolderURL: nil)
        let chosen = SelectionResolver.resolve(selection, in: selection.isEnabled ? snapshot : .empty)
        let files = keyed(manifest.entries.filter { !notOnCard.contains($0.key) }
            .map { CardFile(path: $0.value.path, size: $0.value.cardSize) }
            + extraFiles.map { CardFile(path: $0, size: 5) })
        var plan = SyncPlanner.plan(
            selection: chosen, allSelectedIDs: Set((chosen.tracksToSync + chosen.skippedTracks).map(\.id)),
            manifest: manifest, cardFiles: files,
            libraryIDs: selection.isEnabled ? Set(library.map(\.id)) : nil,
            layout: CardLayout(profile: profile),
            albumCovers: AlbumCovers.folderImageRules(profile.albumCovers, on: true), musicEnabled: selection.isEnabled)
        plan.checkForDifferentLibrary()
        plan.cardOnly = CardOnlyFinder.find(allCardFiles: files, manifest: manifest, orphanedEntries: plan.orphanedEntries,
                                            adoptedPaths: plan.adoptions.map(\.path), profile: profile)
        return plan
    }

    // MARK: The rule

    @Test("More than half, and at least 25", arguments: [
        (missing: 24, onCard: 24, stops: false), (25, 25, true), (25, 49, true), (25, 50, false),
        (26, 50, true), (500, 1_000, false), (501, 1_000, true), (499, 1_000, false), (0, 0, false),
    ])
    func rule(missing: Int, onCard: Int, stops: Bool) {
        #expect(DifferentLibrary.applies(missing: missing, onCard: onCard) == stops)
    }

    @Test("In a plan: at half nothing changes, above it the missing songs are removals", arguments: SyncProfiles.all)
    func inPlan(profile: DeviceProfile) {
        let manifest = syncedCard(profile, 60)
        let half = plan(profile, library: (31...60).map { track($0) }, manifest: manifest)
        #expect(!half.isDifferentLibrary && half.orphanedEntries.count == 30 && half.removals.isEmpty)
        #expect(half.cardOnly.count == 30)

        let above = plan(profile, library: (32...60).map { track($0) }, manifest: manifest)
        #expect(above.isDifferentLibrary && above.orphanedEntries.isEmpty && above.cardOnly.isEmpty)
        #expect(Set(above.removals.map(\.trackID)) == Set((1...31).map { "S\($0)" }))
        #expect(above.removals.allSatisfy { $0.reason == .notInLibrary })
    }

    @Test("Songs no longer on the card don't count", arguments: SyncProfiles.all)
    func onlyWhatsStillThere(profile: DeviceProfile) {
        // 30 missing from Music, but 6 of those are off the card already.
        let result = plan(profile, library: (31...40).map { track($0) }, manifest: syncedCard(profile, 40),
                          notOnCard: Set((1...6).map { "S\($0)" }))
        #expect(!result.isDifferentLibrary && result.orphanedEntries.count == 24)
    }

    @Test("Unchecked songs, and songs not chosen, are still in Music", arguments: SyncProfiles.all)
    func unchecked(profile: DeviceProfile) {
        var checkedOnly = SyncSelection()
        checkedOnly.mode = .entireLibrary
        checkedOnly.onlyChecked = true
        let manifest = syncedCard(profile, 60)
        let result = plan(profile, library: (1...60).map { track($0, unchecked: true) }, manifest: manifest,
                          selection: checkedOnly)
        #expect(!result.isDifferentLibrary)
        #expect(result.removals.count == 60 && result.removals.allSatisfy { $0.reason == .unchecked })

        var nothing = SyncSelection()
        nothing.mode = .selectedItems
        nothing.albumIDs = ["none"]
        let unchosen = plan(profile, library: (1...60).map { track($0) }, manifest: manifest, selection: nothing)
        #expect(!unchosen.isDifferentLibrary && unchosen.removals.count == 60)
    }

    @Test("Music off: never", arguments: SyncProfiles.all)
    func musicOff(profile: DeviceProfile) {
        let result = plan(profile, library: [], manifest: syncedCard(profile, 60),
                          selection: SyncSelection(isEnabled: false, mode: .entireLibrary))
        #expect(!result.isDifferentLibrary)
        #expect(result.removals.count == 60 && result.removals.allSatisfy { $0.reason == .musicOff })
    }

    @Test("A new card, even one full of hand-copied music: never", arguments: SyncProfiles.all)
    func newCard(profile: DeviceProfile) {
        let mine = (1...60).map { profile.music("Mine/\($0).mp3") }
        let result = plan(profile, library: [track(1)], manifest: SyncManifest(), extraFiles: mine)
        #expect(!result.isDifferentLibrary && result.removals.isEmpty && result.cardOnly.count == 60)
    }

    @Test("A rebuilt library, with every song under a new ID: it stops, and new songs take the plain names",
          arguments: SyncProfiles.all)
    func rebuiltLibrary(profile: DeviceProfile) {
        let manifest = syncedCard(profile, 30)
        let result = plan(profile, library: (1...30).map { track($0, prefix: "NEW") }, manifest: manifest)
        #expect(result.isDifferentLibrary && result.cardOnly.isEmpty)
        #expect(result.removals.count == 30 && result.copies.count == 30)
        // As Ready to Sync shows it once the button is clicked.
        let options = SyncOptions(applyRemovals: true, largeRemovalConfirmed: true)
        let names = result.reclaimedNames(freed: result.pathsFreed(by: options))
        #expect(Set(names.values) == Set(manifest.entries.values.map(\.path)))
    }

    // MARK: The stop

    @Test("Sync Now and automatic syncs stop for it once, whatever the answers", arguments: SyncProfiles.all)
    func stops(profile: DeviceProfile) {
        let result = plan(profile, library: [track(99)], manifest: syncedCard(profile, 30))
        for answers in [AutoSyncAnswers(), .withoutReview, goAhead] {
            let options = answers.options(cardOnly: result.cardOnly)
            let assessment = SyncSafety.assess(plan: result, health: .healthy, isFirstSync: false,
                                               availableBytes: 10_000_000_000, includeRemovals: options.applyRemovals,
                                               cardOnlyActions: options.cardOnlyActions, on: "card")
            #expect(assessment.needsLargeRemovalConfirmation)
            #expect(AutoSyncPolicy.decide(plan: result, assessment: assessment, answers: answers, on: "card")
                    == .needsReview(["Most songs on the card aren't in the current Music library."]))
        }
    }

    @Test("The space the old songs free counts, so a full card isn't called too small", arguments: SyncProfiles.all)
    func freedSpace(profile: DeviceProfile) {
        let result = plan(profile, library: (1...30).map { track($0, prefix: "NEW") }, manifest: syncedCard(profile, 30))
        let assessment = SyncSafety.assess(plan: result, health: .healthy, isFirstSync: false, availableBytes: 0,
                                           reservedFreeBytes: 0, includeRemovals: true, on: "card")
        #expect(assessment.canApply && assessment.projectedFreeBytes == 0)
    }

    @Test("Its line comes before the one about no playlists, and names the drive")
    func wording() {
        var plan = SyncPlan()
        #expect(plan.libraryStopLines(on: "iPod").isEmpty)
        plan.isDifferentLibrary = true
        plan.missingPlaylists = .files(2)
        #expect(plan.libraryStopLines(on: "iPod") == [
            "Most songs on the iPod aren't in the current Music library.",
            "Music shows no playlists, so this sync would remove 2 playlists from the iPod."])
    }

    // MARK: Sync and Remove

    @Test("Sync and Remove takes every old song and its cover, and nothing copied by hand", arguments: SyncProfiles.all)
    func syncAndRemove(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile); defer { card.cleanUp() }
        let mac = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: mac) }
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let source = mac.appending(path: "new.mp3")
        try Data(count: 1_000).write(to: source)

        // The card: 30 synced songs, one of them converted and one in an
        // album of its own with QueueSync's cover, and two files copied by
        // hand, one of them in the synced songs' folder.
        var manifest = syncedCard(profile, 30)
        manifest.entries["S2"]?.outputFormat = .mp3
        manifest.entries["S2"]?.outputBitrate = 256
        let folder = (try #require(manifest.entries["S1"]).path as NSString).deletingLastPathComponent
        let other = makeCopyableTrack(id: "S30", title: "Song 30", album: "Other", number: 30)
        let otherPath = CardLayout(profile: profile).preferredPath(for: other)
        manifest.entries["S30"] = makeEntry(otherPath)
        let cover = "\((otherPath as NSString).deletingLastPathComponent)/cover.jpg"
        manifest.albumCovers = [cover: SyncManifest.CoverEntry(sourceKey: "S30", writtenAt: .now)]
        let byHand = [profile.music("Mine/Mine.mp3"), "\(folder)/My Own.mp3"]
        for path in manifest.entries.values.map(\.path) + byHand + [cover] {
            let url = card.root.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(count: 1_000).write(to: url)
        }
        try manifest.save(to: card.fileSystem)

        // The other library: Song 1 under a new ID, and nothing else.
        let new = makeCopyableTrack(id: "NEW1", title: "Song 1", number: 1, fileURL: source)
        let result = plan(profile, library: [new], manifest: manifest, extraFiles: byHand)
        #expect(result.isDifferentLibrary)
        #expect(Set(result.cardOnly.map(\.path)) == Set(byHand))
        #expect(result.cardOnly.allSatisfy { $0.origin == .unmanaged })

        // What the button does (`SyncPreviewView.continueApplying`).
        var options = SyncOptions.removingWhatsNoLongerSynced
        options.largeRemovalConfirmed = true
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: result, manifest: manifest, options: options) { _ in }
        #expect(report.succeeded && report.removed == 30 && report.added == 1)

        let saved = try SyncManifest.load(from: card.fileSystem)
        #expect(saved.entries.mapValues(\.path) == ["NEW1": CardLayout(profile: profile).preferredPath(for: new)])
        let left = CardScanner.scan(folder: profile.musicFolderName, on: card.fileSystem)
            .values.map(\.path).filter { $0.hasSuffix(".mp3") }
        #expect(Set(left) == Set(byHand + saved.entries.values.map(\.path)))

        #expect(!FileManager.default.fileExists(atPath: card.root.appending(path: cover).path))

        // The next sync has nothing to ask.
        let next = plan(profile, library: [new], manifest: saved, extraFiles: byHand)
        #expect(!next.isDifferentLibrary && next.removals.isEmpty && next.copies.isEmpty)
    }
}
