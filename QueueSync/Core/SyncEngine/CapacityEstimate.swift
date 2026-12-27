//
//  CapacityEstimate.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Works out the numbers for the Finder-style capacity bar: how much of the
//  card is QueueSync's music, other files, music the current selection would
//  add, and free space, plus whether the selection fits.
//
//  HOW IT FITS
//  The device page recomputes this whenever the selection changes. It's a
//  quick estimate from the manifest and the library's file sizes (no card
//  scan), so it can update instantly as you tick boxes. The full sync
//  preview later does the exact check before anything is copied.
//
//  THE MATHS
//    used          = total − free
//    music         = sizes of songs QueueSync has on the card (manifest,
//                    without files deleted there: `CardPresence`, #397)
//    other         = used − music   (firmware files, card-only music, …)
//    toAdd         = selected songs not on the card yet (library sizes)
//    deselected    = QueueSync songs on the card that aren't selected; they
//                    stay unless you choose to remove them in the preview
//    toFree        = what redoing old full-resolution photo copies at
//                    screen size frees (#126); taken out of `photos`
//    free after    = free − toAdd + toFree            (without removals)
//                  = free − toAdd + toFree + deselected (with removals)
//    over          = what doesn't fit (#142): reserve − free after with
//                    removals, the warning's "Deselect about …"
//  The app always keeps the player's `reservedFreeBytes` free. The bar
//  shows it as Reserved, the card's last `reserve` bytes (#256): Free is
//  only the space outside it; Over is drawn as red stripes on Reserved for
//  what reaches into it, and as a solid part past the card's end only for
//  what's more than the card holds.
//
//  WHEN THE NUMBERS CAN'T BE TRUSTED
//  • Card unreadable (no access): QueueSync can't see its own songs, so all
//    of `used` is shown as plain used space and nothing as "to add";
//    otherwise every song would count twice (once as other, once to add).
//  • Record not read yet, or damaged (#173): QueueSync's record (manifest)
//    is read in the background, so the bar is drawn before it arrives.
//    Until then it shows only used and free space, nothing to add and no
//    warning ("Calculating…"); otherwise every selected song would count
//    as to add and the bar would flash red. A record that couldn't be
//    read shows the same, with a note instead of "Calculating…".
//  • Music copied onto the card by hand sits in `other`, and the same songs
//    count in `toAdd`; the sync adopts library matches instead of copying
//    them. The bar flags this (`mayIncludeOwnMusic`); the sync preview
//    scans the card and checks exactly.
//

import Foundation

/// Capacity numbers for one card and selection.
struct CapacityEstimate: Sendable, Equatable {

    /// Whether the selection fits.
    enum Fit: Sendable, Equatable {
        /// Fits, keeping the reserve free. A sync removes what's no longer
        /// synced before it copies (#244), so that space counts as free.
        case fits
        /// Doesn't fit even with that space; `shortBy` bytes too many.
        case doesNotFit(shortBy: Int64)
    }

    var totalBytes: Int64
    var freeBytes: Int64
    /// QueueSync's songs on the card that are still selected.
    var selectedMusicBytes: Int64
    /// QueueSync's songs on the card that are no longer selected.
    var deselectedMusicBytes: Int64
    /// Audiobooks QueueSync has on the card that are still chosen.
    var audiobookBytes: Int64 = 0
    /// Podcast episodes QueueSync has on the card that are still synced.
    var podcastBytes: Int64 = 0
    /// Photos QueueSync has on the card that are still synced.
    var photoBytes: Int64 = 0
    /// Everything else on the card.
    var otherBytes: Int64
    /// Selected songs not on the card yet.
    var toAddBytes: Int64
    /// Space the next sync frees by making files on the card smaller (old
    /// full-resolution photos redone at screen size, #126; songs converted
    /// smaller, #118). Not in `photoBytes` or `selectedMusicBytes`, which
    /// are what they'll take afterwards.
    var toFreeBytes: Int64 = 0
    /// The verdict.
    var fit: Fit
    /// `false` if QueueSync can't read the card (no access): then only
    /// `otherBytes` (all used space) and free space mean anything.
    var isCardReadable: Bool = true

    /// Whether QueueSync's record of the card is known (#173).
    enum Record: Sendable, Equatable {
        /// Read (an empty record on a card QueueSync hasn't synced to).
        case known
        /// Still being read: the numbers aren't known yet.
        case reading
        /// Couldn't be read (damaged).
        case unreadable
        /// The card was set up by Q2 Sync, so it isn't synced (#388).
        case fromQ2Sync
    }
    /// The record's state. Unless `.known`, only `otherBytes` (all used
    /// space) and free space mean anything, and nothing counts as to add.
    var record: Record = .known

