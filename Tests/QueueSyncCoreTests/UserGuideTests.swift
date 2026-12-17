//
//  UserGuideTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for the help window's reading of the user guide, including checks
//  on the real `docs/USER_GUIDE.md` and its player pages: if they gain
//  something the window can't show, a link to a heading or page that isn't
//  there, or a page the app doesn't bundle, these fail.
//

import Foundation
import Testing
@testable import QueueSyncCore

/// The plain text of each block, with the tree shown by brackets.
private func outline(_ blocks: [UserGuide.Block]) -> [String] {
    blocks.map { block in
        switch block {
        case .heading(let level, let text, _): "h\(level) \(String(text.characters))"
        case .paragraph(let text): "p \(String(text.characters))"
        case .list(let ordered, let items):
            (ordered ? "ol " : "ul ")
                + items.map { "\($0.number)\(outline($0.blocks))" }.joined(separator: " ")
        case .quote(let blocks): "quote \(outline(blocks))"
        case .table(let header, let rows):
            "table " + ([header] + rows)
                .map { $0.map { String($0.characters) }.joined(separator: "|") }
                .joined(separator: " / ")
        case .code(let code): "code \(code)"
        case .divider: "divider"
        }
    }
}

/// Every link in a section, in order.
private func links(_ blocks: [UserGuide.Block]) -> [URL] {
    blocks.flatMap { block -> [URL] in
        switch block {
        case .heading(_, let text, _), .paragraph(let text): text.runs.compactMap(\.link)
        case .list(_, let items): items.flatMap { links($0.blocks) }
        case .quote(let blocks): links(blocks)
        case .table(let header, let rows):
            ([header] + rows).joined().flatMap { $0.runs.compactMap(\.link) }
        case .code, .divider: []
        }
    }
}

@Suite("User guide parsing")
struct UserGuideParsingTests {

    @Test("Sections come from level-2 headings, without the table of contents")
    func sections() throws {
        let guide = try UserGuide(markdown: """
        # Title

        Opening words.

        ## Contents

        1. [First](#1-first)

        ---

        ## 1. First

        Text.

        ---

        ## What's new?

        More.
        """)
        #expect(guide.sections.map(\.title) == ["Introduction", "1. First", "What's new?"])
        #expect(guide.sections.map(\.id) == ["introduction", "1-first", "whats-new"])
        #expect(outline(guide.sections[1].blocks) == ["h2 1. First", "p Text."])
        #expect(guide.problems.isEmpty)
    }

    @Test("Wrapped lines join into one paragraph")
    func wrapping() throws {
        let guide = try UserGuide(markdown: "## A\n\nOne line\nand the next.")
        #expect(outline(guide.sections[0].blocks) == ["h2 A", "p One line and the next."])
    }

    @Test("Nested lists, quotes and code keep their structure")
    func nesting() throws {
        let guide = try UserGuide(markdown: """
        ## A

        1. One
        2. Two:
           - inner

        > Note
        > - point

        ```
        swift test
        ```
        """)
        #expect(outline(guide.sections[0].blocks) == [
            "h2 A",
            #"ol 1["p One"] 2["p Two:", "ul 1[\"p inner\"]"]"#,
            #"quote ["p Note", "ul 1[\"p point\"]"]"#,
            "code swift test",
        ])
        #expect(guide.problems.isEmpty)
    }

    @Test("Tables keep empty cells in their columns")
    func tables() throws {
        let guide = try UserGuide(markdown: """
        ## A

        | Name | Note |
        | --- | --- |
        | | **bold** |
        | b | |
        """)
        #expect(outline(guide.sections[0].blocks) == ["h2 A", "table Name|Note / |bold / b|"])
    }

    @Test("Links go to a heading or the web; a link to a file is a problem")
    func linkDestinations() throws {
        let guide = try UserGuide(markdown: """
            ## A

            [down](#b-part) [file](../CODE_GUIDE.md) [web](https://example.com/x#y)

            ### B part
            """)
        #expect(links(guide.sections[0].blocks).map(UserGuide.destination(of:)) == [
            .anchor("b-part"),
            .external(URL(string: "https://example.com/x#y")!),
        ])
        #expect(guide.section(containing: "b-part")?.id == "a")
        #expect(guide.problems == ["Link to a file: ../CODE_GUIDE.md"])
    }

    @Test("Repeated headings get numbered anchors, as on GitHub")
    func repeatedHeadings() throws {
        let guide = try UserGuide(markdown: "## Same\n\na\n\n## Same\n\nb")
        #expect(guide.sections.map(\.id) == ["same", "same-1"])
    }

    @Test("A link to a missing heading is reported")
    func brokenLink() throws {
        let guide = try UserGuide(markdown: "## A\n\n[x](#nowhere)")
        #expect(guide.problems == ["Link to a missing heading: #nowhere"])
    }

    @Test("Images and HTML are reported and still show as text",
          arguments: ["![Sync window](sync.png)", "Press <kbd>Sync window</kbd>",
                      "<div>Sync window</div>",
                      "<p>Sync window <img src=\"sync.png\"></p>",
                      "<div><img src=\"sync.png\" alt=\"Sync window\"></div>"])
    func unsupported(markdown: String) throws {
        let guide = try UserGuide(markdown: "## A\n\n\(markdown)")
        #expect(!guide.problems.isEmpty)
        #expect(outline(guide.sections[0].blocks).joined().contains("Sync window"))
    }

    @Test("A picture written as HTML is left out, and the list around it stays whole (#225)")
    func pictures() throws {
        let guide = try UserGuide(markdown: """
        ## A

        1. One

           <p align="center">
             <picture>
               <source media="(prefers-color-scheme: dark)" srcset="dark.png">
               <img src="light.png" alt="Sync window" width="700">
             </picture>
           </p>

        2. Two
        """)
        #expect(outline(guide.sections[0].blocks) == ["h2 A", #"ol 1["p One"] 2["p Two"]"#])
        #expect(guide.problems.isEmpty)
    }
}

