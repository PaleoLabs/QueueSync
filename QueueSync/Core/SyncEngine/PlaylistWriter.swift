//
//  PlaylistWriter.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Turns Apple Music playlists into `.m3u` files the Q2 can import, and
//  decides which playlist files to write, keep or remove on the card.
//
//  WHAT THE Q2 EXPECTS (from Q2 Pod's user guide, release 1.8.5)
//  • Playlists are `.m3u` files in `_explaylist_data/` at the card root.
//    Stock firmware uses the same folder.
//  • One song per line, as `/mnt/mmc/Music/…` (or `A:\Music\…`).
//  • Comment lines must contain "#EXT" (`#EXTM3U`, `#EXTINF`); any other
//    line starting with "#" shows up as a broken song.
//  • The playlist's name on the Q2 is the file name without `.m3u`, at
//    most 63 bytes. Importing replaces a playlist with the same name.
//  • At most 100 playlists.
//  • The user imports them on the Q2: Library → Playlists → Import.
//  These details are UNVERIFIED on a real Q2 until the format check in
//  docs/DEVICE_CHECKS.md is done; they live in `PlaylistFormat` so they're
//  easy to change.
//
//  EXAMPLE OUTPUT
//      #EXTM3U
//      #EXTINF:357,Steel Beans - Too On
//      /mnt/mmc/Music/Steel Beans/Steel Beans/05 Too On.m4a
//
//  OWNERSHIP
//  The manifest records every playlist file QueueSync wrote. Only those are
//  ever replaced or removed. Playlists you put in `_explaylist_data/`
//  yourself (and their pictures) are never touched; a name clash gives
//  ours a " (2)" name instead.
//
//  NAMES FREED BY THIS SYNC (#323)
//  A sync always removes our files that no playlist keeps, and does it
//  before writing any, so `plan` counts their names as free: a playlist
//  deleted in Music and made again gets its plain name, and two playlists
//  can swap names. If such a file can't be deleted after all, `finalNames`
//  finds the playlist a free " (n)" name, once the removals are done and
//  before the first playlist is written.
//
//  ENTRIES WITHOUT A FILE (#333, #335)
//  A playlist's file can be gone while its name is still in the record:
//  taken out of the import folder as imported, or deleted by hand. While
//  the playlist is synced it keeps the name. Once it isn't, the entry is
//  forgotten (`PlaylistPlan.forgotten`), or a file the user puts there later
//  would count as ours, and two playlists could share a name.
//

import CryptoKit
import Foundation

/// A playlist file to write.
struct PlannedPlaylist: Sendable, Hashable, Identifiable {
    let playlist: Playlist
    /// Card path, e.g. `"_explaylist_data/Road Trip.m3u"`. Changed only by
    /// `PlaylistWriter.finalNames`.
    var path: CardPath
    /// `true` if the name had to be shortened or changed for the card.
    let nameWasChanged: Bool
    /// `true` if the card has no file QueueSync wrote for this playlist: a
    /// new one, or one whose file is gone (counted as Add in the sync
    /// preview; the rest are Update).
    var isNew = false
    var id: PersistentID { playlist.id }

    /// The name the playlist will have on the Q2 (file name without extension).
    var nameOnDevice: String { ((path as NSString).lastPathComponent as NSString).deletingPathExtension }
}

/// A playlist file QueueSync wrote earlier that's no longer wanted.
struct PlaylistRemoval: Sendable, Hashable, Identifiable {

    /// Why the file leaves the card, shown under it in Ready to Sync (#321).
    enum Reason: Sendable, Hashable {
        /// Not in what's chosen on the Music tab.
        case notChosen
        /// The playlist is no longer in the Music library.
        case notInLibrary
        /// Music is turned off for the player.
        case musicOff
        /// The playlist's file has another name now.
        case renamed
        /// Chosen, but past the player's playlist limit.
        case overLimit
    }