    /// "Other" this big may hold music copied onto the card by hand.
    static let ownMusicHintBytes: Int64 = 1_000_000_000

    /// `true` if the card holds a lot that QueueSync didn't add while the
    /// selection adds songs: some may already be there (copied by hand),
    /// matched at the sync, so less may be copied than `toAddBytes`.
    var mayIncludeOwnMusic: Bool {
        isCardReadable && otherBytes >= Self.ownMusicHintBytes && toAddBytes > 0
    }

    /// Free space after the sync if deselected songs are kept.
    var freeAfterBytes: Int64 { freeBytes - toAddBytes + toFreeBytes }

    /// How much of `toAddBytes` is more than fits (#142): for
    /// `doesNotFit`, its `shortBy` (what the warning asks to deselect, even
    /// with deselected songs removed, counting the reserve); otherwise 0.
    /// The bar draws it in two places: `overInReservedBytes` and
    /// `overPastEndBytes`.
    var overBytes: Int64 = 0

    /// Space the player keeps free (`reservedFreeBytes`), the bar's
    /// Reserved (#256). 0 when the bar shows only used and free space.
    var reservedBytes: Int64 = 0

    /// The part of `toAddBytes` that fits: the bar's green To add.
    var toAddFittingBytes: Int64 { max(0, toAddBytes - overBytes) }

    /// What To add takes beyond today's free space outside the reserve. A
    /// sync removes before it copies, so it comes out of what's removed
    /// (Not selected), then out of what's made smaller (To free).
    private var addedBeyondFreeBytes: Int64 {
        max(0, toAddFittingBytes - (freeBytes - reservedBytes))
    }

    /// The bar's Free: space outside Reserved left after the next sync,
    /// besides Not selected and To free, which have their own parts.
    var freeShownBytes: Int64 { max(0, freeBytes - reservedBytes - toAddFittingBytes) }

    /// Reserve space the card already fills, even after removals: drawn in
    /// its own colours, so the Reserved part leaves it out (a card fuller
    /// than its reserve allows before the sync adds anything).
    private var reserveTakenBytes: Int64 {
        max(0, reservedBytes + toAddFittingBytes - freeBytes - deselectedMusicBytes - toFreeBytes)
    }

    /// The bar's Reserved part (#256): the reserve, less what the card
    /// already fills of it. The legend gives `reservedBytes`.
    var reservedShownBytes: Int64 { max(0, reservedBytes - reserveTakenBytes) }

    /// The part of Over that reaches into Reserved: red stripes over it.
    var overInReservedBytes: Int64 {
        min(reservedShownBytes, max(0, overBytes - reserveTakenBytes))
    }

    /// The part of Over that's more than the card holds: solid red past
    /// the card's end. Over in the legend stays `overBytes`, the warning's
    /// number.
    var overPastEndBytes: Int64 { max(0, overBytes - reserveTakenBytes - overInReservedBytes) }

    /// The bar's Not selected: the deselected songs (and photos) whose
    /// space the new ones don't take, so the parts add up to the card.
    var deselectedShownBytes: Int64 { max(0, deselectedMusicBytes - addedBeyondFreeBytes) }

    /// The bar's To free, less what the new songs take once Not selected
    /// is used up.
    var toFreeShownBytes: Int64 {
        max(0, toFreeBytes - max(0, addedBeyondFreeBytes - deselectedMusicBytes))
    }

