//
//  ComparedPlayerTests.swift
//  QueueSyncCoreTests
//
//  The one player the sidebar's browsers follow (#81): which it is, which
//  browsers show for it, and the line when nothing is turned on.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Compared player")
struct ComparedPlayerTests {

    private func card(_ uuid: String, name: String? = nil) -> KnownDevice {
        KnownDevice(volumeUUID: uuid, name: name ?? "Card-\(uuid)", playerID: .shanlingQ2, firmwareID: .q2Pod,
                    bookmarkData: Data(), addedDate: .now, hasCompletedFirstSync: false)
    }

    private func record(_ uuid: String, at seconds: TimeInterval) -> CardContentsRecord {
        CardContentsRecord(volumeUUID: uuid, manifest: SyncManifest(), checkedAt: Date(timeIntervalSince1970: seconds))
    }

    // MARK: Which player

    @Test("A connected player is compared with, even when another was picked")
    func connectedWins() {
        let known = [card("A"), card("B")]
        let chosen = ComparedPlayer.choose(connected: known[1], savedUUID: "A", known: known,
                                           records: ["A": record("A", at: 2), "B": record("B", at: 1)])
        #expect(chosen?.volumeUUID == "B")
    }

    @Test("With nothing connected, the saved pick is compared with, not the one read last")
    func savedPick() {
        let known = [card("A"), card("B")]
        let chosen = ComparedPlayer.choose(connected: nil, savedUUID: "A", known: known,
                                           records: ["A": record("A", at: 1), "B": record("B", at: 2)])
        #expect(chosen?.volumeUUID == "A")
    }

    @Test("With no pick (or a forgotten one), the player read most recently")
    func fallback() {
        let known = [card("A"), card("B")]
        let records = ["A": record("A", at: 1), "B": record("B", at: 2)]
        #expect(ComparedPlayer.choose(connected: nil, savedUUID: nil, known: known, records: records)?.volumeUUID == "B")
        #expect(ComparedPlayer.choose(connected: nil, savedUUID: "gone", known: known, records: records)?.volumeUUID == "B")
        // No player read yet: nothing to compare with.
        #expect(ComparedPlayer.choose(connected: nil, savedUUID: nil, known: known, records: [:]) == nil)
    }

    @Test("A connected player with no record is still the one compared with")
    func connectedWithoutRecord() {
        // The marks then come from no record, never another player's
        // (`DeviceMonitor.referenceContents`).
        let known = [card("A"), card("B")]
        let chosen = ComparedPlayer.choose(connected: known[1], savedUUID: "A", known: known,
                                           records: ["A": record("A", at: 1)])
        #expect(chosen?.volumeUUID == "B")
    }

    @Test("The picker lists only players that have been read, in setup order")
    func pickable() {
        let known = [card("A"), card("B"), card("C")]
        let listed = ComparedPlayer.pickable(known: known, records: ["C": record("C", at: 1), "A": record("A", at: 2)])
        #expect(listed.map(\.volumeUUID) == ["A", "C"])
    }

    // MARK: Which browsers

    @Test("The sidebar shows only the kinds turned on, Music included, in sidebar order")
    func shownKinds() {
        var device = card("A")
        // A new player: nothing is on (#274).
        #expect(device.shownKinds(in: .builtIn).isEmpty)
        device.selection = SyncSelection(isEnabled: true)
        #expect(device.shownKinds(in: .builtIn) == [.music])
        device.selection = SyncSelection(isEnabled: false)
        #expect(device.shownKinds(in: .builtIn).isEmpty)
        device.podcasts = PodcastSelection(isEnabled: true)
        device.audiobooks = AudiobookSelection(isEnabled: true)
        #expect(device.shownKinds(in: .builtIn) == [.audiobooks, .podcasts])
        device.selection = SyncSelection(isEnabled: true)
        #expect(device.shownKinds(in: .builtIn) == [.music, .audiobooks, .podcasts])
        // No player: no browsers.
        #expect(ComparedPlayer.shownKinds(settings: nil, profile: nil).isEmpty)
    }

    @Test("Audiobooks, Podcasts and Photos show while turned on, but not on a firmware without them",
          arguments: [ContentKind.audiobooks, .podcasts, .photos])
    func kindFollowsSetting(kind: ContentKind) {
        func device(_ on: Bool?) -> KnownDevice {
            var device = card("A")
            switch kind {
            case .audiobooks: device.audiobooks = on.map { AudiobookSelection(isEnabled: $0) }
            case .podcasts: device.podcasts = on.map { PodcastSelection(isEnabled: $0) }
            case .photos: device.photos = on.map { PhotoSelection(isEnabled: $0) }
            case .music: break
            }
            return device
        }
        #expect(!device(nil).shownKinds(in: .builtIn).contains(kind))
        #expect(!device(false).shownKinds(in: .builtIn).contains(kind))
        #expect(device(true).shownKinds(in: .builtIn).contains(kind))
        // Switched on, but the Q2's stock firmware has none of these.
        var stock = device(true)
        stock.firmwareID = .q2Stock
        #expect(!stock.shownKinds(in: .builtIn).contains(kind))
    }

    // MARK: Nothing turned on

    @Test("“Nothing is turned on” names the player's own tabs, and says to plug it in when it's offline")
    func nothingOn() {
        let plugged = ComparedPlayer.nothingOnMessage(name: "HiBy R1", kinds: [.music, .audiobooks, .podcasts],
                                                      isConnected: true)
        #expect(plugged == "Nothing is turned on for HiBy R1. Select it under Players, open its Music, Audiobooks or Podcasts tab, and check “Sync … onto HiBy R1”.")
        let offline = ComparedPlayer.nothingOnMessage(name: "IPOD", kinds: [.music], isConnected: false)
        #expect(offline == "Nothing is turned on for IPOD. Plug it in, select it under Players, then open its Music tab and check “Sync … onto IPOD”.")
    }
}