    let playlistID: PersistentID
    let path: CardPath
    var reason: Reason = .notChosen
    /// The file, not the playlist: a renamed playlist is also written, and
    /// both are in Ready to Sync's list (#336).
    var id: CardPath { path }
}

/// What will happen to playlists in a sync.
struct PlaylistPlan: Sendable {
    var writes: [PlannedPlaylist] = []
    var removals: [PlaylistRemoval] = []
    /// Playlists in the record that are no longer synced and have no file of
    /// their own on the card: only the record changes. Counts as work, or
    /// the entries would stay for good.
    var forgotten: [PersistentID] = []
    /// Selected playlists left out because of the device's playlist limit.
    var overLimit: [Playlist] = []
    /// `.m3u` files in the playlist folder that QueueSync didn't write.
    var otherPlaylistFiles = 0
    /// Keep only new or changed playlists in the import folder; take out
    /// ones already imported (see `PlaylistImportRule`).
    var onlyChangedForImport = false
    /// Put every playlist up for import this time (a full re-import).
    var reimportAll = false
    /// Unchanged playlists whose file is still in the import folder from an
    /// earlier sync, to be taken out (only with `onlyChangedForImport`).
    var leavingImport: [PlannedPlaylist] = []
    /// How many files the sync takes out if the user says the playlists were
    /// imported: `leavingImport`, and the damaged ones among `writes` (#364).
    var alreadyImported = 0
    /// Selected playlists whose file from an earlier sync is still in the
    /// import folder. With `onlyChangedForImport`, the sync window asks
    /// whether these were imported (`SyncOptions.playlistsWereImported`).
    var waitingForImport = 0
    /// Fingerprints of the files on the card that `writes` would replace,
    /// by playlist. Read only when songs change too, for `unchangedWrites`.
    var digestsOnCard: [PersistentID: String] = [:]
    /// The `writes` whose file will come out the same, with every extra
    /// file on the card left alone. For Ready to Sync only: the executor
    /// compares each file itself, once the songs are on the card.
    var unchangedWrites: Set<PersistentID> = []
    /// Playlists whose file in the import folder is damaged (only with
    /// `onlyChangedForImport`). They're in `writes`, though unchanged (#364).
    var damagedInImport: Set<PersistentID> = []

    /// Sets the card's playlist import settings, which apply only where
    /// the user imports playlists on the player. A player that reads the
    /// folder itself always gets every playlist, written as usual.
    mutating func applyImportSettings(onlyChanged: Bool, reimportAll: Bool, profile: DeviceProfile) {
        let imports = profile.importsPlaylists
        onlyChangedForImport = imports && onlyChanged
        self.reimportAll = imports && reimportAll
    }
}

/// Which playlists go in the import folder.
///
/// The Q2's Import reads EVERY `.m3u` in `_explaylist_data` and looks up
/// every song in each, which takes minutes for a large library. Removing a
/// file there doesn't remove a playlist the Q2 already imported. So, with
/// "only changed playlists" on, a sync leaves in the folder only playlists
/// whose contents changed since they were last put up for import (by
/// SHA-256, `SyncManifest.playlistDigests`). Unchanged ones left from an
/// earlier sync are taken out only when the user confirms they imported
/// them (`SyncOptions.playlistsWereImported`); otherwise they stay, so a
/// skipped Import never loses a playlist.
///
/// One that's still in the folder but got damaged there is written again
/// (`CardFileSystem.playlistIsDamaged`, #364). That puts nothing up for
/// import that wasn't: one whose file is gone, or was changed by somebody,
/// is left as it is, and one the user says was imported is taken out.
enum PlaylistImportRule {

    /// The playlist file's fingerprint.
    static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// The fingerprint that counts for a playlist written at `path`: only
    /// the one it was put up with under that same name. The player imported
    /// it by its name, so a renamed playlist is a new one there (#332).
    static func knownDigest(of id: PersistentID, at path: CardPath, in manifest: SyncManifest) -> String? {
        manifest.playlistFiles[id] == path ? manifest.playlistDigests?[id] : nil
    }

