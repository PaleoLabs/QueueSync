//
//  SanitizerAndLayoutTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for FAT/exFAT-safe names and the card folder layout.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Filename sanitizer")
struct FilenameSanitizerTests {

    @Test("Forbidden characters become underscores")
    func forbidden() {
        #expect(FilenameSanitizer.sanitizeComponent("AC/DC", fallback: "X", maximumBytes: TestQ2.nameBytes) == "AC_DC")
        #expect(FilenameSanitizer.sanitizeComponent(#"a\b:c*d?e"f<g>h|i"#, fallback: "X", maximumBytes: TestQ2.nameBytes) == "a_b_c_d_e_f_g_h_i")
        #expect(FilenameSanitizer.sanitizeComponent("tab\there\nnew", fallback: "X", maximumBytes: TestQ2.nameBytes) == "tab_here_new")
    }

    @Test("Trailing dots and spaces are removed; leading dot is replaced")
    func ends() {
        #expect(FilenameSanitizer.sanitizeComponent("  Album. . ", fallback: "X", maximumBytes: TestQ2.nameBytes) == "Album")
        #expect(FilenameSanitizer.sanitizeComponent("...And Justice", fallback: "X", maximumBytes: TestQ2.nameBytes) == "_..And Justice")
        #expect(FilenameSanitizer.sanitizeComponent(".hidden", fallback: "X", maximumBytes: TestQ2.nameBytes) == "_hidden")
    }

    @Test("DOS device names get an underscore")
    func deviceNames() {
        #expect(FilenameSanitizer.sanitizeComponent("CON", fallback: "X", maximumBytes: TestQ2.nameBytes) == "CON_")
        #expect(FilenameSanitizer.sanitizeComponent("nul.txt", fallback: "X", maximumBytes: TestQ2.nameBytes) == "nul.txt_")
        #expect(FilenameSanitizer.sanitizeComponent("Console", fallback: "X", maximumBytes: TestQ2.nameBytes) == "Console")
    }

    @Test("Empty or all-junk names use the fallback")
    func fallback() {
        #expect(FilenameSanitizer.sanitizeComponent("", fallback: "Unknown Artist", maximumBytes: TestQ2.nameBytes) == "Unknown Artist")
        #expect(FilenameSanitizer.sanitizeComponent(" . . ", fallback: "Unknown Album", maximumBytes: TestQ2.nameBytes) == "Unknown Album")
    }

    @Test("Unicode is normalised to NFC")
    func nfc() {
        let decomposed = "Beyonce\u{0301}" // e + combining acute
        let result = FilenameSanitizer.sanitizeComponent(decomposed, fallback: "X", maximumBytes: TestQ2.nameBytes)
        #expect(result == "Beyonc\u{00E9}")
        #expect(Array(result.utf8) == Array("Beyoncé".precomposedStringWithCanonicalMapping.utf8))
    }

    @Test("Long names are cut by UTF-8 bytes without splitting characters")
    func truncation() {
        let long = String(repeating: "é", count: 80) // 160 bytes
        let result = FilenameSanitizer.sanitizeComponent(long, fallback: "X", maximumBytes: TestQ2.nameBytes)
        #expect(result.utf8.count <= TestQ2.nameBytes)
        #expect(result == String(repeating: "é", count: 50))
        let emoji = String(repeating: "🎸", count: 30) // 4 bytes each
        #expect(FilenameSanitizer.truncate(emoji, maximumBytes: 10) == "🎸🎸")
    }

    @Test("File names keep a lowercase extension within the limit")
    func fileNames() {
        let name = FilenameSanitizer.sanitizeFileName(base: String(repeating: "x", count: 200), fileExtension: "MP3", maximumBytes: TestQ2.nameBytes)
        #expect(name.hasSuffix(".mp3"))
        #expect(name.utf8.count == TestQ2.nameBytes)
        #expect(FilenameSanitizer.sanitizeFileName(base: "01 What?", fileExtension: "m4a", maximumBytes: TestQ2.nameBytes) == "01 What_.m4a")
    }

