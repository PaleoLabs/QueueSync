//
//  BuiltInPlayers.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The players that come with QueueSync, written as `PlayerDefinition`
//  values: the same type, checker and code paths a custom player uses
//  (docs/PLAYERS.md §15.1: Swift values, so the compiler checks them, and
//  tests save each one as JSON so the format stays honest).
//
//  TO ADD A PLAYER
//  Write its definition below, add it to `all`, and run the tests: the
//  checker and the round-trip tests run over every built-in player. Give
//  every firmware a `featureFacts` entry for each feature (researched
//  facts are fine: `.documented` or `.userReports`), then regenerate the
//  README's capability table. See docs/CODE_GUIDE.md › "Adding a player".
//
//  Anything marked "UNVERIFIED" still needs checking on a real player.
//

import Foundation

extension PlayerID {
    /// Shanling Q2.
    static let shanlingQ2: PlayerID = "shanling.q2"
    /// HiBy R1.
    static let hibyR1: PlayerID = "hiby.r1"
    /// SanDisk Sansa Clip+ (on Rockbox).
    static let sansaClipPlus: PlayerID = "sandisk.clip-plus"
    /// SanDisk Sansa Clip Zip (on Rockbox).
    static let sansaClipZip: PlayerID = "sandisk.clip-zip"
    /// Apple iPod 5th generation (Video, 5G and 5.5G), on Rockbox.
    static let iPodVideo: PlayerID = "apple.ipod-video"
    /// HiFi Walker H2 and Surfans F20 (the AIGO Eros Q's hardware), on
    /// Rockbox.
    static let hifiWalkerH2: PlayerID = "hifiwalker.h2"
    /// Innioasis Y1, on its own firmware.
    static let innioasisY1: PlayerID = "innioasis.y1"
    /// Any other player running Rockbox.
    static let rockboxPlayer: PlayerID = "rockbox.other"
}

extension DriveID {
    /// A player's built-in memory, beside its `card`.
    static let builtIn: DriveID = "internal"
}

extension FirmwareID {
    /// The Q2's own firmware.
    static let q2Stock: FirmwareID = "stock"
    /// DiamondBond's Q2 Pod custom firmware for the Q2.
    static let q2Pod: FirmwareID = "q2pod"
    /// The R1's own firmware (HiBy OS).
    static let r1Stock: FirmwareID = "stock"
    /// Tartarus6's Sonix Player custom firmware for the R1.
    static let r1Sonix: FirmwareID = "sonix"
    /// The Y1's own firmware.
    static let y1Stock: FirmwareID = "stock"
    /// Rockbox, the open-source firmware, on any player that runs it.
    static let rockbox: FirmwareID = "rockbox"
}

/// The players built into QueueSync.
enum BuiltInPlayers {

    /// Every built-in player, in the order the app lists them.
    static let all: [PlayerDefinition] = [shanlingQ2, hibyR1, sansaClipPlus, sansaClipZip, iPodVideo, hifiWalkerH2,
                                          innioasisY1, rockboxPlayer]

    // MARK: - Shanling Q2

