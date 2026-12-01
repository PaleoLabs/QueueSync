//
//  ErrorDetailTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests for `ErrorDetail`: the sync log keeps an error's domain, code and
//  underlying POSIX error, so a failed card operation says why it failed
//  (#25), while the sync report keeps the plain description.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Error detail in the sync log")
struct ErrorDetailTests {

    /// One of QueueSync's own errors, which needs no extra detail.
    struct OwnError: LocalizedError {
        var errorDescription: String? { "Something of ours went wrong." }
    }

    @Test("A Cocoa error shows its code and the POSIX error underneath")
    func cocoaWithUnderlying() {
        let posix = NSError(domain: NSPOSIXErrorDomain, code: Int(EPERM))
        let error = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError,
                            userInfo: [NSUnderlyingErrorKey: posix])
        #expect(ErrorDetail.detail(of: error)
                == "NSCocoaErrorDomain 513 ← NSPOSIXErrorDomain 1 EPERM: Operation not permitted")
        #expect(ErrorDetail.forLog(error).hasSuffix(
            " [NSCocoaErrorDomain 513 ← NSPOSIXErrorDomain 1 EPERM: Operation not permitted]"))
        #expect(ErrorDetail.forLog(error).hasPrefix(error.localizedDescription))
    }

    @Test("QueueSync's own errors keep just their description")
    func ownError() {
        #expect(ErrorDetail.detail(of: OwnError()) == nil)
        #expect(ErrorDetail.forLog(OwnError()) == "Something of ours went wrong.")
    }

    @Test("Our own error wrapping a system error shows the system error")
    func ownErrorWrapping() {
        let posix = NSError(domain: NSPOSIXErrorDomain, code: Int(EIO))
        let error = NSError(domain: "QueueSyncCore.Test", code: 2, userInfo: [NSUnderlyingErrorKey: posix])
        #expect(ErrorDetail.detail(of: error)
                == "QueueSyncCore.Test 2 ← NSPOSIXErrorDomain 5 EIO: Input/output error")
    }

    @Test("A long chain of underlying errors stops after four")
    func depthLimit() {
        var error = NSError(domain: NSPOSIXErrorDomain, code: Int(EIO))
        for code in 1...6 {
            error = NSError(domain: NSCocoaErrorDomain, code: code, userInfo: [NSUnderlyingErrorKey: error])
        }
        let levels = ErrorDetail.detail(of: error)?.components(separatedBy: " ← ")
        #expect(levels == ["NSCocoaErrorDomain 6", "NSCocoaErrorDomain 5",
                           "NSCocoaErrorDomain 4", "NSCocoaErrorDomain 3"])
    }

    @Test("POSIX error numbers get their name, or the number when unknown")
    func posixNames() {
        #expect(ErrorDetail.posix(EACCES) == "Permission denied (EACCES)")
        #expect(ErrorDetail.posix(EILSEQ) == "Illegal byte sequence (EILSEQ)")
        #expect(ErrorDetail.errnoName(9999) == nil)
        #expect(ErrorDetail.posix(9999).hasSuffix("(errno 9999)"))
        let error = NSError(domain: NSPOSIXErrorDomain, code: 9999)
        #expect(ErrorDetail.detail(of: error)?.hasPrefix("NSPOSIXErrorDomain 9999 errno: ") == true)
    }

    @Test("FileManager's own delete failure keeps the POSIX reason")
    func realDeleteFailure() throws {
        let folder = try makeTempFolder()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
        }
        let file = folder.appending(path: "a.m4a")
        try Data([1, 2, 3]).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        let error = try #require(throws: (any Error).self) { try FileManager.default.removeItem(at: file) }
        let detail = try #require(ErrorDetail.detail(of: error))
        #expect(detail.hasPrefix("NSCocoaErrorDomain "))
        #expect(detail.contains("EACCES"), "the log shows the errno: \(detail)")
    }

    @Test("A card-only file that can't be deleted logs why; the report stays plain",
          arguments: SyncProfiles.all)
    func syncLogsReason(profile: DeviceProfile) async throws {
        let card = try TestCard(profile: profile)
        let logs = try makeTempFolder(); defer { try? FileManager.default.removeItem(at: logs) }
        let path = profile.music("Mine/locked.mp3")
        try putOnCard(card, path)
        let folder = card.root.appending(path: profile.music("Mine"))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            card.cleanUp()
        }

        var plan = SyncPlan()
        plan.managedSongsOnCard = 20
        plan.cardOnly = [CardOnlyItem(path: path, size: 100, origin: .unmanaged)]
        let executor = SyncExecutor(fileSystem: card.fileSystem, deviceName: "Test", logsDirectory: logs)
        let report = await executor.run(plan: plan, manifest: SyncManifest(),
                                        options: SyncOptions(cardOnlyActions: [path: .delete])) { _ in }

        #expect(report.cardOnlyRemoved == 0)
        let reported = try #require(report.errors.first)
        #expect(reported.hasPrefix("\(path): "))
        #expect(!reported.contains("["), "the report the user sees has no codes: \(reported)")
        let log = try String(contentsOf: try #require(report.logURL), encoding: .utf8)
        let line = try #require(log.split(separator: "\n").first { $0.contains("ERROR  \(path): ") })
        #expect(line.contains("[NSPOSIXErrorDomain 13 EACCES"), "removeFile unlinks directly (#26): \(line)")
        #expect(line.contains("EACCES"), "the log line says why: \(line)")
    }
}
