//
//  AudiobookSync.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Plans the audiobook part of a sync (issue #48): which books to copy to
//  the card, which are already there, and which QueueSync copied earlier
//  but are no longer wanted.
//
//  ON THE CARD (Q2 Pod only)
//      Audiobooks/<book title>/<part file name>
//      e.g.  Audiobooks/The Martian/The Martian - Andy Weir.m4b
//            Audiobooks/Contact/01 Contact Part 1 of 2.m4b
//  `Audiobooks/` gives Q2 Pod's Library its Audiobooks row: books resume,
//  have chapters, and stay out of music lists and shuffle. One folder per
//  book; parts keep their file names (sanitised for the card).
//
//  SAFETY
//  • `Audiobooks/` is a reserved folder; `PathGuard` lets QueueSync change
//    only `Audiobooks/<book>/<audio file>` there, and only on Q2 Pod.
//  • QueueSync records every book it copies in the manifest
//    (`SyncManifest.audiobooks`) and only ever replaces or removes files
//    recorded there. Anything else in `Audiobooks/` is left alone; a new
//    book never goes into a folder that's already there, unless that
//    folder already holds exactly the book's files (then they're adopted).
//  • Removing a book that's no longer wanted is a removal like a song's:
//    only when the user ticks "remove" in the review sheet, never in an
//    automatic sync. A book that's chosen but can't be copied right now
//    (protected, not downloaded) stays on the card.
//  • If Apple Books' list can't be read, or is missing, the caller doesn't
//    plan audiobooks at all, so nothing goes. An empty list is trusted: the
//    last book was deleted (#324). With audiobooks off, the caller passes an
//    empty list without reading Books, and everything goes (#312).
//
//  HOW IT FITS
//  `SyncCoordinator` scans `Audiobooks/`, calls `AudiobookPlanner.plan`
//  and stores the result in `SyncPlan.audiobooks`; `SyncExecutor` applies
//  it: books no longer wanted go before anything is copied, the rest comes
//  after the songs.
//

import Foundation

// MARK: - Manifest records

/// A book QueueSync put on the card.
struct AudiobookRecord: Codable, Sendable, Hashable {
    /// Its folder, e.g. `Audiobooks/The Martian`.
    var folder: CardPath
    /// Its title when copied (names it in reports after it leaves Books).
    var title: String
    /// Its files on the card.
    var files: [AudiobookFileRecord]
}

/// One file of a book QueueSync put on the card.
struct AudiobookFileRecord: Codable, Sendable, Hashable {
    var path: CardPath
    /// The Mac file's size when copied.
    var sourceSize: UInt64
    /// The card file's size after copying.
    var cardSize: UInt64
    var syncedAt: Date
    /// Its SHA-256 and date, for Verify Card (#346).
    var stamp: CardStamp? = nil
}

// MARK: - Card listing

/// The card's `Audiobooks/` listing (the same shape serves `Podcasts/`).
typealias AudiobookCardListing = CardFolderListing

/// What's in a two-level content folder on the card: `Audiobooks/` or
/// `Podcasts/`.
struct CardFolderListing: Sendable, Equatable {
    /// Files at `<Folder>/<folder>/<file>` (and `<Folder>/<file>` if asked
    /// for), keyed by `CardLayout.caseKey`.
    var files: [String: CardFile] = [:]
    /// Folders directly inside the top folder, as `caseKey`s of their paths.
    var folders: Set<String> = []

    /// Lists `Audiobooks/` two levels deep. Hidden items are skipped.
    ///
    /// - Side effects: None (reads directory listings and sizes only).
    static func scan(on fileSystem: CardFileSystem) -> CardFolderListing {
        scan(folderName: fileSystem.pathGuard.profile.audiobooks?.folderName, on: fileSystem)
    }

    /// Lists a top folder (e.g. `Podcasts`) two levels deep. Hidden items
    /// are skipped; `nil` gives an empty listing.
    ///
    /// - Parameter includeLooseFiles: Also list files directly in the top
    ///   folder (`Photos/<photo>`, which All Photos shows).
    /// - Side effects: None (reads directory listings and sizes only).
    static func scan(folderName: String?, on fileSystem: CardFileSystem,
                     includeLooseFiles: Bool = false) -> CardFolderListing {
        var ignored = CardReadProblems()
        return scan(folderName: folderName, on: fileSystem, includeLooseFiles: includeLooseFiles, problems: &ignored)
    }