    /// Shanling Q2, running Shanling's stock firmware or Q2 Pod.
    ///
    /// SOURCES (checked 2026-11-15, USB identity 2026-11-21)
    /// • Shanling Q2 Quick Start Guide v1.0 (stock firmware).
    /// • Q2 Pod README, docs/internals.md, docs/discovery.md and the Q2 Pod
    ///   User Guide for release 1.8.5 (https://github.com/DiamondBond/q2-pod),
    ///   which is GPL-3.0 licensed. We use facts from its documentation, not
    ///   code.
    /// • A Q2 on stock V1.36, read over USB.
    /// • A Q2 on stock firmware, checked on the device 2026-12-02 (songs,
    ///   playlists, covers, USB, firmware install). Still open: track order,
    ///   accented names, the playlist import menu path, where stock shows
    ///   its version, and whether `Audiobooks/` / `Podcasts/` files show up
    ///   among its songs.
    static let shanlingQ2: PlayerDefinition = {
        // Q2 Pod's playlist format, from its user guide (release 1.8.5):
        // `.m3u` files of UTF-8 text with `/mnt/mmc/Music/…` paths, CRLF as
        // iTunes exporters write them, and `#EXT` comment lines (the Q2
        // accepts comments only if they contain "#EXT"). Confirmed on a Q2
        // running Q2 Pod 1.8.9 (2026-11-21): 32 playlists, including ones
        // with thousands of songs, imported with every song in place.
        let q2PodPlaylists = PlaylistFeature(
            folderName: "_explaylist_data",
            format: PlaylistFormat(
                fileExtension: "m3u",
                pathStyle: .absoluteDevicePath(mountPoint: "/mnt/mmc"),
                lineEnding: "\r\n",
                includesExtendedInfo: true,
                includesByteOrderMark: false,
                isVerifiedOnDevice: true),
            maximumCount: 100,
            maximumNameBytes: 63,
            // Both firmwares import playlists by hand (Q2 Pod: Library →
            // Playlists → Import), so QueueSync can leave the ones already
            // imported out of the folder.
            loading: .imported)
        // Stock shares the card layout with Q2 Pod, which keeps stock's
        // playlist folder "as it is". Confirmed on stock (2026-12-02): the
        // same playlists import the same way.
        let stockPlaylists = q2PodPlaylists

        // Items both firmwares create or rely on, shared so the two can't
        // drift apart by accident.
        let reservedItems = ReservedItemRules(
            reservedRootNames: [
                // Firmware update files (stock and Q2 Pod).
                "update.tar", "update.tar.part", "recovery-update",
                // Q2 Pod folders that add their own Library rows, or hold settings.
                "Q2Pod", "EQ", "Podcasts", "Audiobooks", "Photos", "Books", "Videos",
                "Radio", "lockscreenimage",
                // Q2 Pod log written to the card.
                "battery-log.txt",
                // (Windows' folders are in `ReservedItemRules.common`.)
            ],
            // Q2 Pod's folder markers that hide/unhide a folder from the library.
            reservedAnywhereNames: ["database.ignore", "database.unignore"],
            reservedNameFragments: ["librespot"],
            appOwnedHiddenNames: [".q2sync"])

        return PlayerDefinition(
            id: .shanlingQ2,
            origin: .builtIn,
            identity: PlayerIdentity(fullName: "Shanling Q2", shortName: "Q2", maker: "Shanling",
                                     symbolName: "ipod"),
            recognition: Recognition(
                // The Q2 is a Linux device on an Ingenic chip. In USB Storage
                // mode it uses Linux's standard "mass storage gadget": USB IDs
                // 0x0525 / 0xa4a5, manufacturer "ingenic", product
                // "composite-storage", disk "Linux" / "File-Stor Gadget".
                // Q2 Pod ships Shanling's kernel unchanged, so it reports the
                // same, and firmware can't be told apart this way. Both the
                // Ingenic maker AND the gadget IDs or disk name must match,
                // so neither a random Linux gadget nor a random Ingenic
                // device counts on its own. Other Linux players on Ingenic
                // chips may report the same, so the user still confirms.
                usbSignatures: [
                    USBSignature(allOf: [.usbManufacturer("ingenic")],
                                 anyOf: [.usbIDs(vendor: 0x0525, product: 0xa4a5),
                                         .disk(vendor: "Linux", model: "File-Stor Gadget")]),
                ],
                connectSteps: [
                    "Turn on your Q2.",
                    "Swipe down from the top of its screen to open the quick-access menu.",
                    "Set the USB switch to USB Storage (not USB Audio or USB DAC).",
                    "Connect the Q2 to your Mac with its USB-C cable.",
                ],
                cardReaderNote: "You can also put the Q2's microSD card in a card reader. Only take the card out while the Q2 is fully shut down.",
                firmwareHint: "Not sure? Q2 Pod looks like an iPod; stock is Shanling’s own look."),
            storage: StorageFacts(
                // Shanling also lists NTFS, which macOS can't write.
                fileSystems: [.exFAT, .fat],
                mountPath: "/mnt/mmc",
                // Existing Q2 cards keep the folder Q2 Sync used.
                stateFolderName: ".q2sync",
                // Over USB, the Q2's storage gadget shows the Mac only the
                // card's volume, as a whole disk.
                partitionTableHiddenOverUSB: true,
                // One volume on Master Boot Record, as Shanling's guide
                // formats cards.
                partitionScheme: .masterBootRecord,
                // 100 bytes keeps paths well inside the Q2's Linux and FAT
                // limits, with room for the folders above.
                nameRules: NameRules(maximumBytes: 100),
                // 200 MB for the firmware's caches; Q2 Pod's Cover Flow
                // alone needs 16 MB to rebuild.
                reservedFreeBytes: 200 * 1_000_000,
                // The Q2 plays music anywhere on the card, so music
                // QueueSync didn't put there is looked for everywhere
                // (outside reserved and hidden items).
                cardOnlyMusicScope: .wholeCard),
            baseFeatures: Features(
                // Q2 Pod's own docs use `/mnt/mmc/Music/…` in their examples.
                // Both firmwares play every format Apple Music gives
                // (MP3, AAC, ALAC, WAV, AIFF), so nothing is skipped.
                music: MusicFeature(folderName: "Music", playableFormats: AudioFormat.all),
                playlists: q2PodPlaylists,
                // What the Q2 looks for (Q2 Pod docs/internals.md, checked
                // 2026-11-21): the album grid uses `cover.jpg`, then
                // `folder.jpg`, then embedded art; Cover Flow tries embedded
                // art, then `cover`/`folder` `.jpg`/`.png`. Stock's decoder
                // handles a baseline JPEG cheaply at any size, but a large
                // progressive JPEG or PNG can run the player out of memory.
                // 1000 px stays under the 1023 px its JPEG decoder handles
                // at full scale.
                albumCovers: AlbumCoverFeature(
                    fileName: "cover.jpg",
                    maximumPixels: 1000,
                    folderArtworkNames: ["cover.jpg", "cover.jpeg", "cover.png", "cover.webp",
                                         "folder.jpg", "folder.jpeg", "folder.png", "folder.webp"])),
            firmwares: [
                // Stock first: it's what the Q2 ships with.
                FirmwareDefinition(
                    id: .q2Stock,
                    name: "Shanling (stock)",
                    features: Features(playlists: stockPlaylists),
                    instructions: Instructions(
                        libraryScan: "On the Q2, choose Local Songs → Update Library → Scan music now.",
                        playlistImport: "To bring in playlists, open Playlists and choose Import.", // UNVERIFIED wording on stock
                        versionLocation: "On the Q2, open System Setting → About.", // UNVERIFIED on stock
                        // Checked on stock (2026-12-02): covers show after
                        // the library scan alone (they load more slowly
                        // than on Q2 Pod, as stock caches them).
                        coverRefresh: [],
                        // Checked on stock (2026-12-02): installing from
                        // this menu works.
                        firmwareUpdateMenuPath: "System Setting → System Update → TF card update",
                        coversNote: "On Shanling's firmware, covers show in Now Playing and Album Wall after you update the library on the Q2.",
                        missingKindReasons: [
                            ContentKind.audiobooks.rawValue: "Stock firmware treats audiobooks as songs and doesn't remember your place, so QueueSync only syncs audiobooks to a Q2 running Q2 Pod.",
                            ContentKind.podcasts.rawValue: "Stock firmware treats podcast episodes as songs and doesn't remember your place, so QueueSync only syncs podcasts to a Q2 running Q2 Pod.",
                            ContentKind.photos.rawValue: "Shanling's firmware has no photo viewer, so QueueSync only syncs photos to a Q2 running Q2 Pod.",
                        ]),
                    reservedItems: reservedItems,
                    extensions: [.firmwareInstall],
                    featureFacts: facts([
                        .music: FeatureFact(kind: .checkedOnDevice),
                        .playlists: FeatureFact(kind: .checkedOnDevice, note: "same folder and format as Q2 Pod",
                                                checked: "2026-12-02"),
                        .albumCovers: FeatureFact(kind: .checkedOnDevice, note: "after the library scan; slower than Q2 Pod",
                                                  checked: "2026-12-02"),
                        .audiobooks: FeatureFact(kind: .documented, note: "needs Q2 Pod"),
                        .podcasts: FeatureFact(kind: .documented, note: "needs Q2 Pod"),
                        .photos: FeatureFact(kind: .documented, note: "needs Q2 Pod"),
                    ])),
                FirmwareDefinition(
                    id: .q2Pod,
                    name: "Q2 Pod",
                    features: Features(
                        // Its own Library row, resume and chapters. Q2 Pod
                        // never plays an `.m4b` of 2 GB (2³¹ bytes) or more,
                        // as its source and user guide say. Its guide also
                        // says a file longer than about 24 hours (at 44.1
                        // or 48 kHz) may not play; that depends on the file
                        // (a 16-hour book has played fine), so it's only a
                        // warning.
                        audiobooks: AudiobookFeature(folderName: "Audiobooks",
                                                     maximumFileBytes: 1 << 31,
                                                     longFileWarningSeconds: 24 * 3600),
                        // Library › Podcasts, which resumes and keeps
                        // episodes out of music lists. Audio only.
                        podcasts: PodcastFeature(folderName: "Podcasts", allowsVideo: false),
                        // Photos › All Photos, and one album per folder
                        // directly inside. The viewer is 375 × 290; copies
                        // fit twice that, so they stay sharp and open
                        // quickly (about 100 KB each). Q2 Pod only shows a
                        // photo fitted to its screen, and skips a JPEG over
                        // 6 MB or 4096 pixels, which these copies never
                        // reach. Its decoder wants baseline JPEGs. Limits
                        // are Q2 Pod's `PHOTOS_MAX` (photos per grid) and
                        // `ALBUMS_MAX` (album folders listed).
                        photos: PhotoFeature(folderName: "Photos",
                                             screenSize: PixelSize(width: 375, height: 290),
                                             outputSize: PixelSize(width: 750, height: 580),
                                             maximumPerAlbum: 500,
                                             maximumAlbums: 200)),
                    instructions: Instructions(
                        libraryScan: "On the Q2, choose Library → Update Library → Scan music now.",
                        playlistImport: "To bring in playlists, choose Library → Playlists → Import.",
                        versionLocation: "On the Q2, open System settings → About and look for “CFW. Version”.",
                        // Q2 Pod 1.4.3 and later (DiamondBond's): the Refresh
                        // tile at the end of Cover Flow was removed; the
                        // Display setting does the same, applied the next
                        // time Cover Flow opens.
                        coverRefresh: [
                            "To show the new album covers, choose System settings → Display → Coverflow → Refresh Coverflow (it also redoes the album covers in Library).",
                            "Open Cover Flow: the covers rebuild then.",
                        ],
                        firmwareUpdateMenuPath: "System settings → System Update → TF card update"),
                    reservedItems: reservedItems,
                    extensions: [.firmwareInstall, .firmwareUpdateCheck, .podDataBackup, .coverFlowRefresh],
                    // A support page, never the installer or a download.
                    // The website's placeholder for now.
                    howToGetURL: ProductLinks.placeholder,
                    featureFacts: facts([
                        .music: FeatureFact(kind: .checkedOnDevice),
                        .playlists: FeatureFact(kind: .checkedOnDevice, note: "confirmed on Q2 Pod 1.8.9",
                                                checked: "2026-11-21"),
                        .albumCovers: FeatureFact(kind: .checkedOnDevice,
                                                  note: "Cover Flow and Library; book and show covers not yet checked"),
                        .audiobooks: FeatureFact(kind: .checkedOnDevice, note: "with chapters and your place"),
                        .podcasts: FeatureFact(kind: .checkedOnDevice, note: "with your place"),
                        .photos: FeatureFact(kind: .checkedOnDevice, note: "Library › Photos"),
                    ])),
            ],
            sources: [
                FactSource(kind: .documented, summary: "Shanling Q2 Quick Start Guide v1.0 (stock firmware)",
                           checked: "2026-11-15"),
                FactSource(kind: .documented, summary: "Q2 Pod README, internals, discovery notes and User Guide 1.8.5",
                           checked: "2026-11-15"),
                FactSource(kind: .checkedOnDevice, summary: "USB identity of a Q2 on stock V1.36",
                           checked: "2026-11-21"),
                FactSource(kind: .checkedOnDevice, summary: "Playlist import on Q2 Pod 1.8.9",
                           checked: "2026-11-21"),
                FactSource(kind: .checkedOnDevice,
                           summary: "Songs, playlists, covers, USB and firmware install on stock firmware",
                           checked: "2026-12-02"),
            ])
    }()

