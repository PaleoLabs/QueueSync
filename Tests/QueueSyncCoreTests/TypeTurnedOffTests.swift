//
//  TypeTurnedOffTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for what the next sync removes: a type turned off, with or without
//  access to its library (#312), a card's first sync from another Mac with every
//  type off, and the orange note when nothing chosen can be synced (#330). The
//  notes are checked against what the planners really do.
//

import Foundation
import Testing
@testable import QueueSyncCore

private let folder = URL(filePath: "/tmp/none")
private let formats = AudioOutputChooser(playable: [.mp3, .aac], playerName: "Player")
private let fat = FileSizeLimit.fat(on: "card")
private let tooBig = fat.maximumBytes + 1

private func book(_ id: String, by author: String = "Ann", _ availability: TrackAvailability = .available,
                  size: UInt64 = 4, ext: String = "mp3") -> Audiobook {
    Audiobook(id: id, title: id, author: author, durationSeconds: 1,
              parts: [AudiobookPart(fileURL: folder.appending(path: "\(id).\(ext)"), trackNumber: 0, discNumber: 0,
                                    durationSeconds: 1, fileSize: size)],
              availability: availability)
}

private func episode(_ id: String, kind: PodcastEpisodeKind = .audio, state: PodcastPlayState = .unplayed,
                     size: UInt64 = 4, ext: String = "mp3") -> PodcastEpisode {
    PodcastEpisode(id: id, showID: "show", showTitle: "Show", title: id, published: nil,
                   fileURL: folder.appending(path: "\(id).\(ext)"), fileSize: size, kind: kind, playState: state,
                   isProtected: false)
}

private func shows(_ episodes: [PodcastEpisode]) -> [PodcastShow] {
    [PodcastShow(id: "show", title: "Show", author: nil, episodes: episodes)]
}

/// The record of a card with these books and episodes on it.
private func synced(books: [String] = [], episodes: [String] = []) -> SyncManifest {
    var manifest = SyncManifest()
    manifest.audiobooks = Dictionary(uniqueKeysWithValues: books.map { id in
        let file = AudiobookFileRecord(path: "Audiobooks/\(id)/\(id).mp3", sourceSize: 4, cardSize: 4, syncedAt: .now)
        return (id, AudiobookRecord(folder: "Audiobooks/\(id)", title: id, files: [file]))
    })
    manifest.podcasts = Dictionary(uniqueKeysWithValues: episodes.map { id in
        (id, PodcastEpisodeRecord(path: "Podcasts/Show/\(id).mp3", showID: "show", showTitle: "Show", title: id,
                                  sourceSize: 4, cardSize: 4, syncedAt: .now))
    })
    return manifest
}

/// Every recorded book and episode, still on the card.
private func listing(of manifest: SyncManifest) -> CardFolderListing {
    let paths = (manifest.audiobooks ?? [:]).values.flatMap(\.files).map(\.path)
        + (manifest.podcasts ?? [:]).values.map(\.path)
    var listing = CardFolderListing()
    for path in paths { listing.files[CardLayout.caseKey(path)] = CardFile(path: path, size: 4) }
    return listing
}

private func planBooks(_ books: [Audiobook], _ selection: AudiobookSelection, _ manifest: SyncManifest,
                       limit: FileSizeLimit? = nil) -> AudiobookPlan {
    var formats = formats
    formats.fileSizeLimit = limit
    return AudiobookPlanner.plan(books: books, selection: selection, manifest: manifest, card: listing(of: manifest),
                                 folderName: "Audiobooks", nameBytes: 255, formats: formats)
}

private func planEpisodes(_ episodes: [PodcastEpisode], _ selection: PodcastSelection, _ manifest: SyncManifest,
                          limit: FileSizeLimit? = nil) -> PodcastPlan {
    var formats = formats
    formats.fileSizeLimit = limit
    return PodcastPlanner.plan(shows: episodes.isEmpty ? [] : shows(episodes), selection: selection, manifest: manifest,
                               card: listing(of: manifest), folderName: "Podcasts", nameBytes: 255, formats: formats)
}

// MARK: - A type that's off (#312)

@Suite("A type that's turned off")
struct TypeTurnedOffTests {