    /// The same, also noting the folders that couldn't be read. A sync uses
    /// this one, and checks them before planning.
    static func scan(folderName: String?, on fileSystem: CardFileSystem, includeLooseFiles: Bool = false,
                     problems: inout CardReadProblems) -> CardFolderListing {
        var listing = CardFolderListing()
        guard let name = folderName else { return listing }
        let root = fileSystem.pathGuard.cardRoot.appending(path: name, directoryHint: .isDirectory)
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        let books: [URL]
        do {
            books = try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        } catch {
            problems.add(name, error)
            return listing
        }
        for book in books {
            let values = try? book.resourceValues(forKeys: Set(keys))
            if includeLooseFiles, values?.isSymbolicLink != true, values?.isRegularFile == true {
                let path = "\(name)/\(book.lastPathComponent)".precomposedStringWithCanonicalMapping
                listing.files[CardLayout.caseKey(path)] = CardFile(path: path, size: UInt64(values?.fileSize ?? 0))
                continue
            }
            guard values?.isSymbolicLink != true, values?.isDirectory == true else { continue }
            let folder = "\(name)/\(book.lastPathComponent)".precomposedStringWithCanonicalMapping
            listing.folders.insert(CardLayout.caseKey(folder))
            let files: [URL]
            do {
                files = try fm.contentsOfDirectory(at: book, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
            } catch {
                problems.add(folder, error)
                continue
            }
            for file in files {
                let values = try? file.resourceValues(forKeys: Set(keys))
                guard values?.isSymbolicLink != true, values?.isRegularFile == true else { continue }
                let path = "\(folder)/\(file.lastPathComponent)".precomposedStringWithCanonicalMapping
                listing.files[CardLayout.caseKey(path)] = CardFile(path: path, size: UInt64(values?.fileSize ?? 0))
            }
        }
        return listing
    }
}

// MARK: - Plan

/// Copying one audiobook file to the card.
struct AudiobookCopy: Sendable, Hashable, Identifiable {
    enum Kind: String, Sendable { case add, update }
    let kind: Kind
    let bookID: String
    let bookTitle: String
    /// The book's folder on the card.
    let folder: CardPath
    let source: URL
    let sourceSize: UInt64
    let destination: CardPath
    /// Size of the older file this replaces, 0 for none.
    var replacedSize: UInt64 = 0
    /// `true` if none of the book's recorded files is on the card anymore.
    var isMissing = false
    var id: CardPath { destination }

    /// `true` if it counts as Add (`CopyOperation.isAdd`, #396). A missing
    /// part of a book that's still there is an update of that book.
    var isAdd: Bool { kind == .add || isMissing }
}

/// Removing one file QueueSync copied earlier.
struct AudiobookRemoval: Sendable, Hashable, Identifiable {

    /// Why a book leaves the card, shown under it in Ready to Sync.
    enum Reason: Sendable, Hashable {
        /// Not in what's chosen on the Audiobooks tab.
        case notChosen
        /// No longer in Apple Books.
        case notInBooks
        /// In a format the player can't play.
        case cantPlay
        /// Audiobooks are turned off for the player.
        case audiobooksOff
    }

    let bookID: String
    let bookTitle: String
    let path: CardPath
    let cardSize: UInt64
    /// `true` if the book is still wanted and this file is just no longer
    /// one of its parts: removed with the book's update, without asking.
    let isReplaced: Bool
    var reason: Reason = .notChosen
    var id: CardPath { path }
}

/// The audiobook part of a sync.
struct AudiobookPlan: Sendable, Equatable {
    var copies: [AudiobookCopy] = []
    /// Files of books no longer wanted, and replaced files of wanted books.
    var removals: [AudiobookRemoval] = []
    /// Books whose files are already in their folder: recorded, not copied.
    var adoptions: [String: AudiobookRecord] = [:]
    /// Records whose files are all gone and whose book isn't wanted.
    var forgotten: [String] = []
    /// Wanted books already on the card as they are.
    var unchangedBooks = 0
    /// Chosen books that can't be copied (protected, not downloaded, or
    /// with a file too big for the card's format, #278).
    var skipped: [Audiobook] = []
    /// Chosen books with a part in a format the player can't play. Not
    /// kept: a copy already on the card is removed.
    var unplayable: [Unplayable<Audiobook>] = []
    /// Set when books weren't planned at all, e.g. Apple Books couldn't be
    /// read. Shown in the review sheet; nothing on the card changes.
    var note: String?