    // MARK: - HiBy R1

    /// HiBy R1, running HiBy's stock firmware or Sonix Player.
    ///
    /// SOURCES (checked 2026-12-01; details in docs/research/HIBY_R1.md)
    /// • HiBy's R1 user manual, spec page, firmware notes, X1600 FAQ and
    ///   mass storage guide (stock firmware).
    /// • Sonix Player's README, FEATURES.md and source
    ///   (https://github.com/Tartarus6/sonix-player), which is GPL-3.0
    ///   licensed. We use facts from it, not code.
    /// • An R1 on Sonix Player 1.3.3: USB identity, playlists, covers,
    ///   audiobooks and podcasts.
    ///
    /// Stock isn't checked on a device yet (#24): its facts are HiBy's.
    static let hibyR1: PlayerDefinition = {
        // HiBy's documented format: `.m3u` in `playlist_data`, paths
        // relative to the playlist's folder, UTF-8 with a byte-order mark
        // (recommended). QueueSync writes forward slashes; HiBy's examples
        // only show backslashes. Sonix 1.3.3 imported this format, and
        // four other variants, with every song (2026-12-01). Sonix keeps
        // playlists in its own database: the files come in only by Import.
        // No limit on playlists is known on either firmware; 1,000 keeps
        // a runaway library sane.
        let sonixPlaylists = PlaylistFeature(
            folderName: "playlist_data",
            format: PlaylistFormat(
                fileExtension: "m3u",
                pathStyle: .relative,
                lineEnding: "\r\n",
                includesExtendedInfo: true,
                includesByteOrderMark: true,
                isVerifiedOnDevice: true),
            maximumCount: 1000,
            maximumNameBytes: 100,
            loading: .imported)
        // Stock: HiBy's users say playlists appear once the library updates,
        // so stock reads the folder itself. UNVERIFIED on stock (#24):
        // forward slashes, and whether loading is automatic.
        var stockPlaylists = sonixPlaylists
        stockPlaylists.format.isVerifiedOnDevice = false
        stockPlaylists.loading = .direct

        // Items either firmware creates or relies on, shared so a card
        // works on both and the two can't drift apart.
        let reservedItems = ReservedItemRules(
            reservedRootNames: [
                // Firmware update file (stock and Sonix).
                "r1.upt",
                // Stock: screensaver pictures and the radio station list.
                "screensavers", "radio.txt",
                // Sonix folders: e-books, screensavers, boot logo, EQ presets,
                // games, its own playlist backups, and the books and shows
                // it lists (QueueSync manages those on Sonix only).
                "Ebook", "Screensaver", "Bootlogo", "PEQ", "Games", "Playlist",
                "Audiobooks", "Podcast",
                // Sonix's start-up script runs a `sonix_player` found on the
                // card, and can write a battery log there.
                "sonix_player", "batlog.txt",
                // (Sonix's databases are in `.local/`, hidden, so never touched.)
            ],
            reservedAnywhereNames: [],
            // Sonix's podcast subscription lists, in the root or `Podcast`.
            reservedNameFragments: [".opml"],
            appOwnedHiddenNames: [".queuesync"])

        return PlayerDefinition(
            id: .hibyR1,
            origin: .builtIn,
            identity: PlayerIdentity(fullName: "HiBy R1", shortName: "R1", maker: "HiBy",
                                     symbolName: "ipodtouch"),
            recognition: Recognition(
                // HiBy's own USB identity, which Sonix copies, so firmware
                // can't be told apart this way. Checked on Sonix 1.3.3:
                // vendor 0x32BB (HiBy), product 0x0101, manufacturer "HiBy",
                // product "R1", disk "R1 U-DISK". The R3 Pro II runs the same
                // firmware family, so the product string must match too.
                usbSignatures: [
                    USBSignature(allOf: [.usbIDs(vendor: 0x32BB, product: 0x0101), .usbProduct("R1")]),
                ],
                connectSteps: [
                    "Turn on your R1.",
                    "On HiBy’s firmware, choose System → USB working mode → Device. Your Mac can only use the R1 on HiBy firmware 1.2 or later.",
                    "Connect the R1 to your Mac with its USB-C cable.",
                    // Seen on Sonix 1.3.3 (Sonix issue #123).
                    "If your Mac doesn’t see the R1, restart the R1 and connect it again.",
                ],
                cardReaderNote: "You can also put the R1’s microSD card in a card reader, which is faster. Only take the card out while the R1 is turned off.",
                firmwareHint: "Not sure? HiBy’s firmware is the one the R1 came with; Sonix has its own look."),
            storage: StorageFacts(
                // HiBy also lists NTFS, which macOS can't write. exFAT is
                // what HiBy recommends for Macs.
                fileSystems: [.exFAT, .fat],
                // Sonix's start-up script mounts the card here (UNVERIFIED on
                // stock). Not used in playlists, whose paths are relative.
                mountPath: "/mnt/sd_0",
                // Over USB the Mac sees the file system from the disk's first
                // sector, while the player mounts the card's first partition:
                // the R1 shows the Mac only that partition, as the Q2 does.
                partitionTableHiddenOverUSB: true,
                // HiBy reads MBR or GPT.
                partitionScheme: nil,
                nameRules: NameRules(maximumBytes: 100),
                reservedFreeBytes: 200 * 1_000_000,
                // Sonix scans only the folders you pick (Music by default),
                // so music elsewhere is left out of card-only music.
                cardOnlyMusicScope: .musicFolder),
            baseFeatures: Features(
                // HiBy's spec lists all five formats Apple's apps give;
                // ALAC and AAC played on Sonix 1.3.3.
                music: MusicFeature(folderName: "Music", playableFormats: AudioFormat.all),
                playlists: sonixPlaylists,
                // Both firmwares read `cover`, `folder` and `front` pictures
                // beside the songs. HiBy's size limits disagree (1024 px in
                // the manual, unlimited JPEG in the FAQ), and users report
                // slow scrolling with big covers: 500 px is safe under all
                // of them. Shown in Sonix's album list and Now Playing.
                albumCovers: AlbumCoverFeature(
                    fileName: "cover.jpg",
                    maximumPixels: 500,
                    folderArtworkNames: ["cover.jpg", "cover.jpeg", "cover.png", "cover.bmp",
                                         "folder.jpg", "folder.jpeg", "folder.png", "folder.bmp",
                                         "front.jpg", "front.jpeg", "front.png", "front.bmp"])),
            firmwares: [
                // Stock first: it's what the R1 ships with.
                FirmwareDefinition(
                    id: .r1Stock,
                    name: "HiBy (stock)",
                    features: Features(playlists: stockPlaylists),
                    instructions: Instructions(
                        // HiBy: the library updates by itself after USB
                        // unless Manual is chosen.
                        libraryScan: "On the R1, the library updates by itself once it's unplugged. If new music doesn't appear, open Music, tap the gear icon and choose Update database.",
                        versionLocation: "On the R1, open System → About.",
                        coversNote: "On HiBy’s firmware, covers show after the R1 updates its library.",
                        missingKindReasons: [
                            ContentKind.audiobooks.rawValue: "HiBy’s firmware plays audiobooks as songs and doesn’t remember your place, so QueueSync only syncs audiobooks to an R1 running Sonix.",
                            ContentKind.podcasts.rawValue: "HiBy’s firmware plays podcast episodes as songs and doesn’t remember your place, so QueueSync only syncs podcasts to an R1 running Sonix.",
                        ]),
                    reservedItems: reservedItems,
                    featureFacts: facts([
                        .music: FeatureFact(kind: .documented, note: "HiBy’s spec; not yet checked on stock"),
                        .playlists: FeatureFact(kind: .documented, note: "HiBy’s format; not yet checked on stock"),
                        .albumCovers: FeatureFact(kind: .documented, note: "HiBy’s guide"),
                        .audiobooks: FeatureFact(kind: .documented, note: "needs Sonix"),
                        .podcasts: FeatureFact(kind: .documented, note: "needs Sonix"),
                        .photos: FeatureFact(kind: .documented, note: "no photo viewer"),
                    ])),
                FirmwareDefinition(
                    id: .r1Sonix,
                    name: "Sonix",
                    features: Features(
                        // Home screen › Audiobooks: place kept per book,
                        // chapters, bookmarks. No size limit is known.
                        audiobooks: AudiobookFeature(folderName: "Audiobooks"),
                        // Home › Streaming › Podcasts, one folder per show,
                        // place kept per episode.
                        podcasts: PodcastFeature(folderName: "Podcast", allowsVideo: false)),
                    instructions: Instructions(
                        // Seen on Sonix 1.3.3: until it restarts, the player
                        // can keep reading a changed file's old contents
                        // (Tartarus6/sonix-player#129). After the restart,
                        // "Detect changes" checks the card in the background,
                        // with an icon beside the volume in the status bar:
                        // removed songs left the library a couple of minutes
                        // later, re-added ones came back after about one. The
                        // manual scan is the fallback.
                        libraryScan: "Restart the R1: until it restarts, it can keep showing what was on the card before the sync. It then checks the card in the background, with an icon beside the volume in the status bar, which can take a few minutes. If your changes still don't show, open Music, tap the gear icon and choose Scan options → Scan music library.",
                        playlistImport: "To bring in playlists, open Music → Playlists and tap the Import button at the top right. Tick the playlists marked ⚠ (they start unticked), tap Import, then Overwrite.",
                        versionLocation: "On the R1, open Settings → About.",
                        coversNote: "On Sonix, covers show in the album list and Now Playing."),
                    reservedItems: reservedItems,
                    featureFacts: facts([
                        .music: FeatureFact(kind: .checkedOnDevice, note: "including ALAC and AAC",
                                            checked: "2026-12-01"),
                        .playlists: FeatureFact(kind: .checkedOnDevice, note: "imported; confirmed on Sonix 1.3.3",
                                                checked: "2026-12-01"),
                        .albumCovers: FeatureFact(kind: .checkedOnDevice, note: "album list and Now Playing",
                                                  checked: "2026-12-01"),
                        .audiobooks: FeatureFact(kind: .checkedOnDevice, note: "with your place",
                                                 checked: "2026-12-01"),
                        .podcasts: FeatureFact(kind: .checkedOnDevice, note: "Streaming › Podcasts, with your place",
                                               checked: "2026-12-01"),
                        .photos: FeatureFact(kind: .documented, note: "no photo library"),
                    ])),
            ],
            sources: [
                FactSource(kind: .documented,
                           summary: "HiBy R1 user manual, spec, firmware notes, X1600 FAQ and mass storage guide",
                           checked: "2026-12-01"),
                FactSource(kind: .documented, summary: "Sonix Player README, FEATURES.md and source",
                           checked: "2026-12-01"),
                FactSource(kind: .checkedOnDevice,
                           summary: "R1 on Sonix 1.3.3: USB identity, playlists, covers, audiobooks and podcasts",
                           checked: "2026-12-01"),
            ])
    }()

