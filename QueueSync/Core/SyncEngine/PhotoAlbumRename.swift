//
//  PhotoAlbumRename.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Makes a photo album's folder follow the album's new name (#351), as
//  artist and album folders do. The whole folder is renamed on the card,
//  with any files of the user's own in it: nothing is copied again.
//  Audiobook and podcast folders keep their names: some players store the
//  place in a book or an episode by its path, and would lose it.
//
//  THE RULE
//  • What's compared is the name ON THE CARD with the name it should have,
//    not the recorded title. So a card synced before this, and a sync that
//    was cut off, are put right by the next one.
//  • The new name is always free on the card, else it gets " (2)". Two
//    folders are never merged. A " (2)" stays, or it would change at every
//    sync.
//  • A folder that holds two albums' photos stays.
//
//  HOW IT FITS
//      PhotoPlanner ──`PhotoAlbumFolders`──▶ `PhotoPlan.folderRenames`
//      SyncExecutor: after the photos' removals and copies. The plan's paths
//          are the old ones until then, so a rename that fails leaves
//          everything right under the old name.
//  The renames are noted in the record first (`pendingFolderRenames`). Cut
//  off before the record has the new paths, `SyncManifest.load` puts it
//  right, or everything in the folder would be copied again.
//

import Foundation

/// A photo album's folder that gets a new name.
struct PhotoAlbumRename: Sendable, Hashable, Identifiable {
    let albumID: String
    /// Its new title, for the record.
    let title: String
    let folder: FolderRename

    var id: CardPath { folder.from }
}

/// Works out the albums' new folder names, one at a time.
struct PhotoAlbumFolders {
    private let folderName: String
    private let nameBytes: Int
    /// Each folder's name on the card, by `CardLayout.caseKey`.
    private var onCard: [String: CardPath] = [:]
    private var taken: Set<String>

    /// - Parameters:
    ///   - folderName: The photo folder, e.g. `Photos`.
    ///   - taken: `CardLayout.caseKey`s no folder may get: everything in
    ///     that folder now, and every recorded folder.
    init(card: CardFolderListing, folderName: String, taken: Set<String>, nameBytes: Int) {
        self.folderName = folderName
        self.taken = taken
        self.nameBytes = nameBytes
        for file in card.files.values {
            guard let folder = Self.parent(of: file.path) else { continue }
            onCard[CardLayout.caseKey(folder)] = folder
        }
    }

    /// The rename an album's folder needs, or `nil` if its name is right.
    ///
    /// - Parameters:
    ///   - folder: Its recorded folder.
    ///   - recordedTitles: Its titles in the record: a title that itself
    ///     ends in " (2)" isn't a name that was taken.
    mutating func rename(albumID: String, title: String, folder: CardPath, recordedTitles: [String]) -> PhotoAlbumRename? {
        // A title that's missing for now is no new name.
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let parent = Self.parent(of: folder), CardLayout.caseKey(parent) == CardLayout.caseKey(folderName) else { return nil }
        let own = CardLayout.caseKey(folder)
        let from = onCard[own] ?? folder
        let name = (from as NSString).lastPathComponent
        func cleaned(_ title: String) -> String {
            FilenameSanitizer.sanitizeComponent(title, fallback: "Album", maximumBytes: nameBytes)
        }
        let preferred = cleaned(title)
        var new = preferred
        if CardLayout.caseKey(name) != CardLayout.caseKey(preferred) {
            let wasTitle = recordedTitles.contains { CardLayout.caseKey(cleaned($0)) == CardLayout.caseKey(name) }
            if !wasTitle, let suffix = Self.numberSuffix(of: name),
               case let numbered = FilenameSanitizer.truncate(preferred, maximumBytes: nameBytes - suffix.utf8.count) + suffix,
               CardLayout.caseKey(numbered) == CardLayout.caseKey(name) {
                new = numbered
            } else {
                let free = AudiobookPlanner.freeFolder("\(parent)/\(preferred)", taken: taken.subtracting([own]),
                                                       nameBytes: nameBytes)
                new = (free as NSString).lastPathComponent
            }
        }
        guard new != name else { return nil }
        let to = ((from as NSString).deletingLastPathComponent as NSString).appendingPathComponent(new)
        taken.insert(CardLayout.caseKey(to))
        return PhotoAlbumRename(albumID: albumID, title: title, folder: FolderRename(from: from, to: to))
    }

    private static func parent(of path: CardPath) -> CardPath? {
        path.lastIndex(of: "/").map { String(path[..<$0]) }
    }

    /// " (2)" for "Title (2)".
    private static func numberSuffix(of name: String) -> String? {
        guard name.hasSuffix(")"), let open = name.range(of: " (", options: .backwards) else { return nil }
        let digits = name[open.upperBound...].dropLast()
        guard let number = Int(digits), number >= 2, String(number) == digits else { return nil }
        return " (\(number))"
    }
}

extension SyncManifest {

    /// Records an album folder's new name: the photos' paths, and the title.
    mutating func apply(_ rename: PhotoAlbumRename) {
        apply(rename.folder)
        photos = photos?.mapValues { photo in
            var photo = photo
            if photo.albumID == rename.albumID { photo.albumTitle = rename.title }
            return photo
        }
    }

    /// Finishes the record of folder renames a sync was cut off in: each
    /// whose old folder is gone and whose new one is there was done.
    mutating func finishPendingFolderRenames(cardRoot: URL) {
        for rename in pendingFolderRenames ?? [] {
            var info = stat()
            guard lstat(cardRoot.appending(path: rename.from).path, &info) != 0, errno == ENOENT,
                  lstat(cardRoot.appending(path: rename.to).path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR else { continue }
            apply(rename)
        }
        pendingFolderRenames = nil
    }
}
