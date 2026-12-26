//
//  PlayerListNewsTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  The notification about a new player list (#384): which players count as
//  added, which changes to the user's own players count, and every text.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("News in a new player list")
struct PlayerListNewsTests {

    private static let q2 = BuiltInPlayers.shanlingQ2
    private static let r1 = BuiltInPlayers.hibyR1

    private static func player(_ name: String) -> PlayerDefinition {
        var player = r1
        player.id = PlayerID(rawValue: "maker." + name.lowercased().filter(\.isLetter))
        player.identity.fullName = name
        return player
    }

    /// A Q2 card with everything turned on, on Q2 Pod.
    private static func card(_ change: (inout KnownDevice) -> Void = { _ in }) -> KnownDevice {
        var card = KnownDevice(volumeUUID: "U", name: "PLAYER", playerID: .shanlingQ2, firmwareID: .q2Pod,
                               bookmarkData: Data(), addedDate: .distantPast, hasCompletedFirstSync: true)
        var music = SyncSelection(); music.isEnabled = true
        var books = AudiobookSelection(); books.isEnabled = true
        var shows = PodcastSelection(); shows.isEnabled = true
        var photos = PhotoSelection(); photos.isEnabled = true
        (card.selection, card.audiobooks, card.podcasts, card.photos) = (music, books, shows, photos)
        change(&card)
        return card
    }

    private static func r1Card() -> KnownDevice {
        card { $0.playerID = r1.id; $0.firmwareID = r1.firmwares[0].id }
    }

    /// The names of the user's players that changed, with one Q2 entry edited
    /// in every firmware and in its base.
    private static func changed(cards: [KnownDevice] = [card()], _ edit: (inout Features) -> Void) -> [String] {
        PlayerListNews(old: [q2, r1], new: [edited(q2, edit), r1], cards: cards).changed
    }

    private static func edited(_ player: PlayerDefinition, _ edit: (inout Features) -> Void) -> PlayerDefinition {
        var player = player
        edit(&player.baseFeatures)
        for index in player.firmwares.indices { edit(&player.firmwares[index].features) }
        return player
    }

    // MARK: Added players

    @Test("Added players, in the list's order; the same list again brings nothing")
    func added() {
        let new = [Self.q2, Self.player("Mechen M30"), Self.r1, Self.player("Lotoo PAW Pico")]
        let news = PlayerListNews(old: [Self.q2, Self.r1], new: new, cards: [Self.card()])
        #expect(news.added == ["Mechen M30", "Lotoo PAW Pico"] && news.changed.isEmpty)
        let again = PlayerListNews(old: new, new: new, cards: [Self.card()])
        #expect(again.added.isEmpty && again.changed.isEmpty && again.notification == nil)
    }

    @Test("A retired player isn't news")
    func retired() {
        var gone = Self.player("Old Player")
        gone.retired = true
        #expect(PlayerListNews(old: [Self.q2], new: [Self.q2, gone], cards: []).added.isEmpty)
    }

    // MARK: Changes to the user's own players

    @Test("What a sync reads counts")
    func counted() {
        let name = ["Shanling Q2"]
        #expect(Self.changed { $0.music?.playableFormats = [.mp3] } == name)
        #expect(Self.changed { $0.music?.limits = AudioLimits(maximumSampleRate: 48_000) } == name)
        #expect(Self.changed { $0.playlists?.format.lineEnding = "\r" } == name)
        #expect(Self.changed { $0.playlists?.maximumCount = 7 } == name)
        #expect(Self.changed { $0.albumCovers?.maximumPixels = 123 } == name)
        #expect(Self.changed { $0.photos?.outputSize = PixelSize(width: 12, height: 34) } == name)
        var roomier = Self.q2
        roomier.storage.reservedFreeBytes += 1
        #expect(PlayerListNews(old: [Self.q2], new: [roomier], cards: [Self.card()]).changed == name)
    }

    @Test("Sources, names, steps, notes and warnings don't count")
    func notCounted() {
        var other = Self.q2
        other.sources = []
        other.identity.symbolName = "circle"
        other.unknownFields["note"] = .string("x")
        for index in other.firmwares.indices {
            other.firmwares[index].instructions = Instructions()
            other.firmwares[index].featureFacts = [:]
        }
        #expect(other != Self.q2)
        #expect(PlayerListNews(old: [Self.q2], new: [other], cards: [Self.card()]).changed.isEmpty)
        #expect(Self.changed { $0.playlists?.format.isVerifiedOnDevice.toggle() } == [])
        #expect(Self.changed { $0.audiobooks?.longFileWarningSeconds = 5 } == [])
        #expect(Self.changed { $0.photos?.maximumPerAlbum = 5 } == [])
    }

    @Test("A folder or playlist type the next sync couldn't use isn't announced, even beside another change")
    func moved() {
        func alsoFormats(_ features: inout Features) { features.music?.playableFormats = [.mp3] }
        #expect(Self.changed { $0.music?.folderName = "Songs"; alsoFormats(&$0) } == [])
        #expect(Self.changed { $0.playlists?.folderName = "Lists"; alsoFormats(&$0) } == [])
        #expect(Self.changed { $0.playlists?.format.fileExtension = "pls"; alsoFormats(&$0) } == [])
        #expect(Self.changed { $0.audiobooks?.folderName = "Books"; alsoFormats(&$0) } == [])
        var state = Self.edited(Self.q2, alsoFormats)
        state.storage.stateFolderName = ".other"
        #expect(PlayerListNews(old: [Self.q2], new: [state], cards: [Self.card()]).changed.isEmpty)
    }