    // MARK: - Rockbox on the Sansa Clip+ and Clip Zip

    /// SanDisk Sansa Clip+, running Rockbox.
    ///
    /// SOURCES (checked 2026-12-01; details in docs/research/ROCKBOX_CLIP.md)
    /// • Rockbox's source (https://github.com/Rockbox/rockbox), GPL-2.0
    ///   licensed: the player's config, USB storage, volume names,
    ///   playlists, album art, codecs and menus. We use facts, not code.
    /// • The Rockbox manual's source (`manual/`) for the database and
    ///   Automatic Resume.
    ///
    /// Nothing is checked on a device yet: no one on the project has one.
    static let sansaClipPlus: PlayerDefinition = rockboxClip(
        id: .sansaClipPlus, fullName: "SanDisk Sansa Clip+", shortName: "Clip+", productID: 0x74d1,
        // 128 × 64 pixels, one bit deep: Rockbox has no album art for it.
        albumCovers: nil)

    /// SanDisk Sansa Clip Zip, running Rockbox. Sources as for the Clip+.
    static let sansaClipZip: PlayerDefinition = rockboxClip(
        id: .sansaClipZip, fullName: "SanDisk Sansa Clip Zip", shortName: "Clip Zip", productID: 0x74e5,
        // 96 × 96 colour. Rockbox looks beside the song for `<track>`,
        // `<album>`, then `cover` (.jpg, .jpeg or .bmp), then `folder.jpg`,
        // and decodes only baseline JPEGs, which is what QueueSync writes.
        // The theme sets the size shown; 200 px is twice the screen and
        // quick for the player to scale.
        albumCovers: AlbumCoverFeature(
            fileName: "cover.jpg",
            maximumPixels: 200,
            folderArtworkNames: ["cover.jpg", "cover.jpeg", "cover.bmp", "folder.jpg"]))

