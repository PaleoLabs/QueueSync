//
//  FileSizeLimitTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for files too big for a FAT card (#278): songs, audiobooks and
//  podcast episodes over the limit are skipped with one wording, their good
//  copies stay, and an exFAT card is unaffected. Nothing that big is
//  written: planning only needs the sizes.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Files too big for the card")
struct FileSizeLimitTests {

    let limit = FileSizeLimit.fat(on: "card")
    let tooBig = UInt64(UInt32.max) + 1
    let biggest = UInt64(UInt32.max)

    private func volume(_ format: String?) -> VolumeInfo {
        VolumeInfo(url: URL(filePath: "/Volumes/X"), uuid: "U", name: "X", isRemovable: true, isEjectable: true,
                   isInternal: false, isRootFileSystem: false, formatDescription: format, totalCapacity: nil, availableCapacity: nil)
    }

    private func book(_ id: String, _ sizes: [UInt64], _ availability: TrackAvailability = .available) -> Audiobook {
        Audiobook(id: id, title: id, author: nil, durationSeconds: 60,
                  parts: sizes.enumerated().map { index, size in
                      AudiobookPart(fileURL: URL(filePath: "/tmp/\(id)-\(index).m4b"), trackNumber: index, discNumber: 0,
                                    durationSeconds: 60, fileSize: size)
                  }, availability: availability)
    }

    private func episode(_ id: String, _ size: UInt64, protected: Bool = false) -> PodcastEpisode {
        PodcastEpisode(id: id, showID: "S", showTitle: "Show", title: id, published: nil, fileURL: URL(filePath: "/tmp/\(id).mp3"),
                       fileSize: size, kind: .audio, playState: .unplayed, isProtected: protected)
    }

    // MARK: The limit

    @Test("Only FAT has a limit, and only on a connected card")
    func formats() {
        #expect(FileSizeLimit.of(volume("MS-DOS (FAT32)"), drive: "card")?.maximumBytes == 4_294_967_295)
        #expect(FileSizeLimit.of(volume("MS-DOS (FAT)"), drive: "card") != nil)
        for format in ["ExFAT", "Mac OS Extended (Journaled)", "APFS", nil] {
            #expect(FileSizeLimit.of(volume(format), drive: "card") == nil, "\(format ?? "none")")
        }
        #expect(!limit.refuses(biggest) && limit.refuses(tooBig))
    }

    @Test("One wording for every kind, with the drive's own word")
    func words() {
        #expect(limit.reason == "Too big for this card: FAT32 holds files under 4 GB")
        #expect(limit.shortReason == "Too big for this card")
        #expect(FileSizeLimit.fat(on: "iPod").reason == "Too big for this iPod: FAT32 holds files under 4 GB")
        // Another reason comes first.
        let set: FileSizeLimit? = limit
        #expect(set.whySkipped(makeCopyableTrack(id: "a", title: "A", size: tooBig)) == limit)
        #expect(set.whySkipped(makeCopyableTrack(id: "a", title: "A", availability: .cloudOnly)) == nil)
        #expect(set.whySkipped(book("B", [1], .drmProtected)) == nil && set.whySkipped(book("B", [tooBig])) == limit)
        #expect(set.whySkipped(episode("E", 1, protected: true)) == nil && set.whySkipped(episode("E", tooBig)) == limit)
    }

    // MARK: Songs

    private func snapshot(_ tracks: [Track]) -> LibrarySnapshot {
        LibrarySnapshot(tracks: tracks, playlists: [], mediaFolderURL: nil)
    }

    private let everything = SyncSelection(isEnabled: true, mode: .entireLibrary)

    private func plan(_ tracks: [Track], profile: DeviceProfile = .q2Pod, limit: FileSizeLimit?,
                      manifest: SyncManifest = SyncManifest(), conversion: MusicConversion? = nil,
                      onCard: [CardPath: UInt64] = [:]) -> SyncPlan {
        let formats = AudioOutputChooser(profile: profile, conversion: conversion, fileSizeLimit: limit)
        let selection = SelectionResolver.resolve(everything, in: snapshot(tracks), formats: formats)
        return SyncPlanner.plan(selection: selection,
                                allSelectedIDs: Set((selection.tracksToSync + selection.skippedTracks).map(\.id)),
                                manifest: manifest,
                                cardFiles: Dictionary(uniqueKeysWithValues: onCard.map {
                                    (CardLayout.caseKey($0.key), CardFile(path: $0.key, size: $0.value)) }),
                                layout: CardLayout(profile: profile, conversion: conversion), fileSizeLimit: limit)
    }

    @Test("A song over the limit is skipped, not copied; without a limit it's copied", arguments: SyncProfiles.all)
    func songs(profile: DeviceProfile) {
        let tracks = [makeCopyableTrack(id: "BIG", title: "Big", size: tooBig),
                      makeCopyableTrack(id: "FITS", title: "Fits", number: 2, size: biggest)]
        let onFAT = plan(tracks, profile: profile, limit: limit)
        #expect(onFAT.copies.map(\.track.id) == ["FITS"] && onFAT.skipped.map(\.id) == ["BIG"])
        #expect(onFAT.fileSizeLimit.whySkipped(onFAT.skipped[0]) == limit)
        #expect(plan(tracks, profile: profile, limit: nil).copies.count == 2)
    }

