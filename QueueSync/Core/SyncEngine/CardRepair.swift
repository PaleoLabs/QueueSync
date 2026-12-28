//
//  CardRepair.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Plans making the files again that Verify Card found damaged, missing or
//  unreadable (#346), for the normal `SyncExecutor`: the same safety checks,
//  record and log as a sync.
//
//  RULES
//  • A file comes back as it was: a song is converted, or gets its cover, as
//    the record says, not as the settings say now. A changed setting waits
//    for the next sync, like everything else that sync would do.
//  • A cover's picture is chosen as a sync does: songs that lost their artwork
//    don't count (`LostArtwork`, #386).
//  • A file that can't be made again stays as it is on the card, with the
//    reason. The words are those used elsewhere for the same case.
//  • So does one that doesn't fit next to its old copy (#369). The others are
//    still made again.
//

import Foundation

/// What can be made again, and why the rest can't.
struct CardRepair: Sendable {

    /// Only the files to make again.
    var plan = SyncPlan()
    /// Those files.
    var fixable = Set<CardFileRef>()
    /// Why each other file can't be made again.
    var reasons: [CardFileRef: String] = [:]

    static let noArtwork = "No artwork for it on your Mac"

    /// The kinds whose library is needed to make these files again.
    static func kindsNeeded(for problems: [VerifyProblem], profile: DeviceProfile) -> Set<ContentKind> {
        Set(problems.map { kind(of: $0.file, profile: profile) })
    }

    /// The kind a file belongs to. Covers go with their folder's.
    private static func kind(of file: CardFileRef, profile: DeviceProfile) -> ContentKind {
        switch file {
        case .song, .playlist: .music
        case .audiobook: .audiobooks
        case .episode: .podcasts
        case .photo: .photos
        case .cover(let path):
            profile.contentFolderRule(for: path.split(separator: "/").map(String.init))?.kind ?? .music
        }
    }

    /// - Parameters:
    ///   - problems: From `CardVerifier.verify`.
    ///   - manifest: The card's record.
    ///   - sources: What's on the Mac.
    ///   - profile: The player.
    ///   - fileSizeLimit: The biggest file the card can hold (#278).
    ///   - freeBytes: Free space on the card now; `nil` if it can't be read,
    ///     and then nothing is left out for it.
    ///   - sizeOnCard: The size of a file on the card, `nil` if it's missing.
    ///   - artwork: Music, asked only about songs in the folder of a cover
    ///     to make again (#386). `nil` goes by `hasArtwork` alone.
    ///   - fileArtwork: Whether a song's own file has a picture.
    init(problems: [VerifyProblem], manifest: SyncManifest, sources: VerifySources, profile: DeviceProfile,
         fileSizeLimit: FileSizeLimit?, freeBytes: Int64?, sizeOnCard: (CardPath) -> UInt64?,
         artwork: (any AlbumArtworkProviding)?, fileArtwork: LostArtwork.FileCheck = FileArtwork.isInFile(of:)) {
        let drive = PlayerWording.drive(profile)
        let nameBytes = profile.nameRules.maximumBytes
        plan.fileSizeLimit = fileSizeLimit
        let coverFolders = Set(problems.compactMap {
            if case .cover(let path) = $0.file { SyncExecutor.folderKey(path) } else { nil }
        })
        let covers = coverFolders.isEmpty ? [:]
            : Self.covers(in: coverFolders, manifest: manifest, sources: sources, profile: profile,
                          artwork: artwork, fileArtwork: fileArtwork)

        /// The files that aren't on the card anymore: the log says ADD (#400).
        let missing = Set(problems.lazy.filter { $0.kind == .missing }.map(\.file))

        for problem in problems {
            let file = problem.file
            let isMissing = missing.contains(file)
            let replacedSize = sizeOnCard(problem.path) ?? 0
            /// Adds the file to the plan, or notes why not.
            func tooBig(_ bytes: UInt64) -> Bool {
                guard let fileSizeLimit, fileSizeLimit.refuses(bytes) else { return false }
                reasons[file] = fileSizeLimit.reason
                return true
            }
            switch file {
            case .song(let id):
                guard let entry = manifest.entries[id] else { continue }
                // The file as it is now, not at the last library read: that's
                // what's copied, and what the next sync compares with.
                guard let track = sources.tracks[id]?.withCurrentFileFacts() else {
                    reasons[file] = sources.reasonGone(.music); continue
                }
                guard track.isCopyable else { reasons[file] = track.unavailableReason; continue }
                let copy = CopyOperation(kind: .update, track: track, destination: problem.path, obsoletePath: nil,
                                         reason: "\(problem.explanation) on the \(drive)", conversion: entry.conversion,
                                         cover: EmbeddedCovers.recorded(on: entry), replacedSize: replacedSize,
                                         isMissing: isMissing)
                if tooBig(copy.bytes) { continue }
                plan.copies.append(copy)
                plan.tracksByID[id] = track

            case .audiobook(let id, let path):
                guard let record = manifest.audiobooks?[id] else { continue }
                guard let book = sources.books.first(where: { $0.id == id }) else {
                    reasons[file] = sources.reasonGone(.audiobooks); continue
                }
                guard book.availability == .available else {
                    reasons[file] = book.availability.reportDescription; continue
                }
                guard let part = sources.part(of: book, at: path, nameBytes: nameBytes) else {
                    reasons[file] = VerifySources.gone; continue
                }
                if tooBig(part.fileSize) { continue }
                // As in a sync: a missing part of a book that's still there
                // is an update of that book.
                let isBookMissing = isMissing && record.files.allSatisfy { missing.contains(.audiobook(id, $0.path)) }
                plan.audiobooks.copies.append(AudiobookCopy(kind: .update, bookID: id, bookTitle: record.title,
                                                            folder: record.folder, source: part.fileURL,
                                                            sourceSize: part.fileSize, destination: path,
                                                            replacedSize: replacedSize, isMissing: isBookMissing))

            case .episode(let id):
                guard let episode = sources.episode(id) else { reasons[file] = sources.reasonGone(.podcasts); continue }
                guard episode.canSync else {
                    reasons[file] = episode.isEmptyFile ? TrackAvailability.emptyFileReason : VerifySources.gone
                    continue
                }
                if tooBig(episode.fileSize) { continue }
                plan.podcasts.copies.append(PodcastCopy(kind: .update, episodeID: id, showID: episode.showID,
                                                        showTitle: episode.showTitle, title: episode.title,
                                                        source: episode.fileURL, sourceSize: episode.fileSize,
                                                        destination: problem.path, replacedSize: replacedSize,
                                                        isMissing: isMissing))

            case .photo(let key):
                guard let record = manifest.photos?[key] else { continue }
                guard let asset = sources.photos[record.assetID] else {
                    reasons[file] = sources.reasonGone(.photos); continue
                }
                plan.photos.copies.append(PhotoCopy(kind: .update, assetID: record.assetID, albumID: record.albumID,
                                                    albumTitle: record.albumTitle, destination: record.path,
                                                    modified: asset.modified, estimatedSize: record.cardSize,
                                                    replacedSize: replacedSize, isMissing: isMissing))

            case .cover(let path):
                guard var cover = covers[CardLayout.caseKey(path)] else {
                    reasons[file] = sources.unread[Self.kind(of: file, profile: profile)] ?? Self.noArtwork
                    continue
                }
                cover.isUpdate = !isMissing
                plan.coverWrites.append(cover)

            case .playlist(let id):
                guard let playlist = sources.playlists[id] else { reasons[file] = sources.reasonGone(.music); continue }
                plan.playlistPlan.writes.append(PlannedPlaylist(playlist: playlist, path: problem.path,
                                                                nameWasChanged: false))
                for id in playlist.trackIDs { plan.tracksByID[id] = plan.tracksByID[id] ?? sources.tracks[id] }
            }
            fixable.insert(file)
        }
        if let freeBytes { leaveOutWhatDoesNotFit(freeBytes: freeBytes) }
    }