    var bytesToCopy: UInt64 { copies.reduce(0) { $0 + $1.sourceSize } }
    /// Removals that need the user's "remove" choice.
    var bookRemovals: [AudiobookRemoval] { removals.filter { !$0.isReplaced } }
    /// Removals done as part of updating a wanted book.
    var replacedFiles: [AudiobookRemoval] { removals.filter(\.isReplaced) }
    /// Bytes freed by copying over older files. Files replaced under another
    /// name are `replacedFiles`.
    var bytesFreedByUpdates: UInt64 { copies.reduce(0) { $0 + $1.replacedSize } }
    var bytesFreedByRemovals: UInt64 { bookRemovals.reduce(0) { $0 + $1.cardSize } }
    /// Books to add or update, counted once each.
    var booksToCopy: Int { Set(copies.map(\.bookID)).count }
    var booksToRemove: Int { Set(bookRemovals.map(\.bookID)).count }
    /// Books being updated: any part copied over an older one, or any old
    /// part replaced. Each book counted once.
    var booksToUpdate: Int { updatedBookIDs.count }
    /// Books with nothing on the card yet: new ones, and ones deleted there.
    var booksToAdd: Int { Set(copies.map(\.bookID)).subtracting(updatedBookIDs).count }

    /// The books counted as updated; the rest of those copied are added.
    var updatedBookIDs: Set<String> {
        Set(copies.filter { !$0.isAdd }.map(\.bookID)).union(replacedFiles.map(\.bookID))
    }

    var isEmpty: Bool {
        copies.isEmpty && removals.isEmpty && adoptions.isEmpty && forgotten.isEmpty
    }
}

/// Builds the audiobook plan. Pure: changes nothing.
enum AudiobookPlanner {

    /// - Parameters:
    ///   - books: Every audiobook in Apple Books (any availability), from a
    ///     list that could be read, or none with audiobooks off: with none,
    ///     every recorded book goes.
    ///   - selection: The Q2's Audiobooks settings.
    ///   - manifest: The card's manifest.
    ///   - card: What's in `Audiobooks/` now.
    ///   - folderName: The profile's audiobooks folder (`Audiobooks`).
    ///   - nameBytes: The player's longest name (`NameRules.maximumBytes`).
    ///   - formats: The player's audio formats. A book with any part the
    ///     player can't play is left out whole, and so is one with a part
    ///     over `formats.fileSizeLimit`, whose copy on the card is kept.
    ///   - showFolders: `CardLayout.caseKey`s of podcast show folders
    ///     QueueSync manages in the same folder, on a player whose books
    ///     and shows share one (the Innioasis Y1 and Y2, #184). A new book
    ///     never goes into one, and never adopts one.
    static func plan(books: [Audiobook], selection: AudiobookSelection, manifest: SyncManifest,
                     card: AudiobookCardListing, folderName: String, nameBytes: Int,
                     formats: AudioOutputChooser = .everything,
                     showFolders: Set<String> = []) -> AudiobookPlan {
        var plan = AudiobookPlan()
        let records = manifest.audiobooks ?? [:]
        var wanted: [Audiobook] = []
        var tooBig = Set<String>()
        for book in selection.books(from: books) {
            if let why = formats.cantPlay(book) {
                plan.unplayable.append(Unplayable(item: book, why: why))
            } else if formats.fileSizeLimit?.refuses(book) == true {
                tooBig.insert(book.id)
            } else {
                wanted.append(book)
            }
        }
        let wantedIDs = Set(wanted.map(\.id))
        // Chosen but not copyable now: kept on the card, never removed.
        plan.skipped = books.filter {
            ($0.availability != .available && selection.isChosen($0)) || tooBig.contains($0.id)
        }
        let keepIDs = wantedIDs.union(plan.skipped.map(\.id))

        // Folders spoken for: everything in Audiobooks/ now, plus every
        // recorded book's folder (even if it's gone from the card).
        var takenFolders = card.folders.union(showFolders)
        for record in records.values { takenFolders.insert(CardLayout.caseKey(record.folder)) }

        for book in wanted {
            if let record = records[book.id] {
                planExisting(book, record: record, card: card, nameBytes: nameBytes, into: &plan)
            } else {
                let preferred = "\(folderName)/" + FilenameSanitizer.sanitizeComponent(book.title, fallback: "Audiobook",
                                                                                       maximumBytes: nameBytes)
                let names = partNames(book, nameBytes: nameBytes)
                // The user copied this book there already: adopt it.
                if card.folders.contains(CardLayout.caseKey(preferred)),
                   !showFolders.contains(CardLayout.caseKey(preferred)),
                   !records.values.contains(where: { CardLayout.caseKey($0.folder) == CardLayout.caseKey(preferred) }),
                   let adopted = adoption(book, folder: preferred, names: names, card: card) {
                    plan.adoptions[book.id] = adopted
                    continue
                }
                let folder = freeFolder(preferred, taken: takenFolders, nameBytes: nameBytes)
                takenFolders.insert(CardLayout.caseKey(folder))
                for (part, name) in zip(book.parts, names) {
                    plan.copies.append(AudiobookCopy(kind: .add, bookID: book.id, bookTitle: book.title,
                                                     folder: folder, source: part.fileURL,
                                                     sourceSize: part.fileSize, destination: "\(folder)/\(name)"))
                }
            }
        }

        // Books QueueSync copied that are no longer wanted. All of them when
        // Apple Books has none: the last one was deleted there (#324). A
        // list that's missing or damaged never gets here.
        let bookIDs = Set(books.map(\.id))
        let unplayableIDs = Set(plan.unplayable.map(\.item.id))
        for (id, record) in records where !keepIDs.contains(id) {
            let present = record.files.filter { card.files[CardLayout.caseKey($0.path)] != nil }
            if present.isEmpty {
                plan.forgotten.append(id)
            } else {
                let reason: AudiobookRemoval.Reason = !selection.isEnabled ? .audiobooksOff
                    : !bookIDs.contains(id) ? .notInBooks
                    : unplayableIDs.contains(id) ? .cantPlay
                    : .notChosen
                plan.removals += present.map {
                    AudiobookRemoval(bookID: id, bookTitle: record.title, path: $0.path,
                                     cardSize: card.files[CardLayout.caseKey($0.path)]?.size ?? $0.cardSize,
                                     isReplaced: false, reason: reason)
                }
            }
        }
        plan.copies.sort { SortKey.compare($0.destination, $1.destination) }
        plan.removals.sort { SortKey.compare($0.path, $1.path) }
        plan.forgotten.sort()
        return plan
    }

