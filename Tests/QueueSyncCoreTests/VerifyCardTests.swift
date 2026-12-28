//
//  VerifyCardTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for "Verify Card" (#346): what counts as fine, damaged, changed on
//  the card or not checked, for every kind of file QueueSync writes, with and
//  without a stamp in the record, and making the damaged ones again. Cards
//  and Macs are temp folders.
//

import Foundation
import Testing
@testable import QueueSyncCore

private struct OnePicture: PhotoRendering {
    let data: Data
    func content(for assetID: String, fitting box: PixelSize) -> PhotoImageContent? { .data(data) }
}

/// A card synced with one or more of every kind of file.
private struct VerifySetup {
    let card: TestCard
    let mac: URL
    var sources = VerifySources()
    let picture = makeImage(width: 300, height: 200)

    var profile: DeviceProfile { card.profile }
    func manifest() throws -> SyncManifest { try SyncManifest.load(from: card.fileSystem) }

    /// - Parameter converting: Song B is an MP3 made from a WAV.
    init(_ profile: DeviceProfile = .q2Pod, converting: Bool = false) async throws {
        card = try TestCard(profile: profile)
        mac = try makeTempFolder()
        var plan = SyncPlan()
        for (index, id) in ["A", "B", "C"].enumerated() {
            let isConverted = converting && id == "B"
            let url = mac.appending(path: "\(id).\(isConverted ? "wav" : "mp3")")
            try (isConverted ? Self.wav() : Data((0..<(1_500_000 + index * 1000)).map { UInt8(($0 + index) % 251) })).write(to: url)
            var track = makeCopyableTrack(id: id, title: "Song \(id)", number: index + 1, fileURL: url).withCurrentFileFacts()
            track.hasArtwork = true
            sources.tracks[id] = track
            plan.tracksByID[id] = track
            plan.copies.append(CopyOperation(kind: .add, track: track, destination: profile.music("Artist/Album/0\(index + 1) \(id).mp3"),
                                             obsoletePath: nil, reason: nil,
                                             conversion: isConverted ? ConversionTarget(format: .mp3, bitrate: 128) : nil))
        }
        // A book in two parts, an episode, a photo.
        let parts = try (1...2).map { number in
            let url = mac.appending(path: "Part \(number).m4b")
            try Data(repeating: UInt8(number), count: 50_000).write(to: url)
            return AudiobookPart(fileURL: url, trackNumber: number, discNumber: 1, durationSeconds: 60, fileSize: 50_000)
        }
        sources.books = [Audiobook(id: "book", title: "Book", author: nil, durationSeconds: 120, parts: parts,
                                   availability: .available)]
        let bookFolder = profile.path(.audiobooks, "Book")
        plan.audiobooks.copies = parts.map {
            AudiobookCopy(kind: .add, bookID: "book", bookTitle: "Book", folder: bookFolder, source: $0.fileURL,
                          sourceSize: $0.fileSize, destination: "\(bookFolder)/\($0.fileName)")
        }
        let episodeURL = mac.appending(path: "episode.mp3")
        try Data(repeating: 9, count: 40_000).write(to: episodeURL)
        let episode = PodcastEpisode(id: "ep", showID: "show", showTitle: "Show", title: "Episode", published: nil,
                                     fileURL: episodeURL, fileSize: 40_000, kind: .audio, playState: .unplayed, isProtected: false)
        sources.shows = [PodcastShow(id: "show", title: "Show", author: nil, episodes: [episode])]
        plan.podcasts.copies = [PodcastCopy(kind: .add, episodeID: "ep", showID: "show", showTitle: "Show", title: "Episode",
                                            source: episodeURL, sourceSize: 40_000, destination: profile.path(.podcasts, "Show/Episode.mp3"))]
        sources.photos["p"] = PhotoAsset(id: "p", created: .now, modified: nil, isFavorite: false, isHidden: false, pixelWidth: 300,
                                         pixelHeight: 200, originalFileName: "p.jpg", uniformTypeIdentifier: nil)
        plan.photos.copies = [PhotoCopy(kind: .add, assetID: "p", albumID: nil, albumTitle: nil,
                                        destination: profile.path(.photos, "p.jpg"), modified: nil, estimatedSize: 1_000)]
        // The album's cover, and a playlist.
        let source = sources.tracks["A"]!
        plan.coverWrites = [CoverWrite(path: profile.music("Artist/Album/cover.jpg"), source: .track("A"),
                                       sourceKey: AlbumCovers.sourceKey(for: source), albumName: "Album")]
        let playlist = Playlist(id: "PL", name: "Mix", kind: .regular, parentID: nil, trackIDs: ["A", "C"])
        sources.playlists["PL"] = playlist
        plan.playlistPlan.writes = [PlannedPlaylist(playlist: playlist, path: profile.playlistFile("Mix"), nameWasChanged: false)]
        let report = await run(plan)
        #expect(report.succeeded, "\(report.errors) \(report.abortReason ?? "")")
    }

