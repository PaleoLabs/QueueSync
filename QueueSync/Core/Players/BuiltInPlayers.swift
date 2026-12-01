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
}

extension FirmwareID {
    /// The Q2's own firmware.
    static let q2Stock: FirmwareID = "stock"
    /// DiamondBond's Q2 Pod custom firmware for the Q2.
    static let q2Pod: FirmwareID = "q2pod"
}

/// The players built into QueueSync.
enum BuiltInPlayers {

    /// Every built-in player, in the order the app lists them.
    static let all: [PlayerDefinition] = [shanlingQ2]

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
        // playlist folder "as it is". UNVERIFIED on stock: same folder,
        // assumed same format.
        var stockPlaylists = q2PodPlaylists
        stockPlaylists.format.isVerifiedOnDevice = false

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
                        versionLocation: "On the Q2, open System Setting → About.",
                        coverRefresh: [], // UNVERIFIED: whether stock's album grid needs a refresh
                        // UNVERIFIED wording on stock. Q2 Pod's docs say it
                        // reuses stock's System Update page, whose first
                        // button is the TF card update.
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
                        .playlists: FeatureFact(kind: .documented, note: "same folder as Q2 Pod; format not yet checked"),
                        .albumCovers: FeatureFact(kind: .documented, note: "Now Playing and Album Wall"),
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
            ])
    }()

    /// Feature facts keyed the way `FirmwareDefinition.featureFacts` saves
    /// them.
    private static func facts(_ facts: [FeatureKey: FeatureFact]) -> [String: FeatureFact] {
        Dictionary(uniqueKeysWithValues: facts.map { ($0.key.rawValue, $0.value) })
    }
}