    /// `true` if a playlist should be (re)put up for import.
    ///
    /// - Parameters:
    ///   - data: The playlist's file contents now.
    ///   - previousDigest: Its fingerprint when last put up, if recorded.
    ///   - fileOnCard: The file in the import folder now, if any.
    ///   - reimportAll: Put everything up regardless.
    static func needsImport(_ data: Data, previousDigest: String?, fileOnCard: Data?, reimportAll: Bool) -> Bool {
        if reimportAll { return true }
        if let previousDigest { return previousDigest != digest(data) }
        // Never recorded (synced before this existed): an identical file
        // already on the card was imported with it.
        return fileOnCard != data
    }
}

/// The result of rendering one playlist.
struct RenderedPlaylist: Sendable {
    /// The file's bytes.
    let data: Data
    /// Songs written into the playlist.
    let songCount: Int
    /// Songs left out because they aren't on the card (e.g. cloud-only).
    let missingCount: Int
}

/// Plans and renders playlist files.
enum PlaylistWriter {

    // MARK: - Planning

    /// Decides which playlist files to write and remove.
    ///
    /// - Parameters:
    ///   - playlists: Selected playlists (folders already excluded).
    ///   - manifest: Records which playlist files QueueSync wrote before.
    ///   - folderFiles: Files now in the playlist folder, keyed by `caseKey`.
    ///   - profile: Folder name, extension, limits.
    ///   - libraryPlaylistIDs: Every playlist ID in the Music library, for
    ///     the removals' reasons; `nil` if it wasn't read. With none in it,
    ///     nothing is forgotten.
    ///   - musicEnabled: `false` when Music is off for the player, so
    ///     every removal says so.
    /// - Returns: The playlist plan. Empty if the player has no playlists:
    ///   nothing is written or removed, and playlist files from an earlier
    ///   sync stay on the card and in the manifest.
    static func plan(playlists: [Playlist], manifest: SyncManifest,
                     folderFiles: [String: CardFile], profile: DeviceProfile,
                     libraryPlaylistIDs: Set<PersistentID>? = nil, musicEnabled: Bool = true) -> PlaylistPlan {
        var result = PlaylistPlan()
        guard let feature = profile.playlists else { return result }
        let ownedKeys = Set(manifest.playlistFiles.values.map(CardLayout.caseKey))
        let ext = feature.format.fileExtension.lowercased()
        result.otherPlaylistFiles = folderFiles.filter { key, _ in
            key.hasSuffix(".\(ext)") && !ownedKeys.contains(key)
        }.count

        // Sorted by name so the 100-playlist cut-off is predictable.
        let sorted = playlists.sorted { SortKey.compare($0.name, $1.name) }
        let kept = Array(sorted.prefix(feature.maximumCount))
        result.overLimit = Array(sorted.dropFirst(feature.maximumCount))

        // Pass 1: playlists that already have a file keep its name if it
        // still fits their (possibly renamed) playlist name. Only one may
        // keep a name: an older record can have two under the same (#333).
        var assigned: [PersistentID: CardPath] = [:]
        var keptKeys = Set<String>()
        for playlist in kept {
            guard let existing = manifest.playlistFiles[playlist.id] else { continue }
            let preferred = preferredPath(for: playlist, feature: feature)
            if isSameOrVariant(existing, of: preferred, feature: feature),
               keptKeys.insert(CardLayout.caseKey(existing)).inserted {
                assigned[playlist.id] = existing
            }
        }
        // Pass 2: the rest get the first free name. Taken are the names kept
        // above and every file that isn't ours, so a user's own playlist is
        // never overwritten. Our other files are removed below, before
        // anything is written, so their names are free (#323).
        var taken = Set(folderFiles.keys).subtracting(ownedKeys).union(keptKeys)
        for playlist in kept where assigned[playlist.id] == nil {
            let path = firstFreePath(preferredPath(for: playlist, feature: feature), feature: feature) {
                taken.contains(CardLayout.caseKey($0))
            }
            assigned[playlist.id] = path
            taken.insert(CardLayout.caseKey(path))
        }

        for playlist in kept {
            guard let path = assigned[playlist.id] else { continue }
            let plain = cardPath(of: "\(playlist.name).\(feature.format.fileExtension)", in: feature)
            result.writes.append(PlannedPlaylist(playlist: playlist, path: path,
                                                 nameWasChanged: path != plain,
                                                 isNew: manifest.playlistFiles[playlist.id]
                                                     .map { folderFiles[CardLayout.caseKey($0)] == nil } ?? true))
        }

        // Our files that no playlist keeps are removed: those of playlists
        // no longer written, and the old file of one with a new name. That's
        // so even when another playlist is written under the same name.
        // One with no such file is only forgotten, unless it's written now.
        // Not while Music shows no playlists at all: that can be a failed read
        // (`MissingPlaylists`), which mustn't cost names and fingerprints.
        let mayForget = !musicEnabled || libraryPlaylistIDs?.isEmpty != true
        let overLimitIDs = Set(result.overLimit.map(\.id))
        for (id, path) in manifest.playlistFiles {
            let key = CardLayout.caseKey(path)
            if !keptKeys.contains(key), folderFiles[key] != nil {
                let reason: PlaylistRemoval.Reason = !musicEnabled ? .musicOff
                    : libraryPlaylistIDs?.contains(id) == false ? .notInLibrary
                    : overLimitIDs.contains(id) ? .overLimit
                    : assigned[id] != nil ? .renamed
                    : .notChosen
                result.removals.append(PlaylistRemoval(playlistID: id, path: path, reason: reason))
            } else if assigned[id] == nil, mayForget {
                result.forgotten.append(id)
            }
        }
        result.removals.sort { $0.path < $1.path }
        result.forgotten.sort()
        result.waitingForImport = result.writes.filter { planned in
            manifest.playlistFiles[planned.playlist.id] == planned.path
                && folderFiles[CardLayout.caseKey(planned.path)] != nil
        }.count
        return result
    }

