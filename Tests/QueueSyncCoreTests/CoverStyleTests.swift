//
//  CoverStyleTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for where a player reads covers (`AlbumCoverFeature.style`,
//  docs/PLAYERS.md §5.1.1): saving and loading it, and which style gets
//  folder images.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Cover style")
struct CoverStyleTests {

    let covers = AlbumCoverFeature(fileName: "cover.jpg", maximumPixels: 500, folderArtworkNames: ["cover.jpg"])

    func decode(_ json: String) throws -> AlbumCoverFeature {
        try JSONDecoder().decode(AlbumCoverFeature.self, from: Data(json.utf8))
    }

    @Test("A definition without a style reads folder images, as before")
    func missingStyleIsFolderImage() throws {
        let loaded = try decode(#"{"fileName":"cover.jpg","maximumPixels":500}"#)
        #expect(loaded.style == .folderImage)
        #expect(loaded.writesFolderImage)
    }

    @Test("Every style saves and loads unchanged", arguments: AlbumCoverFeature.Style.allCases)
    func roundTrip(style: AlbumCoverFeature.Style) throws {
        var feature = covers
        feature.style = style
        let loaded = try JSONDecoder().decode(AlbumCoverFeature.self, from: JSONEncoder().encode(feature))
        #expect(loaded == feature)
    }

    @Test("A style a newer QueueSync wrote reads as folder images")
    func unknownStyleIsFolderImage() throws {
        let loaded = try decode(#"{"fileName":"cover.jpg","maximumPixels":500,"style":"sideways"}"#)
        #expect(loaded.style == .folderImage)
    }

    @Test("Only an embedded-only player gets no folder images")
    func writesFolderImage() {
        for style in AlbumCoverFeature.Style.allCases {
            var feature = covers
            feature.style = style
            #expect(feature.writesFolderImage == (style != .embedded))
        }
    }

    @Test("Folder image rules: covers on and a player that reads a picture file")
    func folderImageRules() {
        var embedded = covers
        embedded.style = .embedded
        var both = covers
        both.style = .both
        #expect(AlbumCovers.folderImageRules(covers, on: true) == covers)
        #expect(AlbumCovers.folderImageRules(both, on: true) == both)
        #expect(AlbumCovers.folderImageRules(covers, on: false) == nil)
        #expect(AlbumCovers.folderImageRules(embedded, on: true) == nil)
        #expect(AlbumCovers.folderImageRules(nil, on: true) == nil)
    }

    @Test("Ready to Sync tells covers that are off from a player that doesn't use cover files (#370)")
    func whyCoversGo() throws {
        var embedded = covers
        embedded.style = .embedded
        for isCustom in [true, false] {
            #expect(AlbumCovers.playerUsesNoFiles(embedded, on: true, isCustomPlayer: isCustom))
            #expect(!AlbumCovers.playerUsesNoFiles(covers, on: true, isCustomPlayer: isCustom))
            // Off stays off, whatever the player uses.
            for feature in [covers, embedded, nil] {
                #expect(!AlbumCovers.playerUsesNoFiles(feature, on: false, isCustomPlayer: isCustom))
            }
        }
        // Rockbox to the maker's firmware; a custom player's own Add covers off.
        let walker = BuiltInPlayers.hifiWalkerH2
        let firmwares = walker.firmwares.compactMap { walker.profile(firmware: $0.id) }
        #expect(firmwares.count == 2)
        #expect(firmwares.map { AlbumCovers.playerUsesNoFiles($0.albumCovers, on: true, isCustomPlayer: false) } == [true, false])
        #expect(!AlbumCovers.playerUsesNoFiles(nil, on: true, isCustomPlayer: true))

        var plan = SyncPlan()
        plan.coversWithoutArtwork = ["Music/A/B/cover.jpg": ["1"]]
        #expect(plan.reasonForRemoving(cover: "Music/A/C/cover.jpg") == "Covers are turned off for this player")
        plan.playerUsesNoCoverFiles = true
        #expect(plan.reasonForRemoving(cover: "Music/A/C/cover.jpg") == "This player doesn't use cover files")
        #expect(plan.reasonForRemoving(cover: "Music/A/B/cover.jpg") == "The album has no artwork in Music")
    }
}