    @Test("With nothing else to do, an automatic sync has nothing to do")
    func automatic() {
        let alone = plan([makeCopyableTrack(id: "BIG", title: "Big", size: tooBig)], limit: limit)
        #expect(alone.isEmpty)
        #expect(alone.summary(applyRemovals: true, on: "card")
                == "Everything you chose is already on the card, except 1 song that can't sync.")
        #expect(AutoSyncPolicy.decide(plan: alone, assessment: SafetyAssessment(), on: "card") == .nothingToDo)
    }

    @Test("A good copy on the card stays where it is, whether the song's name changed or not", arguments: [false, true])
    func keptCopy(renamed: Bool) {
        let path = renamed ? "Music/Old/Album/01 Big.mp3" : "Music/Artist/Album/01 Big.mp3"
        var manifest = SyncManifest()
        manifest.entries["BIG"] = makeEntry(path, size: 500)
        let result = plan([makeCopyableTrack(id: "BIG", title: "Big", size: tooBig)], limit: limit, manifest: manifest,
                          onCard: [path: 500])
        #expect(result.copies.isEmpty && result.moves.isEmpty && result.removals.isEmpty && result.forgottenEntries.isEmpty)
        #expect(result.skipped.map(\.id) == ["BIG"])
        #expect(result.bytesFreedByUpdates == 0)
    }

    @Test("A converted song is judged by its converted size")
    func converted() {
        var song = makeCopyableTrack(id: "BIG", title: "Big", size: tooBig, fileURL: URL(filePath: "/tmp/big.wav"))
        song.bitRate = 1_411
        var conversion = MusicConversion()
        conversion.shrinkHighBitRate = true
        let small = plan([song], limit: limit, conversion: conversion)
        #expect(small.copies.map(\.track.id) == ["BIG"] && small.copies.first?.conversion != nil && small.skipped.isEmpty)
        #expect(plan([song], limit: limit).skipped.map(\.id) == ["BIG"])
    }

    @Test("An added cover counts too")
    func withCover() throws {
        let profile = try #require(SyncProfiles.all.first { $0.albumCovers?.writesFolderImage == false })
        let song = artTrack("A", size: biggest - 10)
        func result(covers: Bool) -> SyncPlan {
            SyncPlanner.plan(selection: resolved([song]), allSelectedIDs: ["A"], manifest: SyncManifest(), cardFiles: [:],
                             layout: CardLayout(profile: profile),
                             embeddedCovers: covers ? EmbeddedCoverRules(maximumPixels: 500) { _ in false } : nil,
                             fileSizeLimit: limit)
        }
        #expect(result(covers: false).copies.count == 1)
        #expect(result(covers: true).copies.isEmpty && result(covers: true).skipped.map(\.id) == ["A"])
    }

    // MARK: Audiobooks and podcasts

    @Test("A book with one file over the limit is skipped whole, and its copy stays")
    func audiobooks() {
        var manifest = SyncManifest()
        manifest.audiobooks = ["KEPT": AudiobookRecord(folder: "Audiobooks/KEPT", title: "KEPT", files: [
            AudiobookFileRecord(path: "Audiobooks/KEPT/KEPT-0.m4b", sourceSize: 5, cardSize: 5, syncedAt: .now)])]
        var card = AudiobookCardListing()
        card.files = [CardLayout.caseKey("Audiobooks/KEPT/KEPT-0.m4b"): CardFile(path: "Audiobooks/KEPT/KEPT-0.m4b", size: 5)]
        let books = [book("NEW", [10, tooBig]), book("KEPT", [tooBig]), book("OK", [biggest])]
        func result(_ limit: FileSizeLimit?) -> AudiobookPlan {
            AudiobookPlanner.plan(books: books, selection: AudiobookSelection(isEnabled: true, includesAll: true),
                                  manifest: manifest, card: card, folderName: "Audiobooks", nameBytes: 255,
                                  formats: AudioOutputChooser(profile: .q2Pod, fileSizeLimit: limit))
        }
        let onFAT = result(limit)
        #expect(Set(onFAT.copies.map(\.bookID)) == ["OK"] && onFAT.removals.isEmpty && onFAT.forgotten.isEmpty)
        #expect(onFAT.skipped.map(\.id) == ["NEW", "KEPT"])
        #expect(Set(result(nil).copies.map(\.bookID)) == ["NEW", "KEPT", "OK"] && result(nil).skipped.isEmpty)
    }

    @Test("An episode over the limit is skipped, and its copy stays")
    func podcasts() {
        var manifest = SyncManifest()
        manifest.podcasts = ["KEPT": PodcastEpisodeRecord(path: "Podcasts/Show/KEPT.mp3", showID: "S", showTitle: "Show",
                                                          title: "KEPT", sourceSize: 5, cardSize: 5, syncedAt: .now)]
        var card = CardFolderListing()
        card.files = [CardLayout.caseKey("Podcasts/Show/KEPT.mp3"): CardFile(path: "Podcasts/Show/KEPT.mp3", size: 5)]
        let shows = [PodcastShow(id: "S", title: "Show", author: nil,
                                 episodes: [episode("NEW", tooBig), episode("KEPT", tooBig), episode("OK", biggest)])]
        func result(_ limit: FileSizeLimit?) -> PodcastPlan {
            PodcastPlanner.plan(shows: shows, selection: PodcastSelection(isEnabled: true), manifest: manifest, card: card,
                                folderName: "Podcasts", nameBytes: 255,
                                formats: AudioOutputChooser(profile: .q2Pod, fileSizeLimit: limit))
        }
        let onFAT = result(limit)
        #expect(onFAT.copies.map(\.episodeID) == ["OK"] && onFAT.removals.isEmpty && onFAT.forgotten.isEmpty)
        #expect(Set(onFAT.skipped.map(\.id)) == ["NEW", "KEPT"])
        #expect(result(nil).copies.count == 3 && result(nil).skipped.isEmpty)
    }

    // MARK: Capacity bar and browsers

    @Test("The capacity bar counts none of them as to add")
    func capacity() {
        func toAdd(_ limit: FileSizeLimit?) -> Int64 {
            let formats = AudioOutputChooser(profile: .q2Pod, fileSizeLimit: limit)
            return CapacityEstimate.compute(
                totalBytes: 64_000_000_000, freeBytes: 60_000_000_000, manifest: SyncManifest(),
                selection: SelectionResolver.resolve(everything, in: snapshot([
                    makeCopyableTrack(id: "A", title: "A", size: tooBig), makeCopyableTrack(id: "B", title: "B", size: 100)]),
                    formats: formats),
                audiobooks: ([book("X", [tooBig]), book("Y", [20])], AudiobookSelection(isEnabled: true, includesAll: true)),
                podcasts: ([PodcastShow(id: "S", title: "Show", author: nil, episodes: [episode("E", tooBig), episode("F", 3)])],
                           PodcastSelection(isEnabled: true)),
                fileSizeLimit: limit).toAddBytes
        }
        #expect(toAdd(limit) == 123)
        #expect(toAdd(nil) == 123 + 3 * Int64(tooBig))
    }

    @Test("The browsers mark them as can't sync, chosen or not, only with a limit")
    func marks() {
        var onCard = SyncManifest()
        onCard.entries["ON"] = makeEntry("Music/On.mp3")
        onCard.audiobooks = [:]
        onCard.podcasts = [:]
        let record = CardContentsRecord(volumeUUID: "U", manifest: onCard)
        let tracks = [makeCopyableTrack(id: "BIG", title: "Big", size: tooBig), makeCopyableTrack(id: "ON", title: "On", size: tooBig),
                      makeCopyableTrack(id: "OK", title: "OK", size: 5)]
        for selection in [everything, SyncSelection(isEnabled: true, mode: .selectedItems)] {
            let marks = LibraryMarks(snapshot: snapshot(tracks), record: record, selection: selection,
                                     formats: AudioOutputChooser(profile: .q2Pod, fileSizeLimit: limit))
            #expect(marks.placement(of: "BIG") == .cantSync && marks.placement(of: "ON") == .onPlayer)
            #expect(marks.tooBig("BIG") == limit && marks.tooBig("OK") == nil)
            #expect(marks.marks(for: ["BIG", "ON", "OK"]).syncable == 1)
        }
        #expect(LibraryMarks(snapshot: snapshot(tracks), record: record, selection: everything).placement(of: "BIG") == .nextSync)
        let books = AudiobookSelection(isEnabled: true, includesAll: true)
        #expect(AudiobookMarks(record: record, selection: books, fileSizeLimit: limit).placement(of: book("B", [tooBig])) == .cantSync)
        #expect(AudiobookMarks(record: record, selection: books).placement(of: book("B", [tooBig])) == .nextSync)
        let shows = [PodcastShow(id: "S", title: "Show", author: nil, episodes: [episode("E", tooBig)])]
        let podcasts = PodcastSelection(isEnabled: true)
        #expect(PodcastMarks(record: record, selection: podcasts, shows: shows, fileSizeLimit: limit)
            .placement(of: shows[0].episodes[0]) == .cantSync)
        #expect(PodcastMarks(record: record, selection: podcasts, shows: shows).placement(of: shows[0].episodes[0]) == .nextSync)
    }

    @Test("A write the card's format refuses is recognized, however deep the cause is")
    func refusedWrite() {
        let cause = NSError(domain: NSPOSIXErrorDomain, code: Int(EFBIG))
        #expect(ErrorDetail.isFileTooBig(cause))
        #expect(ErrorDetail.isFileTooBig(NSError(domain: NSCocoaErrorDomain, code: 512, userInfo: [NSUnderlyingErrorKey: cause])))
        #expect(!ErrorDetail.isFileTooBig(NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))))
    }
}
