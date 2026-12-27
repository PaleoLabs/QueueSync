//
//  Q2SyncChoicesTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Bringing over a card's choices from Q2 Sync, and the first sync of a card
//  that was already synced waiting for a look.
//
//  SAFETY
//  Uses only temporary folders and made-up settings, written in the shape
//  Q2 Sync 0.5.0 saves. Q2 Sync's real folder is never opened.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Choices from Q2 Sync")
struct Q2SyncChoicesTests {

    /// Two cards: one with every kind chosen, one that only ever synced music
    /// and was saved before the other tabs existed.
    private static let saved = """
    {"ignoredVolumeUUIDs":["OTHER"],"knownDevices":[
      {"volumeUUID":"CARD-1","name":"MYQ2","firmware":"q2Pod","bookmarkData":"AQID","addedDate":0,
       "hasCompletedFirstSync":true,"autoSync":"automatic","albumCovers":false,
       "selection":{"isEnabled":true,"mode":"selectedItems","artistIDs":["artist:adele"],
                    "albumIDs":["album:radiohead|ok computer"],"genreIDs":["genre:rock"],"playlistIDs":["AAAA","BBBB"]},
       "audiobooks":{"isEnabled":true,"includesAll":true},
       "podcasts":{"isEnabled":true},
       "photos":{"isEnabled":true,"includesAll":true}},
      {"volumeUUID":"CARD-2","name":"OLD","firmware":"stock","bookmarkData":"","addedDate":0,
       "hasCompletedFirstSync":true,"selection":{"mode":"entireLibrary"}}]}
    """

    private func withFolder(_ contents: String?, _ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "q2sync-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        if let contents { try Data(contents.utf8).write(to: folder.appending(path: Q2SyncChoices.fileName)) }
        try body(folder)
    }

    @Test("Every tab's choices come over for the card being set up")
    func everyKind() throws {
        try withFolder(Self.saved) { folder in
            let choices = try own(try Q2SyncChoices.find(cardUUID: "CARD-1", in: folder))
            #expect(choices.music.mode == .selectedItems)
            #expect(choices.music.artistIDs == ["artist:adele"])
            #expect(choices.music.albumIDs == ["album:radiohead|ok computer"])
            #expect(choices.music.genreIDs == ["genre:rock"])
            #expect(choices.music.playlistIDs == ["AAAA", "BBBB"])
            #expect(choices.audiobooks.isEnabled && choices.audiobooks.includesAll)
            #expect(choices.podcasts.isEnabled)
            #expect(choices.photos.isEnabled && choices.photos.includesAll)
        }
    }

    @Test("Kinds Q2 Sync never saved start off, as in Q2 Sync")
    func olderCard() throws {
        try withFolder(Self.saved) { folder in
            let choices = try own(try Q2SyncChoices.find(cardUUID: "CARD-2", in: folder))
            #expect(choices.music.isEnabled && choices.music.mode == .entireLibrary)
            #expect(!choices.audiobooks.isEnabled && !choices.podcasts.isEnabled && !choices.photos.isEnabled)
        }
    }

    @Test("A card whose music choices Q2 Sync never saved starts with Music off, like a new card")
    func neverSavedMusic() throws {
        try withFolder(#"{"knownDevices":[{"volumeUUID":"CARD-4","audiobooks":{"isEnabled":true}}]}"#) { folder in
            let choices = try own(try Q2SyncChoices.find(cardUUID: "CARD-4", in: folder))
            #expect(!choices.music.isEnabled && choices.music.isEmpty)
            #expect(choices.audiobooks.isEnabled)
        }
    }

    /// The choices found without asking which card's to use.
    private func own(_ found: Q2SyncChoices.Found) throws -> DeviceSyncSettings {
        guard case .choices(let choices) = found else { throw CocoaError(.fileReadUnknown) }
        return choices
    }

