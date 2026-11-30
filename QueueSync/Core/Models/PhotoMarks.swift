//
//  PhotoMarks.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Where each photo stands relative to a player, for the sidebar's Photos ›
//  Albums browser: on the player, copied at the next sync, or not chosen. The
//  photo counterpart of `PodcastMarks`. Also says when the sidebar's
//  Photos section shows (#68).
//
//  HOW IT FITS
//  Built by `PhotoBrowserView` from the Photos library, the Mac-side
//  record of the card (`CardContentsRecord.photoAssetIDs`) and the player's
//  saved photo settings, using `PhotoPlanner.wantedKeys` so "next sync"
//  means exactly what the sync would copy. Read-only: nothing here plans
//  a sync.
//
//  A photo is marked once, whichever album it's shown in: a photo in two
//  albums is on the player if either copy is.
//

import Foundation

/// Photo marks for the Albums browser.
struct PhotoMarks: Sendable, Equatable {

    /// Photos on the player, or `nil` when there's no record of its photos
    /// (no player read yet, or a record saved before photos were recorded).
    let onPlayerIDs: Set<String>?

    /// Photos the player's settings would copy, or `nil` when that isn't known
    /// (no player, or a source other than the Photos library).
    let wantedIDs: Set<String>?

    /// `true` when there's a player's photos to compare with.
    var hasPlayer: Bool { onPlayerIDs != nil }

    /// Builds the marks.
    ///
    /// - Parameters:
    ///   - record: The player's last known contents, if any.
    ///   - selection: Its saved photo settings, if any.
    ///   - library: The Photos library as read.
    ///   - now: The time "recent" photos are counted back from.
    init(record: CardContentsRecord?, selection: PhotoSelection?, library: PhotoLibraryContents,
         now: Date = .now) {
        onPlayerIDs = record?.photoAssetIDs
        if onPlayerIDs != nil, let selection,
           let wanted = PhotoPlanner.wantedKeys(library: library, selection: selection, now: now) {
            wantedIDs = Set(wanted.values.map(\.id))
        } else {
            wantedIDs = nil
        }
    }

    /// Where one photo stands, or `nil` when there's no player to compare with.
    func placement(of asset: PhotoAsset) -> TrackPlacement? {
        guard let onPlayerIDs else { return nil }
        if onPlayerIDs.contains(asset.id) { return .onPlayer }
        return wantedIDs?.contains(asset.id) == true ? .nextSync : .notChosen
    }

    /// How many of these photos are on the player, or `nil` without a player.
    func onPlayerCount(of assets: [PhotoAsset]) -> Int? {
        guard let onPlayerIDs else { return nil }
        return assets.count { onPlayerIDs.contains($0.id) }
    }

    /// An album's marks for the album list's "On …" column, like a Music
    /// group's: every photo counts as syncable, `onPlayer` are on the player and
    /// `nextSync` are wanted but not copied yet. `nil` without a player.
    func groupMarks(of assetIDs: [String]) -> GroupMarks? {
        guard let onPlayerIDs else { return nil }
        var marks = GroupMarks(total: assetIDs.count, syncable: assetIDs.count)
        for id in assetIDs {
            if onPlayerIDs.contains(id) {
                marks.onPlayer += 1
            } else if wantedIDs?.contains(id) == true {
                marks.nextSync += 1
            }
        }
        return marks
    }
}
