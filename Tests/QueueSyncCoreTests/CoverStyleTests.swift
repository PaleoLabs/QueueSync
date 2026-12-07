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

    @Test("Built-in players keep folder images until research says otherwise")
    func builtInsUnchanged() {
        for player in BuiltInPlayers.all {
            for firmware in player.firmwares {
                let covers = firmware.features.albumCovers ?? player.baseFeatures.albumCovers
                #expect(covers?.style ?? .folderImage == .folderImage, "\(player.id) \(firmware.id)")
            }
        }
    }
}
