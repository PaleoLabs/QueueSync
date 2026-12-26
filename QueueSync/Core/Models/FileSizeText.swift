//
//  FileSizeText.swift
//  QueueSync
//
//  PURPOSE
//  One place for a size inside a sentence, such as "7 MB copied", so a line
//  never ends between the number and its unit (#375, #381).
//

import Foundation

/// e.g. `fileSizeText(7_000_000)` → "7 MB", with a no-break space.
/// For running text; a size on its own, as in a table, can't be split.
func fileSizeText(_ bytes: Int64) -> String {
    bytes.formatted(.byteCount(style: .file)).replacing(" ", with: "\u{00A0}")
}