    @Test("An erased card has a new UUID: the only saved card's choices are used (#388)")
    func unknownCardOneSaved() throws {
        let one = #"{"knownDevices":[{"volumeUUID":"CARD-1","name":"MYQ2","selection":{"mode":"entireLibrary"}}]}"#
        try withFolder(one) { folder in
            let choices = try own(try Q2SyncChoices.find(cardUUID: "NEW", in: folder))
            #expect(choices.music.isEnabled && choices.music.mode == .entireLibrary)
        }
    }

    @Test("An erased card and several saved ones: they're offered by name, each with its own choices (#388)")
    func unknownCardSeveralSaved() throws {
        try withFolder(Self.saved) { folder in
            guard case .several(let cards) = try Q2SyncChoices.find(cardUUID: "NEW", in: folder) else {
                Issue.record("Several cards weren't offered")
                return
            }
            #expect(cards.map(\.id) == ["CARD-1", "CARD-2"])
            #expect(cards.map(\.title) == ["MYQ2", "OLD"])
            let first = try own(try Q2SyncChoices.find(cardUUID: "CARD-1", in: folder))
            #expect(cards[0].choices == first)
            #expect(cards[1].choices.music.mode == .entireLibrary && !cards[1].choices.photos.isEnabled)
        }
    }

    @Test("Saved cards with the same name also say when they were set up (#388)")
    func sameNames() throws {
        let twins = """
        {"knownDevices":[{"volumeUUID":"A","name":"Q2","addedDate":0},{"volumeUUID":"B","name":"Q2","addedDate":86400000},
                         {"volumeUUID":"C","name":""},{"volumeUUID":"D","name":"OTHER","addedDate":0}]}
        """
        try withFolder(twins) { folder in
            guard case .several(let cards) = try Q2SyncChoices.find(cardUUID: "NEW", in: folder) else {
                Issue.record("Several cards weren't offered")
                return
            }
            #expect(cards[0].title.hasPrefix("Q2 (set up ") && cards[1].title.hasPrefix("Q2 (set up "))
            #expect(cards[0].title != cards[1].title)
            #expect(cards[2].title == "Untitled" && cards[3].title == "OTHER")
        }
    }

    @Test("Q2 Sync has no card saved: no choices")
    func noCardSaved() throws {
        try withFolder(#"{"knownDevices":[]}"#) { folder in
            let found = try Q2SyncChoices.find(cardUUID: "NEW", in: folder)
            #expect(found == Q2SyncChoices.Found.none)
        }
    }

    @Test("No settings: nothing to offer. A damaged file: an error, not empty choices")
    func missingOrDamaged() throws {
        try withFolder(nil) { folder in
            #expect(!Q2SyncChoices.exist(in: folder))
        }
        try withFolder("{") { folder in
            #expect(Q2SyncChoices.exist(in: folder))
            #expect(throws: (any Error).self) { try Q2SyncChoices.find(cardUUID: "CARD-1", in: folder) }
        }
    }

    @Test("A new card starts with the choices, and nothing else of Q2 Sync's; it still counts as never synced")
    func savedInNewRecord() throws {
        try withFolder(Self.saved) { folder in
            let choices = try own(try Q2SyncChoices.find(cardUUID: "CARD-1", in: folder))
            let ours = folder.appending(path: "ours")
            try DeviceStore(directory: ours).rememberAccess(uuid: "CARD-1", name: "MYQ2", playerID: .shanlingQ2,
                                                            firmwareID: .q2Stock, bookmarkData: Data([1]),
                                                            startingWith: choices)
            let card = try #require(DeviceStore(directory: ours).device(withUUID: "CARD-1"))
            #expect(card.syncSettings == choices)
            #expect(card.firmwareID == .q2Stock)
            #expect(card.autoSync == nil && card.albumCovers == nil)
            #expect(!card.hasCompletedFirstSync)
        }
    }