    /// Everything on the card: 3 songs, 2 parts, an episode, a photo, a cover and a playlist.
    static let fileCount = 9

    func run(_ plan: SyncPlan, manifest: SyncManifest? = nil) async -> SyncReport {
        let logs = mac.appending(path: "logs")
        return await SyncExecutor(fileSystem: card.fileSystem, deviceName: "T", artwork: FakeArtwork(images: ["A": picture]),
                                  photoRenderer: OnePicture(data: picture), logsDirectory: logs)
            .run(plan: plan, manifest: manifest ?? SyncManifest(), options: SyncOptions()) { _ in }
    }

    func verify(_ manifest: SyncManifest? = nil, sources: VerifySources = VerifySources()) throws -> VerifyResult {
        CardVerifier.verify(manifest: try manifest ?? self.manifest(), sources: sources, fileSystem: card.fileSystem)
    }

    /// Every file's path on the card, by what it is.
    func paths() throws -> [CardFileRef: CardPath] {
        let m = try manifest()
        var paths: [CardFileRef: CardPath] = [:]
        for (id, entry) in m.entries { paths[.song(id)] = entry.path }
        for (id, book) in m.audiobooks ?? [:] { for file in book.files { paths[.audiobook(id, file.path)] = file.path } }
        for (id, record) in m.podcasts ?? [:] { paths[.episode(id)] = record.path }
        for (key, record) in m.photos ?? [:] { paths[.photo(key)] = record.path }
        for path in (m.albumCovers ?? [:]).keys { paths[.cover(path)] = path }
        for (id, path) in m.playlistFiles { paths[.playlist(id)] = path }
        return paths
    }

    func url(_ path: CardPath) -> URL { card.root.appending(path: path) }

    /// Changes one byte in the middle and, like storage that goes bad, not the date.
    func damage(_ path: CardPath) throws {
        let date = try #require(try FileManager.default.attributesOfItem(atPath: url(path).path)[.modificationDate] as? Date)
        try edit(path)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url(path).path)
    }

    /// The same change as somebody saving the file, an hour and a bit later.
    func edit(_ path: CardPath) throws {
        var data = try Data(contentsOf: url(path))
        data[data.count / 2] ^= 0xFF
        try data.write(to: url(path))
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(4_000)], ofItemAtPath: url(path).path)
    }

    /// The record as Q2 Sync, or a QueueSync before stamps, would have it.
    func withoutStamps() throws -> SyncManifest {
        var m = try manifest()
        for id in m.entries.keys { m.entries[id]?.stamp = nil }
        m.audiobooks = m.audiobooks?.mapValues { book in
            var book = book
            for index in book.files.indices { book.files[index].stamp = nil }
            return book
        }
        for id in (m.podcasts ?? [:]).keys { m.podcasts?[id]?.stamp = nil }
        for key in (m.photos ?? [:]).keys { m.photos?[key]?.stamp = nil }
        for path in (m.albumCovers ?? [:]).keys { m.albumCovers?[path]?.stamp = nil }
        m.playlistStamps = nil
        return m
    }

    func repair(_ result: VerifyResult, sources: VerifySources? = nil, limit: FileSizeLimit? = nil,
                freeBytes: Int64? = nil) throws -> CardRepair {
        CardRepair(problems: result.problems, manifest: try manifest(), sources: sources ?? self.sources, profile: profile,
                   fileSizeLimit: limit, freeBytes: freeBytes, sizeOnCard: card.fileSystem.fileSize(at:),
                   artwork: FakeArtwork(images: ["A": picture]))
    }

    func cleanUp() {
        card.cleanUp()
        try? FileManager.default.removeItem(at: mac)
    }

    /// Half a second of a quiet tone, 16-bit stereo.
    static func wav() -> Data {
        var samples = Data()
        for index in 0..<22_050 {
            let value = Int16(3_000 * sin(Double(index) * 0.06))
            for _ in 0..<2 { withUnsafeBytes(of: value.littleEndian) { samples.append(contentsOf: $0) } }
        }
        func number<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
        var file = Data("RIFF".utf8) + number(UInt32(36 + samples.count)) + Data("WAVEfmt ".utf8)
        file += number(UInt32(16)) + number(UInt16(1)) + number(UInt16(2)) + number(UInt32(44_100))
        file += number(UInt32(176_400)) + number(UInt16(4)) + number(UInt16(16))
        return file + Data("data".utf8) + number(UInt32(samples.count)) + samples
    }
}