    /// A Sansa Clip on Rockbox: the two share everything but their USB
    /// product ID, name and screen. Rockbox facts that hold on any player
    /// are in `rockbox(shortName:hasCovers:)`, so another Rockbox player
    /// can reuse them.
    private static func rockboxClip(id: PlayerID, fullName: String, shortName: String, productID: Int,
                                    albumCovers: AlbumCoverFeature?) -> PlayerDefinition {
        PlayerDefinition(
            id: id,
            origin: .builtIn,
            identity: PlayerIdentity(fullName: fullName, shortName: shortName, maker: "SanDisk",
                                     symbolName: "ipodshuffle.gen4"),
            recognition: Recognition(
                // Rockbox keeps SanDisk's vendor and product IDs but names
                // itself: manufacturer "Rockbox.org", product "Rockbox media
                // player". Both must match, so a Clip on SanDisk's firmware
                // (which QueueSync doesn't support) isn't taken for one.
                usbSignatures: [
                    USBSignature(allOf: [.usbIDs(vendor: 0x0781, product: productID),
                                         .usbManufacturer("Rockbox.org")]),
                ],
                connectSteps: [
                    "Turn on your \(shortName) (running Rockbox).",
                    "Connect it to your Mac with its USB cable. Rockbox shows a USB screen.",
                    "Your Mac shows two disks: the \(shortName)’s built-in memory and its microSD card (if one is in).",
                ],
                cardReaderNote: "You can also put the \(shortName)’s microSD card in a card reader. Only take the card out while the \(shortName) is turned off.",
                firmwareHint: nil),
            storage: StorageFacts(
                // Rockbox reads FAT (FAT32 for anything over 2 GB), not exFAT.
                fileSystems: [.fat],
                mountPath: "/",
                // The whole disk comes over USB, partition table and all.
                partitionTableHiddenOverUSB: false,
                partitionScheme: .masterBootRecord,
                // Rockbox's whole path limit is 260 bytes (`MAX_PATH`); 100
                // per name leaves room for the folders.
                nameRules: NameRules(maximumBytes: 100),
                // Rockbox needs little: its database and settings.
                reservedFreeBytes: 50 * 1_000_000,
                // The database scans everything from `/`.
                cardOnlyMusicScope: .wholeCard,
                // One USB device, two LUNs. Rockbox reports the disk vendor
                // "Rockbox" and the model "Internal Storage" or "SD Card
                // Slot". The card is a volume inside the built-in memory's
                // tree on the player: `/<microSD1>`.
                drives: [
                    DriveDefinition(id: .builtIn, role: .builtIn, name: "Built-in", mountPath: "/",
                                    recognition: DriveRecognition(diskModels: ["Internal Storage"],
                                                                  maximumBytes: 9_000_000_000)),
                    DriveDefinition(id: .card, role: .card, name: "Card", mountPath: "/<microSD1>",
                                    recognition: DriveRecognition(diskModels: ["SD Card Slot"])),
                ]),
            baseFeatures: Features(
                // Rockbox plays MP3, AAC (.m4a, .m4b), ALAC, WAV and AIFF.
                music: MusicFeature(folderName: "Music", playableFormats: AudioFormat.all),
                // `.m3u8` (UTF-8) with paths relative to the playlist, which
                // Rockbox joins to the playlist's folder: they hold on the
                // card wherever its volume is. `Playlists` is Rockbox's
                // default playlist folder. Playlists open from the file
                // browser; no import. No limit is known.
                playlists: PlaylistFeature(
                    folderName: "Playlists",
                    format: PlaylistFormat(
                        fileExtension: "m3u8",
                        pathStyle: .relative,
                        lineEnding: "\n",
                        includesExtendedInfo: true,
                        includesByteOrderMark: false,
                        isVerifiedOnDevice: false),
                    maximumCount: 1000,
                    maximumNameBytes: 100,
                    loading: .direct),
                albumCovers: albumCovers),
            firmwares: [rockbox(shortName: shortName, hasCovers: albumCovers != nil)],
            sources: [
                FactSource(kind: .documented,
                           summary: "Rockbox source: player config, USB storage, volumes, playlists, album art, codecs, menus",
                           checked: "2026-12-01"),
                FactSource(kind: .documented, summary: "Rockbox manual source: database and Automatic Resume",
                           checked: "2026-12-01"),
            ])
    }

