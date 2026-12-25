//
//  CardLayout.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Decides where each song goes on the card:
//
//      Music/<Album Artist>/<Album>/<disc-track> <Title>.<ext>
//      e.g.  Music/Adele/25/01 Hello.m4a
//            Music/Pink Floyd/The Wall/2-03 Hey You.mp3   (multi-disc)
//
//  HOW IT FITS
//  The sync planner asks `CardLayout` for each track's preferred path and
//  uses its helpers to handle two songs that would get the same name.
//
//  CONVENTIONS
//  "Relative paths" in this app are relative to the card root, use "/" as
//  the separator, and are NFC-normalised (see FilenameSanitizer).
//  FAT and exFAT ignore case, so two paths that differ only in case are the
//  same file: compare paths with `caseKey(_:)`.
//

import Foundation

/// A path relative to the card root, e.g. `"Music/Adele/25/01 Hello.m4a"`.
typealias CardPath = String

/// Card folder layout for one device profile.
struct CardLayout: Sendable {

    /// The device profile (folder names, mount point).
    let profile: DeviceProfile

    /// The General tab's conversion settings, which can change a song's card
    /// extension (#14). `nil`: every song keeps its own.
    var conversion: MusicConversion? = nil

    /// What happens to a song on its way to the card (copy, convert, skip).
    func output(for track: Track) -> AudioOutput {
        AudioOutput.choose(for: track, profile: profile, conversion: conversion)
    }

    /// The preferred card path for a track.
    ///
    /// - Parameter track: The library track.
    /// - Returns: e.g. `"Music/Adele/25/01 Hello.m4a"`.
    func preferredPath(for track: Track) -> CardPath {
        let bytes = profile.nameRules.maximumBytes
        // The output choice names the card extension: the source's own, or
        // the converted format's; a skipped song never gets this far.
        let ext = output(for: track).cardExtension
            ?? track.fileURL?.pathExtension ?? ""
        let fileName = FilenameSanitizer.sanitizeFileName(base: numberPrefix(for: track) + track.title,
                                                          fileExtension: ext, maximumBytes: bytes)
        return preferredFolder(for: track) + "/" + fileName
    }

    /// The folder of a track's preferred path, e.g. `"Music/Adele/25"`.
    func preferredFolder(for track: Track) -> CardPath {
        let bytes = profile.nameRules.maximumBytes
        let artistFolder = FilenameSanitizer.sanitizeComponent(track.effectiveAlbumArtist, fallback: "Unknown Artist",
                                                               maximumBytes: bytes)
        let albumFolder = FilenameSanitizer.sanitizeComponent(track.displayAlbum, fallback: "Unknown Album",
                                                              maximumBytes: bytes)
        return [profile.musicFolderName, artistFolder, albumFolder].joined(separator: "/")
    }

    /// "01 ", "2-03 ", or "" when the track number is unknown.
    ///
    /// The disc number is only added for multi-disc albums, so single-disc
    /// albums get the familiar "01 Title" names.
    private func numberPrefix(for track: Track) -> String {
        guard track.trackNumber > 0 else { return "" }
        let number = String(format: "%02d", track.trackNumber)
        let isMultiDisc = track.discCount > 1 || track.discNumber > 1
        return isMultiDisc ? "\(max(track.discNumber, 1))-\(number) " : "\(number) "
    }

    /// The Nth alternative name for a path, used when two different songs
    /// would otherwise share a name: `"01 Intro.mp3"` → `"01 Intro (2).mp3"`.
    ///
    /// - Parameters:
    ///   - path: The preferred path.
    ///   - number: 2, 3, 4…
    ///   - maximumBytes: The longest name allowed (the player's
    ///     `NameRules.maximumBytes`).
    /// - Returns: The numbered variant.
    static func variant(of path: CardPath, number: Int, maximumBytes: Int) -> CardPath {
        let (folder, base, ext) = split(path)
        let suffix = " (\(number))"
        let limitedBase = FilenameSanitizer.truncate(
            base, maximumBytes: maximumBytes - suffix.utf8.count - ext.utf8.count - 1)
        let name = limitedBase + suffix + (ext.isEmpty ? "" : ".\(ext)")
        return folder.isEmpty ? name : "\(folder)/\(name)"
    }

    /// `true` if `path` is `preferred` or one of its numbered variants,
    /// ignoring case. Used to keep an existing file's " (2)" name stable.
    static func isSameOrVariant(_ path: CardPath, of preferred: CardPath, maximumBytes: Int) -> Bool {
        respelled(path, as: preferred, maximumBytes: maximumBytes) != nil
    }

    /// `path` spelled as `preferred` is, keeping its " (2)" if it has one, or
    /// `nil` if it's neither `preferred` nor one of its numbered variants
    /// (ignoring case).
    static func respelled(_ path: CardPath, as preferred: CardPath, maximumBytes: Int) -> CardPath? {
        if caseKey(path) == caseKey(preferred) { return preferred }
        // Read the number from a trailing " (n)", rebuild that variant of
        // the preferred path, and compare. Exact, so no false matches.
        let (_, base, _) = split(path)
        guard let range = base.range(of: #" \((\d+)\)$"#, options: .regularExpression) else { return nil }
        let digits = base[range].filter(\.isNumber)
        guard let number = Int(digits), number >= 2 else { return nil }
        let numbered = variant(of: preferred, number: number, maximumBytes: maximumBytes)
        return caseKey(numbered) == caseKey(path) ? numbered : nil
    }

    /// A comparison key that treats paths the way FAT/exFAT do:
    /// case-insensitive, Unicode-normalised.
    static func caseKey(_ path: CardPath) -> String {
        path.precomposedStringWithCanonicalMapping.lowercased()
    }

    /// The path as the player sees it, e.g. `/mnt/mmc/Music/Adele/25/01 Hello.m4a`.
    func devicePath(for path: CardPath) -> String {
        "\(profile.deviceMountPoint)/\(path)"
    }

    /// Splits `"Music/A/B/01 X.mp3"` into `("Music/A/B", "01 X", "mp3")`.
    private static func split(_ path: CardPath) -> (folder: String, base: String, ext: String) {
        let slash = path.lastIndex(of: "/")
        let folder = slash.map { String(path[..<$0]) } ?? ""
        let name = slash.map { String(path[path.index(after: $0)...]) } ?? path
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return (folder, name, "") }
        return (folder, String(name[..<dot]), String(name[name.index(after: dot)...]))
    }
}