    @Test("A title's trailing audio extension is dropped from the file name")
    func audioExtensionInTitle() {
        func name(_ base: String, _ ext: String = "mp3") -> String {
            FilenameSanitizer.sanitizeFileName(base: base, fileExtension: ext, maximumBytes: TestQ2.nameBytes)
        }
        #expect(name("01 Custard Pie.mp3") == "01 Custard Pie.mp3")
        #expect(name("01 Custard Pie.MP3 ") == "01 Custard Pie.mp3")
        #expect(name("01 Song.flac", "m4a") == "01 Song.m4a")
        #expect(name("01 Song.aiff") == "01 Song.mp3")
        #expect(name("01 Song.mp3.mp3") == "01 Song.mp3.mp3")   // only one is dropped
        #expect(name("01 Song.txt") == "01 Song.txt.mp3")       // not an audio extension
        #expect(name("01 Mp3") == "01 Mp3.mp3")                 // no dot, kept
        #expect(name(".mp3") == "Track.mp3")                    // nothing left: fallback
    }
}

@Suite("Card layout")
struct CardLayoutTests {

    /// A track with a real-looking file URL (never opened in these tests).
    func track(title: String = "Hello", artist: String = "Adele", album: String = "25",
               number: Int = 1, disc: Int = 1, discs: Int = 1, ext: String = "m4a") -> Track {
        Track(id: "T", title: title, artist: artist, albumArtist: artist, album: album, genre: nil,
              trackNumber: number, discNumber: disc, discCount: discs, isCompilation: false,
              durationSeconds: 1, fileSize: 1, fileURL: URL(filePath: "/tmp/x.\(ext)"),
              fileKind: nil, modifiedDate: nil, availability: .available)
    }

    @Test("Single-disc albums use “01 Title.ext”", arguments: SyncProfiles.all)
    func singleDisc(profile: DeviceProfile) {
        #expect(CardLayout(profile: profile).preferredPath(for: track()) == profile.music("Adele/25/01 Hello.m4a"))
    }

    @Test("Multi-disc albums add the disc number", arguments: SyncProfiles.all)
    func multiDisc(profile: DeviceProfile) {
        #expect(CardLayout(profile: profile).preferredPath(for: track(number: 3, disc: 2, discs: 2, ext: "MP3"))
                == profile.music("Adele/25/2-03 Hello.mp3"))
    }

    @Test("A title ending in an audio extension isn't named twice", arguments: SyncProfiles.all)
    func extensionInTitle(profile: DeviceProfile) {
        #expect(CardLayout(profile: profile).preferredPath(for: track(title: "Custard Pie.mp3", ext: "mp3"))
                == profile.music("Adele/25/01 Custard Pie.mp3"))
    }

    @Test("Unknown track numbers have no prefix; unsafe tags are cleaned", arguments: SyncProfiles.all)
    func noNumber(profile: DeviceProfile) {
        #expect(CardLayout(profile: profile).preferredPath(for: track(title: "Why?", artist: "AC/DC", album: "Live.", number: 0))
                == profile.music("AC_DC/Live/Why_.m4a"))
    }

    @Test("Long tags are cut to the player's name limit", arguments: SyncProfiles.all)
    func longTags(profile: DeviceProfile) {
        let long = String(repeating: "é", count: 150) // 300 bytes
        let path = CardLayout(profile: profile).preferredPath(for: track(title: long, artist: long, album: long))
        let parts = path.split(separator: "/").map(String.init)
        #expect(parts.first == profile.musicFolderName && parts.count == 4)
        for part in parts.dropFirst() {
            #expect(part.utf8.count <= profile.nameRules.maximumBytes)
            #expect(part.utf8.count > profile.nameRules.maximumBytes - 8, "Uses the room the player allows")
        }
    }

    @Test("Variants number the file name and are recognised again")
    func variants() {
        let path = "Music/A/B/01 Intro.mp3"
        let second = CardLayout.variant(of: path, number: 2, maximumBytes: TestQ2.nameBytes)
        #expect(second == "Music/A/B/01 Intro (2).mp3")
        #expect(CardLayout.isSameOrVariant(second, of: path, maximumBytes: TestQ2.nameBytes))
        #expect(CardLayout.isSameOrVariant("music/a/b/01 INTRO.mp3", of: path, maximumBytes: TestQ2.nameBytes))
        #expect(!CardLayout.isSameOrVariant("Music/A/B/01 Outro (2).mp3", of: path, maximumBytes: TestQ2.nameBytes))
        #expect(!CardLayout.isSameOrVariant("Music/A/C/01 Intro (2).mp3", of: path, maximumBytes: TestQ2.nameBytes))
    }

    @Test("Device paths use the player's mount point", arguments: SyncProfiles.all)
    func devicePath(profile: DeviceProfile) {
        #expect(CardLayout(profile: profile).devicePath(for: profile.music("A/B/01 X.mp3")) == "\(profile.deviceMountPoint)/" + profile.music("A/B/01 X.mp3"))
    }
}