    // MARK: - Rockbox on the iPod 5th generation

    /// Apple iPod 5th generation (iPod Video: the 5G and 5.5G), running
    /// Rockbox. Apple's own firmware isn't defined: it wants iTunes'
    /// database, not folders.
    ///
    /// SOURCES (checked 2026-12-02; details in
    /// docs/research/ROCKBOX_IPOD_VIDEO.md)
    /// • Rockbox's source (https://github.com/Rockbox/rockbox), GPL-2.0
    ///   licensed: the `ipodvideo` config, USB storage, disk and sector
    ///   handling, the default theme. We use facts, not code.
    /// • Rockbox facts shared with the Clips: `rockbox(shortName:hasCovers:)`.
    ///
    /// Not yet checked on a device (#52).
    static let iPodVideo = PlayerDefinition(
        id: .iPodVideo,
        origin: .builtIn,
        identity: PlayerIdentity(fullName: "iPod (5th generation)", shortName: "iPod", maker: "Apple",
                                 symbolName: "ipod"),
        recognition: Recognition(
            // Rockbox keeps Apple's IDs, which Apple's disk mode also shows,
            // but names itself "Rockbox.org". Both must match. The disk's
            // model is the hard drive's own (or a flash mod's), so it's no
            // hint.
            usbSignatures: [
                USBSignature(allOf: [.usbIDs(vendor: 0x05ac, product: 0x1209),
                                     .usbManufacturer("Rockbox.org")]),
            ],
            connectSteps: [
                "Turn on your iPod (running Rockbox).",
                "Connect it to your Mac with its USB cable. Rockbox shows a USB screen.",
                "Your Mac shows the iPod as one disk.",
            ],
            cardReaderNote: nil,
            firmwareHint: nil),
        storage: StorageFacts(
            // Rockbox needs an iPod formatted for Windows: FAT32.
            fileSystems: [.fat],
            mountPath: "/",
            partitionTableHiddenOverUSB: false,
            partitionScheme: .masterBootRecord,
            // Apple's firmware partition (and Rockbox's bootloader) comes
            // before the music volume: never suggest erasing the disk.
            keepsFirmwarePartition: true,
            // Rockbox's whole path limit is 260 bytes (`MAX_PATH`).
            nameRules: NameRules(maximumBytes: 100),
            reservedFreeBytes: 50 * 1_000_000,
            // The database scans everything from `/`.
            // One drive, the hard drive (or flash mod), so no `drives`: the
            // single default drive, as on any one-drive player. Its USB
            // sectors are the FAT volume's (2048 bytes as iTunes formats
            // it), which QueueSync never needs to know.
            cardOnlyMusicScope: .wholeCard),
        baseFeatures: Features(
            music: MusicFeature(folderName: "Music", playableFormats: AudioFormat.all),
            playlists: PlaylistFeature(
                folderName: "Playlists",
                format: PlaylistFormat(
                    fileExtension: "m3u8",
                    pathStyle: .relative,
                    lineEnding: "\n",
                    includesExtendedInfo: true,
                    includesByteOrderMark: false,
                    isVerifiedOnDevice: false),
                maximumCount: 1000,
                maximumNameBytes: 100,
                loading: .direct),
            // 320 × 240 colour. The default theme (cabbiev2) shows covers at
            // 120 × 120; 240 px is twice that and the screen's height, so
            // bigger themes stay sharp. Baseline JPEG, as Rockbox needs.
            albumCovers: AlbumCoverFeature(
                fileName: "cover.jpg",
                maximumPixels: 240,
                folderArtworkNames: ["cover.jpg", "cover.jpeg", "cover.bmp", "folder.jpg"])),
        // iTunes' `iPod_Control` (its music and database, still there for
        // Apple's firmware) is never touched or offered as card-only music.
        firmwares: [rockbox(shortName: "iPod", hasCovers: true, otherReservedRootNames: ["iPod_Control"])],
        sources: [
            FactSource(kind: .documented,
                       summary: "Rockbox source: iPod Video config, USB storage, disk and sector handling, default theme",
                       checked: "2026-12-02"),
            FactSource(kind: .documented, summary: "Rockbox manual source: database and Automatic Resume",
                       checked: "2026-12-01"),
        ])

    // MARK: - Rockbox on the HiFi Walker H2 and Surfans F20

    /// HiFi Walker H2 and Surfans F20, running Rockbox (#29, #35). Both are
    /// the AIGO Eros Q's hardware, as are the Eros K and AGPTek H3: one
    /// Rockbox build (`erosqnative`) and one USB ID for them all, so
    /// QueueSync can't tell them apart and one definition covers them. The
    /// stock firmware isn't defined yet.
    ///
    /// SOURCES (checked 2026-12-02; details in docs/research/ROCKBOX_EROSQ.md)
    /// • Rockbox's source (https://github.com/Rockbox/rockbox), GPL-2.0
    ///   licensed: the `erosqnative` config, USB storage, the SD driver's
    ///   disk names, the manual's install notes, and Rockbox Utility's
    ///   player list (brands, hardware versions, USB ID). We use facts, not
    ///   code.
    /// • HiFi Walker's transfer guide and manual (USB Mode, FAT32).
    /// • Rockbox facts shared with the other players: `rockbox(shortName:hasCovers:)`.
    ///
    /// Nothing is checked on a device yet: no one on the project has one.
    static let hifiWalkerH2 = PlayerDefinition(
        id: .hifiWalkerH2,
        origin: .builtIn,
        identity: PlayerIdentity(fullName: "HiFi Walker H2 / Surfans F20", shortName: "H2 / F20",
                                 maker: "HiFi Walker", symbolName: "ipod"),
        recognition: Recognition(
            // Rockbox keeps the stock firmware's IDs (shared by every Eros Q
            // type, Rockbox Utility says) but names itself "Rockbox.org".
            // Both must match, so the stock firmware isn't taken for it.
            usbSignatures: [
                USBSignature(allOf: [.usbIDs(vendor: 0xc502, product: 0x0023),
                                     .usbManufacturer("Rockbox.org")]),
            ],
            connectSteps: [
                "Put a microSD card in your player and turn it on (running Rockbox).",
                "Connect it to your Mac with its USB cable. Rockbox shows a USB screen.",
                "Your Mac shows the card as one disk.",
            ],
            cardReaderNote: "You can also put the card in a card reader. Only take it out while the player is turned off.",
            firmwareHint: nil),
        storage: StorageFacts(
            // Rockbox reads FAT32 only; many cards come as exFAT. Rockbox
            // and its bootloader live in the player's own flash, so the card
            // can be erased.
            fileSystems: [.fat],
            mountPath: "/",
            partitionTableHiddenOverUSB: false,
            partitionScheme: .masterBootRecord,
            nameRules: NameRules(maximumBytes: 100),
            reservedFreeBytes: 50 * 1_000_000,
            // The database scans everything from `/`.
            // The card is the only storage. Rockbox names it "Internal
            // Storage" over USB all the same (drive 0 on an SD player,
            // `sd.c`), so the disk model is no help: one default drive.
            cardOnlyMusicScope: .wholeCard),
        baseFeatures: Features(
            music: MusicFeature(folderName: "Music", playableFormats: AudioFormat.all),
            playlists: PlaylistFeature(
                folderName: "Playlists",
                format: PlaylistFormat(
                    fileExtension: "m3u8",
                    pathStyle: .relative,
                    lineEnding: "\n",
                    includesExtendedInfo: true,
                    includesByteOrderMark: false,
                    isVerifiedOnDevice: false),
                maximumCount: 1000,
                maximumNameBytes: 100,
                loading: .direct),
            // 320 × 240 colour, album art on; 240 px is the screen's height,
            // as on the iPod.
            albumCovers: AlbumCoverFeature(
                fileName: "cover.jpg",
                maximumPixels: 240,
                folderArtworkNames: ["cover.jpg", "cover.jpeg", "cover.bmp", "folder.jpg"])),
        firmwares: [rockbox(shortName: "player", hasCovers: true)],
        sources: [
            FactSource(kind: .documented,
                       summary: "Rockbox source: Eros Q native config, USB storage, SD disk names, install notes, Rockbox Utility’s player list",
                       checked: "2026-12-02"),
            FactSource(kind: .documented, summary: "HiFi Walker transfer guide and manual: USB Mode, FAT32",
                       checked: "2026-12-02"),
            FactSource(kind: .documented, summary: "Rockbox manual source: database and Automatic Resume",
                       checked: "2026-12-01"),
        ])