    @Test("A card already set up keeps its own choices")
    func keptRecordKeepsChoices() throws {
        try withFolder(Self.saved) { folder in
            let choices = try own(try Q2SyncChoices.find(cardUUID: "CARD-1", in: folder))
            let store = DeviceStore(directory: folder.appending(path: "ours"))
            try store.rememberAccess(uuid: "CARD-1", name: "MYQ2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                     bookmarkData: Data([1]))
            try store.rememberAccess(uuid: "CARD-1", name: "MYQ2", playerID: .shanlingQ2, firmwareID: .q2Pod,
                                     bookmarkData: Data([2]), startingWith: choices)
            #expect(store.device(withUUID: "CARD-1")?.selection == nil)
        }
    }

    @Test("Audiobooks, podcasts or photos switched on select Q2 Pod; music alone leaves the firmware")
    func firmwareThatHoldsTheChoices() throws {
        let q2 = try #require(BuiltInPlayers.all.first { $0.id == .shanlingQ2 })
        func firmware(_ choices: DeviceSyncSettings, selected: FirmwareID) -> FirmwareID? {
            Q2SyncChoices.firmware(for: choices, on: q2, selected: selected)
        }
        let off = DeviceSyncSettings(music: SyncSelection(isEnabled: true), audiobooks: AudiobookSelection(),
                                     podcasts: PodcastSelection(), photos: PhotoSelection())
        var books = off; books.audiobooks.isEnabled = true
        var podcasts = off; podcasts.podcasts.isEnabled = true
        var photos = off; photos.photos.isEnabled = true
        for choices in [books, podcasts, photos] {
            #expect(firmware(choices, selected: .q2Stock) == .q2Pod)
            #expect(firmware(choices, selected: .q2Pod) == .q2Pod)
        }
        #expect(firmware(off, selected: .q2Stock) == .q2Stock)
        #expect(firmware(off, selected: .q2Pod) == .q2Pod)
    }

    // MARK: Sync Now on a card that was already synced

    private static let entry = SyncManifest.Entry(path: "Music/A/B/01 C.mp3", sourceSize: 1, sourceModified: nil,
                                                  cardSize: 1, syncedAt: .now, title: "C")

    private func decision(plan: SyncPlan, manifest: SyncManifest, isFirstSync: Bool) -> AutoSyncDecision {
        var assessment = SafetyAssessment()
        assessment.isFirstSync = isFirstSync
        return AutoSyncPolicy.decide(plan: plan, assessment: assessment,
                                     hasRecord: manifest.hasContent, startedByYou: true, on: "card")
    }

    @Test("Sync Now: a first sync shows the list if the card was already synced")
    func syncNowStopsOnFirstSync() {
        var synced = SyncManifest()
        synced.entries = ["x": Self.entry]
        var plan = SyncPlan()
        plan.removals = [RemoveOperation(trackID: "x", entry: Self.entry)]

        guard case .needsReview = decision(plan: plan, manifest: synced, isFirstSync: true) else {
            Issue.record("The first sync of a card with a record didn't stop")
            return
        }
        // Later syncs, and a card nothing was ever synced to, go ahead.
        #expect(decision(plan: plan, manifest: synced, isFirstSync: false) == .apply)
        #expect(decision(plan: plan, manifest: SyncManifest(), isFirstSync: true) == .apply)
        // Nothing to do: nothing to look at.
        #expect(decision(plan: SyncPlan(), manifest: synced, isFirstSync: true) == .nothingToDo)
    }

    @Test("Any kind on the card counts as already synced")
    func hasContent() {
        #expect(!SyncManifest().hasContent)
        var songs = SyncManifest(); songs.entries = ["x": Self.entry]
        var playlists = SyncManifest(); playlists.playlistFiles = ["p": "Mix.m3u"]
        var books = SyncManifest(); books.audiobooks = [:]
        #expect(songs.hasContent && playlists.hasContent)
        #expect(!books.hasContent)
    }
}
