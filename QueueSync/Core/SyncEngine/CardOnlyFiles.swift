//
//  CardOnlyFiles.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Finds music on the card that QueueSync didn't put there ("card-only"
//  music), so you can decide, item by item, what happens to each one.
//  Nothing is ever deleted automatically.
//
//  WHAT COUNTS
//  Audio files copied by hand, by another app, an old sync tool…, never in
//  reserved items, the app's own state folder or the playlist folder. Where
//  else it looks is the player's `cardOnlyMusicScope`: only the music folder
//  (the default: a phone's card is full of ringtones and recordings), or the
//  whole card for a player that plays music from anywhere.
//  Songs QueueSync synced that have since left the Music library aren't
//  card-only: `SyncPlanner` removes them (#322).
//
//  THE CHOICES
//  Leave (the default) · Move to Mac (copy to Downloads › QueueSync Recovered,
//  then delete from the card once the copy is checked) · Delete.
//
//  HOW IT FITS
//      card scan + manifest ──▶ CardOnlyFinder ──▶ [CardOnlyItem]
//      AudioTagReader fills in tags ──▶ preview lists them with a choice each
//      SyncExecutor applies the choices (copy-backs through RecoveryCopier)
//

import AVFoundation
import Foundation

/// What to do with one card-only file.
enum CardOnlyAction: String, Sendable, CaseIterable, Identifiable, Codable {
    case leave
    /// Copy to the Mac, then delete from the card if the copy worked.
    case moveToMac
    case delete

    var id: String { rawValue }

    /// Label for menus, e.g. "Leave on Card".
    ///
    /// - Parameter drive: The drive, as `PlayerWording.driveTitle` says it.
    func title(on drive: String) -> String {
        switch self {
        case .leave:       return "Leave on \(drive)"
        case .moveToMac:   return "Move to Mac"
        case .delete:      return "Delete from \(drive)"
        }
    }

    /// Label for a choice that covers a whole group, e.g. "Leave All on Card".
    func allTitle(on drive: String) -> String {
        switch self {
        case .leave:       return "Leave All on \(drive)"
        case .moveToMac:   return "Move All to Mac"
        case .delete:      return "Delete All from \(drive)"
        }
    }

    /// `true` if the file leaves the card's music.
    var removesFromCard: Bool { self == .moveToMac || self == .delete }

}

/// The two kinds of card-only music the preview lists separately, each
/// with its own choice.
enum CardOnlyGroup: String, Sendable, CaseIterable, Identifiable, Hashable {
    /// Not put there by QueueSync, and not known to be in the library.
    case unmanaged
    /// A copy of a song the library has as a local file.
    case inLibrary

    var id: String { rawValue }

    /// The group an item belongs in.
    init(_ item: CardOnlyItem) {
        self = item.isInLibrary ? .inLibrary : .unmanaged
    }

    /// The group's heading.
    var title: String {
        switch self {
        case .unmanaged: return "Not Put There by QueueSync"
        case .inLibrary: return "Already in Your Library"
        }
    }

    var explanation: String {
        switch self {
        case .unmanaged: return "Copied by hand or by another app."
        case .inLibrary: return "Copies of songs your library has, so there's nothing to move to your Mac. Delete frees their space."
        }
    }

    /// The line in the preview's choice box, e.g. "67 songs on the card
    /// weren't put there by QueueSync."
    ///
    /// - Parameter drive: The drive, as `PlayerWording.drive` says it.
    func summary(count: Int, on drive: String) -> String {
        let songs = (count == 1 ? "1 song" : "\(count.formatted()) songs") + " on the \(drive)"
        switch self {
        case .unmanaged: return "\(songs) \(count == 1 ? "wasn't" : "weren't") put there by QueueSync."
        case .inLibrary:
            return count == 1 ? "\(songs) is an extra copy of a song in your library."
                : "\(songs) are extra copies of songs in your library."
        }
    }

    /// The choices that make sense here: copying a song your library
    /// already has does nothing, so Move to Mac isn't offered.
    var actions: [CardOnlyAction] {
        self == .inLibrary ? [.leave, .delete] : CardOnlyAction.allCases
    }

    /// `true` if any of the files can be moved to the Mac, so it's worth
    /// saying what that does.
    static func offersMoveToMac(for items: [CardOnlyItem]) -> Bool {
        items.contains { CardOnlyGroup($0).actions.contains(.moveToMac) }
    }

