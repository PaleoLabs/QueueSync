//
//  UserGuide.swift
//  QueueSync › Core › Help
//
//  PURPOSE
//  Turns the user guide's Markdown into sections and blocks the help window
//  can draw, and works out where each link goes. The guide is
//  `docs/USER_GUIDE.md` (the general chapters) plus one page per player in
//  `docs/guide/players/`, reached by links from it.
//
//  HOW IT FITS
//  `HelpView` loads the copies of the guide bundled with the app and draws
//  these blocks. Everything here is plain data, so it can be unit tested,
//  including against the real guide.
//
//  PAGES
//  Paths are relative to `docs/`. A link to a `.md` file under `guide/` is a
//  guide page: `load` reads it and it shows as one page under "Players".
//  Links work on GitHub too, since they're ordinary relative links. The
//  app's bundle keeps only file names, so page file names must be unique.
//  Anchors in a page are its path, `#`, and GitHub's anchor
//  ("guide/players/hiby-r1.md#connect-your-r1"), so pages can share heading
//  names; the main guide's anchors stay bare.
//
//  HOW PARSING WORKS
//  Foundation does the Markdown parsing. It returns one long
//  `AttributedString` in which every run of text says which blocks it sits
//  in (`presentationIntent`), for example "paragraph, inside list item 2,
//  inside an ordered list". We group neighbouring runs by those blocks to
//  rebuild the tree.
//
//  NOTHING IS HARD-CODED
//  Sections come from the `##` headings and link targets from the heading
//  text, so editing the guide needs no code change. Anything the window
//  can't draw (images, HTML, links to other files) is shown as plain text
//  and listed in `problems`, which a test requires to be empty for the real guide.
//  The one exception is a screenshot written as a block of HTML, as GitHub
//  needs for light and dark versions: it's left out (#225).
//

import Foundation

/// The user guide, ready to display.
struct UserGuide: Sendable {

    /// One piece of a page.
    enum Block: Sendable {
        /// A heading. `anchor` is the name links use to reach it.
        case heading(level: Int, text: AttributedString, anchor: String)
        case paragraph(AttributedString)
        case list(ordered: Bool, items: [ListItem])
        case quote([Block])
        /// A table. Every row has as many cells as `header`.
        case table(header: [AttributedString], rows: [[AttributedString]])
        case code(String)
        case divider
    }

    /// One bullet or numbered entry, which may hold further blocks.
    struct ListItem: Sendable {
        /// The number shown in an ordered list.
        let number: Int
        var blocks: [Block]
    }

    /// One page of the guide: a `##` heading and everything under it.
    struct Section: Sendable, Identifiable {
        /// The heading's anchor (or "introduction" for the opening text).
        let id: String
        /// The title shown in the sidebar.
        let title: String
        let blocks: [Block]
    }

    /// Where a link in the guide leads.
    enum Destination: Equatable, Sendable {
        /// A heading in this guide.
        case anchor(String)
        /// Anything else: opened in the browser or by macOS.
        case external(URL)
    }

    /// The opening text (if any), then one section per `##` heading of the
    /// main guide.
    let sections: [Section]

    /// One section per player page, in the order the guide first links to
    /// them. Its id is the page's path, its title the page's `#` heading.
    let players: [Section]

    /// What the window can't show properly: links to headings or pages that
    /// don't exist, links to other files, and unsupported content. Empty for
    /// a healthy guide.
    let problems: [String]

    /// The scheme marking links that stay inside the help window.
    static let anchorScheme = "queuesync-guide"

    /// The main guide's path, relative to `docs/`.
    static let mainPage = "USER_GUIDE.md"

    /// The folder (relative to `docs/`) whose `.md` files are guide pages.
    static let pagesFolder = "guide/"

    /// The heading of the guide's own table of contents, which the sidebar
    /// replaces.
    private static let contentsTitle = "Contents"

    /// The chapters, then the player pages.
    var allSections: [Section] { sections + players }

    /// The section that contains the heading named `anchor`.
    func section(containing anchor: String) -> Section? {
        allSections.first { section in
            section.id == anchor || section.blocks.contains { block in
                if case .heading(_, _, let name) = block { return name == anchor }
                return false
            }
        }
    }

    /// Reads back a link from the parsed text.
    static func destination(of url: URL) -> Destination {
        guard url.scheme == anchorScheme else { return .external(url) }
        let name = String(url.absoluteString.dropFirst(anchorScheme.count + 1))
        return .anchor(name.removingPercentEncoding ?? name)
    }

