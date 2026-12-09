//
//  main.swift
//  QueueSync › Tools › MakePlayers
//
//  PURPOSE
//  `swift run make-players` writes QueueSync/Core/Players/BuiltInPlayers.json
//  from PlayerDefinitions/ (#168; the rules are in PlayerSources.swift) and
//  lists the players whose entries changed, so an edit to a family base
//  that reaches more players than meant shows at once.
//
//  USAGE (from the repository root)
//      swift run make-players            write the file
//      swift run make-players --check    only say whether it's up to date
//                                        (exits 1 if not)
//

import Foundation
import PlayerSources

let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()   // MakePlayers
    .deletingLastPathComponent()   // Tools
    .deletingLastPathComponent()
let sources = root.appending(path: "PlayerDefinitions")
let output = root.appending(path: "QueueSync/Core/Players/BuiltInPlayers.json")

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.isEmpty || arguments == ["--check"] else {
    print("Usage: swift run make-players [--check]")
    exit(2)
}
let checkOnly = arguments == ["--check"]

do {
    let catalog = try PlayerSources.catalog(from: sources)
    let data = try catalog.encoded()
    let old = FileManager.default.contents(atPath: output.path)
    if old == data {
        print("✓ BuiltInPlayers.json is up to date.")
        exit(0)
    }
    let oldCatalog = old.flatMap { try? JSON(data: $0) } ?? .object([:])
    let changed = PlayerSources.changedPlayers(old: oldCatalog, new: catalog)
    let list = changed.isEmpty ? "none (layout or catalog fields only)" : changed.joined(separator: ", ")
    if checkOnly {
        print("✗ BuiltInPlayers.json is out of date. Players that would change (\(changed.count)): \(list)")
        exit(1)
    }
    try data.write(to: output, options: .atomic)
    print("✓ Wrote BuiltInPlayers.json. Players changed (\(changed.count)): \(list)")
} catch {
    print("✗ \(error)")
    exit(1)
}