    // MARK: - Innioasis Y1

    /// Innioasis Y1 on its own firmware (#30), a minimal definition: music
    /// and audiobooks only, from Innioasis's docs. Playlists, covers,
    /// podcasts and photos stay off until someone checks them on a Y1. The
    /// community Rockbox for the Y1 is an Android app, not a Rockbox build,
    /// and isn't defined.
    ///
    /// SOURCES (checked 2026-12-02; details in docs/research/INNIOASIS_Y1.md)
    /// • Innioasis's Y1 docs (www.innioasis.com/a/docs): Turn on USB
    ///   storage, the music app's formats and sorting, the Audiobooks
    ///   folder. Several of the Y1 pages say "Y2" in their text.
    /// • A Y1 review (joelchrono.xyz): USB drive, not MTP; tracks sorted by
    ///   file name or title, not track number.
    ///
    /// Nothing is checked on a device yet: no one on the project has one.
    static let innioasisY1 = PlayerDefinition(
        id: .innioasisY1,
        origin: .builtIn,
        identity: PlayerIdentity(fullName: "Innioasis Y1", shortName: "Y1", maker: "Innioasis",
                                 symbolName: "ipod"),
        recognition: Recognition(
            // Android's USB storage, on a MediaTek chip. Its USB IDs and
            // names aren't published, so it isn't recognised: the user
            // chooses it in the setup window.
            usbSignatures: [],
            connectSteps: [
                "Turn on your Y1 and unlock its screen.",
                "Connect the Y1 to your Mac with its USB-C cable.",
                "On the Y1, press the center button to confirm “Turn on USB storage”. Your Mac shows it as a USB drive.",
                "When you’re done, eject the Y1, then press the center button again to turn USB storage off.",
            ],
            // Its microSD card is inside the case.
            cardReaderNote: nil,
            firmwareHint: nil),
        storage: StorageFacts(
            // UNVERIFIED: no source names the file system. Android 4.2 reads
            // FAT32; exFAT is listed so a card that works isn't warned about.
            fileSystems: [.fat, .exFAT],
            // Android's card path (the Y1 playlist scripts use
            // `/sdcard/Music/`). Not used: no playlists yet.
            mountPath: "/sdcard",
            partitionTableHiddenOverUSB: false,
            partitionScheme: nil,
            nameRules: NameRules(maximumBytes: 100),
            reservedFreeBytes: 200 * 1_000_000,
            cardOnlyMusicScope: .musicFolder),
        baseFeatures: Features(
            // The music app reads tags from MP3 and M4A (and FLAC, OGG, APE),
            // not raw `.aac`; Apple's AAC is M4A. ALAC (also M4A), WAV and
            // AIFF aren't mentioned, so they stay off.
            music: MusicFeature(folderName: "Music", playableFormats: [.mp3, .aac]),
            // Only books in `Audiobooks` keep your place; anything else
            // plays as music. Protected `.m4b`/`.aax` aren't read.
            audiobooks: AudiobookFeature(folderName: "Audiobooks")),
        firmwares: [
            FirmwareDefinition(
                id: .y1Stock,
                name: "Innioasis (stock)",
                instructions: Instructions(
                    missingKindReasons: [
                        ContentKind.podcasts.rawValue: "The Y1 only remembers your place in its Audiobooks folder, and how it shows podcasts there isn’t known yet, so QueueSync doesn’t sync podcasts to it.",
                    ]),
                reservedItems: ReservedItemRules(
                    reservedRootNames: [
                        // Android's own folders on the card.
                        "Android", "LOST.DIR", "DCIM", "Alarms", "Notifications", "Ringtones",
                        "Download", "Movies", "Pictures", "Podcasts",
                        // The player's recordings and FM radio recordings.
                        "Recording", "Recordings",
                        // Community software: Rockbox for the Y1 and the
                        // better-Y launcher keep their files here, and
                        // the Y1 playlist scripts write to `Playlists`.
                        ".rockbox", "better-Y", "Playlists",
                    ],
                    reservedAnywhereNames: [],
                    reservedNameFragments: [],
                    appOwnedHiddenNames: [".queuesync"]),
                featureFacts: facts([
                    .music: FeatureFact(kind: .documented, note: "Innioasis’s docs: MP3 and M4A; not yet checked on a device"),
                    .playlists: FeatureFact(kind: .guess, note: "has Import M3U; folder and format unknown"),
                    .albumCovers: FeatureFact(kind: .guess, note: "not documented"),
                    .audiobooks: FeatureFact(kind: .documented, note: "in Audiobooks, with your place"),
                    .podcasts: FeatureFact(kind: .guess, note: "place kept only in Audiobooks"),
                    .photos: FeatureFact(kind: .guess, note: "photo viewer; folder unknown"),
                ])),
        ],
        sources: [
            FactSource(kind: .documented,
                       summary: "Innioasis Y1 docs: USB storage, music app formats and sorting, Audiobooks folder",
                       checked: "2026-12-02"),
            FactSource(kind: .userReports, summary: "Y1 review: USB drive, not MTP; tracks sorted by file name or title",
                       checked: "2026-12-02"),
        ])

