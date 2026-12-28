//
//  DeletedSources.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Tells a file that was deleted from the Mac while a sync ran, such as a
//  podcast episode the Podcasts app cleaned up, from one that can't be
//  reached. A deleted one is skipped, not an error (#403).
//
//  HOW IT KNOWS
//  "No such file" isn't enough: a file on a drive that was disconnected gives
//  the same answer, and so can a missing folder on the card. So it asks about
//  the file on the Mac itself, and the nearest folder above it that's still
//  there must be on the volume the file was on when the sync started. If
//  anything is unclear, the answer is no, and the copy reports its error.
//
//  SAFETY
//  Asks the file system only. Nothing is opened or changed.
//

import Darwin
import Foundation

/// The volumes a sync's files on the Mac are on, noted when it starts.
struct DeletedSources: Sendable {

    /// A mounted volume, as `statfs` tells it.
    private struct Volume: Sendable, Equatable {
        let id: [Int32]
        let mountPoint: String

        init?(holding path: String) {
            var info = statfs()
            guard statfs(path, &info) == 0 else { return nil }
            id = [info.f_fsid.val.0, info.f_fsid.val.1]
            mountPoint = withUnsafeBytes(of: &info.f_mntonname) {
                String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
            }
        }
    }

    /// The volume of each folder that holds a file to copy. A folder that's
    /// already gone has none.
    private var volumes: [String: Volume] = [:]

    /// Asks once per folder, not per file.
    init(noting sources: [URL]) {
        for folder in Set(sources.map { Self.parent(of: $0.path) }) {
            volumes[folder] = Volume(holding: folder)
        }
    }

    /// `true` only if the file is certainly gone from the Mac: deleted,
    /// moved or renamed, with its drive still connected.
    func isDeleted(_ source: URL) -> Bool {
        guard Self.state(of: source.path) == .missing else { return false }
        var missing = source.path
        var folder = Self.parent(of: missing)
        while Self.state(of: folder) == .missing, folder != "/" {
            missing = folder
            folder = Self.parent(of: folder)
        }
        // A link that's there but leads nowhere: to a drive that's gone, maybe.
        var info = stat()
        guard lstat(missing, &info) != 0, errno == ENOENT,
              Self.state(of: folder) == .there, let volume = Volume(holding: folder) else { return false }
        // Under /Volumes, but on the Mac's own disk: the drive isn't
        // connected, even if an empty folder with its name is left.
        if source.path.hasPrefix("/Volumes/"), !volume.mountPoint.hasPrefix("/Volumes/") { return false }
        guard let before = volumes[Self.parent(of: source.path)] else { return true }
        return volume == before
    }

    private enum State { case there, missing, unknown }

    /// Links are followed, as a copy does.
    private static func state(of path: String) -> State {
        var info = stat()
        if stat(path, &info) == 0 { return .there }
        return errno == ENOENT ? .missing : .unknown
    }

    private static func parent(of path: String) -> String { (path as NSString).deletingLastPathComponent }
}