    /// A library that can't be read.
    private struct Unreadable: Error {}

    /// What `SyncCoordinator` plans with, and whether it warns: an empty list
    /// for a type that's off, nothing at all without a list.
    private func list<Item>(_ use: LibraryUse<() throws -> [Item]>) -> (items: [Item]?, warns: Bool) {
        switch use {
        case .off: return ([], false)
        case .read(let read):
            let items = try? read()
            return (items, items == nil)
        case .noAccess: return (nil, true)
        }
    }

    @Test("Off: everything goes, without access and with a library that can't be read, and nothing warns (#312)")
    func offRemoves() {
        let manifest = synced(books: ["a", "b"], episodes: ["1"])
        let unreadableBooks: () throws -> [Audiobook] = { throw Unreadable() }
        let unreadableEpisodes: () throws -> [PodcastEpisode] = { throw Unreadable() }
        for hasAccess in [false, true] {
            let books = list(LibraryUse(isOn: false, source: hasAccess ? unreadableBooks : nil))
            let episodes = list(LibraryUse(isOn: false, source: hasAccess ? unreadableEpisodes : nil))
            #expect(!books.warns && !episodes.warns)
            let bookPlan = books.items.map { planBooks($0, AudiobookSelection(), manifest) }
            #expect(bookPlan?.removals.map(\.bookID) == ["a", "b"])
            #expect(bookPlan?.removals.allSatisfy { $0.reason == .audiobooksOff } == true)
            let episodePlan = episodes.items.map { planEpisodes($0, PodcastSelection(), manifest) }
            #expect(episodePlan?.removals.map(\.reason) == [.podcastsOff])
        }
    }

    @Test("On: without access, or with a list that's missing or damaged, nothing is planned and a line says so")
    func onLeaves() {
        let missing: () throws -> [Audiobook] = { throw AudiobookError.noBooksList }
        let books = list(LibraryUse(isOn: true, source: missing))
        #expect(books.items == nil && books.warns)
        let noAccess = list(LibraryUse(isOn: true, source: (() throws -> [PodcastEpisode])?.none))
        #expect(noAccess.items == nil && noAccess.warns)
    }

    @Test("The capacity bar counts a type that's off as leaving, without its library")
    func capacity() {
        let bar = CapacityEstimate.compute(totalBytes: 1_000, freeBytes: 500, manifest: synced(books: ["a"], episodes: ["1"]),
                                           selection: nil, audiobooks: ([], AudiobookSelection()),
                                           podcasts: ([], PodcastSelection()))
        #expect(bar.deselectedMusicBytes == 8 && bar.audiobookBytes == 0 && bar.podcastBytes == 0)
    }

    @Test("The capacity bar counts the card's photos as leaving with photos off, and as staying while they're on but not read (#354)")
    func photoCapacity() {
        let record = PhotoRecord(path: "Photos/a.jpg", assetID: "a", albumID: nil, albumTitle: nil, modified: nil,
                                 fullResolution: false, cardSize: 4, syncedAt: .now)
        var manifest = SyncManifest()
        manifest.photos = [record.key: record]
        func bar(_ photos: (library: PhotoLibraryContents, selection: PhotoSelection, copyBytes: UInt64)?) -> CapacityEstimate {
            CapacityEstimate.compute(totalBytes: 1_000, freeBytes: 500, manifest: manifest, selection: nil, photos: photos)
        }
        let off = bar((PhotoLibraryContents(), PhotoSelection(isEnabled: false), 4))
        #expect(off.deselectedMusicBytes == 4 && off.photoBytes == 0 && off.toAddBytes == 0)
        let notRead = bar(nil)
        #expect(notRead.deselectedMusicBytes == 0 && notRead.photoBytes == 4)
    }

