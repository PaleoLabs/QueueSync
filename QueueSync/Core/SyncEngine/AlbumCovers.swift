//
//  AlbumCovers.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Puts a cover file (e.g. `cover.jpg`) in each album folder on the card,
//  made from the album's artwork in Apple Music, so the player shows covers
//  even for songs whose files have no artwork embedded. (Apple Music often
//  keeps artwork in its own database rather than inside the song file.)
//
//  WHAT THE PLAYER LOOKS FOR
//  The profile's `albumCovers` block: the file name to write, the largest
//  size the player decodes safely, and the names it reads as a folder's
//  picture. Why each player's values are what they are is in its notes
//  in docs/research (the values: BuiltInPlayers.json). Covers are always
//  baseline RGB JPEGs (`CoverImage.makeJPEG`), which small players decode
//  cheaply; a large progressive JPEG or PNG can run one out of memory.
//
//  RULES
//  • Only folders holding songs QueueSync manages get a cover.
//  • A folder that already has your own picture (any of the player's
//    `folderArtworkNames`) is left alone: QueueSync never replaces
//    artwork it didn't write.
//  • QueueSync's covers are recorded in the manifest (`albumCovers`). A cover
//    is written again if its file went missing or the album's artwork
//    source changed, and removed when its folder no longer holds any
//    managed song (so the empty folder can go too).
//  • A picture you put in a cover's place, under the same name, is yours:
//    it's never replaced or removed (`isOurs`, #350).
//  • It's also removed when the album has no artwork in Music anymore (#340),
//    but only if Music says so for every song, twice (`withoutArtwork`, then
//    the executor).
//
//  SAFETY
//  The artwork is READ from Apple Music (`LibraryArtworkReader`, read-only
//  ITLibrary) and converted in memory. Nothing is written to the library.
//

import Foundation

/// Where a cover's picture comes from.
enum CoverSource: Sendable, Hashable {
    /// A song's artwork in Apple Music (album covers).
    case track(PersistentID)
    /// The picture inside an audio file (an audiobook's part).
    case embedded(URL)
    /// An image file (a show's artwork in the Podcasts app's cache).
    case imageFile(URL)
}

/// A cover to write on the card.
struct CoverWrite: Sendable, Hashable, Identifiable {
    /// e.g. `Music/Adele/25/cover.jpg`.
    let path: CardPath
    /// Where the picture comes from.
    let source: CoverSource
    /// Identifies the artwork source, to notice changes later.
    let sourceKey: String
    /// For the preview, e.g. "Adele — 25", a book's or a show's title.
    let albumName: String
    /// `true` if it replaces a cover QueueSync wrote earlier whose picture
    /// changed (an Update in the preview's counts), `false` for a new one.
    var isUpdate = false
    var id: CardPath { path }

    /// The song whose artwork is used, for album covers.
    var trackID: PersistentID? {
        if case .track(let id) = source { return id }
        return nil
    }
}

/// Reads an album's artwork from the library: raw image bytes (JPEG, PNG…).
protocol AlbumArtworkProviding: Sendable {
    /// The artwork image data for a track, or `nil` if there's none.
    func artworkData(for trackID: PersistentID) -> Data?
    /// Whether there is a picture, told apart from not being able to ask.
    func artwork(for trackID: PersistentID) -> ArtworkAnswer
}

extension AlbumArtworkProviding {
    /// For a reader that can always answer.
    func artwork(for trackID: PersistentID) -> ArtworkAnswer {
        artworkData(for: trackID) == nil ? .none : .picture
    }
}

/// Planning covers.
enum AlbumCovers {

    /// The rules for writing folder images: the player's cover rules when
    /// the user turned covers on and the player reads a picture file, else
    /// `nil`, which also takes away every folder image QueueSync wrote.
    static func folderImageRules(_ covers: AlbumCoverFeature?, on: Bool) -> AlbumCoverFeature? {
        guard on, let covers, covers.writesFolderImage else { return nil }
        return covers
    }

