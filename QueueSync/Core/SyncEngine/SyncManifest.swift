//
//  SyncManifest.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The manifest is QueueSync's record of what it has put on the card: for
//  each song, where it is and what the Mac file looked like when copied.
//  It's what makes repeat syncs fast (unchanged songs are skipped) and
//  lets the app tell its own files apart from files someone else put on
//  the card.
//
//  WHERE IT LIVES
//  On the card, in the player's state folder (`.queuesync/manifest.json`).
//  Keeping it on the card means it always describes THAT card, even if you
//  use it with another Mac. A card with only Q2 Sync's folder isn't taken
//  for a new one: `load` stops (`Q2SyncCard`, #388).
//
//  HOW IT FITS
//  Loaded before planning, updated by the executor as files are copied,
//  and saved (atomically) every few files and at the end, so a cancelled
//  or interrupted sync still leaves an accurate record.
//
//  SAVED FORMAT (docs/PLAYERS.md §10)
//  `formatVersion` says which format it's in. A manifest from a newer
//  QueueSync stops the sync rather than being rewritten, and sections this
//  version doesn't know are kept when it saves.
//

import Foundation

/// QueueSync's record of the songs it manages on one card.
struct SyncManifest: Codable, Sendable, Equatable {

    /// One managed song on the card.
    struct Entry: Codable, Sendable, Hashable {
        /// Where the song is on the card.
        var path: CardPath
        /// The Mac file's own size when copied (`SongFileFacts`).
        var sourceSize: UInt64
        /// The Mac file's own modification date when copied.
        var sourceModified: Date?
        /// Size of the file on the card after copying.
        var cardSize: UInt64
        /// When it was copied.
        var syncedAt: Date
        /// Tags, kept so reports can name songs even after they leave the
        /// Mac library.
        var title: String
        var artist: String?
        var album: String?
        /// What the song was converted to (#14, #118): `nil` when copied as
        /// it is. Optional so older manifests load unchanged.
        var outputFormat: AudioFormat? = nil
        /// The AAC or MP3 bit rate it was converted at, in kbps.
        var outputBitrate: Int? = nil
        /// The player's limits it was made within (#165), or `nil` for none.
        var outputLimits: AudioLimits? = nil
        /// The cover QueueSync added inside this copy (#111): its key
        /// (`EmbeddedCover.key`), or `nil` for none.
        var embeddedCover: String? = nil
        /// `true` once QueueSync checked and left the copy without an added
        /// cover: its file has artwork of its own, or its layout can't take
        /// one, or its picture couldn't be read in
        /// `EmbeddedCovers.maximumPictureTries` syncs. Checked again only
        /// when the Mac file changes.
        var coverLeftOut: Bool? = nil
        /// How many syncs in a row copied the song without its cover because
        /// the picture couldn't be read; `nil` for none. The next sync tries
        /// again until `coverLeftOut` is set.
        var coverPictureTries: Int? = nil
        /// The copy's SHA-256 and date, for Verify Card (#346). `nil` for a
        /// song that was already on the card, and in older manifests.
        var stamp: CardStamp? = nil

        /// What the card copy was made as: `nil` for a plain copy.
        var conversion: ConversionTarget? {
            outputFormat.map { ConversionTarget(format: $0, bitrate: outputBitrate, limits: outputLimits) }
        }
    }

    /// The format version this QueueSync writes. Bumped only for changes
    /// an older QueueSync couldn't read safely; new sections don't bump it.
    static let currentFormatVersion = 1

    /// The version of the format this manifest was saved in.
    var formatVersion = SyncManifest.currentFormatVersion

    /// Managed songs, by Apple Music persistent ID.
    var entries: [PersistentID: Entry] = [:]

    /// Playlist files QueueSync wrote (card paths), so it only ever replaces
    /// or removes its own playlists.
    var playlistFiles: [PersistentID: CardPath] = [:]

    /// SHA-256 of each playlist file as it was last put up for import, by
    /// playlist ID. Lets a sync put only changed playlists in the import
    /// folder. Optional so older manifests still load.
    var playlistDigests: [PersistentID: String]?

    /// The SHA-256 and date of each playlist file on the card, by playlist
    /// ID, for Verify Card (#346). Not `playlistDigests`: a file can be taken
    /// off again once imported, or written again without going up for import
    /// (#299), and those stay as they were. None while it isn't on the card.
    var playlistStamps: [PersistentID: CardStamp]?

    /// Album covers QueueSync wrote, by card path (e.g. `…/cover.jpg`). Optional
    /// so manifests from before covers existed still load.
    var albumCovers: [CardPath: CoverEntry]?

