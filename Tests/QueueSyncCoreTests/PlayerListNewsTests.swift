//
//  PlayerListNewsTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  The notifications about a new player list (#384): which players count as
//  added, what counts as gained by the user's own players, and every text.
//  Also that a player gaining podcasts gets its Podcasts tab, turned off.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("News in a new player list")
struct PlayerListNewsTests {

    private static let q2 = BuiltInPlayers.shanlingQ2
    private static let r1 = BuiltInPlayers.hibyR1

    private static func player(_ name: String) -> PlayerDefinition {
        var player = q2
        player.id = PlayerID(rawValue: "maker." + name.lowercased().filter { $0.isLetter || $0.isNumber })
        player.identity.fullName = name
        return player
    }

    /// A card with only music on: a Q2 on Q2 Pod, which holds every kind.
    private static func card(_ change: (inout KnownDevice) -> Void = { _ in }) -> KnownDevice {
        var card = KnownDevice(volumeUUID: "U", name: "PLAYER", playerID: .shanlingQ2, firmwareID: .q2Pod,
                               bookmarkData: Data(), addedDate: .distantPast, hasCompletedFirstSync: true)
        var music = SyncSelection(); music.isEnabled = true
        card.selection = music
        change(&card)
        return card
    }

    /// The player before it gained `kinds`: no firmware holds them.
    private static func without(_ kinds: Set<ContentKind>, _ player: PlayerDefinition) -> PlayerDefinition {
        edited(player) { features in
            if kinds.contains(.audiobooks) { features.audiobooks = nil }
            if kinds.contains(.podcasts) { features.podcasts = nil }
            if kinds.contains(.photos) { features.photos = nil }
        }
    }

    private static func edited(_ player: PlayerDefinition, _ edit: (inout Features) -> Void) -> PlayerDefinition {
        var player = player
        edit(&player.baseFeatures)
        for index in player.firmwares.indices { edit(&player.firmwares[index].features) }
        return player
    }

    /// What the Q2 gained, when a list adds `kinds` to it.
    private static func gained(_ kinds: Set<ContentKind>, cards: [KnownDevice] = [card()]) -> [PlayerListNews.Gain] {
        PlayerListNews(old: [without(kinds, q2), r1], new: [q2, r1], cards: cards).gained
    }

    // MARK: Added players

    @Test("Added players, in the list's order; the same list again brings nothing")
    func added() {
        let new = [Self.q2, Self.player("Mechen M30"), Self.r1, Self.player("Lotoo PAW Pico")]
        let news = PlayerListNews(old: [Self.q2, Self.r1], new: new, cards: [Self.card()])
        #expect(news.added == ["Mechen M30", "Lotoo PAW Pico"] && news.gained.isEmpty)
        let again = PlayerListNews(old: new, new: new, cards: [Self.card()])
        #expect(again.added.isEmpty && again.gained.isEmpty)
        #expect(again.addedNotification == nil && again.gainedNotification == nil)
    }

    @Test("A retired player isn't news")
    func retired() {
        var gone = Self.player("Old Player")
        gone.retired = true
        #expect(PlayerListNews(old: [Self.q2], new: [Self.q2, gone], cards: []).added.isEmpty)
    }

    // MARK: What the user's own players gained

