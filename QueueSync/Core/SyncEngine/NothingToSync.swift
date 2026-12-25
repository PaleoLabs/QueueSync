//
//  NothingToSync.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  When a player's tab shows the orange note that the next sync removes
//  everything of its type, by one rule for all four types (#311, #330): the type
//  is on, nothing chosen can be copied, and no copy on the card stays.
//
//  HOW IT FITS
//  Each tab asks its selection's `nothingToSync`, with the library it shows and
//  the card's record; `PlayerWording.nothingToSyncNote` words the answer. A type
//  that's off has its own note. The planners decide what really goes:
//  `NothingToSyncTests` checks that they agree.
//

/// Why the next sync removes everything of a type that's on.
enum NothingToSync: Equatable, Sendable {
    /// Nothing is checked, or only things no longer in the library.
    case notChosen
    /// Something is checked, but nothing of it can be copied.
    case cantSync

    /// The rule.
    ///
    /// - Parameters:
    ///   - isOn: The type is on for the player.
    ///   - isOnCard: The card holds files of the type from QueueSync.
    ///   - isChecked: Something in the library is checked, or "All" is.
    ///   - copiesAny: Something chosen can be copied, or is on the card as it is.
    ///   - keepsAny: Something chosen can't be copied now, but its copy on the
    ///     card stays (a missing file, say).
    /// - Returns: `nil` if the note doesn't show.
    static func check(isOn: Bool, isOnCard: Bool, isChecked: Bool, copiesAny: Bool, keepsAny: Bool) -> NothingToSync? {
        guard isOn, isOnCard, !copiesAny, !keepsAny else { return nil }
        return isChecked ? .cantSync : .notChosen
    }
}

extension SyncSelection {

    /// - Parameters:
    ///   - resolved: This selection, resolved for the player and its card.
    ///   - snapshot: The library it was resolved against.
    ///   - records: The songs QueueSync put on the card.
    func nothingToSync(_ resolved: ResolvedSelection, in snapshot: LibrarySnapshot,
                       records: [PersistentID: SyncManifest.Entry]) -> NothingToSync? {
        .check(isOn: isEnabled, isOnCard: !records.isEmpty,
               isChecked: mode == .entireLibrary ? !snapshot.tracks.isEmpty : ticksInLibrary(snapshot).total > 0,
               copiesAny: !resolved.tracksToSync.isEmpty,
               keepsAny: resolved.skippedTracks.contains { records[$0.id] != nil })
    }
}

extension AudiobookSelection {

    /// - Parameters:
    ///   - books: Every audiobook in Apple Books. With none, all go (#324).
    ///   - formats: What the player plays, and the card's file size limit.
    ///   - records: The books QueueSync put on the card.
    func nothingToSync(in books: [Audiobook], formats: AudioOutputChooser,
                       records: [String: AudiobookRecord]) -> NothingToSync? {
        let chosen = books.filter(isChosen)
        // As `AudiobookPlanner`: one the player can't play goes.
        let playable = chosen.filter { $0.availability == .available && formats.cantPlay($0) == nil }
        let tooBig = playable.filter { formats.fileSizeLimit?.refuses($0) == true }
        let kept = chosen.filter { $0.availability != .available } + tooBig
        return .check(isOn: isEnabled, isOnCard: !records.isEmpty, isChecked: !chosen.isEmpty,
                      copiesAny: playable.count > tooBig.count,
                      keepsAny: kept.contains { records[$0.id] != nil })
    }
}

extension PodcastSelection {

    /// - Parameters:
    ///   - shows: Every show with downloaded episodes.
    ///   - formats: What the player plays, and the card's file size limit.
    ///   - records: The episodes QueueSync put on the card.
    func nothingToSync(in shows: [PodcastShow], formats: AudioOutputChooser,
                       records: [String: PodcastEpisodeRecord]) -> NothingToSync? {
        // As `PodcastPlanner`: one the player can't play goes.
        let playable = episodes(from: shows).filter { formats.cantPlay($0) == nil }
        let tooBig = playable.filter { formats.fileSizeLimit?.refuses($0) == true }
        let kept = skipped(from: shows) + tooBig
        // A show the rule applies to is checked, even if the rule fits none of
        // its episodes, such as "all new" with every episode played.
        let isChecked = shows.contains { show in
            ruleApplies(toShow: show.id) || show.episodes.contains { episodeIDs.contains($0.id) }
        }
        return .check(isOn: isEnabled, isOnCard: !records.isEmpty, isChecked: isChecked,
                      copiesAny: playable.count > tooBig.count,
                      keepsAny: kept.contains { records[$0.id] != nil })
    }
}

extension PhotoSelection {

    /// `nil` for a library with no photos too: a sync leaves the card's alone
    /// then (#324).
    ///
    /// - Parameters:
    ///   - library: The Photos library.
    ///   - wanted: `PhotoPlanner.wantedKeys` for these settings, which the
    ///     tab has already worked out for its footer (slow to repeat for a
    ///     big library); `nil` for a source that isn't available.
    ///   - records: The photos QueueSync put on the card.
    func nothingToSync(in library: PhotoLibraryContents, wanted: [String: PhotoAsset]?,
                       records: [String: PhotoRecord]) -> NothingToSync? {
        guard !library.isEmpty, let wanted else { return nil }
        return .check(isOn: isEnabled, isOnCard: !records.isEmpty,
                      isChecked: includesAll || library.albums.contains { albumIDs.contains($0.id) },
                      copiesAny: !wanted.isEmpty,
                      keepsAny: false) // Every photo can be copied.
    }
}