    /// `true` when Add covers is on but the player (or its firmware) doesn't
    /// use cover files: why QueueSync's come off, when covers aren't turned
    /// off (#370). A custom player without covers had its own Add covers
    /// turned off, so it doesn't count.
    static func playerUsesNoFiles(_ covers: AlbumCoverFeature?, on: Bool, isCustomPlayer: Bool) -> Bool {
        guard on else { return false }
        return covers.map { !$0.writesFolderImage } ?? !isCustomPlayer
    }

    /// Plans the covers for the songs that will be on the card.
    ///
    /// - Parameters:
    ///   - tracks: Songs that will be on the card after the sync.
    ///   - finalPaths: Each of those songs' card path after the sync.
    ///   - manifest: The card's manifest (for QueueSync's own covers).
    ///   - cardFiles: Files now in the Music folder, keyed by `caseKey`.
    ///   - covers: The player's cover rules.
    ///   - coverWasReplaced: `CardFileSystem.coverWasReplaced(at:entry:)`.
    /// - Returns: Covers to write (new, missing or changed).
    static func plan(tracks: [Track], finalPaths: [PersistentID: CardPath],
                     manifest: SyncManifest, cardFiles: [String: CardFile],
                     covers: AlbumCoverFeature,
                     coverWasReplaced: CoverCheck = { _, _ in false }) -> [CoverWrite] {
        // Group songs by album folder (case-insensitive, as FAT is).
        var folders: [String: (folder: CardPath, tracks: [Track])] = [:]
        for track in tracks {
            guard let path = finalPaths[track.id] else { continue }
            let folder = (path as NSString).deletingLastPathComponent
            guard !folder.isEmpty else { continue }
            folders[CardLayout.caseKey(folder), default: (folder, [])].tracks.append(track)
        }

        let ours = ourCovers(in: manifest)
        var writes: [CoverWrite] = []
        for (_, group) in folders {
            // The first song (by disc and track) that has artwork.
            let ordered = group.tracks.sorted(by: isEarlier)
            guard let source = ordered.first(where: { $0.hasArtwork == true }) else { continue }
            let recorded = ours[CardLayout.caseKey("\(group.folder)/\(covers.fileName)")]?.sourceKey
            if let write = write(in: group.folder, source: .track(source.id),
                                 sourceKey: sourceKey(for: source, recorded: recorded),
                                 name: "\(source.effectiveAlbumArtist) — \(source.displayAlbum)",
                                 ours: ours, cardFiles: cardFiles, covers: covers,
                                 coverWasReplaced: coverWasReplaced) {
                writes.append(write)
            }
        }
        return writes.sorted { SortKey.compare($0.path, $1.path) }
    }

    /// The order an album's songs are looked at for a picture: by disc and track.
    static func isEarlier(_ a: Track, _ b: Track) -> Bool {
        (a.discNumber, a.trackNumber, a.title) < (b.discNumber, b.trackNumber, b.title)
    }

    /// The pictures (`sourceKey`) that are covers on the card already.
    static func sourcesOnCard(_ manifest: SyncManifest, cardFiles: [String: CardFile]) -> Set<String> {
        Set((manifest.albumCovers ?? [:]).filter { path, entry in
            entry.isUpcoming != true && cardFiles[CardLayout.caseKey(path)] != nil
        }.values.map(\.sourceKey))
    }