@Suite("Verify Card")
struct VerifyCardTests {

    @Test("Every kind of file is checked, without reading anything on the Mac")
    func healthy() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        var last = VerifyProgress()
        let result = CardVerifier.verify(manifest: try setup.manifest(), fileSystem: setup.card.fileSystem) { last = $0 }
        #expect(result.verified == VerifySetup.fileCount && result.problems.isEmpty && result.notChecked.isEmpty)
        #expect(last.filesDone == VerifySetup.fileCount && last.fraction == 1)
        #expect(result.headline == "No damage found. 9 files checked.")
    }

    @Test("Every kind of file: damage is found, and fixing it brings the file back", arguments: [false, true])
    func damaged(missing: Bool) async throws {
        let setup = try await VerifySetup(converting: true); defer { setup.cleanUp() }
        let paths = try setup.paths()
        #expect(paths.count == VerifySetup.fileCount)
        for path in paths.values {
            if missing { try FileManager.default.removeItem(at: setup.url(path)) } else { try setup.damage(path) }
        }
        let result = try setup.verify()
        #expect(Set(result.problems.map(\.file)) == Set(paths.keys))
        #expect(result.problems.allSatisfy { $0.kind == (missing ? .missing : .damaged) })
        #expect(result.verified == 0 && result.changedOnCard.isEmpty)

        let repair = try setup.repair(result)
        #expect(repair.reasons.isEmpty && repair.fixable == Set(paths.keys))
        // The converted song is converted again, as the record says.
        #expect(repair.plan.copies.first { $0.track.id == "B" }?.conversion == ConversionTarget(format: .mp3, bitrate: 128))
        let report = await setup.run(repair.plan, manifest: try setup.manifest())
        #expect(report.succeeded, "\(report.errors)")
        let again = try setup.verify()
        #expect(again.verified == VerifySetup.fileCount && again.problems.isEmpty)
        #expect(try setup.paths() == paths)
        #expect(try Data(contentsOf: setup.url(paths[.song("A")]!)) == Data(contentsOf: setup.mac.appending(path: "A.mp3")))
    }

    @Test("The log of a fix says ADD for a missing file and UPDATE for a damaged one, for every kind (#400)",
          arguments: [false, true])
    func logWording(missing: Bool) async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let logs = setup.mac.appending(path: "logs")
        try FileManager.default.removeItem(at: logs) // the first sync's
        for path in try setup.paths().values {
            if missing { try FileManager.default.removeItem(at: setup.url(path)) } else { try setup.damage(path) }
        }
        let report = await setup.run(try setup.repair(setup.verify()).plan, manifest: try setup.manifest())
        #expect(report.succeeded, "\(report.errors)")
        #expect(report.added == (missing ? 3 : 0) && report.updated == (missing ? 0 : 3))
        let file = try #require(try FileManager.default.contentsOfDirectory(at: logs, includingPropertiesForKeys: nil).first)
        let log = try String(contentsOf: file, encoding: .utf8)
        let (verb, other) = missing ? ("ADD", "UPDATE") : ("UPDATE", "ADD")
        for kind in ["", " AUDIOBOOK", " PODCAST EPISODE", " PHOTO"] {
            #expect(log.contains("\(verb)\(kind)  "), "\(verb)\(kind)")
            #expect(!log.contains("\(other)\(kind)  "), "\(other)\(kind)")
        }
    }

    @Test("A missing part of a book that's still on the card is an update, as in a sync (#400)")
    func missingPart() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let parts = try #require(try setup.manifest().audiobooks?["book"]?.files.map(\.path))
        #expect(parts.count == 2)
        try FileManager.default.removeItem(at: setup.url(parts[0]))
        #expect(try setup.repair(setup.verify()).plan.audiobooks.copies.map(\.isAdd) == [false])
        // The other part is there, though damaged.
        try setup.damage(parts[1])
        #expect(try setup.repair(setup.verify()).plan.audiobooks.copies.map(\.isAdd) == [false, false])
        try FileManager.default.removeItem(at: setup.url(parts[1]))
        #expect(try setup.repair(setup.verify()).plan.audiobooks.copies.map(\.isAdd) == [true, true])
    }

    @Test("A file changed on the card, any kind, is left alone and never fixed")
    func changedOnCard() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let paths = try setup.paths()
        for path in paths.values { try setup.edit(path) }
        // Another size makes no difference.
        try Data("my own picture".utf8).write(to: setup.url(setup.profile.music("Artist/Album/cover.jpg")))
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(4_000)],
                                              ofItemAtPath: setup.url(setup.profile.music("Artist/Album/cover.jpg")).path)
        let result = try setup.verify()
        #expect(Set(result.changedOnCard) == Set(paths.values) && result.problems.isEmpty && result.verified == 0)
        #expect(result.changedLine(on: "card") == "9 files were changed on the card, so they were left alone.")
        #expect(result.isIncomplete)
    }

    @Test("A copy cut short keeps its date, so it's damaged")
    func cutShort() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let url = setup.url(try setup.paths()[.song("A")]!)
        let date = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]!
        try Data(contentsOf: url).prefix(1_000).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        #expect(try setup.verify().problems.map(\.kind) == [.damaged])
    }

    @Test("A file changed on the Mac, or gone from it, since the copy is still fine")
    func changedOnMac() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        try Data("other bytes".utf8).write(to: setup.mac.appending(path: "A.mp3"))
        try FileManager.default.removeItem(at: setup.mac.appending(path: "B.mp3"))
        #expect(try setup.verify(sources: setup.sources).verified == VerifySetup.fileCount)
    }

    @Test("A damaged converted song is found, though the Mac has no such file")
    func convertedSong() async throws {
        let setup = try await VerifySetup(converting: true); defer { setup.cleanUp() }
        #expect(try setup.verify().verified == VerifySetup.fileCount)
        try setup.damage(try setup.paths()[.song("B")]!)
        #expect(try setup.verify().problems.map(\.file) == [.song("B")])
    }

    @Test("Checking changes nothing on the card")
    func readOnly() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        func facts() throws -> [CardPath: SongFileFacts?] {
            Dictionary(uniqueKeysWithValues: try setup.paths().values.map { ($0, SongFileFacts(of: setup.url($0))) })
        }
        let before = try facts(), record = try setup.manifest()
        _ = try setup.verify()
        #expect(try facts() == before && (try setup.manifest()) == record)
    }

    @Test("On a card that's gone, the check stops instead of calling everything missing")
    func disconnected() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let gone = Flag()
        let pathGuard = try PathGuard(cardRoot: setup.card.root, expectedVolumeUUID: TestCard.uuid, profile: setup.profile,
                                      homeMusicFolder: fakeHomeMusic,
                                      volumeInfo: { _ in makeVolume(uuid: gone.isSet ? "OTHER" : TestCard.uuid) })
        let manifest = try setup.manifest()
        gone.isSet = true
        for path in try setup.paths().values { try FileManager.default.removeItem(at: setup.url(path)) }
        let result = CardVerifier.verify(manifest: manifest, fileSystem: CardFileSystem(pathGuard: pathGuard))
        #expect(result.wasDisconnected && result.problems.isEmpty)
    }

    private final class Flag: @unchecked Sendable { var isSet = false }

    // MARK: What can't be fixed

    @Test("A file that can't be made again says why, for every kind")
    func cannotFix() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        for path in try setup.paths().values { try setup.damage(path) }
        let result = try setup.verify()
        // Nothing on the Mac any more.
        let gone = try setup.repair(result, sources: VerifySources())
        #expect(gone.fixable.isEmpty && gone.reasons.count == VerifySetup.fileCount)
        #expect(Set(gone.reasons.values) == [VerifySources.gone, CardRepair.noArtwork])
        // Not allowed to read any library.
        var unread = VerifySources()
        for kind in ContentKind.allCases { unread.unread[kind] = kind.noAccessReason }
        #expect(try setup.repair(result, sources: unread).reasons[.song("A")]
                == "QueueSync can't read your Music library: allow access on the Music tab")
        #expect(Set(try setup.repair(result, sources: unread).reasons.values) == Set(ContentKind.allCases.map(\.noAccessReason)))
    }

    @Test("A file that's too big for the card now can't be fixed (#352)")
    func tooBig() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        try setup.damage(try setup.paths()[.song("A")]!)
        let limit = FileSizeLimit(maximumBytes: 1_000, formatName: "FAT32", drive: "card")
        let repair = try setup.repair(try setup.verify(), limit: limit)
        #expect(repair.reasons == [.song("A"): limit.reason] && repair.plan.copies.isEmpty)
    }

    @Test("A file that doesn't fit next to its damaged copy stays as it is; the others are fixed (#369)")
    func doesNotFit() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let paths = try setup.paths()
        try setup.damage(paths[.song("A")]!) // 1,500,000 bytes
        try setup.damage(paths[.song("B")]!) // 1,501,000 bytes
        let result = try setup.verify()
        let repair = try setup.repair(result, freeBytes: 1_500_400)
        #expect(repair.fixable == [.song("A")] && repair.plan.copies.map(\.track.id) == ["A"])
        #expect(repair.reasons == [.song("B"): "Needs about 600\u{00A0}bytes more free space"])
        // Just enough for both, one after the other.
        #expect(try setup.repair(result, freeBytes: 1_501_000).reasons.isEmpty)

        let damaged = try Data(contentsOf: setup.url(paths[.song("B")]!))
        #expect(await setup.run(repair.plan, manifest: try setup.manifest()).succeeded)
        #expect(try setup.verify().problems.map(\.file) == [.song("B")])
        #expect(try Data(contentsOf: setup.url(paths[.song("B")]!)) == damaged)
    }

    @Test("Fixing counts a damaged file's real size on the card, and nothing for a missing one (#369)")
    func sizeOnCardCounts() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let paths = try setup.paths()
        try setup.damage(paths[.song("B")]!)
        // Cut short, with its date kept: only 1,000 bytes come back.
        let url = setup.url(paths[.song("A")]!)
        let date = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]!
        try Data(contentsOf: url).prefix(1_000).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        #expect(try setup.repair(try setup.verify(), freeBytes: 2_000_000).reasons
                == [.song("B"): "Needs about 1\u{00A0}MB more free space"]) // 501,000 left for 1,501,000
        // Gone: nothing comes back.
        try FileManager.default.removeItem(at: url)
        let repair = try setup.repair(try setup.verify(), freeBytes: 3_000_900)
        #expect(repair.reasons == [.song("B"): "Needs about 100\u{00A0}bytes more free space"])
    }

    @Test("Songs, books, episodes and photos that don't fit get the same reason (#369)")
    func doesNotFitEveryKind() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let paths = try setup.paths()
        for path in paths.values { try setup.damage(path) }
        let repair = try setup.repair(try setup.verify(), freeBytes: 0)
        // Covers and playlists are small, and not counted.
        #expect(repair.fixable.count == 2 && repair.reasons.count == VerifySetup.fileCount - 2)
        #expect(repair.reasons.values.allSatisfy { $0.hasPrefix("Needs about ") && $0.hasSuffix(" more free space") })
        #expect(repair.plan.allBytesToCopy == 0)
    }

    @Test("A Mac file that's empty now never replaces the copy (#283)")
    func emptyNow() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        try setup.damage(try setup.paths()[.song("A")]!)
        try Data().write(to: setup.mac.appending(path: "A.mp3"))
        let repair = try setup.repair(try setup.verify())
        #expect(repair.reasons == [.song("A"): TrackAvailability.emptyFileReason])
    }

    // MARK: Without stamps (Q2 Sync's cards, adopted songs)

    @Test("Without stamps, plain copies are compared with the Mac, and the rest isn't checked")
    func withoutStamps() async throws {
        let setup = try await VerifySetup(converting: true); defer { setup.cleanUp() }
        let old = try setup.withoutStamps()
        #expect(CardVerifier.kindsToCompare(in: old) == [.music, .audiobooks, .podcasts])
        let result = try setup.verify(old, sources: setup.sources)
        #expect(result.verified == 5) // 2 plain songs, 2 parts, 1 episode
        #expect(result.notChecked == [CardVerifier.noStamp: 4]) // converted song, photo, cover, playlist
        try setup.damage(old.entries["A"]!.path)
        #expect(try setup.verify(old, sources: setup.sources).problems.map(\.kind) == [.damaged])
        #expect(CardVerifier.kindsToCompare(in: try setup.manifest()).isEmpty)
    }

    @Test("Without a stamp, a Mac file that can't be read isn't a pass (#359), and an empty one says so (#329)")
    func withoutStampsUnreadable() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        var old = try setup.withoutStamps()
        old.audiobooks = nil; old.podcasts = nil; old.photos = nil; old.albumCovers = nil; old.playlistFiles = [:]
        let a = setup.mac.appending(path: "A.mp3")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: a.path)
        var sources = setup.sources
        try Data().write(to: setup.mac.appending(path: "B.mp3"))
        sources.tracks["B"] = sources.tracks["B"]!.withCurrentFileFacts()
        sources.tracks["C"] = nil
        let result = try setup.verify(old, sources: sources)
        #expect(result.verified == 0 && result.problems.isEmpty)
        #expect(result.notChecked == [CardVerifier.macUnreadable: 1, "Empty file": 1, VerifySources.gone: 1])
        #expect(result.headline == "No files could be checked.")
        #expect(result.notCheckedTitle == "3 files weren't checked:")
    }

    @Test("Without a stamp, a song changed on the Mac isn't called damaged")
    func withoutStampsChanged() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let old = try setup.withoutStamps()
        // A: another size. B: the same size, later. The library was read before both.
        let a = setup.mac.appending(path: "A.mp3"), b = setup.mac.appending(path: "B.mp3")
        try (Data(contentsOf: a) + Data([1])).write(to: a)
        var bytes = try Data(contentsOf: b)
        bytes[500] ^= 0xFF
        try bytes.write(to: b)
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(60)], ofItemAtPath: b.path)
        let result = try setup.verify(old, sources: setup.sources)
        #expect(result.problems.isEmpty && result.notChecked[CardVerifier.changedOnMac] == 2)
    }

    // MARK: The record

    @Test("Stamps are saved and read back; a record without them still loads, in the same format")
    func record() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let m = try setup.manifest()
        #expect(m.formatVersion == 1 && m.entries.values.allSatisfy { $0.stamp?.sha.count == 43 })
        #expect(m.playlistStamps?.keys.sorted() == ["PL"])
        var old = try setup.withoutStamps()
        try old.save(to: setup.card.fileSystem)
        #expect(try setup.manifest().entries.values.allSatisfy { $0.stamp == nil })
    }

    @Test("A playlist written again gets a new stamp; one that's no longer synced loses it")
    func playlistStamp() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let before = try setup.manifest().playlistStamps?["PL"]
        let changed = Playlist(id: "PL", name: "Mix", kind: .regular, parentID: nil, trackIDs: ["C"])
        let path = setup.profile.playlistFile("Mix")
        var plan = SyncPlan()
        plan.playlistPlan.writes = [PlannedPlaylist(playlist: changed, path: path, nameWasChanged: false)]
        _ = await setup.run(plan, manifest: try setup.manifest())
        #expect(try setup.manifest().playlistStamps?["PL"]?.sha != before?.sha)
        #expect(try setup.verify().verified == VerifySetup.fileCount)
        plan = SyncPlan()
        plan.playlistPlan.removals = [PlaylistRemoval(playlistID: "PL", path: path)]
        _ = await setup.run(plan, manifest: try setup.manifest())
        #expect(try setup.manifest().playlistStamps?["PL"] == nil)
    }

    @Test("The same date, as FAT and another time zone give it back", arguments: [
        (0, true), (-2, true), (3, true), (3_600, true), (-3_601, true), (19_800, true), (50_400, true),
        (10, false), (500, false), (-1_000, false), (90 * 86_400, false),
    ])
    func dates(shift: Int, isSame: Bool) {
        #expect(CardStamp(sha: "", date: 1_700_000_000).isSameDate(1_700_000_000 + shift) == isSame)
    }

    @Test("What the window says")
    func wording() {
        var result = VerifyResult()
        #expect(result.headline == "No files to check.")
        result.wasCancelled = true
        #expect(result.headline == "Stopped.")
        result.wasCancelled = false
        result.verified = 1
        #expect(result.headline == "No damage found. 1 file checked.")
        result.notChecked = ["Empty file": 1, "In the Trash": 30]
        #expect(result.headline == "No damage found in the 1 file checked.")
        #expect(result.notCheckedLines == ["30 · In the Trash", "1 · Empty file"])
        result.wasCancelled = true
        #expect(result.headline == "Stopped. No damage found in the 1 file checked.")
        result.verified = 20
        #expect(result.headline == "Stopped. No damage found in the 20 files checked.")
        result.problems = [VerifyProblem(file: .song("A"), path: "Music/a.mp3", title: "A", kind: .missing)]
        #expect(result.headline == "1 file is damaged or missing.")
    }

    @Test("A stopped check that found problems says how far it got")
    func wordingStopped() async throws {
        let setup = try await VerifySetup(); defer { setup.cleanUp() }
        let manifest = try setup.manifest()
        for path in manifest.entries.values.map(\.path) { try FileManager.default.removeItem(at: setup.url(path)) }
        let full = CardVerifier.verify(manifest: manifest, fileSystem: setup.card.fileSystem)
        #expect(full.filesDone == VerifySetup.fileCount && full.totalFiles == VerifySetup.fileCount)
        #expect(!full.problems.isEmpty && full.stoppedLine == nil)

        // Stopped while the last file is about to be checked.
        let fileSystem = setup.card.fileSystem
        let stopped = await Task {
            CardVerifier.verify(manifest: manifest, fileSystem: fileSystem) { progress in
                if progress.filesDone == VerifySetup.fileCount - 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }.value
        #expect(stopped.wasCancelled && stopped.problems == full.problems)
        #expect(stopped.stoppedLine == "Stopped after 8 of 9 files.")

        // Without problems, the headline says it already.
        var clean = stopped
        clean.problems = []
        #expect(clean.stoppedLine == nil && clean.headline.hasPrefix("Stopped."))
    }

    @Test("After fixing, the files that couldn't be fixed are counted")
    func wordingUnfixable() {
        var result = VerifyResult()
        result.problems = ["A", "B", "C", "D"].map {
            VerifyProblem(file: .song($0), path: "Music/\($0).mp3", title: $0, kind: .damaged)
        }
        #expect(result.unfixableLine(fixable: 4) == nil)
        #expect(result.unfixableLine(fixable: 3) == "1 file couldn't be fixed.")
        #expect(result.unfixableLine(fixable: 1) == "3 files couldn't be fixed.")
        // With a failed fix too, one line counts them all.
        var recheck = VerifyResult()
        recheck.verified = 1
        #expect(SyncReport().unfixedLine(of: 2, unfixable: 2, recheck: recheck, drive: "card") == "3 files couldn't be fixed.")
        recheck.verified = 2
        #expect(SyncReport().unfixedLine(of: 2, unfixable: 2, recheck: recheck, drive: "card") == nil)
    }

    @Test("After fixing, a stopped or cut-off check isn't called a failed fix")
    func wordingAfterFixing() {
        func line(verified: Int, _ change: (inout SyncReport, inout VerifyResult) -> Void = { _, _ in }) -> String? {
            var report = SyncReport(), recheck = VerifyResult()
            recheck.verified = verified
            change(&report, &recheck)
            return report.unfixedLine(of: 4, unfixable: 0, recheck: recheck, drive: "card")
        }
        #expect(line(verified: 4) == nil)
        #expect(line(verified: 1) == "3 files couldn't be fixed.")
        #expect(line(verified: 1) { report, _ in report.wasCancelled = true } == "Stopped.")
        #expect(line(verified: 0) { _, recheck in recheck.wasCancelled = true } == "Stopped.")
        #expect(line(verified: 0) { _, recheck in recheck.wasDisconnected = true } == "The card was disconnected.")
        #expect(line(verified: 0) { report, _ in report.abortReason = "Full." } == "Full.")
    }
}
