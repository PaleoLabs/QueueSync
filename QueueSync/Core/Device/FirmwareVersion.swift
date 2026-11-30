//
//  FirmwareVersion.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  Reads and compares version numbers the way Q2 firmware and GitHub
//  write them ("1.8.5", "V1850"). Used to tell which firmware a file is,
//  to compare Q2 Pod releases, and to compare QueueSync versions.
//
//  BUILDS
//  In every build: it only reads text. The checks that use it are behind
//  FIRMWARE_INSTALL and UPDATE_CHECK.
//

import Foundation

/// A comparable firmware version such as 1.8.5.
struct FirmwareVersion: Comparable, Sendable, CustomStringConvertible {

    /// The numbers, e.g. [1, 8, 5]. Trailing zeros are removed so 1.8.5
    /// and 1.8.5.0 compare equal.
    let components: [Int]

    /// Parses what people and GitHub write:
    ///   "1.8.5", "v1.8.5", "V1.8.5", "Q2 Pod 1.8.5" → 1.8.5
    ///   "V1850", "1850" (the internal style) → 1.8.5.0 → 1.8.5
    /// Returns `nil` for text with no version in it.
    init?(_ text: String) {
        // Prefer a dotted number ("1.8.5"); otherwise take the longest run
        // of digits, so the "2" in "Q2" isn't mistaken for the version.
        let token: String
        if let dotted = text.range(of: #"\d+(\.\d+)+"#, options: .regularExpression) {
            token = String(text[dotted])
        } else if let longest = text.split(whereSeparator: { !$0.isNumber }).max(by: { $0.count < $1.count }) {
            token = String(longest)
        } else {
            return nil
        }
        var numbers: [Int]
        if token.contains(".") {
            numbers = token.split(separator: ".").compactMap { Int($0) }
        } else if (3...4).contains(token.count) {
            // "1850" → 1, 8, 5, 0 (one digit per part, as in "V1850").
            numbers = token.compactMap { $0.wholeNumberValue }
        } else {
            numbers = [Int(token) ?? 0]
        }
        while numbers.count > 1, numbers.last == 0 { numbers.removeLast() }
        guard !numbers.isEmpty else { return nil }
        components = numbers
    }

    static func < (a: FirmwareVersion, b: FirmwareVersion) -> Bool {
        for index in 0..<max(a.components.count, b.components.count) {
            let x = index < a.components.count ? a.components[index] : 0
            let y = index < b.components.count ? b.components[index] : 0
            if x != y { return x < y }
        }
        return false
    }

    var description: String { components.map(String.init).joined(separator: ".") }
}