    @Test("The Books and Episodes buttons and the rule's gray checks stay with the type off, and nothing is copied (#357)")
    func countsStay() {
        let books = [book("a"), book("b", by: "Bob"), book("c", by: "Bob"), book("d", by: "Bob", .drmProtected), book("e")]
        var audiobooks = AudiobookSelection(isEnabled: true, includesAll: false, bookIDs: ["a", "gone"], authors: ["bob"])
        #expect(audiobooks.checkedBooks(in: books) == audiobooks.books(from: books))
        audiobooks.isEnabled = false
        #expect(audiobooks.checkedBooks(in: books).map(\.id) == ["a", "b", "c"])
        #expect(audiobooks.books(from: books).isEmpty)

        // One by the rule, one by hand, one neither.
        let list = shows([episode("new"), episode("byHand", state: .played), episode("played", state: .played)])
        var podcasts = PodcastSelection(isEnabled: true, rule: .allUnplayed, includesAll: false, showIDs: ["show"],
                                        episodeIDs: ["byHand", "gone"])
        #expect(podcasts.checkedIDs(in: list) == podcasts.chosenIDs(in: list))
        #expect(podcasts.ruleCheckedIDs(in: list) == ["new"])
        podcasts.isEnabled = false
        #expect(podcasts.checkedIDs(in: list) == ["new", "byHand"])
        // The list's gray check stays too, and with the one by hand adds up to the count.
        #expect(podcasts.ruleCheckedIDs(in: list) == ["new"])
        #expect(podcasts.chosenIDs(in: list).isEmpty && podcasts.episodes(from: list).isEmpty)
        #expect(!podcasts.ruleApplies(toShow: "show") && podcasts.ruleEpisodes(in: list[0]).isEmpty)
        // Without Automatically copy there are none, on or off.
        podcasts.autoCopy = false
        #expect(podcasts.ruleCheckedIDs(in: list).isEmpty && podcasts.checkedIDs(in: list) == ["byHand"])
    }

    @Test("A hand-checked episode that can't be synced anymore has no check, and gets it back when it can (#372)",
          arguments: [true, false])
    func checkNeedsSyncable(isEnabled: Bool) {
        let podcasts = PodcastSelection(isEnabled: isEnabled, autoCopy: false, episodeIDs: ["a", "b"])
        let whole = shows([episode("a"), episode("b")])
        let emptied = shows([episode("a"), episode("b", size: 0)])
        #expect(podcasts.checkedIDs(in: whole) == ["a", "b"])
        #expect(podcasts.checkedIDs(in: emptied) == ["a"])
        // The footer agrees: one chosen and one that can't be synced, or none while off.
        #expect(podcasts.episodes(from: emptied).map(\.id) == (isEnabled ? ["a"] : []))
        #expect(podcasts.skipped(from: emptied).map(\.id) == (isEnabled ? ["b"] : []))
    }

    // MARK: A first sync from another Mac

    enum Kind: CaseIterable { case books, episodes }

    /// Every type off on this Mac; the card holds another Mac's books or episodes.
    private func firstSync(_ kind: Kind, _ answers: (SyncPlan, SyncManifest) -> AutoSyncAnswers) -> AutoSyncDecision {
        let manifest = kind == .books ? synced(books: ["a"]) : synced(episodes: ["1"])
        var plan = SyncPlan()
        plan.audiobooks = planBooks([], AudiobookSelection(), manifest)
        plan.podcasts = planEpisodes([], PodcastSelection(), manifest)
        #expect(plan.audiobooks.removals.count + plan.podcasts.removals.count == 1)
        let assessment = SyncSafety.assess(plan: plan, health: .healthy, isFirstSync: true, availableBytes: 1_000_000_000,
                                           reservedFreeBytes: 0, includeRemovals: true, on: "card")
        return AutoSyncPolicy.decide(plan: plan, assessment: assessment, answers: answers(plan, manifest),
                                     hasRecord: manifest.hasContent, on: "card")
    }

    @Test("Every type off, first sync from another Mac: Sync Now stops, and so does an automatic sync by default",
          arguments: Kind.allCases)
    func firstSyncStops(kind: Kind) {
        let stop = AutoSyncDecision.needsReview(["This card already has synced files, so it waits for you to review it."])
        #expect(firstSync(kind) { AutoSyncAnswers.withoutReview(plan: $0, manifest: $1) } == stop)
        #expect(firstSync(kind) { _, _ in AutoSyncAnswers() } == stop)
    }

    @Test("Every type off, first sync from another Mac: Sync Without Review doesn't stop", arguments: Kind.allCases)
    func firstSyncWithoutReview(kind: Kind) {
        var answers = AutoSyncAnswers()
        answers.firstSync = .syncWithoutReview
        #expect(firstSync(kind) { _, _ in answers } == .apply)
    }
}

