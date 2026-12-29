//
//  SidebarSelectionTests.swift
//  QueueSyncCoreTests
//
//  The sidebar's highlight comes first and the page follows (#407), and both
//  always end on the same row.
//

import Testing
@testable import QueueSyncCore

@Suite("The sidebar's highlight and the page")
@MainActor
struct SidebarSelectionTests {

    /// Stands in for the window: holds what waits for it to draw.
    @MainActor
    private final class Window {
        private var waiting: [@MainActor () -> Void] = []

        func afterDrawing(_ work: @escaping @MainActor () -> Void) { waiting.append(work) }

        func draw() {
            let due = waiting
            waiting = []
            for work in due { work() }
        }
    }

    /// The page changes seen, as "old>new".
    @MainActor
    private final class Changes {
        var seen: [String] = []
    }

    private let window = Window()
    private let changes = Changes()

    private func selection(_ start: String?) -> SidebarSelection<String> {
        let selection = SidebarSelection(start, afterDrawing: window.afterDrawing)
        selection.onPageChange = { [changes] old, new in
            changes.seen.append("\(old ?? "none")>\(new ?? "none")")
        }
        return selection
    }

    @Test("A click highlights the row first and the page follows")
    func highlightFirst() {
        let selection = selection("Artists")
        selection.choose("Books")
        #expect(selection.highlighted == "Books")
        #expect(selection.page == "Artists")
        window.draw()
        #expect(selection.highlighted == "Books")
        #expect(selection.page == "Books")
        #expect(changes.seen == ["Artists>Books"])
    }

    @Test("With fast clicks the last row wins and pages in between are skipped")
    func fastClicks() {
        let selection = selection("Artists")
        selection.choose("Albums")
        selection.choose("Genres")
        selection.choose("Books")
        window.draw()
        #expect(selection.highlighted == "Books")
        #expect(selection.page == "Books")
        #expect(changes.seen == ["Artists>Books"])
    }

    @Test("Clicking back to the page's row before it switched builds nothing")
    func clickBack() {
        let selection = selection("Artists")
        selection.choose("Books")
        selection.choose("Artists")
        window.draw()
        #expect(selection.highlighted == "Artists")
        #expect(selection.page == "Artists")
        #expect(changes.seen.isEmpty)
    }

    @Test("Clicking the selected row changes nothing")
    func clickSelected() {
        let selection = selection("Artists")
        selection.choose("Artists")
        window.draw()
        #expect(selection.highlighted == "Artists")
        #expect(selection.page == "Artists")
        #expect(changes.seen.isEmpty)
    }

    @Test("A page the app shows moves the highlight at once")
    func appShows() {
        let selection = selection("Artists")
        selection.show("Player")
        #expect(selection.highlighted == "Player")
        #expect(selection.page == "Player")
        #expect(changes.seen == ["Artists>Player"])
    }

    @Test("A click still waiting doesn't override a page the app shows")
    func appOverridesWaitingClick() {
        let selection = selection("Artists")
        selection.choose("Books")
        selection.show("Player")
        window.draw()
        #expect(selection.highlighted == "Player")
        #expect(selection.page == "Player")
        #expect(changes.seen == ["Artists>Player"])
    }

    @Test("The app showing the current page again takes the highlight back")
    func appShowsCurrentPage() {
        let selection = selection("Artists")
        selection.choose("Books")
        selection.show("Artists")
        window.draw()
        #expect(selection.highlighted == "Artists")
        #expect(selection.page == "Artists")
        #expect(changes.seen.isEmpty)
    }

    @Test("A click after a page the app shows wins")
    func clickAfterAppShows() {
        let selection = selection("Artists")
        selection.choose("Books")
        selection.show("Player")
        selection.choose("Albums")
        window.draw()
        #expect(selection.highlighted == "Albums")
        #expect(selection.page == "Albums")
        #expect(changes.seen == ["Artists>Player", "Player>Albums"])
    }

    @Test("Leaving the player's page is told once")
    func leavingOnce() {
        let selection = selection("Player")
        selection.choose("Albums")
        #expect(changes.seen.isEmpty)
        selection.choose("Books")
        // The app reads the page while the click still waits.
        selection.showHighlighted()
        window.draw()
        selection.show("Books")
        #expect(selection.page == "Books")
        #expect(changes.seen == ["Player>Books"])
    }

    @Test("Nothing selected works for clicks and for the app")
    func nothingSelected() {
        let selection = selection("Artists")
        selection.show(nil)
        #expect(selection.highlighted == nil)
        #expect(selection.page == nil)
        selection.choose("Books")
        window.draw()
        #expect(selection.page == "Books")
        selection.choose(nil)
        #expect(selection.highlighted == nil)
        #expect(selection.page == "Books")
        window.draw()
        #expect(selection.page == nil)
        #expect(changes.seen == ["Artists>none", "none>Books", "Books>none"])
    }
}