    /// The name GitHub gives a heading, so `[text](#name)` links work both
    /// there and here: lower case, punctuation removed, spaces as hyphens.
    static func anchor(for heading: String) -> String {
        String(heading.lowercased().compactMap { character -> Character? in
            if character == " " { return "-" }
            if character.isLetter || character.isNumber || character == "-" || character == "_" {
                return character
            }
            return nil
        })
    }

    /// Parses the main guide on its own: links to player pages are reported
    /// as missing.
    ///
    /// - Parameter markdown: The guide's text.
    /// - Throws: If Foundation can't parse the text at all.
    init(markdown: String) throws {
        // The main page is always readable here, so the result isn't nil.
        self = try Self.load { $0 == Self.mainPage ? markdown : nil }!
    }

    /// Reads the main guide and every guide page it links to, directly or
    /// through another page.
    ///
    /// - Parameter read: The text of the file at a path relative to `docs/`,
    ///   or `nil` if there's no such file.
    /// - Returns: `nil` if the main guide can't be read.
    /// - Throws: If Foundation can't parse a page at all.
    static func load(read: (String) -> String?) throws -> UserGuide? {
        guard let main = read(mainPage) else { return nil }
        var problems: [String] = []
        var linkedAnchors: [String] = []
        var missingPages: Set<String> = []

        var mainBuilder = Builder(page: mainPage)
        let sections = split(try mainBuilder.blocks(of: main))
        problems += mainBuilder.problems
        linkedAnchors += mainBuilder.linkedAnchors

        var players: [Section] = []
        var queue = mainBuilder.linkedPages
        var seen: Set<String> = [mainPage]
        while !queue.isEmpty {
            let page = queue.removeFirst()
            guard seen.insert(page).inserted else { continue }
            guard let markdown = read(page) else {
                missingPages.insert(page)
                problems.append("Link to a missing page: \(page)")
                continue
            }
            var builder = Builder(page: page)
            let section = playerSection(page, try builder.blocks(of: markdown))
            players.append(section)
            problems += builder.problems
            linkedAnchors += builder.linkedAnchors
            queue += builder.linkedPages
        }

        let anchors = Set((sections + players).flatMap { section in
            [section.id] + section.blocks.compactMap { block in
                if case .heading(_, _, let name) = block { return name }
                return nil
            }
        })
        let broken = linkedAnchors
            .filter { !anchors.contains($0) && !missingPages.contains(page(of: $0)) }
            .map { "Link to a missing heading: \($0.contains("#") ? $0 : "#" + $0)" }
        return UserGuide(sections: sections, players: players, problems: problems + broken)
    }

    private init(sections: [Section], players: [Section], problems: [String]) {
        self.sections = sections
        self.players = players
        self.problems = problems
    }

    /// The anchor of the heading `anchor` on `page`.
    static func anchor(_ anchor: String, on page: String) -> String {
        page == mainPage ? anchor : "\(page)#\(anchor)"
    }

    /// The heading every player page, and the main guide, gives the card
    /// format fix under (#152).
    static let cardFormatHeading = "Card format"

    /// The anchor of a player's "Card format" section.
    ///
    /// - Parameter helpPage: The player's page name (e.g. "shanling-q2"),
    ///   or `nil` for the main guide's general section.
    static func cardFormatAnchor(helpPage: String?) -> String {
        let heading = anchor(for: cardFormatHeading)
        guard let helpPage else { return heading }
        return anchor(heading, on: "\(pagesFolder)players/\(helpPage).md")
    }

    /// The main guide's chapter for people coming from Q2 Sync (#388).
    static let fromQ2SyncHeading = "Coming from Q2 Sync"

    /// The anchor of that chapter.
    static var fromQ2SyncAnchor: String { anchor(for: fromQ2SyncHeading) }

    /// The anchor of the top of `page`.
    static func top(of page: String) -> String {
        page == mainPage ? "introduction" : page
    }

    /// The page an anchor is on.
    private static func page(of anchor: String) -> String {
        anchor.contains("#") ? String(anchor.prefix { $0 != "#" })
            : anchor.hasPrefix(pagesFolder) ? anchor : mainPage
    }

    /// A player page as one section, titled by its first `#` heading.
    private static func playerSection(_ page: String, _ blocks: [Block]) -> Section {
        var blocks = blocks
        while case .divider = blocks.last { blocks.removeLast() }
        let title = blocks.lazy.compactMap { block -> String? in
            if case .heading(1, let text, _) = block { return String(text.characters) }
            return nil
        }.first ?? String(page.split(separator: "/").last ?? "")
        return Section(id: page, title: title, blocks: blocks)
    }

    /// Splits the page at each `##` heading, dropping the table of contents
    /// and the divider lines between sections.
    private static func split(_ blocks: [Block]) -> [Section] {
        var sections: [Section] = []
        var id = "introduction"
        var title = "Introduction"
        var current: [Block] = []

        func finish() {
            while case .divider = current.last { current.removeLast() }
            if !current.isEmpty && title != contentsTitle {
                sections.append(Section(id: id, title: title, blocks: current))
            }
            current = []
        }

        for block in blocks {
            if case .heading(2, let text, let anchor) = block {
                finish()
                id = anchor
                title = String(text.characters)
            }
            current.append(block)
        }
        finish()
        return sections
    }
}

/// Rebuilds the block tree from Foundation's flat list of text runs,
/// collecting anchors, links and problems on the way.
private struct Builder {