    @Test("Audiobooks, podcasts and photos count, in that order")
    func kinds() {
        #expect(Self.gained([.audiobooks]) == [.init(player: "Shanling Q2", kinds: [.audiobooks])])
        #expect(Self.gained([.podcasts]) == [.init(player: "Shanling Q2", kinds: [.podcasts])])
        #expect(Self.gained([.photos]) == [.init(player: "Shanling Q2", kinds: [.photos])])
        #expect(Self.gained([.photos, .podcasts, .audiobooks])
                == [.init(player: "Shanling Q2", kinds: [.audiobooks, .podcasts, .photos])])
    }

    @Test("Losing a kind, or any other change, isn't news")
    func otherChanges() {
        func news(_ new: PlayerDefinition) -> PlayerListNews {
            PlayerListNews(old: [Self.q2], new: [new], cards: [Self.card()])
        }
        #expect(news(Self.without([.podcasts], Self.q2)).gained.isEmpty)
        let other = Self.edited(Self.q2) {
            $0.music?.playableFormats = [.mp3]
            $0.playlists?.maximumCount = 7
            $0.albumCovers?.maximumPixels = 123
            $0.photos?.outputSize = PixelSize(width: 12, height: 34)
            $0.podcasts?.folderName = "Shows"
        }
        #expect(other != Self.q2)
        #expect(news(other).gained.isEmpty && news(other).gainedNotification == nil)
    }

    @Test("A kind already turned on for the card isn't news")
    func alreadyOn() {
        let on = Self.card {
            var shows = PodcastSelection(); shows.isEnabled = true
            $0.podcasts = shows
        }
        #expect(Self.gained([.podcasts], cards: [on]).isEmpty)
        #expect(Self.gained([.podcasts, .photos], cards: [on]) == [.init(player: "Shanling Q2", kinds: [.photos])])
        // Off on another card of the same player: there's something to turn on.
        #expect(Self.gained([.podcasts], cards: [on, Self.card()]) == [.init(player: "Shanling Q2", kinds: [.podcasts])])
    }

    @Test("Only on the firmware the card uses")
    func firmware() {
        let stock = Self.card { $0.firmwareID = .stock }
        // Only Q2 Pod holds them.
        #expect(Self.gained([.podcasts], cards: [stock]).isEmpty)
        #expect(Self.gained([.podcasts], cards: [stock, Self.card()]).count == 1)
        // One the lists don't know.
        #expect(Self.gained([.podcasts], cards: [Self.card { $0.firmwareID = "gone" }]).isEmpty)
    }

    @Test("Only players set up on this Mac, each named once; a forgotten or custom one isn't news")
    func owned() {
        #expect(Self.gained([.podcasts], cards: []).isEmpty)
        #expect(Self.gained([.podcasts], cards: [Self.card { $0.playerID = "custom.mine" }]).isEmpty)
        #expect(Self.gained([.podcasts], cards: [Self.card { $0.playerID = Self.r1.id; $0.firmwareID = .stock }]).isEmpty)
        #expect(Self.gained([.podcasts], cards: [Self.card(), Self.card { $0.volumeName = "SECOND" }]).count == 1)
    }

    @Test("A player that's new in the list gains nothing, even with a card set up")
    func newPlayer() {
        let news = PlayerListNews(old: [Self.r1], new: [Self.q2, Self.r1], cards: [Self.card()])
        #expect(news.added == ["Shanling Q2"] && news.gained.isEmpty)
    }

    // MARK: On the player's page

    @Test("A player that gains podcasts gets its Podcasts tab, with podcasts off and nothing else changed")
    func podcastsTab() throws {
        let card = Self.card()
        let old = Self.without([.podcasts], Self.q2)
        let was = try #require(card.profile(in: PlayerCatalog.withCustom([], builtIn: [old])))
        let now = try #require(card.profile(in: PlayerCatalog.withCustom([], builtIn: [Self.q2])))
        #expect(DeviceTab.tabs(for: was) == [.general, .content(.music), .content(.audiobooks), .content(.photos)])
        #expect(DeviceTab.tabs(for: now)
                == [.general, .content(.music), .content(.audiobooks), .content(.podcasts), .content(.photos)])

        #expect(!card.syncSettings.podcasts.isEnabled)
        #expect(ContentKind.allCases.filter { $0.syncs(card.syncSettings, on: was) } == [.music])
        #expect(ContentKind.allCases.filter { $0.syncs(card.syncSettings, on: now) } == [.music])

        // Every stored value of the profile, except those about podcasts.
        let about: Set = ["podcasts", "kindsOnAnyFirmware", "firmwaresHoldingKind", "kindFoldersOnOtherFirmwares"]
        let changed = zip(Mirror(reflecting: was).children, Mirror(reflecting: now).children).filter { before, after in
            guard let a = before.value as? AnyHashable, let b = after.value as? AnyHashable else { return true }
            return a != b
        }
        #expect(Set(changed.compactMap(\.0.label)).isSubset(of: about))
        for kind in ContentKind.allCases where kind != .podcasts {
            #expect(was.firmwaresHoldingKind[kind] == now.firmwaresHoldingKind[kind])
            #expect(was.kindFoldersOnOtherFirmwares[kind] == now.kindFoldersOnOtherFirmwares[kind])
        }
    }

    // MARK: The words

    /// The two notifications' texts for some added players, and some of the
    /// user's own with what they gained.
    private func news(added: [String] = [], gained: [(String, Set<ContentKind>)] = []) -> PlayerListNews {
        let owned = gained.map { Self.player($0.0) }
        return PlayerListNews(old: zip(owned, gained).map { Self.without($1.1, $0) },
                              new: owned + added.map(Self.player),
                              cards: owned.map { player in Self.card { $0.playerID = player.id } })
    }

    private func addedText(_ names: String...) -> [String] {
        news(added: names).addedNotification.map { [$0.title, $0.body] } ?? []
    }

    private func gainedText(_ gained: (String, Set<ContentKind>)...) -> [String] {
        news(gained: gained).gainedNotification.map { [$0.title, $0.body] } ?? []
    }

    @Test("Added: up to two names, then how many more")
    func addedWords() {
        #expect(addedText("Mechen M30") == ["New Player in QueueSync", "Mechen M30"])
        #expect(addedText("Mechen M30", "Lotoo PAW Pico")
                == ["New Players in QueueSync", "Mechen M30 and Lotoo PAW Pico"])
        #expect(addedText("Mechen M30", "Lotoo PAW Pico", "A")
                == ["New Players in QueueSync", "Mechen M30, Lotoo PAW Pico and 1 more"])
        #expect(addedText("Mechen M30", "Lotoo PAW Pico", "A", "B", "C", "D")
                == ["New Players in QueueSync", "Mechen M30, Lotoo PAW Pico and 4 more"])
    }

    @Test("One player gained something")
    func gainedWords() {
        #expect(gainedText(("HiBy R1", [.podcasts]))
                == ["New for Your HiBy R1", "QueueSync can now sync podcasts to it. Turn them on in its Podcasts tab."])
        #expect(gainedText(("HiBy R1", [.audiobooks]))
                == ["New for Your HiBy R1", "QueueSync can now sync audiobooks to it. Turn them on in its Audiobooks tab."])
        #expect(gainedText(("HiBy R1", [.photos]))
                == ["New for Your HiBy R1", "QueueSync can now sync photos to it. Turn them on in its Photos tab."])
        #expect(gainedText(("HiBy R1", [.audiobooks, .podcasts]))
                == ["New for Your HiBy R1",
                    "QueueSync can now sync audiobooks and podcasts to it. Turn them on in its Audiobooks and Podcasts tabs."])
        #expect(gainedText(("HiBy R1", [.audiobooks, .podcasts, .photos]))
                == ["New for Your HiBy R1",
                    "QueueSync can now sync audiobooks, podcasts and photos to it. "
                        + "Turn them on in its Audiobooks, Podcasts and Photos tabs."])
    }

    @Test("Several players gained the same")
    func sameWords() {
        #expect(gainedText(("Shanling Q2", [.podcasts]), ("HiBy R1", [.podcasts]))
                == ["New for Your Players",
                    "QueueSync can now sync podcasts to your Shanling Q2 and HiBy R1. Turn them on in their Podcasts tabs."])
        #expect(gainedText(("Shanling Q2", [.podcasts, .photos]), ("HiBy R1", [.podcasts, .photos]))
                == ["New for Your Players",
                    "QueueSync can now sync podcasts and photos to your Shanling Q2 and HiBy R1. "
                        + "Turn them on in their Podcasts and Photos tabs."])
        #expect(gainedText(("Shanling Q2", [.podcasts]), ("HiBy R1", [.podcasts]), ("A", [.podcasts]), ("B", [.podcasts]))
                == ["New for Your Players",
                    "QueueSync can now sync podcasts to your Shanling Q2, HiBy R1 and 2 more. Turn them on in their Podcasts tabs."])
    }

    @Test("Several players gained different things")
    func differentWords() {
        #expect(gainedText(("HiBy R1", [.podcasts]), ("Shanling Q2", [.photos]))
                == ["New for Your Players",
                    "QueueSync can now sync podcasts to your HiBy R1 and photos to your Shanling Q2. "
                        + "Turn them on in their Podcasts and Photos tabs."])
        #expect(gainedText(("HiBy R1", [.podcasts]), ("Shanling Q2", [.photos]), ("A", [.audiobooks]))
                == ["New for Your Players",
                    "QueueSync can now sync podcasts to your HiBy R1, photos to your Shanling Q2 and audiobooks to your A. "
                        + "Turn them on in their Audiobooks, Podcasts and Photos tabs."])
    }

    @Test("A list that brings both has both, each with only its own words")
    func bothWords() throws {
        let both = news(added: ["Mechen M30"], gained: [("HiBy R1", [.podcasts])])
        let added = try #require(both.addedNotification)
        let gained = try #require(both.gainedNotification)
        #expect(added.title == "New Player in QueueSync" && added.body == "Mechen M30")
        #expect(gained.title == "New for Your HiBy R1"
                && gained.body == "QueueSync can now sync podcasts to it. Turn them on in its Podcasts tab.")
        #expect(news(added: ["Mechen M30"]).gainedNotification == nil)
        #expect(news(gained: [("HiBy R1", [.podcasts])]).addedNotification == nil)
    }
}
