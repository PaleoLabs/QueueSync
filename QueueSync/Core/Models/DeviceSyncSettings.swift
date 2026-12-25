//
//  DeviceSyncSettings.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  What a Q2 is set to sync, across every kind of content, and the edits
//  made on the Q2's page that haven't been applied yet. Like Finder's iPod
//  page: ticking boxes changes nothing until Apply; Revert puts the saved
//  choices back; leaving the device throws the edits away. One Apply
//  covers every content tab at once.
//
//  HOW IT FITS
//  `DeviceMonitor` holds an `UnappliedChanges` and saves on Apply; the
//  device page shows `settings(for:)` and edits through `edit(_:_:)`.
//
//  ADDING A KIND OF CONTENT (video…)
//  1. Its feature block in `Features` (PlayerDefinition.swift, with its
//     Codable and `patched(with:)`) and on `DeviceProfile`.
//  2. A `ContentKind` case (ContentKind.swift). The compiler then lists
//     every exhaustive `switch` that needs an answer for it: title, icon,
//     folder, choice, folder rule, the device page's tab view, the
//     sidebar footer's source line.
//  3. A selection type like `AudiobookSelection`: `isEnabled` ("Sync
//     podcasts onto [Q2]") plus its choices, Codable with
//     `decodeIfPresent` for every key, conforming to `ContentSyncChoice`.
//  4. A property here, added to `contentChoices`.
//  5. An optional field on `KnownDevice` (nil = default), read in
//     `syncSettings`, saved in `DeviceMonitor.saveSyncSettings`.
//  6. Its tab view, starting with `SyncSectionHeader`, saying what's needed
//     when the card's firmware lacks the block. Messages in place of the
//     list go in a `SyncMessagePage`, with `SyncMessageButtons`.
//  7. Its sidebar section (#70), like Audiobooks › Books: a `SidebarItem`
//     case shown when `DeviceMonitor.shownKinds` has it (#81), a browser view
//     with an info panel, its IDs in `CardContentsRecord` for "On Q2", and
//     the toolbar's Refresh following it (`RootView`).
//  The tab bar (`DeviceTab.tabs(for:)`), Revert, Apply, "thrown away when
//  you leave" and the Sync button's "nothing chosen" check then cover it.
//

import Foundation

/// What every kind of content's tab has in common, like Finder's: a
/// "Sync … onto [Q2]" checkbox, then what to sync when it's on.
protocol ContentSyncChoice: Hashable, Sendable {

    /// The tab's "Sync … onto [Q2]" checkbox.
    var isEnabled: Bool { get }

    /// `true` if the tab's list can be changed: this kind is on, and the
    /// list matters. Otherwise the whole list is dimmed (#319).
    var canChooseItems: Bool { get }

    /// `true` if this kind of content puts nothing on the card: switched
    /// off, or on with nothing chosen. (Off can still remove what QueueSync
    /// put there earlier.)
    var choosesNothing: Bool { get }
}

/// Everything a Q2 is set to sync. Edits on the Q2's page are a copy of
/// this until Apply saves them.
struct DeviceSyncSettings: Hashable, Sendable {

    /// The Music tab: entire library, or the ticked artists, albums,
    /// genres and playlists.
    var music: SyncSelection

    /// The Audiobooks tab: on or off, all or the ticked books.
    var audiobooks: AudiobookSelection = AudiobookSelection()

    /// The Podcasts tab: on or off, all or the ticked shows, unplayed only.
    var podcasts: PodcastSelection = PodcastSelection()

    /// The Photos tab: on or off, all or the ticked albums, favourites,
    /// and recent photos.
    var photos: PhotoSelection = PhotoSelection()

    /// Every kind of content's settings. A new kind is added here.
    var contentChoices: [any ContentSyncChoice] { [music, audiobooks, podcasts, photos] }

    /// `true` if no kind of content puts anything on the card.
    var choosesNothing: Bool { contentChoices.allSatisfy(\.choosesNothing) }

    /// Switches one kind off, as unchecking its "Sync … onto [Q2]" does.
    /// What's chosen is kept.
    mutating func turnOff(_ kind: ContentKind) {
        switch kind {
        case .music: music.isEnabled = false
        case .audiobooks: audiobooks.isEnabled = false
        case .podcasts: podcasts.isEnabled = false
        case .photos: photos.isEnabled = false
        }
    }
}

extension KnownDevice {

    /// The saved sync settings for this Q2.
    var syncSettings: DeviceSyncSettings {
        DeviceSyncSettings(music: effectiveSelection, audiobooks: effectiveAudiobooks,
                           podcasts: effectivePodcasts, photos: effectivePhotos)
    }
}

/// Edits made on the Q2's page and not applied yet, kept per Q2 (by volume
/// UUID) so several connected Q2s could each have their own.
struct UnappliedChanges: Sendable {

    /// The edited settings, only for Q2s whose edits differ from what's saved.
    private var edits: [String: DeviceSyncSettings] = [:]

    /// What the Q2's page shows: the edits if there are any, else the
    /// saved settings.
    func settings(for device: KnownDevice) -> DeviceSyncSettings {
        edits[device.volumeUUID] ?? device.syncSettings
    }

    /// `true` if the page shows edits that differ from what's saved.
    func hasChanges(for device: KnownDevice) -> Bool {
        guard let edited = edits[device.volumeUUID] else { return false }
        return edited != device.syncSettings
    }

    /// The edits to save, or `nil` if there's nothing to apply.
    func changes(for device: KnownDevice) -> DeviceSyncSettings? {
        hasChanges(for: device) ? edits[device.volumeUUID] : nil
    }

    /// Edits the settings shown for a Q2. Edits that end up the same as
    /// what's saved (ticked, then unticked) count as no change.
    ///
    /// - Parameters:
    ///   - device: The Q2, with its saved settings.
    ///   - change: Edits a copy of the shown settings in place.
    mutating func edit(_ device: KnownDevice, _ change: (inout DeviceSyncSettings) -> Void) {
        var copy = settings(for: device)
        change(&copy)
        edits[device.volumeUUID] = copy == device.syncSettings ? nil : copy
    }

    /// Throws away one Q2's edits (Revert, or after Apply saved them).
    mutating func discard(volumeUUID: String) {
        edits[volumeUUID] = nil
    }

    /// Throws away every Q2's edits (leaving the Q2's page, unplugging).
    mutating func discardAll() {
        edits.removeAll()
    }
}