@Suite("User guide pages")
struct UserGuidePagesTests {

    private let files = [
        "USER_GUIDE.md": """
            # Guide

            ## 1. Start

            See [the X1](guide/players/x1.md) and [its setup](guide/players/x1.md#set-up).

            ## 2. More

            [Back](#1-start)
            """,
        "guide/players/x1.md": """
            # Acme X1

            ## Set up

            [Start](../../USER_GUIDE.md#1-start), [down](#set-up), [Y2](y2.md)

            ## 1. Start
            """,
        "guide/players/y2.md": "# Acme Y2\n\nText.",
    ]

    private func guide(_ files: [String: String]) throws -> UserGuide {
        try #require(try UserGuide.load { files[$0] })
    }

    @Test("Linked pages become player sections, in the order they're found")
    func players() throws {
        let guide = try guide(files)
        #expect(guide.sections.map(\.title) == ["Introduction", "1. Start", "2. More"])
        #expect(guide.players.map(\.title) == ["Acme X1", "Acme Y2"])
        #expect(guide.players.map(\.id) == ["guide/players/x1.md", "guide/players/y2.md"])
        #expect(guide.problems == [])
    }

    @Test("A page's anchors carry its path, so pages can share headings")
    func anchors() throws {
        let guide = try guide(files)
        #expect(guide.section(containing: "guide/players/x1.md#1-start")?.id == "guide/players/x1.md")
        #expect(guide.section(containing: "1-start")?.id == "1-start")
        let x1 = try #require(guide.players.first)
        let start = try #require(guide.sections.first { $0.id == "1-start" })
        let pageLinks = links(x1.blocks).map(UserGuide.destination(of:))
        #expect(pageLinks == [
            .anchor("1-start"),
            .anchor("guide/players/x1.md#set-up"),
            .anchor("guide/players/y2.md"),
        ])
        #expect(links(start.blocks).map(UserGuide.destination(of:)) == [
            .anchor("guide/players/x1.md"),
            .anchor("guide/players/x1.md#set-up"),
        ])
    }

    @Test("A missing page, a missing heading on a page and a file outside the guide are problems")
    func problems() throws {
        var files = files
        files["guide/players/y2.md"] = nil
        files["guide/players/x1.md"]! += "\n[gone](#nowhere) [design](../../PLAYERS.md)"
        #expect(try guide(files).problems == [
            "Link to a file: ../../PLAYERS.md",
            "Link to a missing page: guide/players/y2.md",
            "Link to a missing heading: guide/players/x1.md#nowhere",
        ])
    }

    @Test("No main guide, no guide")
    func noMain() throws {
        #expect(try UserGuide.load { _ in nil } == nil)
    }
}

@Suite("The real user guide")
struct RealUserGuideTests {

    /// The repository folder, found from this file's own path.
    private static let repository = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    private func guide() throws -> UserGuide {
        try #require(try UserGuide.load { path in
            try? String(contentsOf: Self.repository.appending(path: "docs/" + path), encoding: .utf8)
        })
    }

    /// Every page file under `docs/guide/`, relative to `docs/`.
    private func pageFiles() throws -> [String] {
        let folder = Self.repository.appending(path: "docs/" + UserGuide.pagesFolder)
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "md" } ?? []
        return files.map { url in
            let path = url.path(percentEncoded: false)
            return String(path[path.range(of: "/docs/", options: .backwards)!.upperBound...])
        }.sorted()
    }

    @Test("Everything in it can be shown and every link works")
    func noProblems() throws {
        #expect(try guide().problems == [])
    }

    @Test("It has a page for each built-in player, and the guide links every page")
    func playerPages() throws {
        let guide = try guide()
        #expect(guide.players.map(\.title) == BuiltInPlayers.all.map(\.identity.fullName))
        #expect(guide.players.map(\.id).sorted() == (try pageFiles()))
    }

    @Test("Every built-in player names its page, which has a Card format section, as does the guide (#152)")
    func cardFormatSections() throws {
        let guide = try guide()
        for player in BuiltInPlayers.all {
            let page = try #require(player.identity.helpPage, "No helpPage: \(player.id)")
            let anchor = UserGuide.cardFormatAnchor(helpPage: page)
            #expect(guide.section(containing: anchor)?.id == "\(UserGuide.pagesFolder)players/\(page).md",
                    "No Card format section: \(anchor)")
        }
        #expect(guide.section(containing: UserGuide.cardFormatAnchor(helpPage: nil)) != nil)
    }

    @Test("The app bundles every page, and their file names don't clash")
    func bundled() throws {
        let project = try String(
            contentsOf: Self.repository.appending(path: "QueueSync.xcodeproj/project.xcproj"),
            encoding: .utf8)
        let pages = [UserGuide.mainPage] + (try pageFiles())
        for page in pages {
            #expect(project.contains("\"docs/\(page)\""), "Not in the app's resources: docs/\(page)")
        }
        let names = pages.map { $0.split(separator: "/").last! }
        #expect(Set(names).count == names.count)
    }

    @Test("It has an introduction and numbered sections")
    func sections() throws {
        let titles = try guide().sections.map(\.title)
        #expect(titles.first == "Introduction")
        #expect(titles.count > 1)
        #expect(!titles.contains("Contents"))
    }
}