    /// The preferred card path for a playlist, e.g.
    /// `"_explaylist_data/Road Trip.m3u"`, with the name cleaned for FAT and
    /// shortened to the device's byte limit.
    static func preferredPath(for playlist: Playlist, feature: PlaylistFeature) -> CardPath {
        let name = FilenameSanitizer.sanitizeComponent(playlist.name, fallback: "Playlist",
                                                       maximumBytes: feature.maximumNameBytes)
        return cardPath(of: "\(name).\(feature.format.fileExtension)", in: feature)
    }

    /// `fileName` in the playlist folder, or at the top of the card when the
    /// folder name is empty (#163).
    static func cardPath(of fileName: String, in feature: PlaylistFeature) -> CardPath {
        feature.folderName.isEmpty ? fileName : "\(feature.folderName)/\(fileName)"
    }

    /// The Nth numbered variant, keeping the name within the byte limit:
    /// "Road Trip.m3u" → "Road Trip (2).m3u".
    static func variant(of path: CardPath, number: Int, feature: PlaylistFeature) -> CardPath {
        let ext = feature.format.fileExtension
        let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        let suffix = " (\(number))"
        let base = FilenameSanitizer.truncate(name, maximumBytes: feature.maximumNameBytes - suffix.utf8.count)
        return cardPath(of: "\(base)\(suffix).\(ext)", in: feature)
    }

