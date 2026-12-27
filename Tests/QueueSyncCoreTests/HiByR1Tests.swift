//
//  HiByR1Tests.swift
//  QueueSyncCoreTests
//
//  The HiBy R1's definition ("HiBy R1 profile", #9): how it's recognised
//  over USB, what it leaves alone on the card, its card's partition table,
//  and the steps after a sync on each firmware. The checker, round-trip and
//  sync tests already run over every built-in player.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("HiBy R1")
struct HiByR1Tests {

    /// What an R1 on Sonix 1.3.3 reported over USB (2026-12-01).
    private let r1 = DriveIdentity(usbVendorID: 0x32BB, usbProductID: 0x0101,
                                   usbManufacturer: "HiBy", usbProduct: "R1",
                                   diskVendor: "HiBy", diskModel: "R1 U-DISK", busProtocol: "USB")

    private var stock: DeviceProfile { BuiltInPlayers.hibyR1.profile(firmware: .r1Stock)! }
    private var sonix: DeviceProfile { BuiltInPlayers.hibyR1.profile(firmware: .r1Sonix)! }

    /// What an R1 on HiBy's stock firmware reported over USB (2026-12-05):
    /// the same IDs and disk, but no USB strings at all (#91).
    private let stockR1 = DriveIdentity(usbVendorID: 0x32BB, usbProductID: 0x0101,
                                        diskVendor: "HiBy", diskModel: "R1 U-DISK", busProtocol: "USB")

    @Test("An R1 is recognised on either firmware; another HiBy player with the same IDs isn't")
    func recognised() {
        #expect(CardConnection.classify(r1, catalog: .builtIn) == .player(.hibyR1))
        #expect(CardConnection.classify(stockR1, catalog: .builtIn) == .player(.hibyR1))
        var other = r1; other.usbProduct = "R4"; other.diskModel = "R4 U-DISK"
        #expect(CardConnection.classify(other, catalog: .builtIn) == .otherDrive)
        var idsOnly = stockR1; idsOnly.diskVendor = nil; idsOnly.diskModel = nil
        #expect(CardConnection.classify(idsOnly, catalog: .builtIn) == .otherDrive)
    }

    @Test("Over USB the card's partition table isn't judged, and no scheme is required")
    func partitionTable() {
        #expect(BuiltInPlayers.hibyR1.storage.partitionTableHiddenOverUSB)
        // In a card reader: no partition table, MBR and GPT are all fine.
        for scheme: PartitionScheme in [.none, .masterBootRecord, .guid] {
            #expect(CardFormatAdvice.check(scheme: scheme, profile: stock) == nil)
            #expect(CardFormatAdvice.check(scheme: scheme, profile: sonix) == nil)
        }
    }

    @Test("The player's own items are left alone on both firmwares")
    func reservedItems() {
        for profile in [stock, sonix] {
            let rules = profile.reservedItems
            // Sonix's databases, hidden.
            #expect(rules.isReserved(relativePath: ".local/library.db"))
            #expect(rules.isReserved(relativePath: "r1.upt"))
            #expect(rules.isReserved(relativePath: "screensavers/1.jpg"))
            #expect(rules.isReserved(relativePath: "Playlist/Mine.m3u"))
            #expect(rules.isReserved(relativePath: "Podcast/feeds.opml"))
            #expect(rules.isReserved(relativePath: "sonix_player"))
            // Case doesn't matter, as on FAT and exFAT.
            #expect(rules.isReserved(relativePath: "PLAYLIST/Mine.m3u"))
            // macOS and Windows items, as on every player.
            #expect(rules.isReserved(relativePath: "Music/A/._01 Song.m4a"))
            #expect(rules.isReserved(relativePath: ".DS_Store"))
            #expect(rules.isReserved(relativePath: "System Volume Information"))
            // Root-only names are only reserved at the root, and QueueSync's
            // state folder is only its own there.
            #expect(!rules.isReserved(relativePath: "Music/Artist/Games/01 Song.m4a"))
            #expect(rules.isReserved(relativePath: "Music/.queuesync/x"))
            // QueueSync's own folders.
            #expect(!rules.isReserved(relativePath: "Music/Artist/Album/01 Song.m4a"))
            #expect(!rules.isReserved(relativePath: "playlist_data/Road Trip.m3u"))
            #expect(!rules.isReserved(relativePath: ".queuesync/manifest.json"))
        }
        // Only Sonix has this folder (#392).
        #expect(sonix.reservedItems.isReserved(relativePath: "Screenshots/1.png"))
    }

