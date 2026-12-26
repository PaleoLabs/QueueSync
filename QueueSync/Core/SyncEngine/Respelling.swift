//
//  Respelling.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Makes folder and file names on the card follow Music when only their
//  capitals change (#289): "Theory of A Deadman" → "Theory of a Deadman".
//  FAT and exFAT take both for one name, so nothing else notices: a song
//  keeps its path, and a copy over it keeps the folder's old capitals.
//
//  THE RULE
//  • A folder (artist or album) gets a new spelling only if all of
//    QueueSync's songs that stay in it agree on it. With two spellings of
//    one artist in Music, a card can only have one folder for both: it keeps
//    the one it has, or it would go back and forth at every sync.
//  • A song's file follows its own title. A " (2)" keeps its number.
//
//  HOW IT FITS
//      SyncPlanner.plan ──passes 1 and 2──▶ SyncPlan ──`respell`──▶ SyncPlan
//          folders: `folderRenames`, done before any song is moved or copied
//          songs otherwise unchanged: ordinary `moves` (Rename Songs)
//          updated songs: their `destination`, in the new spelling
//  What's compared is the spelling ON THE CARD, from its listing, not the
//  record's. So a sync that was cut off is simply finished by the next one,
//  and since the record is always compared ignoring case, an old spelling
//  there never loses a song. The record follows with the folder.
//

import Foundation

/// Giving a folder on the card new capitals, or a new name
/// (`PhotoAlbumRename`, #351).
struct FolderRename: Codable, Sendable, Hashable {
    /// The folder with its old name, its parents already in their new spelling.
    let from: CardPath
    let to: CardPath

    /// A path inside the folder in its new spelling; any other as it is.
    func applied(to path: CardPath) -> CardPath {
        guard CardLayout.caseKey(path).hasPrefix(CardLayout.caseKey(from) + "/") else { return path }
        let depth = from.split(separator: "/").count
        return ([to] + path.split(separator: "/").dropFirst(depth).map(String.init)).joined(separator: "/")
    }
}

extension SyncManifest {

    /// Follows a folder that got new capitals: its songs and covers.
    mutating func apply(_ rename: FolderRename) {
        for (id, entry) in entries { entries[id]?.path = rename.applied(to: entry.path) }
        if let covers = albumCovers {
            albumCovers = Dictionary(covers.map { (rename.applied(to: $0.key), $0.value) }, uniquingKeysWith: { first, _ in first })
        }
        photos = photos?.mapValues { photo in
            var photo = photo
            photo.path = rename.applied(to: photo.path)
            return photo
        }
    }
}

extension SyncPlan {

    /// `true` if the sync adds, updates, renames, records, removes or
    /// forgets a song, so playlists may change.
    var changesSongs: Bool {
        !(copies.isEmpty && moves.isEmpty && removals.isEmpty && adoptions.isEmpty && forgottenEntries.isEmpty)
    }

    /// Gives every planned path the spelling its folders will have, and plans
    /// what must be renamed on the card for it (see the file header).
    ///
    /// - Parameters:
    ///   - kept: Songs that keep their path (unchanged and updated in place),
    ///     with that path as Music spells it now.
    ///   - tracks: Every song to sync, in the order they're copied.
    ///   - manifest: The card's record.
    ///   - cardFiles: Files in the Music folder, keyed by `caseKey`.
    ///   - layout: Where songs go.
    mutating func respell(kept: [PersistentID: CardPath], tracks: [Track], manifest: SyncManifest,
                          cardFiles: [String: CardFile], layout: CardLayout) {
        // Where each song will be, as Music spells it.
        var wanted = kept
        for copy in copies { wanted[copy.track.id] = copy.destination }
        for move in moves { wanted[move.track.id] = move.to }
        for adoption in adoptions { wanted[adoption.track.id] = layout.preferredPath(for: adoption.track) }

        var folders = FolderSpellings(cardFiles: cardFiles)
        for track in tracks { if let path = wanted[track.id] { folders.addSong(at: path) } }
        // Songs that can't be copied now stay in their folder, and have a say.
        for track in skipped {
            guard let path = manifest.entries[track.id]?.path, cardFiles[CardLayout.caseKey(path)] != nil else { continue }
            folders.addKeptSong(at: path, folder: layout.preferredFolder(for: track))
        }
        folderRenames = folders.renames()

        /// The path of a file on the card as it's spelled there, when it
        /// differs from `path` in capitals only.
        func otherSpelling(of path: CardPath) -> CardPath? {
            guard let file = cardFiles[CardLayout.caseKey(path)] else { return nil }
            // Not the Music folder's own name, which is never renamed.
            let new = path.split(separator: "/").map(String.init), old = file.path.split(separator: "/").map(String.init)
            guard new.dropFirst() != old.dropFirst() else { return nil }
            return (new.prefix(1) + old.dropFirst()).joined(separator: "/")
        }

        for index in copies.indices {
            copies[index].destination = folders.spelled(copies[index].destination)
            copies[index].preferred = copies[index].preferred.map { folders.spelled($0) }
            if kept[copies[index].track.id] != nil { copies[index].nameOnCard = otherSpelling(of: copies[index].destination) }
        }
        for index in moves.indices {
            moves[index].to = folders.spelled(moves[index].to)
            moves[index].preferred = moves[index].preferred.map { folders.spelled($0) }
        }
        let copied = Set(copies.map(\.track.id))
        for track in tracks where !copied.contains(track.id) {
            guard let path = kept[track.id].map({ folders.spelled($0) }) else { continue }
            if let old = otherSpelling(of: path) {
                moves.append(MoveOperation(track: track, from: old, to: path))
                unchangedCount -= 1
            } else if manifest.entries[track.id]?.path != path {
                recordedSpellings[track.id] = path
            }
        }
        for adoption in adoptions {
            let path = folders.spelled(wanted[adoption.track.id] ?? adoption.path)
            if let old = otherSpelling(of: path) { moves.append(MoveOperation(track: adoption.track, from: old, to: path)) }
        }
    }
}