    /// `true` if `path` is `preferred` or one of its numbered variants.
    private static func isSameOrVariant(_ path: CardPath, of preferred: CardPath, feature: PlaylistFeature) -> Bool {
        let key = CardLayout.caseKey(path)
        if key == CardLayout.caseKey(preferred) { return true }
        let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        guard let range = name.range(of: #" \((\d+)\)$"#, options: .regularExpression),
              let number = Int(name[range].filter(\.isNumber)), number >= 2 else { return false }
        return key == CardLayout.caseKey(variant(of: preferred, number: number, feature: feature))
    }

    /// The preferred path if free, otherwise the first free variant.
    private static func firstFreePath(_ preferred: CardPath, feature: PlaylistFeature,
                                      isTaken: (CardPath) -> Bool) -> CardPath {
        var path = preferred
        var number = 2
        while isTaken(path) {
            path = variant(of: preferred, number: number, feature: feature)
            number += 1
        }
        return path
    }

    /// The names the playlists really get, worked out after the sync's
    /// removals and before the first playlist is written. A playlist keeps
    /// its planned name unless a file that isn't its own is there: one of
    /// ours that couldn't be deleted, or one added since the plan. Then it
    /// gets the first free " (n)" name, so nothing is overwritten. A renamed
    /// one whose old file couldn't be deleted keeps its old name instead, or
    /// that file would stay on the card for good (#334).
    ///
    /// - Parameters:
    ///   - planned: Every playlist to write, in order.
    ///   - manifest: The record, with the removed files taken out.
    ///   - profile: Folder name, extension, limits.
    ///   - keepingOldName: Renamed playlists whose old file is still there.
    ///   - fileExists: Whether a file is at a card path now.
    /// - Returns: `planned`, in the same order, with the final paths.
    static func finalNames(for planned: [PlannedPlaylist], manifest: SyncManifest, profile: DeviceProfile,
                           keepingOldName: Set<PersistentID> = [],
                           fileExists: (CardPath) -> Bool) -> [PlannedPlaylist] {
        guard let feature = profile.playlists else { return planned }
        // Names spoken for though no file may be there: the other
        // playlists', and those of files taken out of the import folder.
        var reserved = Set((planned.map(\.path) + manifest.playlistFiles.values).map(CardLayout.caseKey))
        return planned.map { playlist in
            if keepingOldName.contains(playlist.id), let old = manifest.playlistFiles[playlist.id] {
                var kept = playlist
                kept.path = old
                return kept
            }
            let own = manifest.playlistFiles[playlist.id].map(CardLayout.caseKey)
            guard own != CardLayout.caseKey(playlist.path), fileExists(playlist.path) else { return playlist }
            var renamed = playlist
            renamed.path = firstFreePath(preferredPath(for: playlist.playlist, feature: feature), feature: feature) {
                reserved.contains(CardLayout.caseKey($0)) || fileExists($0)
            }
            reserved.insert(CardLayout.caseKey(renamed.path))
            return renamed
        }
    }

    /// When a sync changes no songs, drops playlist writes whose file on
    /// the card already has exactly the right contents, so an unchanged
    /// card shows "Already Up to Date".
    ///
    /// - Parameters:
    ///   - plan: The sync plan to adjust.
    ///   - manifest: The current manifest (accurate when no songs change).
    ///   - profile: Format details.
    ///   - isDamaged: Whether the file at a card path is damaged, by its
    ///     stamp in the record (`CardFileSystem.playlistIsDamaged`).
    ///   - read: Reads a card file's bytes, or `nil` if it doesn't exist.
    ///
    /// When songs do change, every write stays in the plan, and only
    /// `unchangedWrites` is filled in (#273).
    static func dropUnchangedWrites(in plan: inout SyncPlan, manifest: SyncManifest, profile: DeviceProfile,
                                    isDamaged: (CardPath, CardStamp?) -> Bool,
                                    read: (CardPath) -> Data?) {
        if plan.playlistPlan.onlyChangedForImport {
            plan.playlistPlan.damagedInImport = Set(plan.playlistPlan.writes.filter {
                manifest.playlistFiles[$0.playlist.id] == $0.path && isDamaged($0.path, manifest.playlistStamps?[$0.playlist.id])
            }.map(\.playlist.id))
        }
        guard !plan.changesSongs else {
            for planned in plan.playlistPlan.writes where manifest.playlistFiles[planned.playlist.id] == planned.path {
                plan.playlistPlan.digestsOnCard[planned.playlist.id] = read(planned.path).map(PlaylistImportRule.digest)
            }
            plan.playlistPlan.unchangedWrites = unchangedWrites(in: plan, manifest: manifest, profile: profile,
                                                                options: .removingWhatsNoLongerSynced)
            return
        }
        let playlistPlan = plan.playlistPlan
        var leaving: [PlannedPlaylist] = []
        var damagedLeaving = 0
        plan.playlistPlan.writes.removeAll { planned in
            guard manifest.playlistFiles[planned.playlist.id] == planned.path else { return false }
            let rendered = render(planned.playlist, entries: manifest.entries, tracks: plan.tracksByID, profile: profile)
            let onCard = read(planned.path)
            guard playlistPlan.onlyChangedForImport else { return onCard == rendered.data }
            if PlaylistImportRule.needsImport(rendered.data, previousDigest: manifest.playlistDigests?[planned.playlist.id],
                                              fileOnCard: onCard, reimportAll: playlistPlan.reimportAll) {
                return false // keep: it goes up for import
            }
            if playlistPlan.damagedInImport.contains(planned.playlist.id) {
                if onCard != nil { damagedLeaving += 1 }
                return false // keep: written again, unless it was imported
            }
            if onCard != nil { leaving.append(planned) }
            return true
        }
        plan.playlistPlan.leavingImport = leaving
        plan.playlistPlan.alreadyImported = leaving.count + damagedLeaving
    }

    /// The planned playlist writes that will turn out not to be needed: the
    /// songs' paths after the sync give the file that's on the card already,
    /// or, with `onlyChangedForImport`, the one last put up for import, unless
    /// that's damaged and will be written again rather than taken out. The
    /// same rules as the executor's, on the record as the sync will leave it.
    ///
    /// - Parameters:
    ///   - plan: The plan, with `digestsOnCard` filled in.
    ///   - manifest: The record before the sync.
    ///   - profile: Format details.
    ///   - options: What's removed or moved off the card, which can give a
    ///     song its plain name back (#61) and so change its playlists; and
    ///     whether the playlists were imported.
    static func unchangedWrites(in plan: SyncPlan, manifest: SyncManifest, profile: DeviceProfile,
                                options: SyncOptions) -> Set<PersistentID> {
        let playlistPlan = plan.playlistPlan
        guard !playlistPlan.reimportAll else { return [] }
        let candidates = playlistPlan.writes.filter { manifest.playlistFiles[$0.playlist.id] == $0.path }
        guard !candidates.isEmpty else { return [] }
        let entries = plan.entriesAfterSync(manifest: manifest, options: options)
        return Set(candidates.compactMap { planned in
            let id = planned.playlist.id
            if playlistPlan.damagedInImport.contains(id), !options.playlistsWereImported { return nil }
            let digest = PlaylistImportRule.digest(render(planned.playlist, entries: entries, tracks: plan.tracksByID,
                                                          profile: profile).data)
            let known = playlistPlan.onlyChangedForImport
                ? manifest.playlistDigests?[id] ?? playlistPlan.digestsOnCard[id] : playlistPlan.digestsOnCard[id]
            return digest == known ? id : nil
        })
    }

    /// The playlists a stopped sync left naming songs under a name they no
    /// longer have (#299): still synced, their file on the card, and naming a
    /// song this sync renamed, moved or converted.
    ///
    /// - Parameters:
    ///   - plan: The playlist plan the sync was working on.
    ///   - before: The record's songs before the sync.
    ///   - manifest: The record as the sync left it.
    /// - Returns: Each such playlist, with the path of its file now.
    static func namingChangedSongs(in plan: PlaylistPlan, before: [PersistentID: SyncManifest.Entry],
                                   manifest: SyncManifest) -> [(playlist: Playlist, path: CardPath)] {
        let changed = Set(manifest.entries.compactMap { id, entry in
            before[id].map { $0.path != entry.path } == true ? id : nil
        })
        guard !changed.isEmpty else { return [] }
        return (plan.writes + plan.leavingImport).compactMap { planned in
            guard let path = manifest.playlistFiles[planned.playlist.id],
                  planned.playlist.trackIDs.contains(where: changed.contains) else { return nil }
            return (planned.playlist, path)
        }
    }

    // MARK: - Rendering

    /// Writes a playlist as M3U text.
    ///
    /// Only songs that are actually on the card (in the manifest) are
    /// included, in the playlist's order, duplicates kept.
    ///
    /// - Parameters:
    ///   - playlist: The playlist.
    ///   - entries: The manifest's songs on the card, by track ID.
    ///   - tracks: Library tracks by ID, for durations and names.
    ///   - profile: Mount point and format.
    /// - Returns: The file contents and counts; nothing if the player has
    ///   no playlists (the planner never writes any then).
    static func render(_ playlist: Playlist, entries: [PersistentID: SyncManifest.Entry],
                       tracks: [PersistentID: Track], profile: DeviceProfile) -> RenderedPlaylist {
        guard let feature = profile.playlists else {
            return RenderedPlaylist(data: Data(), songCount: 0, missingCount: 0)
        }
        let format = feature.format
        var lines: [String] = []
        if format.includesExtendedInfo { lines.append("#EXTM3U") }

        var songs = 0
        var missing = 0
        for id in playlist.trackIDs {
            guard let entry = entries[id] else { missing += 1; continue }
            if format.includesExtendedInfo {
                let track = tracks[id]
                let seconds = Int((track?.durationSeconds ?? 0).rounded())
                let artist = track?.artist ?? entry.artist
                let title = track?.title ?? entry.title
                let label = [artist, title].compactMap { $0 }.joined(separator: " - ")
                lines.append("#EXTINF:\(seconds),\(singleLine(label))")
            }
            lines.append(devicePath(for: entry.path, style: format.pathStyle, playlistFolder: feature.folderName,
                                    usesBackslashes: format.usesBackslashes))
            songs += 1
        }

        let text = lines.map { $0 + format.lineEnding }.joined()
        var data = Data()
        if format.includesByteOrderMark { data.append(contentsOf: [0xEF, 0xBB, 0xBF]) }
        data.append(Data(text.precomposedStringWithCanonicalMapping.utf8))
        return RenderedPlaylist(data: data, songCount: songs, missingCount: missing)
    }

    /// A card path as the player sees it, in the chosen style.
    ///
    /// - Parameters:
    ///   - path: The song's path on the card.
    ///   - style: How the path is written. An empty mount point gives a
    ///     path from the top of the card, e.g. `/Music/A/B/01 X.mp3`.
    ///   - playlistFolder: The card folder the playlist file is in, which
    ///     a relative path starts from; empty at the top of the card.
    ///   - usesBackslashes: Write `\` between folders instead of `/`.
    ///     Drive-letter paths always do.
    static func devicePath(for path: CardPath, style: PlaylistPathStyle, playlistFolder: CardPath,
                           usesBackslashes: Bool = false) -> String {
        let written: String
        switch style {
        case .absoluteDevicePath(let mountPoint):
            let root = mountPoint.hasSuffix("/") ? String(mountPoint.dropLast()) : mountPoint
            written = "\(root)/\(path)"
        case .windowsDrive(let letter):
            return "\(letter):\\" + path.replacingOccurrences(of: "/", with: "\\")
        case .relative:
            // A song below the playlist's own folder (playlists inside the
            // music folder, #180) is written from there: `A/B/01 X.mp3`.
            let prefix = playlistFolder + "/"
            if !playlistFolder.isEmpty, path.lowercased().hasPrefix(prefix.lowercased()) {
                written = String(path.dropFirst(prefix.count))
            } else {
                let depth = playlistFolder.split(separator: "/").count
                written = String(repeating: "../", count: depth) + path
            }
        }
        return usesBackslashes ? written.replacingOccurrences(of: "/", with: "\\") : written
    }

    /// Removes line breaks so a title can't start a new (broken) line.
    private static func singleLine(_ text: String) -> String {
        text.components(separatedBy: .newlines).joined(separator: " ")
    }
}
