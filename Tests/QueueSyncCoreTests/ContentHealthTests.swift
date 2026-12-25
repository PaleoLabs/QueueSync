//
//  ContentHealthTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Unit tests for the Apple Books and Podcasts app "OK to sync" checks,
//  and the sidebar's "Read in 4s" wording.
//
//  SAFETY
//  Temporary folders only. Never touches Apple Books or the Podcasts app.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("A library that can't be read, in the sidebar's boxes")
struct LibraryReadProblemTests {

    @Test("One short line for every kind, and the full message kept for the hover tip (#296)")
    func wording() {
        let off = LibraryReadProblem.accessOff(message: "Full message.")
        let unreadable = LibraryReadProblem.unreadable(message: "Full message.")
        #expect(off.lineText == "access is off")
        #expect(unreadable.lineText == "couldn't be read")
        #expect(off.boxText(for: .music) == "Access to Music is off")
        #expect(off.boxText(for: .photos) == "Access to Photos is off")
        #expect(ContentKind.allCases.map(unreadable.boxText) == [
            "Music couldn't be read", "Audiobooks couldn't be read",
            "Podcasts couldn't be read", "Photos couldn't be read",
        ])
        #expect(off.message == "Full message." && unreadable.message == "Full message.")
    }
}

@Suite("Books and Podcasts health")
struct ContentHealthTests {

    @Test("Apple Books' folder must be reachable; which books' files are missing doesn't matter (#322)")
    func booksFolderMissing() throws {
        let gone = URL(filePath: "/Volumes/QueueSyncTestDriveThatDoesNotExist/Books")
        #expect(!AppleBooksSource(folder: gone).health().isHealthy)

        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(AppleBooksSource(folder: folder).health().isHealthy)
    }

    @Test("Podcasts needs its database and downloads folder; no episodes is fine")
    func podcasts() throws {
        let folder = try makeTempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let fm = FileManager.default
        #expect(!PodcastHealthCheck.evaluate(folder: folder).isHealthy)

        let database = folder.appending(path: ApplePodcastsSource.databasePath)
        try fm.createDirectory(at: database.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: database)
        #expect(!PodcastHealthCheck.evaluate(folder: folder).isHealthy) // No downloads folder yet.

        try fm.createDirectory(at: folder.appending(path: ApplePodcastsSource.downloadsPath),
                               withIntermediateDirectories: true)
        // An empty downloads folder: played downloads are deleted by default.
        #expect(PodcastHealthCheck.evaluate(folder: folder).isHealthy)
    }

    @Test("Photos needs access; an empty library is fine")
    func photos() {
        #expect(PhotoHealthCheck.evaluate(isAllowed: true).isHealthy)
        #expect(!PhotoHealthCheck.evaluate(isAllowed: false).isHealthy)
    }

    @Test("Read time: whole seconds, one decimal under a second")
    func readTime() {
        let us = Locale(identifier: "en_US")
        #expect(ReadTimeWording.text(.milliseconds(3_968), locale: us) == "Read in 4s")
        #expect(ReadTimeWording.text(.milliseconds(1_200), locale: us) == "Read in 1s")
        #expect(ReadTimeWording.text(.milliseconds(420), locale: us) == "Read in 0.4s")
        #expect(ReadTimeWording.text(.milliseconds(970), locale: us) == "Read in 1s")
        #expect(ReadTimeWording.text(.milliseconds(3), locale: us) == "Read in 0.1s")
        #expect(ReadTimeWording.text(.milliseconds(420), locale: Locale(identifier: "fr_FR")) == "Read in 0,4s")
    }
}