// MARK: - Nothing chosen can be synced (#330)

@Suite("Nothing chosen, or nothing chosen can be synced (#311, #330)")
struct NothingToSyncTests {

    /// The Audiobooks tab's note, checked against the plan.
    private func note(_ selection: AudiobookSelection, _ books: [Audiobook], onCard: [String],
                      limit: FileSizeLimit? = nil) -> NothingToSync? {
        let manifest = synced(books: onCard)
        var formats = formats
        formats.fileSizeLimit = limit
        let note = selection.nothingToSync(in: books, formats: formats, records: manifest.audiobooks ?? [:])
        let plan = planBooks(books, selection, manifest, limit: limit)
        let removesAll = !onCard.isEmpty && Set(plan.removals.map(\.bookID)) == Set(onCard) && plan.copies.isEmpty
        #expect((note != nil) == (removesAll && selection.isEnabled))
        return note
    }

    @Test("Audiobooks")
    func audiobooks() {
        let library = [book("free"), book("locked", by: "Bob", .drmProtected), book("huge", by: "Cat", size: tooBig),
                       book("odd", by: "Dan", ext: "flac")]
        func chosen(_ ids: Set<String> = [], authors: Set<String> = []) -> AudiobookSelection {
            AudiobookSelection(isEnabled: true, includesAll: false, bookIDs: ids, authors: authors)
        }
        #expect(note(chosen(), library, onCard: ["free"]) == .notChosen)
        #expect(note(chosen(["gone"], authors: ["gone"]), library, onCard: ["free"]) == .notChosen)
        #expect(note(chosen(["free"]), library, onCard: ["free"]) == nil)
        // An author whose only book is protected: the others go.
        #expect(note(chosen(authors: ["bob"]), library, onCard: ["free"]) == .cantSync)
        // The same, but with its copy on the card, which stays.
        #expect(note(chosen(authors: ["bob"]), library, onCard: ["free", "locked"]) == nil)
        // Too big for the card: like a protected one. It fits without the limit.
        #expect(note(chosen(["huge"]), library, onCard: ["free"], limit: fat) == .cantSync)
        #expect(note(chosen(["huge"]), library, onCard: ["huge"], limit: fat) == nil)
        #expect(note(chosen(["huge"]), library, onCard: ["free"]) == nil)
        // One the player can't play goes, even if it's on the card.
        #expect(note(chosen(["odd"]), library, onCard: ["odd"]) == .cantSync)
        #expect(note(AudiobookSelection(isEnabled: true), [library[1]], onCard: ["free"]) == .cantSync)
        // Apple Books has none: a sync removes the card's, also under All (#324).
        #expect(note(chosen(), [], onCard: ["free"]) == .notChosen)
        #expect(note(AudiobookSelection(isEnabled: true), [], onCard: ["free"]) == .notChosen)
        // Nothing on the card, or audiobooks off (which has its own note).
        #expect(note(chosen(), library, onCard: []) == nil)
        #expect(note(AudiobookSelection(includesAll: false), library, onCard: ["free"]) == nil)
    }

    /// The Podcasts tab's note, checked against the plan.
    private func note(_ selection: PodcastSelection, _ episodes: [PodcastEpisode], onCard: [String],
                      limit: FileSizeLimit? = nil) -> NothingToSync? {
        let manifest = synced(episodes: onCard)
        var formats = formats
        formats.fileSizeLimit = limit
        let note = selection.nothingToSync(in: episodes.isEmpty ? [] : shows(episodes), formats: formats,
                                           records: manifest.podcasts ?? [:])
        let plan = planEpisodes(episodes, selection, manifest, limit: limit)
        let removesAll = !onCard.isEmpty && Set(plan.removals.map(\.episodeID)) == Set(onCard) && plan.copies.isEmpty
        #expect((note != nil) == (removesAll && selection.isEnabled))
        return note
    }

