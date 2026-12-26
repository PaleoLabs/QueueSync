//
//  ContentKind.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  The registry of content kinds (docs/PLAYERS.md §6): music, audiobooks,
//  podcasts and photos, each with its title, icon, card folder, the
//  feature block that turns it on, its choice in the sync settings, and
//  the rule for what QueueSync may write in its folder. The device page's
//  tab bar, the sidebar, the sync preview and the path guard ask this
//  registry and the profile, never "which firmware is this?".
//
//  ADDING A KIND (video…)
//  Add a case. Every `switch` below (and the device page's) is exhaustive,
//  so the compiler lists each place that needs an answer for it. Then
//  follow "Adding a kind of content" in DeviceSyncSettings.swift.
//

import Foundation

/// One kind of content QueueSync syncs (docs/PLAYERS.md §6).
enum ContentKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case music
    case audiobooks
    case podcasts
    case photos

    var id: String { rawValue }

    /// The tab's title, e.g. "Audiobooks".
    var title: String {
        switch self {
        case .music: return "Music"
        case .audiobooks: return "Audiobooks"
        case .podcasts: return "Podcasts"
        case .photos: return "Photos"
        }
    }

    /// One item's word for titles, e.g. "Audiobook" in "Audiobook Sync".
    var singularTitle: String {
        switch self {
        case .music: return "Music"
        case .audiobooks: return "Audiobook"
        case .podcasts: return "Podcast"
        case .photos: return "Photo"
        }
    }

    /// What QueueSync reads this kind from, in sentences.
    private var libraryName: String {
        switch self {
        case .music: return "your Music library"
        case .audiobooks: return "Apple Books"
        case .podcasts: return "the Podcasts app"
        case .photos: return "your Photos library"
        }
    }

    /// Why a kind that's switched on isn't synced when QueueSync may not
    /// read its library, and where to allow it. Not for music: without its
    /// library the sync stops.
    var noAccessNote: String {
        "QueueSync can't read \(libraryName), so \(title.lowercased()) aren't synced. Allow access on the \(title) tab."
    }

    /// The same, shorter, for Ready to Sync, where an Allow Access… button
    /// is beside it.
    var noAccessLine: String { "\(title) aren't synced: QueueSync can't read \(libraryName)." }

    /// Why a file of this kind can't be checked or made again (Verify
    /// Card) when its library couldn't be read.
    var unreadReason: String { "QueueSync can't read \(libraryName)" }

    /// The same when QueueSync wasn't allowed to read it, and where to.
    var noAccessReason: String { "\(unreadReason): allow access on the \(title) tab" }

    /// Shown while Verify Card reads this kind's library.
    var readingTitle: String { "Reading \(libraryName)…" }

    /// SF Symbol for the kind.
    var symbolName: String {
        switch self {
        case .music: return "music.note"
        case .audiobooks: return "book.closed"
        case .podcasts: return "mic"
        case .photos: return "photo.on.rectangle"
        }
    }

    /// The card folder this kind goes in, from its feature block, or `nil`
    /// if `features` doesn't have the block.
    func folderName(in features: Features) -> String? {
        switch self {
        case .music: return features.music?.folderName
        case .audiobooks: return features.audiobooks?.folderName
        case .podcasts: return features.podcasts?.folderName
        case .photos: return features.photos?.folderName
        }
    }

    /// The card folder this kind goes in on a profile's player, or `nil` if
    /// the profile doesn't support it.
    func folderName(in profile: DeviceProfile) -> String? {
        switch self {
        case .music: return profile.musicFolderName
        case .audiobooks: return profile.audiobooks?.folderName
        case .podcasts: return profile.podcasts?.folderName
        case .photos: return profile.photos?.folderName
        }
    }

    /// `true` if the profile's player, on its firmware, holds this kind.
    func isSupported(by profile: DeviceProfile) -> Bool {
        folderName(in: profile) != nil
    }

    /// This kind's settings on the device page.
    func choice(in settings: DeviceSyncSettings) -> any ContentSyncChoice {
        switch self {
        case .music: return settings.music
        case .audiobooks: return settings.audiobooks
        case .podcasts: return settings.podcasts
        case .photos: return settings.photos
        }
    }

    /// `true` if this kind is switched on in `settings` and the profile
    /// supports it. A card switched to a firmware without the kind keeps
    /// its setting, but nothing of that kind syncs.
    func syncs(_ settings: DeviceSyncSettings, on profile: DeviceProfile) -> Bool {
        isSupported(by: profile) && choice(in: settings).isEnabled
    }

    /// What QueueSync may write in this kind's folder on a profile's
    /// player, or `nil` for music (its folder is QueueSync's outright) and
    /// for a kind the profile doesn't support.
    func folderRule(in profile: DeviceProfile) -> ContentFolderRule? {
        switch self {
        case .music:
            return nil
        case .audiobooks, .podcasts:
            guard let folder = folderName(in: profile) else { return nil }
            return ContentFolderRule(kind: self, folderName: folder, fileExtensions: AudioFiles.recognisedExtensions,
                                     coverFileName: profile.albumCovers?.fileName, allowsLooseFiles: false)
        case .photos:
            guard let folder = folderName(in: profile) else { return nil }
            return ContentFolderRule(kind: self, folderName: folder, fileExtensions: PhotoImage.cardFileExtensions,
                                     coverFileName: nil, allowsLooseFiles: true)
        }
    }
}