    /// Takes the files that wouldn't fit while they're copied out of the plan.
    private mutating func leaveOutWhatDoesNotFit(freeBytes: Int64) {
        let shortages = plan.copyShortages(freeBytes: freeBytes, skippingThem: true)
        guard !shortages.isEmpty else { return }
        for shortage in shortages {
            reasons[shortage.step.file] = "Needs about \(fileSizeText(shortage.missingBytes)) more free space"
        }
        let left = Set(shortages.map(\.step.file))
        fixable.subtract(left)
        plan.copies.removeAll { left.contains(.song($0.track.id)) }
        plan.audiobooks.copies.removeAll { left.contains(.audiobook($0.bookID, $0.destination)) }
        plan.podcasts.copies.removeAll { left.contains(.episode($0.episodeID)) }
        plan.photos.copies.removeAll { left.contains(.photo($0.key)) }
    }

    /// The covers the card's songs in `folders` (`SyncExecutor.folderKey`),
    /// and all its books and episodes, would get now, by `caseKey`. An empty
    /// card listing makes the planners plan them all.
    private static func covers(in folders: Set<String>, manifest: SyncManifest, sources: VerifySources,
                               profile: DeviceProfile, artwork: (any AlbumArtworkProviding)?,
                               fileArtwork: LostArtwork.FileCheck) -> [String: CoverWrite] {
        guard let rules = profile.albumCovers else { return [:] }
        let inFolders = manifest.entries.filter { folders.contains(SyncExecutor.folderKey($0.value.path)) }
        // As in `SyncPlanner`, but no picture counts as on the card: these
        // covers are damaged or missing, so a picture is needed now.
        let tracks = LostArtwork.correct(inFolders.keys.compactMap { sources.tracks[$0] },
                                         album: { inFolders[$0.id].map { SyncExecutor.folderKey($0.path) } },
                                         coversOnCard: [], artwork: artwork, fileCheck: fileArtwork).tracks
        let songs = AlbumCovers.plan(tracks: tracks,
                                     finalPaths: manifest.entries.mapValues(\.path), manifest: manifest,
                                     cardFiles: [:], covers: rules)
        let others = FolderCovers.plan(books: sources.books, audiobooks: AudiobookPlan(), shows: sources.shows,
                                       podcasts: PodcastPlan(), manifest: manifest, cardFiles: [:], covers: rules)
        return Dictionary((songs + others).map { (CardLayout.caseKey($0.path), $0) }, uniquingKeysWith: { first, _ in first })
    }
}

extension EmbeddedCovers {

    /// What the record says a copy got, to make it again the same way.
    static func recorded(on entry: SyncManifest.Entry) -> CoverDecision? {
        if entry.coverLeftOut == true { return .leaveOut }
        // The key is the picture song's ID, its date, a WAV's picture and the size.
        guard let key = entry.embeddedCover, let song = pictureSongID(ofKey: key),
              let pixels = key.split(separator: "@").last.flatMap({ Int($0) }) else { return nil }
        return .add(EmbeddedCover(sourceTrackID: song, key: key, maximumPixels: pixels))
    }
}