    /// The warning before files are deleted for good. Only when every one
    /// is an extra copy of a library song does it say the songs stay and
    /// leave out Move to Mac, which those don't offer (#220); otherwise a
    /// file may be the only copy, so it suggests keeping one.
    ///
    /// - Parameter items: The files set to Delete.
    static func deleteWarning(for items: [CardOnlyItem]) -> String {
        if !items.isEmpty, items.allSatisfy({ CardOnlyGroup($0) == .inLibrary }) {
            return items.count == 1
                ? "This file is an extra copy of a song in your library. The song stays in your library, but the copy can't be recovered after deleting."
                : "These files are extra copies of songs in your library. The songs stay in your library, but the copies can't be recovered after deleting."
        }
        return "\(items.count == 1 ? "This file isn't" : "These files aren't") in your Mac library selection and can't be recovered after deleting. Choose “Move to Mac” instead to keep a copy in Downloads › QueueSync Recovered."
    }
}

/// The user's card-only choices: one per group, which either covers every
/// file in the group or hands over to per-file choices.
struct CardOnlyChoices: Sendable, Equatable {

    /// A group's choice.
    enum GroupChoice: Sendable, Hashable {
        /// Every file in the group gets this action.
        case all(CardOnlyAction)
        /// Each file has its own action.
        case individually
    }

    /// Groups not listed are "Leave All on Card".
    var groups: [CardOnlyGroup: GroupChoice] = [:]
    /// Per-file choices. Kept while a group covers everything, so they come
    /// back when the group returns to "Choose Individually".
    var perFile: [CardPath: CardOnlyAction] = [:]

    func choice(for group: CardOnlyGroup) -> GroupChoice { groups[group] ?? .all(.leave) }

    /// What happens to one file.
    func action(for item: CardOnlyItem) -> CardOnlyAction {
        let group = CardOnlyGroup(item)
        switch choice(for: group) {
        case .all(let action): return action
        case .individually:
            let action = perFile[item.path] ?? .leave
            return group.actions.contains(action) ? action : .leave
        }
    }

    /// Every item's action, for `SyncOptions.cardOnlyActions` (Leave is
    /// left out, as "missing" means leave).
    func actions(for items: [CardOnlyItem]) -> [CardPath: CardOnlyAction] {
        var result: [CardPath: CardOnlyAction] = [:]
        for item in items {
            let action = action(for: item)
            if action != .leave { result[item.path] = action }
        }
        return result
    }

    /// Changes a group's choice. Switching to "Choose Individually" starts
    /// files that have no choice of their own on the group's previous one.
    mutating func setChoice(_ choice: GroupChoice, for group: CardOnlyGroup, items: [CardOnlyItem]) {
        if choice == .individually, case .all(let previous) = self.choice(for: group) {
            for item in items where CardOnlyGroup(item) == group && perFile[item.path] == nil {
                perFile[item.path] = previous
            }
        }
        groups[group] = choice
    }
}

/// One card-only music file.
struct CardOnlyItem: Sendable, Hashable, Identifiable {
    let path: CardPath
    let size: UInt64
    /// Tags, if they could be read.
    var title: String?
    var artist: String?
    var album: String?
    var durationSeconds: Double?
    /// `true` if your library has this song as a local file already
    /// (matched by title, artist and length). Copying it back is skipped.
    var isInLibrary = false

    var id: CardPath { path }

    /// e.g. "Adele — Hello", or the file name when untagged.
    var displayName: String {
        guard let title else { return (path as NSString).lastPathComponent }
        return [artist, title].compactMap { $0 }.joined(separator: " — ")
    }
}

/// Card-only files from one album, for the preview's album rows.
struct CardOnlyAlbum: Sendable, Identifiable {
    /// Folder and album name, so two "Greatest Hits" stay apart.
    let id: String
    /// The album tag, or the folder name for untagged files.
    let title: String
    /// Set when every song has the same artist.
    let artist: String?
    let items: [CardOnlyItem]

    var size: UInt64 { items.reduce(0) { $0 + $1.size } }

    /// e.g. "The SteelDrivers — Hammer Down".
    var displayName: String { [artist, title].compactMap { $0 }.joined(separator: " — ") }

    /// Groups items by folder and album tag, keeping their order.
    static func group(_ items: [CardOnlyItem]) -> [CardOnlyAlbum] {
        var order: [String] = []
        var byKey: [String: [CardOnlyItem]] = [:]
        for item in items {
            let folder = (item.path as NSString).deletingLastPathComponent
            let key = "\(folder.lowercased())|\(item.album?.lowercased() ?? "")"
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(item)
        }
        return order.map { key in
            let songs = byKey[key] ?? []
            let first = songs[0]
            let folder = (first.path as NSString).deletingLastPathComponent
            let title = first.album ?? (folder.isEmpty ? "Unknown Album" : (folder as NSString).lastPathComponent)
            let artists = Set(songs.map { $0.artist ?? "" })
            let artist = artists.count == 1 ? first.artist : nil
            return CardOnlyAlbum(id: key, title: title, artist: artist, items: songs)
        }
    }
}