    /// A wanted book QueueSync copied before: keep its folder; copy parts
    /// that are new, changed or missing; remove files no longer its parts.
    /// The folder stays even if the title changes (#351): some players store
    /// the place in a book by its path, and would lose it.
    private static func planExisting(_ book: Audiobook, record: AudiobookRecord,
                                     card: AudiobookCardListing, nameBytes: Int,
                                     into plan: inout AudiobookPlan) {
        var recorded: [String: AudiobookFileRecord] = [:]
        for file in record.files { recorded[CardLayout.caseKey(file.path)] = file }
        var expected = Set<String>()
        var changed = false
        let isMissing = !recorded.keys.contains { card.files[$0] != nil }
        for (part, name) in zip(book.parts, partNames(book, nameBytes: nameBytes)) {
            let path = "\(record.folder)/\(name)"
            let key = CardLayout.caseKey(path)
            expected.insert(key)
            let onCard = card.files[key]
            if let file = recorded[key], let onCard, onCard.size == file.cardSize, !sourceChanged(part, since: file) {
                continue
            }
            // Never overwrite a file QueueSync didn't put there.
            if recorded[key] == nil, onCard != nil {
                plan.note = plan.note ?? "Some audiobook files weren't copied: files QueueSync didn't put there already have their names."
                continue
            }
            changed = true
            plan.copies.append(AudiobookCopy(kind: recorded[key] == nil ? .add : .update, bookID: book.id,
                                             bookTitle: book.title, folder: record.folder, source: part.fileURL,
                                             sourceSize: part.fileSize, destination: path,
                                             replacedSize: onCard?.size ?? 0, isMissing: isMissing))
        }
        for file in record.files where !expected.contains(CardLayout.caseKey(file.path)) {
            guard let onCard = card.files[CardLayout.caseKey(file.path)] else { continue }
            changed = true
            plan.removals.append(AudiobookRemoval(bookID: book.id, bookTitle: book.title, path: file.path,
                                                  cardSize: onCard.size, isReplaced: true))
        }
        if !changed { plan.unchangedBooks += 1 }
    }

