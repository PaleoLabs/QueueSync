//
//  PodcastMarks.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  Where each downloaded episode stands relative to a player, for the
//  sidebar's Podcasts › Episodes browser: on the player, copied at the next
//  sync, not chosen, or can't sync. The podcast counterpart of
//  `AudiobookMarks`. Also says when the sidebar's Podcasts section shows
//  (#70).
//
//  HOW IT FITS
//  Built by `PodcastBrowserView` from the Podcasts app's downloads, the
//  Mac-side record of the card (`CardContentsRecord.podcastEpisodeIDs`)
//  and the player's saved podcast settings. Read-only: nothing here plans a
//  sync.
//

import Foundation

/// Episode marks for the Episodes browser.
struct PodcastMarks: Sendable, Equatable {

    /// Episodes on the player, or `nil` when there's no record of its episodes
    /// (no player read yet, or a record saved before podcasts were recorded).
    let onPlayerIDs: Set<String>?

    /// The episodes the player's saved settings copy, or `nil` without a player.
    /// Worked out per show, since a rule like "3 most recent" needs the
    /// show's other episodes.
    let chosenIDs: Set<String>?

    /// What the connected card's format can hold, if that's limited (#278).
    let fileSizeLimit: FileSizeLimit?

    /// `true` when there's a player's episodes to compare with.
    var hasPlayer: Bool { onPlayerIDs != nil }

    /// Builds the marks.
    ///
    /// - Parameters:
    ///   - record: The player's last known contents, if any.
    ///   - selection: Its saved podcast settings, if any.
    ///   - shows: The Podcasts app's downloads.
    ///   - fileSizeLimit: The biggest file its card can hold.
    init(record: CardContentsRecord?, selection: PodcastSelection?, shows: [PodcastShow],
         fileSizeLimit: FileSizeLimit? = nil) {
        self.fileSizeLimit = fileSizeLimit
        onPlayerIDs = record?.podcastEpisodeIDs
        chosenIDs = onPlayerIDs == nil ? nil : selection?.chosenIDs(in: shows)
    }

    /// `true` if an episode can be copied to this player's card.
    func canSync(_ episode: PodcastEpisode) -> Bool {
        episode.canSync && fileSizeLimit?.refuses(episode) != true
    }

    /// Where one episode stands, or `nil` when there's no player to compare
    /// with and the episode can be copied.
    func placement(of episode: PodcastEpisode) -> TrackPlacement? {
        if onPlayerIDs?.contains(episode.id) == true { return .onPlayer }
        guard canSync(episode) else { return .cantSync }
        guard onPlayerIDs != nil else { return nil }
        return chosenIDs?.contains(episode.id) == true ? .nextSync : .notChosen
    }
}