    @Test("Only what's turned on for the card counts")
    func turnedOff() {
        let noPhotos = Self.card { $0.photos?.isEnabled = false }
        #expect(Self.changed(cards: [noPhotos]) { $0.photos?.outputSize = PixelSize(width: 1, height: 1) } == [])
        let noMusic = Self.card { $0.selection?.isEnabled = false }
        #expect(Self.changed(cards: [noMusic]) { $0.playlists?.maximumCount = 7 } == [])
        let noCovers = Self.card { $0.albumCovers = false }
        #expect(Self.changed(cards: [noCovers]) { $0.albumCovers?.maximumPixels = 9 } == [])
        let nothing = Self.card { $0.selection = nil; $0.audiobooks = nil; $0.podcasts = nil; $0.photos = nil }
        #expect(Self.changed(cards: [nothing]) { $0.music?.playableFormats = [.mp3] } == [])
    }

    @Test("A kind the player gains waits to be turned on; one it loses counts")
    func kinds() {
        func without(_ player: PlayerDefinition) -> PlayerDefinition {
            Self.edited(player) { $0.podcasts = nil }
        }
        let off = Self.card { $0.podcasts = nil }
        #expect(PlayerListNews(old: [without(Self.q2)], new: [Self.q2], cards: [off]).changed.isEmpty)
        #expect(PlayerListNews(old: [Self.q2], new: [without(Self.q2)], cards: [Self.card()]).changed == ["Shanling Q2"])
    }

    @Test("Only players set up on this Mac, each named once, on the firmware their card runs")
    func owned() {
        #expect(Self.changed(cards: []) { $0.music?.playableFormats = [.mp3] } == [])
        #expect(Self.changed(cards: [Self.r1Card()]) { $0.music?.playableFormats = [.mp3] } == [])
        #expect(Self.changed(cards: [Self.card(), Self.card { $0.name = "SECOND" }]) { $0.music?.playableFormats = [.mp3] }
                == ["Shanling Q2"])
        // Another firmware's entry changed.
        var other = Self.q2
        for index in other.firmwares.indices where other.firmwares[index].id != .q2Pod {
            other.firmwares[index].features.music = MusicFeature(folderName: "Music", playableFormats: [.mp3])
        }
        #expect(other != Self.q2)
        #expect(PlayerListNews(old: [Self.q2], new: [other], cards: [Self.card()]).changed.isEmpty)
    }

    @Test("A custom player is in neither list")
    func custom() {
        let own = Self.card { $0.playerID = "custom.mine" }
        #expect(Self.changed(cards: [own]) { $0.music?.playableFormats = [.mp3] } == [])
    }

    // MARK: The words

    /// The text for some added and changed players.
    private func text(added: [String] = [], changed: [String] = []) -> [String] {
        let owned = changed.map(Self.player)
        let cards = owned.map { player in Self.card { $0.playerID = player.id; $0.firmwareID = player.firmwares[0].id } }
        let news = PlayerListNews(old: owned,
                                  new: owned.map { Self.edited($0) { $0.music?.playableFormats = [.mp3] } } + added.map(Self.player),
                                  cards: cards)
        return news.notification.map { [$0.title, $0.body] } ?? []
    }

    @Test("Added: up to two names, then how many more")
    func addedWords() {
        #expect(text(added: ["Mechen M30"]) == ["New Player in QueueSync", "Mechen M30"])
        #expect(text(added: ["Mechen M30", "Lotoo PAW Pico"])
                == ["New Players in QueueSync", "Mechen M30 and Lotoo PAW Pico"])
        #expect(text(added: ["Mechen M30", "Lotoo PAW Pico", "A"])
                == ["New Players in QueueSync", "Mechen M30, Lotoo PAW Pico and 1 more"])
        #expect(text(added: ["Mechen M30", "Lotoo PAW Pico", "A", "B", "C", "D"])
                == ["New Players in QueueSync", "Mechen M30, Lotoo PAW Pico and 4 more"])
    }

    @Test("Your players changed")
    func changedWords() {
        #expect(text(changed: ["Shanling Q2"]) == ["Changes for Your Shanling Q2", "The next sync uses them."])
        #expect(text(changed: ["Shanling Q2", "HiBy R1"])
                == ["Changes for Your Players", "Shanling Q2 and HiBy R1. The next sync uses them."])
        #expect(text(changed: ["Shanling Q2", "HiBy R1", "A", "B"])
                == ["Changes for Your Players", "Shanling Q2, HiBy R1 and 2 more. The next sync uses them."])
    }

    @Test("Both")
    func bothWords() {
        #expect(text(added: ["Mechen M30"], changed: ["Shanling Q2"])
                == ["New Player in QueueSync", "Mechen M30. Also changes for your Shanling Q2."])
        #expect(text(added: ["Mechen M30", "Lotoo PAW Pico"], changed: ["Shanling Q2", "HiBy R1"])
                == ["New Players in QueueSync", "Mechen M30 and Lotoo PAW Pico. Also changes for your players."])
        #expect(text().isEmpty)
    }
}