    /// `true` if a part's file on the Mac isn't the one that was copied:
    /// another size, or modified since the copy. Tags and pictures are
    /// often edited without changing the size (#269). A date still to come
    /// (a wrong clock) doesn't count, or it would be copied at every sync.
    static func sourceChanged(_ part: AudiobookPart, since file: AudiobookFileRecord, now: Date = .now) -> Bool {
        if part.fileSize != file.sourceSize { return true }
        guard let modified = part.modified, modified <= now else { return false }
        // Dates go through JSON, so allow sub-second rounding.
        return modified.timeIntervalSince(file.syncedAt) > 1
    }

    /// The record for a book already in `folder`, if every part is there
    /// with the same size; otherwise `nil`.
    private static func adoption(_ book: Audiobook, folder: CardPath, names: [String],
                                 card: AudiobookCardListing) -> AudiobookRecord? {
        var files: [AudiobookFileRecord] = []
        for (part, name) in zip(book.parts, names) {
            let path = "\(folder)/\(name)"
            guard let onCard = card.files[CardLayout.caseKey(path)], onCard.size == part.fileSize else { return nil }
            files.append(AudiobookFileRecord(path: onCard.path, sourceSize: part.fileSize,
                                             cardSize: onCard.size, syncedAt: .now))
        }
        return files.isEmpty ? nil : AudiobookRecord(folder: folder, title: book.title, files: files)
    }

    /// Card file names for a book's parts, sanitised, with " (2)" added if
    /// two parts would share a name.
    static func partNames(_ book: Audiobook, nameBytes: Int) -> [String] {
        var used = Set<String>()
        return book.parts.map { part in
            let url = part.fileURL
            var name = FilenameSanitizer.sanitizeFileName(base: url.deletingPathExtension().lastPathComponent,
                                                          fileExtension: url.pathExtension, maximumBytes: nameBytes)
            var number = 2
            let original = name
            while used.contains(CardLayout.caseKey(name)) {
                name = CardLayout.variant(of: original, number: number, maximumBytes: nameBytes)
                number += 1
            }
            used.insert(CardLayout.caseKey(name))
            return name
        }
    }

    /// `preferred` if free, else "Title (2)", "Title (3)"… (a folder name
    /// has no extension, so a title like "Dr. No" keeps its dot).
    static func freeFolder(_ preferred: CardPath, taken: Set<String>, nameBytes: Int) -> CardPath {
        if !taken.contains(CardLayout.caseKey(preferred)) { return preferred }
        var number = 2
        while true {
            let suffix = " (\(number))"
            let slash = preferred.lastIndex(of: "/").map { preferred.index(after: $0) } ?? preferred.startIndex
            let parent = String(preferred[..<slash])
            let name = FilenameSanitizer.truncate(String(preferred[slash...]),
                                                  maximumBytes: nameBytes - suffix.utf8.count)
            let candidate = parent + name + suffix
            if !taken.contains(CardLayout.caseKey(candidate)) { return candidate }
            number += 1
        }
    }
}

// MARK: - Books and shows in one folder

/// A player whose audiobooks and podcasts share one folder (the Innioasis
/// Y1 and Y2 keep your place only in `Audiobooks`, #184). Book folders and
/// show folders QueueSync manages there are kept apart: a new book never
/// goes into a show's folder, nor a new show into a book's.
enum SharedSpokenFolder {

    /// `true` if `profile` puts audiobooks and podcasts in the same folder.
    static func isShared(on profile: DeviceProfile) -> Bool {
        guard let books = profile.audiobooks?.folderName, let shows = profile.podcasts?.folderName else { return false }
        return CardLayout.caseKey(books) == CardLayout.caseKey(shows)
    }

    /// The show folders a new book must avoid: every recorded episode's.
    static func showFolders(in manifest: SyncManifest) -> Set<String> {
        Set((manifest.podcasts ?? [:]).values.map { CardLayout.caseKey($0.folder) })
    }

    /// The book folders a new show must avoid: every recorded book's, and
    /// every book `plan` copies or adopts.
    static func bookFolders(in manifest: SyncManifest, plan: AudiobookPlan) -> Set<String> {
        var folders = Set((manifest.audiobooks ?? [:]).values.map { CardLayout.caseKey($0.folder) })
        folders.formUnion(plan.copies.map { CardLayout.caseKey($0.folder) })
        folders.formUnion(plan.adoptions.values.map { CardLayout.caseKey($0.folder) })
        return folders
    }
}