    /// One cover QueueSync wrote.
    struct CoverEntry: Codable, Sendable, Hashable {
        /// Which artwork it was made from (see `AlbumCovers.sourceKey`).
        var sourceKey: String
        /// When it was written.
        var writtenAt: Date
        /// Its SHA-256 and date, for Verify Card (#346) and to tell it from
        /// a picture the user put in its place (#350).
        var stamp: CardStamp? = nil
        /// `true` while it's only listed before it's written (#280): still
        /// there after a sync that was cut off. `writtenAt` is then when the
        /// record was saved.
        var isUpcoming: Bool? = nil
    }

    /// Audiobooks QueueSync put in `Audiobooks/`, by Apple Books id.
    /// Optional so manifests from before audiobooks still load.
    var audiobooks: [String: AudiobookRecord]?

    /// Podcast episodes QueueSync put in `Podcasts/`, by the Podcasts app's
    /// episode UUID. Optional so older manifests still load.
    var podcasts: [String: PodcastEpisodeRecord]?

    /// Photos QueueSync put in `Photos/`, one per photo per folder, keyed by
    /// `PhotoPlanner.key` ("assetID|albumID"). Optional so older manifests
    /// still load.
    var photos: [String: PhotoRecord]?

    /// When the manifest was last saved.
    var updatedAt: Date?

    /// Sections a newer QueueSync wrote (a content kind this one doesn't
    /// know, say), kept as read so saving doesn't drop them.
    var unknownFields: [String: JSONValue] = [:]

    /// Photo album folders about to get a new name (#351), noted before the first is
    /// renamed. Cut off then, `load` puts the record right. `nil` otherwise.
    var pendingFolderRenames: [FolderRename]?

    /// `true` if anything was synced to the card: songs, playlists,
    /// audiobooks, podcast episodes or photos.
    var hasContent: Bool {
        !entries.isEmpty || !playlistFiles.isEmpty || !(audiobooks ?? [:]).isEmpty
            || !(podcasts ?? [:]).isEmpty || !(photos ?? [:]).isEmpty
    }

    /// Card path of the manifest for a profile.
    static func path(for profile: DeviceProfile) -> CardPath {
        "\(profile.appStateFolderName)/manifest.json"
    }

    /// Reads the manifest from the card.
    ///
    /// - Parameter fileSystem: The card.
    /// - Returns: The manifest, or an empty one if there isn't one yet.
    /// - Throws: `ManifestError.unreadable` if a manifest exists but is
    ///   damaged. We stop rather than guess, because a wrong manifest could
    ///   make the planner misjudge what's on the card.
    static func load(from fileSystem: CardFileSystem) throws -> SyncManifest {
        try load(cardRoot: fileSystem.pathGuard.cardRoot, profile: fileSystem.pathGuard.profile)
    }

    /// Reads the manifest given just the card root (reading needs no guard).
    ///
    /// - Parameters:
    ///   - cardRoot: The card's root folder.
    ///   - profile: For the manifest's location.
    /// - Returns: The manifest, or an empty one if there isn't one yet.
    /// - Throws: `ManifestError.unreadable` if it exists but is damaged,
    ///   `.cannotRead` if macOS can't say whether it exists or won't open
    ///   it. Only a card that answers "there's none" has no record: taking
    ///   any failure for that would plan to copy everything again (#153).
    ///   `.setUpByQ2Sync` if there's none, but Q2 Sync's folder is there.
    static func load(cardRoot: URL, profile: DeviceProfile) throws -> SyncManifest {
        let url = cardRoot.appending(path: path(for: profile))
        func cannotRead(_ reason: String) -> ManifestError {
            .cannotRead(path(for: profile), reason, drive: PlayerWording.drive(profile))
        }
        // The card itself first: on one that's gone, nothing exists.
        var info = stat()
        guard stat(cardRoot.path, &info) == 0 else { throw cannotRead(ErrorDetail.posix(errno)) }
        guard stat(url.path, &info) == 0 else {
            let code = errno
            if code == ENOENT || code == ENOTDIR {
                try Q2SyncCard.check(cardRoot: cardRoot, profile: profile)
                return SyncManifest()
            }
            throw cannotRead(ErrorDetail.posix(code))
        }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw cannotRead(error.localizedDescription) }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var manifest = try decoder.decode(SyncManifest.self, from: data)
            guard manifest.formatVersion <= currentFormatVersion else {
                throw ManifestError.newerVersion(path(for: profile), drive: PlayerWording.drive(profile))
            }
            manifest.finishPendingFolderRenames(cardRoot: cardRoot)
            return manifest
        } catch let error as ManifestError {
            throw error
        } catch {
            throw ManifestError.unreadable(path(for: profile), error.localizedDescription,
                                           drive: PlayerWording.drive(profile))
        }
    }

    /// Saves the manifest to the card (temp file, flush, rename).
    ///
    /// - Parameter fileSystem: The card.
    /// - Throws: Guard or file-system errors. The old manifest then stays.
    mutating func save(to fileSystem: CardFileSystem) throws {
        updatedAt = .now
        let encoder = JSONEncoder()
        // Compact (no indentation): it's read only by QueueSync, and is
        // rewritten during big syncs, so size matters.
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try fileSystem.writeAtomically(try encoder.encode(self), to: Self.path(for: fileSystem.pathGuard.profile))
    }
}