    /// Computes the estimate.
    ///
    /// - Parameters:
    ///   - totalBytes: Card size.
    ///   - freeBytes: Free space now.
    ///   - manifest: Songs QueueSync has on the card (`nil` if unknown).
    ///   - missing: Recorded files that aren't on the card anymore
    ///     (`CardPresence.missingFiles`, #397): not counted as on it, and
    ///     as to add if they're still chosen, as Ready to Sync does. Empty
    ///     until the card has been listed.
    ///   - record: Whether the record is known, still being read or
    ///     couldn't be read. Ignored when `manifest` isn't `nil`.
    ///   - selection: The resolved selection, or `nil` if the library
    ///     hasn't been read yet (then nothing is "to add").
    ///   - reserve: Space always left free.
    ///   - cardReadable: `false` if QueueSync can't read the card (no
    ///     access): all used space is shown as such, nothing to add.
    ///   - audiobooks: Apple Books' audiobooks and the Q2's Audiobooks
    ///     settings, or `nil` if not read (then audiobooks on the card
    ///     count as chosen, and nothing as to add). Audiobooks no longer
    ///     chosen count with deselected songs; new ones with songs to add.
    ///   - podcasts: The downloaded podcasts and the Q2's Podcasts
    ///     settings, or `nil` if not read; counted the same way as
    ///     audiobooks. An episode a q2-podcasts copy already covers still
    ///     counts as to add (a slight overestimate).
    ///   - photos: The Photos library, the card's Photos settings and the
    ///     estimated size of one copy (`PhotoPlanner.estimatedCopyBytes`),
    ///     or `nil` if not read; counted per photo per folder from the
    ///     manifest. Photos to add count at that estimate: they're made
    ///     as they're written.
    ///   - layout: The card layout with the General tab's conversion settings, so
    ///     songs to convert count at their converted size; `nil` counts
    ///     every song at its own size.
    ///   - fileSizeLimit: The biggest file the card can hold (#278). Books
    ///     and episodes over it add nothing; `selection` has left out the
    ///     songs already.
    /// - Returns: The estimate.
    static func compute(totalBytes: Int64, freeBytes: Int64, manifest: SyncManifest?,
                        missing: Set<String> = [], record: Record = .known,
                        selection: ResolvedSelection?,
                        reserve: Int64 = StorageFacts.defaultReservedFreeBytes,
                        cardReadable: Bool = true,
                        audiobooks: (books: [Audiobook], selection: AudiobookSelection)? = nil,
                        podcasts: (shows: [PodcastShow], selection: PodcastSelection)? = nil,
                        photos: (library: PhotoLibraryContents, selection: PhotoSelection, copyBytes: UInt64)? = nil,
                        layout: CardLayout? = nil, fileSizeLimit: FileSizeLimit? = nil)
        -> CapacityEstimate {
        guard cardReadable else {
            return CapacityEstimate(totalBytes: totalBytes, freeBytes: freeBytes,
                                    selectedMusicBytes: 0, deselectedMusicBytes: 0,
                                    otherBytes: max(0, totalBytes - freeBytes), toAddBytes: 0,
                                    fit: .fits, isCardReadable: false)
        }
        // No record yet (or a damaged one): show only what's known.
        if manifest == nil && record != .known {
            return CapacityEstimate(totalBytes: totalBytes, freeBytes: freeBytes,
                                    selectedMusicBytes: 0, deselectedMusicBytes: 0,
                                    otherBytes: max(0, totalBytes - freeBytes), toAddBytes: 0,
                                    fit: .fits, record: record)
        }
        let recordedBooks = manifest?.audiobooks ?? [:]
        let manifest = manifest?.leavingOut(missing)
        let entries = manifest?.entries ?? [:]
        let selectedIDs = Set(selection.map { ($0.tracksToSync + $0.skippedTracks).map(\.id) } ?? [])

        var selectedMusic: Int64 = 0
        var deselectedMusic: Int64 = 0
        for (id, entry) in entries {
            // Without a selection, treat everything on the card as selected.
            if selection == nil || selectedIDs.contains(id) {
                selectedMusic += Int64(entry.cardSize)
            } else {
                deselectedMusic += Int64(entry.cardSize)
            }
        }

        var toAdd: Int64 = 0
        var songsFreed: Int64 = 0
        for track in selection?.tracksToSync ?? [] {
            // A song to convert counts at its estimated converted size (#14, #118).
            let conversion = layout?.output(for: track).conversion
            let cardBytes = Int64(conversion.map { ConversionEstimate.bytes(track, $0) } ?? track.fileSize)
            if let entry = entries[track.id] {
                // Re-copied if changed (or made differently now): growth is
                // to add; a smaller copy (converted now) frees the difference.
                if track.fileSize != entry.sourceSize || entry.conversion != conversion {
                    let change = cardBytes - Int64(entry.cardSize)
                    if change > 0 { toAdd += change } else { songsFreed -= change }
                }
            } else {
                toAdd += cardBytes
            }
        }

        // Audiobooks (see AudiobookSync.swift): by book, from the manifest.
        var audiobookOnCard: Int64 = 0
        let records = manifest?.audiobooks ?? [:]
        let keptBooks: Set<String>? = audiobooks.map { books, settings in
            Set(books.filter(settings.isChosen).map(\.id))
        }
        for (id, record) in records {
            let bytes = record.files.reduce(Int64(0)) { $0 + Int64($1.cardSize) }
            if keptBooks?.contains(id) ?? true { audiobookOnCard += bytes } else { deselectedMusic += bytes }
        }
        if let (books, settings) = audiobooks {
            for book in settings.books(from: books) where fileSizeLimit?.refuses(book) != true {
                if let onCard = records[book.id] {
                    // Some of its files may be missing: those are to add.
                    let there = Set(onCard.files.map(\.path))
                    for file in recordedBooks[book.id]?.files ?? [] where !there.contains(file.path) {
                        toAdd += Int64(file.sourceSize)
                    }
                } else {
                    toAdd += Int64(book.totalSize)
                }
            }
        }

        // Podcasts (see PodcastSync.swift): by episode, from the manifest.
        // Kept: still synced, or in a chosen show but not copyable now.
        var podcastOnCard: Int64 = 0
        let episodeRecords = manifest?.podcasts ?? [:]
        let keptEpisodes: Set<String>? = podcasts.map { shows, settings in
            settings.chosenIDs(in: shows).union(settings.skipped(from: shows).map(\.id))
        }
        for (id, record) in episodeRecords {
            if keptEpisodes?.contains(id) ?? true { podcastOnCard += Int64(record.cardSize) }
            else { deselectedMusic += Int64(record.cardSize) }
        }
        if let (shows, settings) = podcasts {
            for episode in settings.episodes(from: shows) where episodeRecords[episode.id] == nil
                && fileSizeLimit?.refuses(episode) != true {
                toAdd += Int64(episode.fileSize)
            }
        }

        // Photos (see PhotoSync.swift): by photo and folder, from the manifest.
        // A photo whose size setting changed counts its growth as to add.
        var photoOnCard: Int64 = 0
        let photoRecords = manifest?.photos ?? [:]
        // Photos with nothing in it: the sync leaves the card's alone (#324).
        let wantedPhotos = photos.flatMap { photos in
            photos.selection.isEnabled && photos.library.isEmpty ? nil
                : PhotoPlanner.wantedKeys(library: photos.library, selection: photos.selection)
        }
        for (key, record) in photoRecords {
            if wantedPhotos.map({ $0[key] != nil }) ?? true { photoOnCard += Int64(record.cardSize) }
            else { deselectedMusic += Int64(record.cardSize) }
        }
        var toFree: Int64 = 0
        if let wantedPhotos {
            // An old full-resolution copy is redone smaller, so it adds
            // nothing, and what it shrinks by is shown as to free.
            let copyBytes = photos?.copyBytes ?? 0
            toAdd += Int64(wantedPhotos.keys.filter { photoRecords[$0] == nil }.count) * Int64(copyBytes)
            toFree = Int64(PhotoPlanner.bytesFreedByResizing(wantedPhotos.keys, records: photoRecords,
                                                             copyBytes: copyBytes))
            photoOnCard -= toFree
        }
        // Songs that will be smaller count at their new size, the rest as to free.
        selectedMusic -= songsFreed
        toFree += songsFreed

        let used = max(0, totalBytes - freeBytes)
        let other = max(0, used - selectedMusic - deselectedMusic - audiobookOnCard - podcastOnCard - photoOnCard - toFree)

        let fit: Fit
        let over: Int64
        let freeAfter = freeBytes - toAdd + toFree
        // Removals run before copies (`SyncExecutor`), and since #244 a
        // sync always removes what's no longer synced: that space is free.
        if freeAfter + deselectedMusic >= reserve {
            fit = .fits
            over = 0
        } else {
            over = reserve - (freeAfter + deselectedMusic)
            fit = .doesNotFit(shortBy: over)
        }

        return CapacityEstimate(totalBytes: totalBytes, freeBytes: freeBytes,
                                selectedMusicBytes: selectedMusic, deselectedMusicBytes: deselectedMusic,
                                audiobookBytes: audiobookOnCard, podcastBytes: podcastOnCard,
                                photoBytes: photoOnCard,
                                otherBytes: other, toAddBytes: toAdd, toFreeBytes: toFree, fit: fit,
                                overBytes: over, reservedBytes: max(0, reserve))
    }
}

/// How `CapacityBarView` sizes the parts of its bar. Here, not in the view,
/// so it can be tested.
enum CapacityBarLayout {

    /// Each part's width in proportion to its bytes, so the parts and the
    /// gaps between them fill `width` exactly. Tiny parts stay visible as a
    /// 2-point sliver; what that adds comes off the widest part (it used to
    /// push the last part, Free, out past the bar's right end).
    static func widths(of bytes: [Int64], in width: Double, spacing: Double) -> [Double] {
        guard !bytes.isEmpty else { return [] }
        let available = max(0, width - spacing * Double(bytes.count - 1))
        let total = Double(max(1, bytes.reduce(0, +)))
        var widths = bytes.map { max(2, available * Double($0) / total) }
        let excess = widths.reduce(0, +) - available
        if excess > 0, let widest = widths.indices.max(by: { widths[$0] < widths[$1] }) {
            widths[widest] = max(2, widths[widest] - excess)
        }
        return widths
    }
}