    @Test("Sonix imports playlists after a restart; stock loads them after a library update (#24)")
    func afterSync() {
        let connection = CardConnection.player(.hibyR1)
        let sonixSteps = sonix.postSyncSteps(connection: connection, includePlaylists: true, includeCovers: true)
        #expect(sonixSteps.count == 3)
        #expect(sonixSteps[1].hasPrefix("Restart the R1"))
        #expect(sonixSteps[1].contains("Scan options → Rescan whole library") && sonixSteps[1].contains("Scan audiobooks"))
        #expect(sonixSteps[2].contains("Overwrite"))
        #expect(sonix.versionLocationHint == "On the R1, open Settings → System → About.")
        let stockSteps = stock.postSyncSteps(connection: connection, includePlaylists: true, includeCovers: true)
        #expect(stockSteps.count == 3)
        #expect(stockSteps[1].contains("Update database"))
        #expect(stockSteps[2].contains("Load playlist") && stockSteps[2].contains("Overwrite"))
        #expect(stock.importsPlaylists)
        #expect(sonix.importsPlaylists)
        // With no playlists to bring in, no import step.
        #expect(stock.postSyncSteps(connection: connection, includePlaylists: false, includeCovers: true).count == 2)
    }

    @Test("Sonix keeps its own playlist step")
    func sonixImportStep() {
        #expect(sonix.playlistImportStep == "To bring in playlists, open Music → Playlists and tap Import at the top right. Select the playlists marked ⚠ and tap Import, then Overwrite.")
    }

    @Test("Playlists use paths relative to playlist_data, with a byte-order mark")
    func playlists() throws {
        for profile in [stock, sonix] {
            let format = try #require(profile.playlists?.format)
            #expect(format.pathStyle == .relative, "\(profile.firmwareName)")
            #expect(format.includesByteOrderMark, "\(profile.firmwareName)")
            #expect(format.isVerifiedOnDevice, "\(profile.firmwareName)")
            #expect(profile.playlists?.folderName == "playlist_data", "\(profile.firmwareName)")
        }
    }

    @Test("Both firmwares play all five formats and FLAC and get a 500 px cover.jpg")
    func formatsAndCovers() {
        for profile in [stock, sonix] {
            #expect(Set(profile.playableFormats) == Set(AudioFormat.known), "\(profile.firmwareName)")
            #expect(profile.albumCovers?.style == .folderImage && profile.albumCovers?.fileName == "cover.jpg",
                    "\(profile.firmwareName)")
            #expect(profile.albumCovers?.maximumPixels == 500, "\(profile.firmwareName)")
        }
    }

    @Test("Audiobooks on both firmwares, in the same folder; podcasts need Sonix")
    func kindsNeedSonix() {
        // HiBy's firmware notes add m4b in 1.4 (#183).
        #expect(stock.audiobooks?.folderName == "Audiobooks")
        #expect(sonix.audiobooks?.folderName == "Audiobooks")
        #expect(stock.podcasts == nil && stock.photos == nil)
        #expect(sonix.podcasts?.folderName == "Podcast")
        #expect(sonix.photos == nil)
        #expect(stock.needsFirmwareTitle(for: .podcasts) == "Podcast Sync Needs Sonix")
        #expect(stock.needsFirmwareExplanation(for: .podcasts).contains("Sonix"))
    }
}