    /// QueueSync's covers of albums that have no artwork in Music anymore,
    /// with the album's songs (#340).
    ///
    /// Only when it's certain: Music says so for every song in the folder,
    /// each song's own file can be read and has no picture (#353), and none of the album's chosen songs is one it may not know about (its
    /// file missing or empty, only in iCloud, or not open to QueueSync).
    ///
    /// - Parameters:
    ///   - tracks, finalPaths, manifest, cardFiles: As for `plan`.
    ///   - skipped: Chosen songs that can't be copied.
    ///   - preferredPath: Where a skipped song would go.
    ///   - fileCheck: Whether a song's own file has a picture, asked only
    ///     about songs in a folder whose cover would go.
    ///   - coverWasReplaced: `CardFileSystem.coverWasReplaced(at:entry:)`.
    static func withoutArtwork(tracks: [Track], skipped: [Track], finalPaths: [PersistentID: CardPath],
                               manifest: SyncManifest, cardFiles: [String: CardFile],
                               preferredPath: (Track) -> CardPath,
                               fileCheck: LostArtwork.FileCheck,
                               coverWasReplaced: CoverCheck) -> [CardPath: [PersistentID]] {
        guard let covers = manifest.albumCovers, !covers.isEmpty else { return [:] }
        var songs: [String: [Track]] = [:]
        var uncertain = Set<String>()
        for track in tracks {
            guard let path = finalPaths[track.id] else { continue }
            let folder = SyncExecutor.folderKey(path)
            songs[folder, default: []].append(track)
            if track.hasArtwork != false { uncertain.insert(folder) }
        }
        for track in skipped {
            let isKnown = track.hasArtwork == false && (track.isCopyable || track.availability == .drmProtected)
            for path in [manifest.entries[track.id]?.path, preferredPath(track)].compactMap({ $0 }) {
                let folder = SyncExecutor.folderKey(path)
                if isKnown { songs[folder]?.append(track) } else { uncertain.insert(folder) }
            }
        }
        var result: [CardPath: [PersistentID]] = [:]
        for (path, entry) in covers {
            let folder = SyncExecutor.folderKey(path)
            guard let songs = songs[folder], !uncertain.contains(folder), cardFiles[CardLayout.caseKey(path)] != nil,
                  !coverWasReplaced(path, entry), songs.allSatisfy({ fileCheck($0) == false }) else { continue }
            result[path] = songs.map(\.id)
        }
        return result
    }

    /// Whether the user put a picture of their own in the place of a cover
    /// QueueSync wrote, given its card path and record.
    typealias CoverCheck = (CardPath, SyncManifest.CoverEntry) -> Bool

    /// `true` if a cover file is still the one QueueSync wrote (#350): the
    /// same date (other bytes are then damage), or the same bytes under
    /// another date. Not `CardStamp.isSameDate`, which allows for time zones:
    /// a picture saved some quarter hours from the cover would pass for it.
    /// A record without a stamp only has the date to go by (`isAsWritten`).
    ///
    /// - Parameter sha: The file's `CardStamp.sha`, or `nil` if it can't be
    ///   read. Asked only when the date is another one.
    static func isOurs(_ entry: SyncManifest.CoverEntry, fileDate: Date, sha: () -> String?) -> Bool {
        guard let stamp = entry.stamp else { return isAsWritten(entry, fileDate: fileDate) }
        return abs(fileDate.timeIntervalSince1970 - Double(stamp.date)) <= 3 || sha() == stamp.sha
    }

    /// `true` if a cover file has the date QueueSync wrote it: a picture
    /// copied over it has its own. FAT keeps dates to 2 seconds and in local
    /// time, so one hour off (daylight saving) is the same date. When in
    /// doubt it isn't, and the file stays.
    ///
    /// A cover listed before it was written (`isUpcoming`) was written up to
    /// one save of the record later.
    static func isAsWritten(_ entry: SyncManifest.CoverEntry, fileDate: Date) -> Bool {
        let late = fileDate.timeIntervalSince(entry.writtenAt)
        let latest = entry.isUpcoming == true ? 120.0 : 3.0
        return [0.0, -3_600, 3_600].contains { (-10.0...latest).contains(late - $0) }
    }

    /// QueueSync's covers from the manifest, keyed by `caseKey`.
    static func ourCovers(in manifest: SyncManifest) -> [String: SyncManifest.CoverEntry] {
        Dictionary((manifest.albumCovers ?? [:]).map { (CardLayout.caseKey($0.key), $0.value) },
                   uniquingKeysWith: { first, _ in first })
    }