/// What QueueSync may do in a content kind's folder, which the player may
/// share with its own files (docs/PLAYERS.md §12 row 7). Items go at most
/// two levels in: `<folder>/<group>/<file>`, where a group is a book, a
/// show or an album.
struct ContentFolderRule: Hashable, Sendable {

    /// The kind whose folder this is.
    let kind: ContentKind

    /// The folder at the card root.
    let folderName: String

    /// File types QueueSync writes there (lowercased, no dot).
    let fileExtensions: Set<String>

    /// The cover file a group folder may also hold, or `nil` for none.
    let coverFileName: String?

    /// `true` if files may also sit directly in the folder, outside a
    /// group (loose photos, say).
    let allowsLooseFiles: Bool

    /// `true` if `components` (a card path split at "/") is inside this
    /// folder and no deeper than `<folder>/<group>/<file>`.
    func contains(_ components: [String]) -> Bool {
        guard let first = components.first, first.lowercased() == folderName.lowercased() else { return false }
        return components.count <= 3
    }
}

extension DeviceProfile {

    /// The content kinds this profile holds, in the registry's order.
    var contentKinds: [ContentKind] {
        ContentKind.allCases.filter { $0.isSupported(by: self) }
    }

    /// The folder rules of every supported kind that has one.
    var contentFolderRules: [ContentFolderRule] {
        ContentKind.allCases.compactMap { $0.folderRule(in: self) }
    }

    /// The rule for the content folder `components` is inside, if any.
    /// See `PathGuard.check(url:for:)` for what's allowed there.
    func contentFolderRule(for components: [String]) -> ContentFolderRule? {
        contentFolderRules.first { $0.contains(components) }
    }
}

extension DeviceSyncSettings {

    /// `true` if no kind the profile holds puts anything on the card. A
    /// kind the player doesn't hold (left on from another firmware) counts
    /// as nothing.
    func choosesNothing(on profile: DeviceProfile) -> Bool {
        profile.contentKinds.allSatisfy { $0.choice(in: self).choosesNothing }
    }
}

/// The tabs on the device page, in the order shown: General first, like
/// Finder, then one per content kind.
enum DeviceTab: Hashable, Identifiable, Sendable {
    case general
    case content(ContentKind)

    var id: String {
        switch self {
        case .general: return "general"
        case .content(let kind): return kind.rawValue
        }
    }

    /// The tab's title.
    var title: String {
        switch self {
        case .general: return "General"
        case .content(let kind): return kind.title
        }
    }

    /// General plus every kind.
    static var all: [DeviceTab] { [.general] + ContentKind.allCases.map(DeviceTab.content) }

    /// The tabs for a profile's player: General plus every kind some
    /// firmware of the player holds. A kind only another firmware has
    /// still gets its tab, which says what's needed (docs/PLAYERS.md §6).
    static func tabs(for profile: DeviceProfile) -> [DeviceTab] {
        [.general] + ContentKind.allCases.filter(profile.kindsOnAnyFirmware.contains).map(DeviceTab.content)
    }

    /// The tab a profile's player shows when this one is open: itself, or
    /// General if the player doesn't have it (left from another card).
    func shown(for profile: DeviceProfile) -> DeviceTab {
        Self.tabs(for: profile).contains(self) ? self : .general
    }

    /// The kind whose library the shown tab is about, on or off for the
    /// player (#305), or `nil` on General and where the tab only says which
    /// firmware the kind needs.
    func libraryKind(for profile: DeviceProfile) -> ContentKind? {
        guard case .content(let kind) = shown(for: profile), kind.isSupported(by: profile) else { return nil }
        return kind
    }

    /// The kind whose library Refresh re-reads with this tab open: the shown
    /// tab's (`libraryKind(for:)`), or Music on General while it's on for the
    /// player (#342). `nil` where there's nothing to refresh.
    func refreshKind(for profile: DeviceProfile, syncsMusic: Bool) -> ContentKind? {
        if shown(for: profile) == .general { return syncsMusic ? .music : nil }
        return libraryKind(for: profile)
    }
}
