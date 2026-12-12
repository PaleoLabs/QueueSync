//
//  CustomPlayerPageProblemTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Each custom player page shows the mistakes its own answers cause, and
//  Continue waits until there are none (#195).
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Custom player page problems (#195)")
struct CustomPlayerPageProblemTests {

    static let answerPages: [CustomPlayerDraft.Page] = [.features, .formats, .folders, .playlists, .songPaths, .screen]

    static func draft() -> CustomPlayerDraft {
        var draft = CustomPlayerTests.named(CustomPlayerDraft())
        draft.playlistsOn = true
        draft.photosOn = true
        return draft
    }

    @Test("A blank player with every feature on has no mistakes on any page")
    func blankIsClean() {
        let draft = Self.draft()
        #expect(draft.problems.isEmpty, "\(draft.problems)")
        for page in Self.answerPages + [.name, .review] {
            #expect(draft.problems(on: page).isEmpty, "\(page)")
        }
    }

    @Test("An empty built-in memory path shows on Song Paths, naming the built-in memory")
    func emptyBuiltInPath() {
        var draft = Self.draft()
        draft.pathStyle = .absolute
        draft.hasBuiltInStorage = true
        draft.builtInMountPath = ""
        #expect(draft.problems(on: .songPaths) == ["Type where the player sees its built-in memory, such as /internal."])
        for page in Self.answerPages where page != .songPaths { #expect(draft.problems(on: page).isEmpty, "\(page)") }
        draft.builtInMountPath = "/internal"
        #expect(draft.problems(on: .songPaths).isEmpty)
    }

    @Test("A card path without a slash names the card")
    func badCardPath() {
        var draft = Self.draft()
        draft.pathStyle = .absolute
        draft.mountPath = "sdcard"
        #expect(draft.problems(on: .songPaths).contains { $0.contains("the card, “sdcard”, must start with “/”") },
                "\(draft.problems(on: .songPaths))")
    }

    @Test("A bad drive letter shows on Song Paths")
    func badDriveLetter() {
        var draft = Self.draft()
        draft.pathStyle = .driveLetter
        draft.driveLetter = "12"
        #expect(!draft.problems(on: .songPaths).isEmpty)
    }

    @Test("Folder mistakes show on Folders")
    func folders() {
        var draft = Self.draft()
        draft.photoFolder = "Music"
        #expect(!draft.problems(on: .folders).isEmpty)
        #expect(draft.problems(on: .songPaths).isEmpty)
        draft.photoFolder = ""
        #expect(!draft.problems(on: .folders).isEmpty)
    }

    @Test("In their own folder with no folder name shows on Folders and blocks Save")
    func emptyPlaylistFolder() {
        var draft = Self.draft()
        draft.playlistFolder = "  "
        #expect(draft.problems(on: .folders)
                == ["Type a name for the playlists folder, or put playlists at the top of the card."])
        #expect(!draft.problems.isEmpty, "Review lists it too")
        draft.playlistPlace = .cardTop
        #expect(draft.problems(on: .folders).isEmpty)
        draft.playlistPlace = .musicFolder
        #expect(draft.problems(on: .folders).isEmpty)
        draft.playlistPlace = .folder
        draft.playlistsOn = false
        #expect(draft.problems(on: .folders).isEmpty, "No playlists, no playlists folder")
    }

    @Test("No audio format shows on Audio Formats")
    func formats() {
        var draft = Self.draft()
        draft.playableFormats = []
        #expect(!draft.problems(on: .formats).isEmpty)
    }

    @Test("A zero screen size shows on Screen")
    func screen() {
        var draft = Self.draft()
        draft.screenWidth = 0
        #expect(!draft.problems(on: .screen).isEmpty)
    }

    @Test("Every mistake a page shows is also in Review's list")
    func reviewListsEverything() {
        var draft = Self.draft()
        draft.photoFolder = "Music"
        draft.pathStyle = .absolute
        draft.mountPath = "x"
        for page in Self.answerPages {
            #expect(Set(draft.problems(on: page)).isSubset(of: Set(draft.problems)))
        }
    }
}