    // MARK: - Any other player on Rockbox

    /// Any player running Rockbox that has no definition of its own (#45).
    /// Offered when a drive's USB manufacturer is "Rockbox.org" and no
    /// model's definition matches (`isFallback`), and in the setup list for
    /// a card in a card reader. Facts that differ by model (screen, drives'
    /// sizes) are guesses on the safe side.
    ///
    /// SOURCES (checked 2026-12-02): Rockbox's source, as for the Clips and
    /// the iPod (docs/research/ROCKBOX_CLIP.md, ROCKBOX_IPOD_VIDEO.md):
    /// every Rockbox build names itself "Rockbox.org" over USB; SD-based
    /// players name their disks "Internal Storage" and "SD Card Slot"
    /// (`sd.c`), hard-drive players the drive's own name (`ata.c`).
    static let rockboxPlayer = PlayerDefinition(
        id: .rockboxPlayer,
        origin: .builtIn,
        identity: PlayerIdentity(fullName: "Other Rockbox player", shortName: "Rockbox player",
                                 maker: "Rockbox", symbolName: "music.note"),
        recognition: Recognition(
            // Whatever IDs the player keeps, Rockbox's USB stack names
            // itself. A model's own definition always wins.
            usbSignatures: [USBSignature(allOf: [.usbManufacturer("Rockbox.org")])],
            isFallback: true,
            connectSteps: [
                "Turn on your player (running Rockbox).",
                "Connect it to your Mac with its USB cable. Rockbox shows a USB screen.",
                "Your Mac shows the player’s built-in memory, and its card as a second disk if it has one.",
            ],
            cardReaderNote: "If your player has a memory card, you can also put the card in a card reader. Only take it out while the player is turned off.",
            firmwareHint: nil),
        storage: StorageFacts(
            fileSystems: [.fat],
            mountPath: "/",
            partitionTableHiddenOverUSB: false,
            partitionScheme: .masterBootRecord,
            // Some Rockbox players (iPods) start from a partition before the
            // music volume: never suggest erasing a disk of an unknown model.
            keepsFirmwarePartition: true,
            nameRules: NameRules(maximumBytes: 100),
            reservedFreeBytes: 50 * 1_000_000,
            cardOnlyMusicScope: .wholeCard,
            // Built-in memory gives no hint, so any disk that isn't Rockbox's
            // "SD Card Slot" is taken for it: flash players' "Internal
            // Storage" and hard drives' own names alike. Playlist paths are
            // relative, so neither drive needs a mount path. No size
            // limits: the model is unknown.
            drives: [
                DriveDefinition(id: .builtIn, role: .builtIn, name: "Built-in"),
                DriveDefinition(id: .card, role: .card, name: "Card",
                                recognition: DriveRecognition(diskModels: ["SD Card Slot"])),
            ]),
        baseFeatures: Features(
            music: MusicFeature(folderName: "Music", playableFormats: AudioFormat.all),
            playlists: PlaylistFeature(
                folderName: "Playlists",
                format: PlaylistFormat(
                    fileExtension: "m3u8",
                    pathStyle: .relative,
                    lineEnding: "\n",
                    includesExtendedInfo: true,
                    includesByteOrderMark: false,
                    isVerifiedOnDevice: false),
                maximumCount: 1000,
                maximumNameBytes: 100,
                loading: .direct),
            // The screen is unknown. 240 px baseline JPEGs suit the usual
            // 320 × 240 colour screens; a player without album art ignores
            // the files.
            albumCovers: AlbumCoverFeature(
                fileName: "cover.jpg",
                maximumPixels: 240,
                folderArtworkNames: ["cover.jpg", "cover.jpeg", "cover.bmp", "folder.jpg"])),
        firmwares: [rockbox(shortName: "player", hasCovers: true)],
        sources: [
            FactSource(kind: .documented,
                       summary: "Rockbox source: USB stack, storage drivers’ disk names, playlists, album art",
                       checked: "2026-12-02"),
            FactSource(kind: .documented, summary: "Rockbox manual source: database and Automatic Resume",
                       checked: "2026-12-01"),
        ])

    /// Rockbox, as any player runs it.
    ///
    /// - Parameters:
    ///   - shortName: The player's short name, for the steps.
    ///   - hasCovers: `true` if the player's screen shows album art.
    ///   - otherReservedRootNames: Folders at the root that belong to
    ///     something else on this player (an iPod's `iPod_Control`).
    private static func rockbox(shortName: String, hasCovers: Bool,
                                otherReservedRootNames: [String] = []) -> FirmwareDefinition {
        FirmwareDefinition(
            id: .rockbox,
            name: "Rockbox",
            features: Features(
                // Settings › General Settings › Automatic Resume keeps your
                // place per file (the Help page says how to turn it on).
                audiobooks: AudiobookFeature(folderName: "Audiobooks"),
                podcasts: PodcastFeature(folderName: "Podcasts", allowsVideo: false)),
            instructions: Instructions(
                // The file browser sees new files at once; the database
                // (off until set up) needs updating.
                libraryScan: "On the \(shortName), new music shows in Files straight away. To see it in Database, choose Settings → General Settings → Database → Update Now (or turn on Auto Update there).",
                versionLocation: "On the \(shortName), choose System → Rockbox Info.",
                coversNote: hasCovers ? "On Rockbox, covers show in Now Playing when the theme shows album art." : nil),
            reservedItems: ReservedItemRules(
                // Rockbox's own folder is hidden (`.rockbox`), so never
                // touched. Recordings go here.
                reservedRootNames: Set(["Recordings"] + otherReservedRootNames),
                reservedAnywhereNames: [],
                reservedNameFragments: [],
                appOwnedHiddenNames: [".queuesync"]),
            featureFacts: facts([
                .music: FeatureFact(kind: .documented, note: "Rockbox’s codecs; not yet checked on a device"),
                .playlists: FeatureFact(kind: .documented, note: "relative .m3u8 from Rockbox’s source"),
                .albumCovers: hasCovers
                    ? FeatureFact(kind: .documented, note: "Now Playing, when the theme shows it")
                    : FeatureFact(kind: .documented, note: "no album art on its screen"),
                .audiobooks: FeatureFact(kind: .documented, note: "turn on Automatic Resume"),
                .podcasts: FeatureFact(kind: .documented, note: "turn on Automatic Resume"),
                .photos: FeatureFact(kind: .documented, note: "no photo library"),
            ]))
    }

    /// Feature facts keyed the way `FirmwareDefinition.featureFacts` saves
    /// them.
    private static func facts(_ facts: [FeatureKey: FeatureFact]) -> [String: FeatureFact] {
        Dictionary(uniqueKeysWithValues: facts.map { ($0.key.rawValue, $0.value) })
    }
}