    /// The cover to write in one folder, or `nil` if the folder has your
    /// own artwork or QueueSync's cover there is up to date.
    ///
    /// - Parameters:
    ///   - folder: The folder on the card.
    ///   - source, sourceKey, name: The picture, its change key, and the
    ///     name the preview shows.
    ///   - ours: `ourCovers(in:)`.
    ///   - cardFiles: Files on the card around `folder`, keyed by `caseKey`.
    ///   - covers: The player's cover rules.
    ///   - pictureMayDiffer: Write QueueSync's cover again though its key
    ///     is the same.
    ///   - coverWasReplaced: `CardFileSystem.coverWasReplaced(at:entry:)`,
    ///     asked only about a cover that would be replaced.
    static func write(in folder: CardPath, source: CoverSource, sourceKey: String, name: String,
                      ours: [String: SyncManifest.CoverEntry], cardFiles: [String: CardFile],
                      covers: AlbumCoverFeature, pictureMayDiffer: Bool = false,
                      coverWasReplaced: CoverCheck = { _, _ in false }) -> CoverWrite? {
        let coverPath = "\(folder)/\(covers.fileName)"
        let coverKey = CardLayout.caseKey(coverPath)
        let existing = ours[coverKey]

        // Someone else's artwork in this folder? Leave the folder alone.
        if existing == nil {
            let hasOwnArt = covers.folderArtworkNames.contains { cardFiles[CardLayout.caseKey("\(folder)/\($0)")] != nil }
            if hasOwnArt { return nil }
        }
        if let existing, existing.sourceKey == sourceKey, cardFiles[coverKey] != nil, !pictureMayDiffer { return nil }
        // The user's picture took the cover's place (#350).
        if let existing, cardFiles[coverKey] != nil, coverWasReplaced(coverPath, existing) { return nil }
        return CoverWrite(path: coverPath, source: source, sourceKey: sourceKey, albumName: name,
                          isUpdate: existing != nil && cardFiles[coverKey] != nil)
    }

    /// The track and its file's modification date: changes when the album's
    /// first song changes, or Music saves new artwork in its file. Music
    /// can't save it in a WAV, so a WAV's key also has its picture's
    /// fingerprint, after a "#" (#366). Artwork replaced in a locked file
    /// isn't noticed: nothing Music reports changes then either.
    ///
    /// - Parameter recorded: The key on record for the same cover. If the
    ///   picture's fingerprint isn't known (Music wasn't asked, or couldn't
    ///   answer), the recorded one of the same song and date counts, so the
    ///   cover stays.
    static func sourceKey(for track: Track, recorded: String? = nil) -> String {
        let key = "\(track.id)@\(Int(track.modifiedDate?.timeIntervalSince1970 ?? 0))"
        if let fingerprint = track.artworkFingerprint { return "\(key)#\(fingerprint)" }
        guard let recorded, recorded.hasPrefix("\(key)#") else { return key }
        // A cover inside a song has its size after another "@".
        return key + recorded.dropFirst(key.count).prefix { $0 != "@" }
    }

    /// A picture's fingerprint for `sourceKey`: the start of its SHA-256.
    static func fingerprint(of picture: Data) -> String {
        String(FileHasher.sha(of: picture).prefix(16))
    }
}

/// Covers for audiobook and podcast folders (#81, #82): the player's cover
/// file in each book's folder and each show's folder, by the same rules as
/// album covers.
///
/// SOURCES (read-only)
/// • A book: the picture inside its first part that has one
///   (`Audiobook.artworkFileURL`). Apple Books keeps no other cover for
///   audiobooks that QueueSync can read, so a book without one gets none.
/// • A show: its artwork in the Podcasts app's image cache
///   (`PodcastShow.artworkURL`). Nothing is downloaded; a show whose
///   artwork isn't cached gets none until it is.
enum FolderCovers {

    /// The files `plan` checks for an existing cover: the Audiobooks
    /// and Podcasts folders' own listings. Not the whole-card scan, which
    /// skips reserved root folders, so it never sees these covers (#101).
    static func cardFiles(audiobooks: CardFolderListing, podcasts: CardFolderListing) -> [String: CardFile] {
        audiobooks.files.merging(podcasts.files) { first, _ in first }
    }