/// Manifest problems. `drive` is the drive as `PlayerWording.drive` says
/// it ("card", "iPod").
enum ManifestError: LocalizedError, Equatable {
    /// The manifest (at this card path) is damaged.
    case unreadable(CardPath, String, drive: String)
    /// macOS couldn't read the manifest (at this card path), or the card.
    case cannotRead(CardPath, String, drive: String)
    /// The manifest (at this card path) was saved by a newer QueueSync.
    case newerVersion(CardPath, drive: String)
    /// The card only has the folder Q2 Sync kept its record in (`Q2SyncCard`).
    case setUpByQ2Sync(drive: String)

    /// The guide's page about it, for a "How to Fix This" link.
    var helpAnchor: String? {
        if case .setUpByQ2Sync = self { return UserGuide.fromQ2SyncAnchor }
        return nil
    }

    var errorDescription: String? {
        switch self {
        case .unreadable(let path, let reason, let drive):
            return "QueueSync's record of this \(drive) (\(path)) is damaged, so syncing has stopped to be safe. (\(reason))"
        case .cannotRead(let path, let reason, let drive):
            return "QueueSync couldn't read its record of this \(drive) (\(path)), so nothing was changed. Eject the \(drive), connect it again and try once more. (\(reason))"
        case .newerVersion(let path, let drive):
            return "QueueSync's record of this \(drive) (\(path)) was saved by a newer version of QueueSync, so this version won't change the \(drive). Update QueueSync to sync it."
        case .setUpByQ2Sync(let drive):
            return "This \(drive) was set up by Q2 Sync. It needs to be erased before QueueSync can sync it."
        }
    }
}

extension SyncManifest {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case formatVersion, entries, playlistFiles, playlistDigests, playlistStamps, albumCovers,
             audiobooks, podcasts, photos, pendingFolderRenames, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try c.decodeIfPresent(Int.self, forKey: .formatVersion) ?? 1
        entries = try c.decodeIfPresent([PersistentID: Entry].self, forKey: .entries) ?? [:]
        playlistFiles = try c.decodeIfPresent([PersistentID: CardPath].self, forKey: .playlistFiles) ?? [:]
        playlistDigests = try c.decodeIfPresent([PersistentID: String].self, forKey: .playlistDigests)
        playlistStamps = try c.decodeIfPresent([PersistentID: CardStamp].self, forKey: .playlistStamps)
        albumCovers = try c.decodeIfPresent([CardPath: CoverEntry].self, forKey: .albumCovers)
        audiobooks = try c.decodeIfPresent([String: AudiobookRecord].self, forKey: .audiobooks)
        podcasts = try c.decodeIfPresent([String: PodcastEpisodeRecord].self, forKey: .podcasts)
        photos = try c.decodeIfPresent([String: PhotoRecord].self, forKey: .photos)
        pendingFolderRenames = try c.decodeIfPresent([FolderRename].self, forKey: .pendingFolderRenames)
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt)
        unknownFields = try decoder.unknownFields(besides: CodingKeys.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(formatVersion, forKey: .formatVersion)
        try c.encode(entries, forKey: .entries)
        try c.encode(playlistFiles, forKey: .playlistFiles)
        try c.encodeIfPresent(playlistDigests, forKey: .playlistDigests)
        try c.encodeIfPresent(playlistStamps, forKey: .playlistStamps)
        try c.encodeIfPresent(albumCovers, forKey: .albumCovers)
        try c.encodeIfPresent(audiobooks, forKey: .audiobooks)
        try c.encodeIfPresent(podcasts, forKey: .podcasts)
        try c.encodeIfPresent(photos, forKey: .photos)
        try c.encodeIfPresent(pendingFolderRenames, forKey: .pendingFolderRenames)
        try c.encodeIfPresent(updatedAt, forKey: .updatedAt)
        try encoder.encodeUnknownFields(unknownFields)
    }
}