    /// A stretch of text and the blocks it sits in, outermost first.
    struct Run {
        let path: [PresentationIntent.IntentType]
        let text: AttributedString
    }

    /// The page being read, relative to `docs/`.
    let page: String
    var problems: [String] = []
    /// Every in-guide link, checked once all headings are known.
    var linkedAnchors: [String] = []
    /// The guide pages this page links to, in order.
    var linkedPages: [String] = []
    /// How often each anchor has appeared: GitHub numbers repeats.
    private var anchorUses: [String: Int] = [:]

    init(page: String) {
        self.page = page
    }

    /// Parses a whole page into blocks.
    mutating func blocks(of markdown: String) throws -> [UserGuide.Block] {
        let text = try AttributedString(
            markdown: markdown,
            options: .init(interpretedSyntax: .full)
        )
        let runs = text.runs.filter { run in
            !isPicture(run, String(text[run.range].characters))
        }.map { run in
            Run(
                // Foundation lists the innermost block first.
                path: (run.presentationIntent?.components ?? []).reversed(),
                text: inline(AttributedString(text[run.range]))
            )
        }
        return blocks(from: runs[...], depth: 0)
    }

    /// Whether a run is a block of HTML holding only a picture, such as a
    /// `<picture>` with light and dark versions in a centred `<p>`. The help
    /// window leaves these out; they show on GitHub (#225).
    private func isPicture(_ run: AttributedString.Runs.Run, _ html: String) -> Bool {
        guard run.inlinePresentationIntent?.contains(.blockHTML) == true else { return false }
        let tags = html.matches(of: /<\/?([A-Za-z][A-Za-z0-9]*)[^>]*>/).map { $0.output.1.lowercased() }
        let text = html.replacing(/<[^>]*>/, with: "")
        return tags.contains("img")
            && Set(tags).isSubset(of: ["p", "picture", "source", "img"])
            && text.allSatisfy(\.isWhitespace)
    }

    /// Prepares one run's text: rewrites its link and notes content that
    /// can't be drawn.
    mutating func inline(_ run: AttributedString) -> AttributedString {
        var run = run
        if let link = run.link, link.scheme == nil {
            if let anchor = guideAnchor(link.relativeString) {
                linkedAnchors.append(anchor)
                let encoded = anchor.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)
                run.link = URL(string: "\(UserGuide.anchorScheme):\(encoded ?? anchor)")
            } else {
                // Any other file: the app has no copy of it and the
                // repository is private, so there's nowhere to open.
                problems.append("Link to a file: \(link.relativeString)")
                run.link = nil
            }
        }
        if let image = run.imageURL {
            problems.append("Image: \(image.relativeString)")
            run.imageURL = nil
        }
        if let intent = run.inlinePresentationIntent,
           intent.contains(.inlineHTML) || intent.contains(.blockHTML) {
            problems.append("HTML: \(String(run.characters))")
            // Show the source rather than letting it disappear.
            run.inlinePresentationIntent = .code
        }
        return run
    }