/// Finds card-only music.
enum CardOnlyFinder {

    /// Lists card-only files.
    ///
    /// - Parameters:
    ///   - allCardFiles: Every non-reserved file on the card (whole-card scan).
    ///   - manifest: Songs QueueSync manages, never listed.
    ///   - adoptedPaths: Files this sync's plan adopts (library songs already
    ///     on the card but missing from the manifest, e.g. after a sync was
    ///     interrupted before it saved the manifest). They're about to be
    ///     managed, so they're not card-only, and must never be offered for
    ///     trashing or deleting.
    ///   - profile: Folder names, and where to look (`cardOnlyMusicScope`):
    ///     the whole card, or only the music folder.
    /// - Returns: Items sorted by path.
    static func find(allCardFiles: [String: CardFile], manifest: SyncManifest,
                     adoptedPaths: [CardPath] = [], profile: DeviceProfile) -> [CardOnlyItem] {
        let managedKeys = Set(manifest.entries.values.map { CardLayout.caseKey($0.path) })
            .union(adoptedPaths.map(CardLayout.caseKey))
        // QueueSync's state, playlists, and the folders of the other kinds
        // it syncs (a book in Audiobooks/ isn't card-only music, even on a
        // player that doesn't reserve that folder).
        // Playlists inside the music folder (#180) don't skip it: they
        // aren't audio files, so they're never listed anyway.
        let playlistFolder = profile.playlistsInMusicFolder ? nil : profile.playlists?.folderName
        let skipped = ([profile.appStateFolderName] + [playlistFolder].compactMap { $0 }
            + profile.contentFolderRules.map(\.folderName)).filter { !$0.isEmpty }
        let skippedTopFolders = Set(skipped.map { $0.lowercased() })
        let musicFolder = profile.musicFolderName.lowercased()
        var items: [CardOnlyItem] = []

        for (key, file) in allCardFiles where !managedKeys.contains(key) {
            let top = file.path.split(separator: "/").first.map { String($0).lowercased() } ?? ""
            guard !skippedTopFolders.contains(top) else { continue }
            // Only inside the music folder unless the player plays music
            // from anywhere (a loose file at the root has no folder).
            if profile.cardOnlyMusicScope == .musicFolder,
               top != musicFolder || !file.path.contains("/") { continue }
            let ext = (file.path as NSString).pathExtension.lowercased()
            guard AudioFiles.recognisedExtensions.contains(ext) else { continue }
            items.append(CardOnlyItem(path: file.path, size: file.size))
        }
        return items.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    /// Marks items your library already has as LOCAL files (same title and
    /// artist, ignoring case, and length within 2 seconds). A cloud-only
    /// match doesn't count: then the card copy may be the only file. One
    /// QueueSync may not open does: its file is on this Mac (#284).
    static func markLibraryMatches(_ items: inout [CardOnlyItem], snapshot: LibrarySnapshot) {
        var index: [String: [Track]] = [:]
        for track in snapshot.tracks where track.isCopyable || track.availability == .noAccess {
            index[matchKey(title: track.title, artist: track.artist), default: []].append(track)
        }
        for i in items.indices {
            guard let title = items[i].title,
                  let candidates = index[matchKey(title: title, artist: items[i].artist)] else { continue }
            if let duration = items[i].durationSeconds {
                items[i].isInLibrary = candidates.contains { abs($0.durationSeconds - duration) <= 2 }
            } else {
                items[i].isInLibrary = false // Without a length we can't be sure.
            }
        }
    }

    /// Turns new-song copies into adoptions of the same song already on the
    /// card, for music copied there by hand (in Finder, say).
    ///
    /// A card-only file counts as the same song when it's in the music
    /// folder (not in a hidden folder), its title and artist match (ignoring
    /// case), its length is within 2 seconds, and its size equals the Mac
    /// file's exactly. Then, instead of copying the song again, the plan
    /// adopts that file and moves it to QueueSync's path for it, and it's no
    /// longer card-only. Other matches stay card-only (marked "already in
    /// your library"), for the user to trash or delete.
    ///
    /// Call after `fillTags` and `markLibraryMatches`, with the plan's
    /// `cardOnly` filled in.
    ///
    /// - Parameters:
    ///   - plan: The plan to adjust.
    ///   - musicFolderName: The card's music folder, e.g. "Music".
    /// - Returns: How many copies were turned into adoptions.
    @discardableResult
    static func adoptIdenticalCopies(in plan: inout SyncPlan, musicFolderName: String) -> Int {
        let musicFolder = musicFolderName.lowercased()
        // Candidates by title|artist; each is used at most once.
        var candidates: [String: [CardOnlyItem]] = [:]
        for item in plan.cardOnly where item.isInLibrary {
            let parts = item.path.split(separator: "/").map(String.init)
            guard parts.count >= 2, parts[0].lowercased() == musicFolder,
                  !parts.contains(where: { $0.hasPrefix(".") }),
                  let title = item.title, item.durationSeconds != nil else { continue }
            candidates[matchKey(title: title, artist: item.artist), default: []].append(item)
        }
        guard !candidates.isEmpty else { return 0 }

        var adopted = Set<CardPath>()
        var keptCopies: [CopyOperation] = []
        for copy in plan.copies {
            let track = copy.track
            let key = matchKey(title: track.title, artist: track.artist)
            // A song to convert never matches a hand-copied file: its size differs.
            guard copy.kind == .add, copy.conversion == nil,
                  let index = candidates[key]?.firstIndex(where: { item in
                      item.size == track.fileSize
                          && abs((item.durationSeconds ?? -10) - track.durationSeconds) <= 2
                  }),
                  let item = candidates[key]?.remove(at: index) else {
                keptCopies.append(copy)
                continue
            }
            plan.adoptions.append(AdoptOperation(track: track, path: item.path, size: item.size))
            if CardLayout.caseKey(item.path) != CardLayout.caseKey(copy.destination) {
                plan.moves.append(MoveOperation(track: track, from: item.path, to: copy.destination))
            }
            adopted.insert(item.path)
        }
        plan.copies = keptCopies
        plan.cardOnly.removeAll { adopted.contains($0.path) }
        return adopted.count
    }

    private static func matchKey(title: String, artist: String?) -> String {
        "\(title.lowercased())|\((artist ?? "").lowercased())"
    }
}

/// How far the card check has got: song files opened so far, of those
/// `AudioTagReader.fillTags` will open (#176). Shown like the Photos read's
/// `PhotoReadProgress`.
struct CardCheckProgress: Equatable, Sendable, ReadCount {
    let done: Int
    let total: Int
    /// What the text calls the drive (`PlayerWording.drive`); empty until
    /// `SyncCoordinator` names it.
    var drive = ""