    @Test("Podcasts")
    func podcasts() {
        let all = PodcastSelection(isEnabled: true)
        let show = PodcastSelection(isEnabled: true, includesAll: false, showIDs: ["show"])
        let video = episode("v", kind: .video), played = episode("p", state: .played)
        #expect(note(PodcastSelection(isEnabled: true, includesAll: false), [episode("1")], onCard: ["1"]) == .notChosen)
        #expect(note(PodcastSelection(isEnabled: true, includesAll: false, showIDs: ["gone"], episodeIDs: ["gone"]),
                     [episode("1")], onCard: ["1"]) == .notChosen)
        #expect(note(PodcastSelection(isEnabled: true, autoCopy: false), [episode("1")], onCard: ["1"]) == .notChosen)
        #expect(note(show, [episode("1")], onCard: ["1"]) == nil)
        #expect(note(PodcastSelection(isEnabled: true, autoCopy: false, episodeIDs: ["1"]), [episode("1")], onCard: ["1"]) == nil)
        // A show with only a video episode, and the same with its copy on the card.
        #expect(note(show, [video], onCard: ["1"]) == .cantSync)
        #expect(note(show, [video], onCard: ["1", "v"]) == nil)
        // A rule that fits none of the episodes.
        #expect(note(PodcastSelection(isEnabled: true, rule: .allUnplayed), [played], onCard: ["p"]) == .cantSync)
        #expect(note(all, [episode("big", size: tooBig)], onCard: ["1"], limit: fat) == .cantSync)
        #expect(note(all, [episode("big", size: tooBig)], onCard: ["big"], limit: fat) == nil)
        #expect(note(all, [episode("odd", ext: "flac")], onCard: ["odd"]) == .cantSync)
        #expect(note(all, [], onCard: ["1"]) == .notChosen)
        #expect(note(show, [video], onCard: []) == nil)
        #expect(note(PodcastSelection(autoCopy: false), [episode("1")], onCard: ["1"]) == nil) // off
    }

    @Test("Music")
    func music() {
        let snapshot = LibrarySnapshot(tracks: [
            makeCopyableTrack(id: "free", title: "Free", artist: "Ann"),
            makeCopyableTrack(id: "locked", title: "Locked", artist: "Bob", availability: .drmProtected),
        ], playlists: [Playlist(id: "P", name: "Empty", kind: .regular, parentID: nil, trackIDs: [])], mediaFolderURL: nil)
        /// The Music tab's note, checked against the plan.
        func note(_ selection: SyncSelection, onCard: [String]) -> NothingToSync? {
            var manifest = SyncManifest()
            for id in onCard { manifest.entries[id] = makeEntry("Music/\(id).mp3") }
            let resolved = SelectionResolver.resolve(selection, in: snapshot)
            let note = selection.nothingToSync(resolved, in: snapshot, records: manifest.entries)
            let made = plan(.q2Pod, resolved.tracksToSync, skipped: resolved.skippedTracks, manifest: manifest,
                            card: onCard.map { CardFile(path: "Music/\($0).mp3", size: 1_000) })
            let removesAll = !onCard.isEmpty && Set(made.removals.map(\.trackID)) == Set(onCard) && made.copies.isEmpty
            #expect((note != nil) == (removesAll && selection.isEnabled))
            return note
        }
        func artists(_ ids: Set<String>) -> SyncSelection { SyncSelection(isEnabled: true, artistIDs: ids) }
        #expect(note(artists([]), onCard: ["free"]) == .notChosen)
        #expect(note(artists(["artist:gone"]), onCard: ["free"]) == .notChosen)
        #expect(note(artists(["artist:ann"]), onCard: ["free"]) == nil)
        // Only protected songs are checked: the rest goes, unless one of them has a copy there.
        #expect(note(artists(["artist:bob"]), onCard: ["free"]) == .cantSync)
        #expect(note(artists(["artist:bob"]), onCard: ["free", "locked"]) == nil)
        #expect(note(SyncSelection(isEnabled: true, playlistIDs: ["P"]), onCard: ["free"]) == .cantSync)
        #expect(note(SyncSelection(isEnabled: true, mode: .entireLibrary), onCard: ["free"]) == nil)
        #expect(note(artists([]), onCard: []) == nil)
        #expect(note(SyncSelection(isEnabled: false), onCard: ["free"]) == nil) // off
    }
}
