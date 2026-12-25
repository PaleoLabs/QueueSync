//
//  AudioFormatTests.swift
//  QueueSyncCoreTests
//
//  "Audio formats per player" (#13): telling a file's format, the one
//  output choice, skipping songs, audiobooks and episodes a player can't
//  play (and removing their copies), saved definitions without a list, the
//  checker, the wizard's draft and the change list.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite(.serialized) struct AudioFormatTests {

    /// A music-only custom player that plays `formats`.
    static func profile(_ formats: [AudioFormat]) -> DeviceProfile {
        var player = SamplePlayers.musicOnly
        player.baseFeatures.music?.playableFormats = formats
        return player.profile(firmware: "android")!
    }

    static func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "AudioFormatTests-\(UUID().uuidString)",
                                                                      directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// One AAC and one Apple Lossless `.m4a` (a tenth of a second of
    /// silence), copied once for the suite from `Fixtures` into a temp
    /// folder. They're committed rather than encoded here because encoding
    /// isn't available everywhere tests run (not in a sandboxed shell).
    /// Remade with `afconvert -f m4af -d aac|alac silence.wav <name>.m4a`.
    static let m4aFiles: (aac: URL, alac: URL) = {
        let folder = try! temporaryFolder()
        let aac = folder.appending(path: "aac.m4a"), alac = folder.appending(path: "alac.m4a")
        try! FileManager.default.copyItem(at: Bundle.module.url(forResource: "aac", withExtension: "m4a")!, to: aac)
        try! FileManager.default.copyItem(at: Bundle.module.url(forResource: "alac", withExtension: "m4a")!, to: alac)
        return (aac, alac)
    }()

    // MARK: Telling the format

    @Test("The extension names the format, or the two an MPEG-4 file may hold")
    func candidates() {
        #expect(AudioFormat.candidates(forExtension: "MP3") == [.mp3])
        #expect(AudioFormat.candidates(forExtension: "wav") == [.wav])
        #expect(AudioFormat.candidates(forExtension: "aif") == [.aiff])
        #expect(AudioFormat.candidates(forExtension: "m4a") == [.aac, .alac])
        #expect(AudioFormat.candidates(forExtension: "m4b") == [.aac, .alac])
        #expect(AudioFormat.candidates(forExtension: "flac") == [.flac])
        #expect(AudioFormat.candidates(forExtension: "ogg").isEmpty)
        #expect([AudioFormat.alac, .aac].namesJoinedWithOr == "AAC or ALAC")
    }

    @Test("AAC and Apple Lossless are read from the file, once while it doesn't change")
    func readsMPEG4() {
        let (aac, alac) = Self.m4aFiles
        let reader = AudioFormatReader()
        #expect(reader.mpeg4Format(of: aac, modified: nil) == .aac)
        #expect(reader.mpeg4Format(of: alac, modified: nil) == .alac)
        #expect(reader.mpeg4Format(of: alac, modified: nil) == .alac)
        #expect(reader.readCount == 2)
        #expect(reader.mpeg4Format(of: alac, modified: .now) == .alac)
        #expect(reader.readCount == 3)
        #expect(reader.mpeg4Format(of: aac.deletingLastPathComponent().appending(path: "missing.m4a"), modified: nil) == nil)
    }

    // MARK: The output choice

    @Test("A player that plays all five gets every file as it is, unopened")
    func everythingCopies() {
        let reader = AudioFormatReader()
        let chooser = AudioOutputChooser(profile: .q2Pod, reader: reader)
        #expect(chooser.playsEverything)
        for name in ["a.mp3", "b.m4a", "c.flac", "d.ogg"] {
            let url = URL(filePath: "/tmp/none/\(name)")
            #expect(chooser.choose(for: url, modified: nil) == .copy(cardExtension: url.pathExtension))
        }
        #expect(reader.readCount == 0)
    }

    @Test("Formats the player doesn't play are skipped and named")
    func skipsByExtension() {
        let reader = AudioFormatReader()
        let chooser = AudioOutputChooser(profile: Self.profile([.mp3]), reader: reader)
        #expect(chooser.choose(for: URL(filePath: "/tmp/a.mp3"), modified: nil) == .copy(cardExtension: "mp3"))
        let wav = chooser.choose(for: URL(filePath: "/tmp/a.wav"), modified: nil)
        #expect(wav.cantPlay?.reason == "Can't play on Plain: WAV")
        // Neither AAC nor Apple Lossless: skipped without opening the file.
        let m4a = chooser.choose(for: URL(filePath: "/tmp/a.m4a"), modified: nil)
        #expect(m4a.cantPlay?.formats == [.aac, .alac])
        #expect(reader.readCount == 0)
        // A format QueueSync can't tell.
        let ogg = chooser.choose(for: URL(filePath: "/tmp/a.ogg"), modified: nil)
        #expect(ogg.cantPlay?.formats == [])
        #expect(ogg.cantPlay?.formatName == "Unknown format")
    }

    @Test("Playing one of AAC and Apple Lossless reads each MPEG-4 file")
    func aacOnlyReads() {
        let (aac, alac) = Self.m4aFiles
        let chooser = AudioOutputChooser(profile: Self.profile([.mp3, .aac]), reader: AudioFormatReader())
        #expect(chooser.choose(for: aac, modified: nil) == .copy(cardExtension: "m4a"))
        #expect(chooser.choose(for: alac, modified: nil).cantPlay?.reason == "Can't play on Plain: ALAC")
        // Both played: no need to look.
        let both = AudioOutputChooser(profile: Self.profile([.aac, .alac]), reader: AudioFormatReader())
        #expect(both.choose(for: URL(filePath: "/tmp/none.m4a"), modified: nil) == .copy(cardExtension: "m4a"))
        #expect(both.reader.readCount == 0)
    }

    @Test("The card path keeps the song's own extension")
    func cardExtension() {
        let track = makeCopyableTrack(id: "1", title: "Song", fileURL: URL(filePath: "/tmp/none.m4a"))
        #expect(CardLayout(profile: .q2Pod).preferredPath(for: track).hasSuffix(".m4a"))
        #expect(CardLayout(profile: Self.profile([.aac, .alac])).preferredPath(for: track).hasSuffix(".m4a"))
    }

    // MARK: Skipping songs

    static let library = LibrarySnapshot(tracks: [
        makeCopyableTrack(id: "mp3", title: "One", number: 1, fileURL: URL(filePath: "/tmp/one.mp3")),
        makeCopyableTrack(id: "wav", title: "Two", number: 2, fileURL: URL(filePath: "/tmp/two.wav")),
        makeCopyableTrack(id: "cloud", title: "Three", number: 3, fileURL: URL(filePath: "/tmp/three.wav"),
                          availability: .cloudOnly),
    ], playlists: [], mediaFolderURL: nil)

    @Test("The resolver lists songs the player can't play apart from skipped ones")
    func resolverSkips() {
        let all = SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: Self.library,
                                            formats: AudioOutputChooser(profile: Self.profile([.mp3, .aac])))
        #expect(all.tracksToSync.map(\.id) == ["mp3"])
        #expect(all.skippedTracks.map(\.id) == ["cloud"])
        #expect(all.unplayableTracks.map(\.item.id) == ["wav"])
        #expect(all.cantSyncCount == 2)
        #expect(all.unplayableCounts.map(\.reason) == ["Can't play on Plain: WAV"])
        // The Q2 plays everything: unchanged.
        let q2 = SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: Self.library,
                                           formats: AudioOutputChooser(profile: .q2Pod))
        #expect(q2.tracksToSync.map(\.id) == ["mp3", "wav"])
        #expect(q2.unplayableTracks.isEmpty)
    }

    @Test("A song in a format no longer played is removed from the card; a skipped one stays")
    func removesUnplayable() {
        let profile = Self.profile([.mp3])
        let selection = SelectionResolver.resolve(SyncSelection(isEnabled: true, mode: .entireLibrary), in: Self.library,
                                                  formats: AudioOutputChooser(profile: profile))
        var manifest = SyncManifest()
        let wavPath = "Music/Artist/Album/02 Two.wav", cloudPath = "Music/Artist/Album/03 Three.wav"
        manifest.entries["wav"] = makeEntry(wavPath)
        manifest.entries["cloud"] = makeEntry(cloudPath)
        let files = [wavPath, cloudPath].map { CardFile(path: $0, size: 1_000) }
        let plan = SyncPlanner.plan(selection: selection,
                                    allSelectedIDs: Set((selection.tracksToSync + selection.skippedTracks).map(\.id)),
                                    manifest: manifest,
                                    cardFiles: Dictionary(uniqueKeysWithValues: files.map { (CardLayout.caseKey($0.path), $0) }),
                                    layout: CardLayout(profile: profile))
        #expect(plan.removals.map(\.trackID) == ["wav"])
        #expect(plan.removals.map(\.reason) == [.cantPlay])
        #expect(plan.unplayable.map(\.item.id) == ["wav"])
        #expect(plan.skipped.map(\.id) == ["cloud"])

        // Music off: every removal says so, whatever else is true.
        let off = SyncPlanner.plan(selection: selection, allSelectedIDs: [], manifest: manifest,
                                   cardFiles: Dictionary(uniqueKeysWithValues: files.map { (CardLayout.caseKey($0.path), $0) }),
                                   layout: CardLayout(profile: profile), musicEnabled: false)
        #expect(Set(off.removals.map(\.reason)) == [.musicOff])
        // Not chosen: a song simply no longer selected.
        let deselected = SyncPlanner.plan(selection: selection, allSelectedIDs: ["wav"], manifest: manifest,
                                          cardFiles: Dictionary(uniqueKeysWithValues: files.map { (CardLayout.caseKey($0.path), $0) }),
                                          layout: CardLayout(profile: profile))
        #expect(deselected.removals.map(\.reason) == [.notChosen])
    }

    @Test("The browsers mark a chosen song the player can't play")
    func marks() {
        var manifest = SyncManifest()
        manifest.entries["wav"] = makeEntry("Music/Artist/Album/02 Two.wav")
        let record = CardContentsRecord(volumeUUID: "ABCD-1234", manifest: manifest)
        let marks = LibraryMarks(snapshot: Self.library, record: record, selection: SyncSelection(isEnabled: true, mode: .entireLibrary),
                                 formats: AudioOutputChooser(profile: Self.profile([.mp3])))
        #expect(marks.cantPlay("wav")?.formats == [.wav])
        #expect(marks.placement(of: "wav") == .onPlayer)
        #expect(marks.cantPlay("mp3") == nil)
        #expect(marks.placement(of: "mp3") == .nextSync)
    }

    @Test("Audiobooks and podcast episodes the player can't play are left out and not kept")
    func booksAndEpisodes() {
        let formats = AudioOutputChooser(profile: Self.profile([.mp3]))
        let part = AudiobookPart(fileURL: URL(filePath: "/tmp/book.m4b"), trackNumber: 1, discNumber: 1,
                                 durationSeconds: 60, fileSize: 10)
        let book = Audiobook(id: "b", title: "Book", author: nil, durationSeconds: 60, parts: [part], availability: .available)
        var manifest = SyncManifest()
        manifest.audiobooks = ["b": AudiobookRecord(folder: "Audiobooks/Book", title: "Book",
                                                    files: [AudiobookFileRecord(path: "Audiobooks/Book/book.m4b", sourceSize: 10,
                                                                                cardSize: 10, syncedAt: .now)])]
        let books = AudiobookPlanner.plan(books: [book], selection: AudiobookSelection(isEnabled: true, includesAll: true),
                                          manifest: manifest,
                                          card: CardFolderListing(files: ["audiobooks/book/book.m4b": CardFile(path: "Audiobooks/Book/book.m4b", size: 10)],
                                                                  folders: ["audiobooks/book"]),
                                          folderName: "Audiobooks", nameBytes: 100, formats: formats)
        #expect(books.copies.isEmpty)
        #expect(books.unplayable.map(\.item.id) == ["b"])
        #expect(books.unplayable.first?.why.reason == "Can't play on Plain: AAC or ALAC")
        #expect(books.booksToRemove == 1)
        #expect(books.bookRemovals.map(\.reason) == [.cantPlay])
        let listing = CardFolderListing(files: ["audiobooks/book/book.m4b": CardFile(path: "Audiobooks/Book/book.m4b", size: 10)],
                                        folders: ["audiobooks/book"])
        // Audiobooks off, and a book gone from Apple Books, say so.
        let off = AudiobookPlanner.plan(books: [book], selection: AudiobookSelection(isEnabled: false),
                                        manifest: manifest, card: listing, folderName: "Audiobooks", nameBytes: 100)
        #expect(off.bookRemovals.map(\.reason) == [.audiobooksOff])
        let other = Audiobook(id: "o", title: "Other", author: nil, durationSeconds: 60, parts: [part], availability: .available)
        let gone = AudiobookPlanner.plan(books: [other], selection: AudiobookSelection(isEnabled: true, includesAll: false),
                                         manifest: manifest, card: listing, folderName: "Audiobooks", nameBytes: 100)
        #expect(gone.bookRemovals.map(\.reason) == [.notInBooks])
        let unticked = AudiobookPlanner.plan(books: [book], selection: AudiobookSelection(isEnabled: true, includesAll: false),
                                             manifest: manifest, card: listing, folderName: "Audiobooks", nameBytes: 100)
        #expect(unticked.bookRemovals.map(\.reason) == [.notChosen])

        let wav = PodcastEpisode(id: "e1", showID: "s", showTitle: "Show", title: "Wave", published: nil,
                                 fileURL: URL(filePath: "/tmp/e1.wav"), fileSize: 10, kind: .audio,
                                 playState: .unplayed, isProtected: false)
        let mp3 = PodcastEpisode(id: "e2", showID: "s", showTitle: "Show", title: "Mp3", published: nil,
                                 fileURL: URL(filePath: "/tmp/e2.mp3"), fileSize: 10, kind: .audio,
                                 playState: .unplayed, isProtected: false)
        let shows = [PodcastShow(id: "s", title: "Show", author: nil, episodes: [wav, mp3])]
        let episodes = PodcastPlanner.plan(shows: shows, selection: PodcastSelection(isEnabled: true), manifest: SyncManifest(),
                                           card: CardFolderListing(), folderName: "Podcasts", nameBytes: 100,
                                           formats: formats)
        #expect(episodes.copies.map(\.episodeID) == ["e2"])
        #expect(episodes.unplayable.map(\.item.id) == ["e1"])
    }

    // MARK: Definitions

    @Test("A saved player without a list plays all five; a list and unknown formats survive a round trip")
    func codable() throws {
        let old = try JSONDecoder().decode(MusicFeature.self, from: Data(#"{"folderName":"Music"}"#.utf8))
        #expect(old.playableFormats == AudioFormat.all)
        let newer = try JSONDecoder().decode(MusicFeature.self,
                                             from: Data(#"{"folderName":"Music","playableFormats":["mp3","flac"]}"#.utf8))
        #expect(newer.playableFormats == [.mp3, AudioFormat(rawValue: "flac")])
        let again = try JSONDecoder().decode(MusicFeature.self, from: JSONEncoder().encode(newer))
        #expect(again == newer)
    }

    @Test("The checker refuses a player that plays no format")
    func checker() {
        var player = SamplePlayers.musicOnly
        player.baseFeatures.music?.playableFormats = []
        let problems = PlayerDefinitionChecker.problems(in: player)
        #expect(problems.contains(.noPlayableFormats("android")))
        #expect(PlayerDefinitionProblem.noPlayableFormats("standard").message(forCustomPlayer: true)
            == "Check at least one audio format the player plays.")
    }

    // MARK: The wizard

    @Test("The draft's ticks: all five blank, the source's on a copy, the player's when editing")
    func draft() {
        var blank = CustomPlayerTests.named(CustomPlayerDraft())
        #expect(blank.playableFormats == Set(AudioFormat.all))
        #expect(blank.definition.baseFeatures.music?.playableFormats == AudioFormat.all)

        var source = SamplePlayers.musicOnly
        source.baseFeatures.music?.playableFormats = [.mp3, .aac]
        let catalog = PlayerCatalog.withCustom([source])
        blank.start(from: .init(player: source.id, firmware: "android", name: ""), catalog: catalog)
        #expect(blank.playableFormats == [.mp3, .aac])

        let editing = CustomPlayerDraft(editing: source)
        #expect(editing.playableFormats == [.mp3, .aac])
        #expect(editing.definition.baseFeatures.music?.playableFormats == [.mp3, .aac])

        var none = editing
        none.playableFormats = []
        #expect(none.problems.contains("Check at least one audio format the player plays."))
    }

    @Test("Unticking a format on a used player says those files are removed")
    func changeList() {
        var old = SamplePlayers.musicOnly
        old.baseFeatures.music?.playableFormats = AudioFormat.all
        var new = old
        new.baseFeatures.music?.playableFormats = [.mp3, .aac, .wav, .aiff]
        let lines = CustomPlayerChanges(old: old, new: new).list
        #expect(lines == ["ALAC songs, audiobooks and podcast episodes are removed from the card, and no longer synced."])
        #expect(CustomPlayerChanges(old: new, new: old).list
            == ["ALAC songs, audiobooks and podcast episodes sync to the card again."])
    }
}