/// How the artist and album folders in the Music folder are spelled: on the
/// card now, and in Music.
private struct FolderSpellings {

    /// Each folder's name on the card, by the `caseKey` of its path. More
    /// than one only on a card whose format tells capitals apart.
    private var onCard: [String: Set<String>] = [:]
    /// The names its songs want, the first to be copied first.
    private var wanted: [String: [String]] = [:]
    /// Each such folder's path, as a song's path spells it.
    private var paths: [String: CardPath] = [:]
    /// Folders with a song this sync looks after, not only skipped ones.
    private var synced = Set<String>()

    init(cardFiles: [String: CardFile]) {
        for (key, file) in cardFiles { Self.forEachFolder(of: file.path, key: key) { key, name, _ in
            onCard[key, default: []].insert(name)
        } }
    }

    /// Calls `body` with the key, name and path of each folder a file is in,
    /// below the Music folder, outermost first.
    private static func forEachFolder(of path: CardPath, key: String, _ body: (String, String, CardPath) -> Void) {
        let names = path.split(separator: "/"), keys = key.split(separator: "/")
        guard names.count == keys.count, names.count > 2 else { return }
        for index in 1..<(names.count - 1) {
            body(keys[...index].joined(separator: "/"), String(names[index]), names[...index].joined(separator: "/"))
        }
    }

    mutating func addSong(at path: CardPath) {
        Self.forEachFolder(of: path, key: CardLayout.caseKey(path)) { key, name, folder in
            synced.insert(key)
            paths[key] = paths[key] ?? folder
            add(name, for: key)
        }
    }

    /// A song that stays at `path` though it isn't copied now. It only has a
    /// say in folders that are still its own.
    mutating func addKeptSong(at path: CardPath, folder: CardPath) {
        let own = CardLayout.caseKey(path)
        Self.forEachFolder(of: folder + "/x", key: CardLayout.caseKey(folder + "/x")) { key, name, _ in
            if own.hasPrefix(key + "/") { add(name, for: key) }
        }
    }

    private mutating func add(_ name: String, for key: String) {
        if wanted[key]?.contains(name) != true { wanted[key, default: []].append(name) }
    }

    /// The folder's name after the sync, or `nil` to leave names as they are.
    private func finalName(_ key: String) -> String? {
        let names = wanted[key] ?? []
        guard let current = onCard[key] else { return names.first } // A new folder.
        guard current.count == 1, let current = current.first else { return nil }
        return names.count == 1 && synced.contains(key) ? names[0] : current
    }

    /// A song's path with its folders spelled as they'll be.
    func spelled(_ path: CardPath) -> CardPath {
        var parts = path.split(separator: "/").map(String.init)
        var index = 1
        Self.forEachFolder(of: path, key: CardLayout.caseKey(path)) { key, _, _ in
            if let name = finalName(key) { parts[index] = name }
            index += 1
        }
        return parts.joined(separator: "/")
    }

    /// The folders to rename, artists before their albums.
    func renames() -> [FolderRename] {
        var result: [FolderRename] = []
        for (key, path) in paths {
            guard let old = onCard[key], old.count == 1, let old = old.first, let new = finalName(key), new != old else { continue }
            let parent = ((spelled(path + "/x") as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent
            result.append(FolderRename(from: "\(parent)/\(old)", to: "\(parent)/\(new)"))
        }
        return result.sorted { ($0.to.split(separator: "/").count, $0.to) < ($1.to.split(separator: "/").count, $1.to) }
    }
}
