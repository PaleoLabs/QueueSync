//
//  CardPresence.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Finds the files QueueSync recorded on the card that aren't there anymore:
//  deleted in Finder, say, while the record stayed (#397). For display only:
//  the capacity bar and the "On Player" marks leave them out. The record on
//  the card is never changed by it, and a sync looks at the card itself.
//
//  HOW IT FITS
//  `DeviceMonitor` runs it in the background after it has read the record,
//  and again when QueueSync becomes active and the free space has changed.
//
//  UNKNOWN IS NOT MISSING
//  Only a folder that was read without the file, or that isn't there at all,
//  makes a file missing. With a folder that can't be read, its files count as
//  there, as before. A card that's gone gives no answer.
//

import Foundation

enum CardPresence {

    /// The recorded songs, audiobook files, episodes and photos that aren't
    /// on the card, as `CardLayout.caseKey`s of their paths.
    ///
    /// Reads only names, one folder at a time, and only folders that should
    /// hold a recorded file (about 5 to 10 ms a folder on a slow card).
    ///
    /// - Parameters:
    ///   - manifest: The card's record.
    ///   - cardRoot: The card, with access.
    ///   - stateFolder: The folder the record was read from, on every card
    ///     that has one: without it at the end, the card has gone.
    ///   - beforeFolder: Called before each folder is read. Waits while
    ///     something else uses the card; `false` stops.
    /// - Returns: The missing files, or `nil` if it was stopped or the card
    ///   has gone.
    /// - Side effects: None (reads folder listings).
    static func missingFiles(in manifest: SyncManifest, cardRoot: URL, stateFolder: String,
                             beforeFolder: () async -> Bool = { true }) async -> Set<String>? {
        var byFolder: [String: (folder: String, keys: Set<String>)] = [:]
        for path in manifest.contentPaths {
            let folder = path.lastIndex(of: "/").map { String(path[..<$0]) } ?? ""
            byFolder[CardLayout.caseKey(folder), default: (folder, [])].keys.insert(CardLayout.caseKey(path))
        }
        var missing = Set<String>()
        for (_, recorded) in byFolder {
            guard await beforeFolder() else { return nil }
            if let there = names(in: recorded.folder, cardRoot: cardRoot) {
                missing.formUnion(recorded.keys.subtracting(there))
            }
        }
        guard await beforeFolder(), names(in: stateFolder, cardRoot: cardRoot)?.isEmpty == false else { return nil }
        return missing
    }

    /// What's in a folder, as `caseKey`s of card paths: empty if it isn't
    /// there, `nil` if it couldn't be read.
    private static func names(in folder: CardPath, cardRoot: URL) -> Set<String>? {
        let url = folder.isEmpty ? cardRoot : cardRoot.appending(path: folder)
        do {
            // Not `atPath:`: it says "doesn't exist" for a folder inside one
            // that can't be read.
            return Set(try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: []).map {
                let name = $0.lastPathComponent
                return CardLayout.caseKey((folder.isEmpty ? name : "\(folder)/\(name)").precomposedStringWithCanonicalMapping)
            })
        } catch {
            return CardReadProblems.meansNotThere(error) ? [] : nil
        }
    }
}

extension SyncManifest {

    /// The card paths of everything the capacity bar and the marks count:
    /// songs, audiobook files, episodes and photos.
    fileprivate var contentPaths: [CardPath] {
        var paths = entries.values.map(\.path)
        paths += (audiobooks ?? [:]).values.flatMap { $0.files.map(\.path) }
        paths += (podcasts ?? [:]).values.map(\.path)
        paths += (photos ?? [:]).values.map(\.path)
        return paths
    }

    /// The record without the files that aren't on the card, for display
    /// only. An audiobook stays with the files it still has.
    ///
    /// - Parameter missing: From `CardPresence.missingFiles`.
    func leavingOut(_ missing: Set<String>) -> SyncManifest {
        guard !missing.isEmpty else { return self }
        func isThere(_ path: CardPath) -> Bool { !missing.contains(CardLayout.caseKey(path)) }
        var shown = self
        shown.entries = entries.filter { isThere($0.value.path) }
        shown.audiobooks = audiobooks?.compactMapValues { record in
            var record = record
            record.files.removeAll { !isThere($0.path) }
            return record.files.isEmpty ? nil : record
        }
        shown.podcasts = podcasts?.filter { isThere($0.value.path) }
        shown.photos = photos?.filter { isThere($0.value.path) }
        return shown
    }
}