    /// "Checking songs on the iPod…".
    var title: String { "Checking songs on the \(drive)…" }

    /// "400 of 2,600 songs", the line under `title` (#232).
    var countLine: String { countText("songs") }
}

/// Reads basic tags from an audio file (read-only), using AVFoundation.
enum AudioTagReader {

    /// Fills in every item's title, artist, album and length.
    ///
    /// - Parameters:
    ///   - items: Items to complete.
    ///   - cardRoot: The card root, to build file URLs.
    ///   - onProgress: Called after each file is opened (read or not), with
    ///     the count of files to open; never when there are none. May be
    ///     called on any thread.
    /// - Side effects: Opens files for reading only. Stops early, leaving
    ///   the rest as they are, if the task is cancelled.
    static func fillTags(_ items: inout [CardOnlyItem], cardRoot: URL,
                         onProgress: (@Sendable (CardCheckProgress) -> Void)? = nil) async {
        let total = items.count
        var done = 0
        for i in items.indices {
            if Task.isCancelled { return }
            // Counted whether or not the file can be read.
            defer {
                done += 1
                onProgress?(CardCheckProgress(done: done, total: total))
            }
            let url = cardRoot.appending(path: items[i].path)
            let asset = AVURLAsset(url: url)
            // `try?` turns any failure (unreadable or unsupported file) into
            // nil, so one odd file can't stop the scan.
            guard let (metadata, duration) = try? await asset.load(.commonMetadata, .duration) else { continue }
            items[i].durationSeconds = duration.seconds.isFinite ? duration.seconds : items[i].durationSeconds
            items[i].title = await string(.commonIdentifierTitle, in: metadata)
            items[i].artist = await string(.commonIdentifierArtist, in: metadata)
            items[i].album = await string(.commonIdentifierAlbumName, in: metadata)
        }
    }

    /// The first string value for a metadata identifier, if any.
    private static func string(_ identifier: AVMetadataIdentifier, in metadata: [AVMetadataItem]) async -> String? {
        let matches = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: identifier)
        guard let item = matches.first else { return nil }
        return (try? await item.load(.stringValue))?.nonEmpty
    }
}