    /// The covers to write for books and shows that will be on the card
    /// after the sync.
    ///
    /// - Parameters:
    ///   - books: All of Apple Books' audiobooks, or `nil` if not read.
    ///   - audiobooks: This sync's audiobook plan.
    ///   - shows: The Podcasts app's shows, or `nil` if not read.
    ///   - podcasts: This sync's podcast plan.
    ///   - manifest: The card's manifest.
    ///   - cardFiles: Files in the Audiobooks and Podcasts folders, keyed
    ///     by `caseKey`.
    ///   - covers: The player's cover rules.
    ///   - coverWasReplaced: `CardFileSystem.coverWasReplaced(at:entry:)`.
    static func plan(books: [Audiobook]?, audiobooks: AudiobookPlan,
                     shows: [PodcastShow]?, podcasts: PodcastPlan,
                     manifest: SyncManifest, cardFiles: [String: CardFile],
                     covers: AlbumCoverFeature,
                     coverWasReplaced: AlbumCovers.CoverCheck = { _, _ in false }) -> [CoverWrite] {
        let ours = AlbumCovers.ourCovers(in: manifest)
        var writes: [CoverWrite] = []

        if let books {
            let byID = Dictionary(books.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            // Files copied again: the picture inside may have changed too (#269).
            let updated = Set(audiobooks.copies.filter { $0.kind == .update }.map(\.source))
            for (id, folder) in bookFolders(audiobooks: audiobooks, manifest: manifest) {
                guard let book = byID[id], let art = book.artworkFileURL else { continue }
                let size = book.parts.first { $0.fileURL == art }?.fileSize ?? 0
                if let write = AlbumCovers.write(in: folder, source: .embedded(art),
                                                 sourceKey: "book:\(id)@\(art.lastPathComponent)#\(size)",
                                                 name: book.title, ours: ours, cardFiles: cardFiles,
                                                 covers: covers, pictureMayDiffer: updated.contains(art),
                                                 coverWasReplaced: coverWasReplaced) {
                    writes.append(write)
                }
            }
        }

        if let shows {
            let byID = Dictionary(shows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for (folder, id) in showFolders(podcasts: podcasts, manifest: manifest) {
                guard let show = byID[id], let art = show.artworkURL else { continue }
                if let write = AlbumCovers.write(in: folder, source: .imageFile(art),
                                                 sourceKey: "show:\(id)@\(art.lastPathComponent)",
                                                 name: show.title, ours: ours, cardFiles: cardFiles,
                                                 covers: covers, coverWasReplaced: coverWasReplaced) {
                    writes.append(write)
                }
            }
        }
        return writes.sorted { SortKey.compare($0.path, $1.path) }
    }

    /// Each book's folder after the sync, by book ID. Books being removed
    /// are left out.
    static func bookFolders(audiobooks: AudiobookPlan, manifest: SyncManifest) -> [String: CardPath] {
        var folders = (manifest.audiobooks ?? [:]).mapValues(\.folder)
        for (id, record) in audiobooks.adoptions { folders[id] = record.folder }
        for copy in audiobooks.copies { folders[copy.bookID] = copy.folder }
        for id in audiobooks.forgotten { folders[id] = nil }
        for removal in audiobooks.bookRemovals { folders[removal.bookID] = nil }
        return folders
    }

    /// Each show folder after the sync, with its show's ID. Episodes being
    /// removed are left out; a folder holding two shows' episodes (it
    /// shouldn't) takes the first by path.
    static func showFolders(podcasts: PodcastPlan, manifest: SyncManifest) -> [CardPath: String] {
        var paths: [String: (path: CardPath, showID: String)] = [:]
        for (id, record) in manifest.podcasts ?? [:] { paths[id] = (record.path, record.showID) }
        for id in podcasts.forgotten { paths[id] = nil }
        for removal in podcasts.removals { paths[removal.episodeID] = nil }
        for copy in podcasts.copies { paths[copy.episodeID] = (copy.destination, copy.showID) }
        var folders: [CardPath: String] = [:]
        for (path, showID) in paths.values.sorted(by: { SortKey.compare($0.path, $1.path) }) {
            guard let slash = path.lastIndex(of: "/") else { continue }
            let folder = String(path[..<slash])
            if folders[folder] == nil { folders[folder] = showID }
        }
        return folders
    }
}