    /// The blocks formed by `runs`, looking `depth` levels into each path.
    mutating func blocks(from runs: ArraySlice<Run>, depth: Int) -> [UserGuide.Block] {
        groups(of: runs, depth: depth).flatMap { component, runs -> [UserGuide.Block] in
            guard let component else {
                // Text outside any block (block HTML, for instance).
                return [.paragraph(joined(runs))]
            }
            switch component.kind {
            case .paragraph:
                return [.paragraph(joined(runs))]
            case .header(let level):
                let text = joined(runs)
                return [.heading(level: level, text: text,
                                 anchor: uniqueAnchor(String(text.characters)))]
            case .orderedList:
                return [.list(ordered: true, items: items(from: runs, depth: depth + 1))]
            case .unorderedList:
                return [.list(ordered: false, items: items(from: runs, depth: depth + 1))]
            case .blockQuote:
                return [.quote(blocks(from: runs, depth: depth + 1))]
            case .table(let columns):
                return [table(from: runs, columns: columns.count, depth: depth + 1)]
            case .codeBlock:
                var code = String(joined(runs).characters)
                if code.hasSuffix("\n") { code.removeLast() }
                return [.code(code)]
            case .thematicBreak:
                return [.divider]
            default:
                problems.append("Unsupported block: \(component.kind)")
                return [.paragraph(joined(runs))]
            }
        }
    }

    private mutating func items(from runs: ArraySlice<Run>, depth: Int) -> [UserGuide.ListItem] {
        groups(of: runs, depth: depth).map { component, runs in
            var number = 1
            if case .listItem(let ordinal) = component?.kind { number = ordinal }
            return UserGuide.ListItem(number: number, blocks: blocks(from: runs, depth: depth + 1))
        }
    }

    /// Builds a table. Foundation reports no text for an empty cell, so
    /// cells are placed by column number.
    private func table(from runs: ArraySlice<Run>, columns: Int, depth: Int) -> UserGuide.Block {
        let empty = Array(repeating: AttributedString(), count: columns)
        var header = empty
        var rows: [[AttributedString]] = []
        for (row, runs) in groups(of: runs, depth: depth) {
            var cells = empty
            for (cell, runs) in groups(of: runs, depth: depth + 1) {
                if case .tableCell(let column) = cell?.kind, cells.indices.contains(column) {
                    cells[column] = joined(runs)
                }
            }
            if case .tableHeaderRow = row?.kind {
                header = cells
            } else {
                rows.append(cells)
            }
        }
        return .table(header: header, rows: rows)
    }

    /// Splits `runs` into neighbouring groups that share the same block at
    /// `depth`.
    private func groups(of runs: ArraySlice<Run>, depth: Int)
        -> [(PresentationIntent.IntentType?, ArraySlice<Run>)] {
        func component(_ run: Run) -> PresentationIntent.IntentType? {
            run.path.indices.contains(depth) ? run.path[depth] : nil
        }
        var result: [(PresentationIntent.IntentType?, ArraySlice<Run>)] = []
        var start = runs.startIndex
        while start < runs.endIndex {
            let first = component(runs[start])
            var end = start + 1
            while end < runs.endIndex, component(runs[end])?.identity == first?.identity {
                end += 1
            }
            result.append((first, runs[start..<end]))
            start = end
        }
        return result
    }

    private func joined(_ runs: ArraySlice<Run>) -> AttributedString {
        var text = runs.reduce(into: AttributedString()) { $0 += $1.text }
        text.presentationIntent = nil
        return text
    }

    /// Where a relative link leads in the guide: a heading's anchor, or the
    /// top of a page. `nil` for a file that isn't part of the guide.
    private mutating func guideAnchor(_ link: String) -> String? {
        let base = URL(filePath: "/docs/" + page)
        guard let url = URL(string: link, relativeTo: base)?.absoluteURL.standardized
        else { return nil }
        let path = url.path(percentEncoded: false)
        guard path.hasPrefix("/docs/") else { return nil }
        let target = String(path.dropFirst("/docs/".count))
        let isPage = target.hasPrefix(UserGuide.pagesFolder) && target.hasSuffix(".md")
        guard target == UserGuide.mainPage || isPage else { return nil }
        if target != page && target != UserGuide.mainPage && !linkedPages.contains(target) {
            linkedPages.append(target)
        }
        guard let fragment = url.fragment(percentEncoded: false), !fragment.isEmpty else {
            return UserGuide.top(of: target)
        }
        return UserGuide.anchor(fragment, on: target)
    }

    private mutating func uniqueAnchor(_ heading: String) -> String {
        let name = UserGuide.anchor(for: heading)
        let uses = anchorUses[name, default: 0]
        anchorUses[name] = uses + 1
        return UserGuide.anchor(uses == 0 ? name : "\(name)-\(uses)", on: page)
    }
}
