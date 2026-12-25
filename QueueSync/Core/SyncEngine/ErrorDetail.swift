//
//  ErrorDetail.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Turns a failed card operation's error into text for the sync log that
//  says *why* it failed. An error's `localizedDescription` often says only
//  "“X” couldn't be removed."; the reason is in its domain and code and in
//  the error underneath it (`NSUnderlyingError`), usually a POSIX error
//  such as EPERM or EIO. This keeps all of that.
//
//  The sync report the user sees keeps the plain `localizedDescription`.
//  Only the log gets the detail.
//

import Foundation

/// Log text for errors from card operations.
enum ErrorDetail {

    /// Error domains from the system, whose codes mean something on their
    /// own. QueueSync's own Swift errors already say what went wrong in
    /// their description, so they get no extra detail.
    private static let systemDomains: Set<String> = [
        NSCocoaErrorDomain, NSPOSIXErrorDomain, NSOSStatusErrorDomain,
        NSMachErrorDomain, NSURLErrorDomain,
    ]

    /// How many underlying errors to follow, so a loop can't hang the log.
    private static let maxDepth = 4

    /// An error's description followed by its detail, for one log line,
    /// e.g. `“A.m4a” couldn’t be removed. [NSCocoaErrorDomain 513 ←
    /// NSPOSIXErrorDomain 1 EPERM: Operation not permitted]`.
    static func forLog(_ error: Error) -> String {
        guard let detail = detail(of: error) else { return error.localizedDescription }
        return "\(error.localizedDescription) [\(detail)]"
    }

    /// The error's domain and code, then each underlying error's, joined
    /// by "←". POSIX errors add their name and text. `nil` for QueueSync's
    /// own errors with nothing underneath.
    static func detail(of error: Error) -> String? {
        var levels: [String] = []
        var current: NSError? = error as NSError
        while let nsError = current, levels.count < maxDepth {
            levels.append(describeLevel(nsError))
            current = nsError.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        let top = error as NSError
        let hasUnderlying = top.userInfo[NSUnderlyingErrorKey] is NSError
        guard systemDomains.contains(top.domain) || hasUnderlying else { return nil }
        return levels.joined(separator: " ← ")
    }

    /// A POSIX error number as text with its name, e.g.
    /// `Operation not permitted (EPERM)`. Pass `errno` straight after the
    /// call that failed.
    static func posix(_ code: Int32) -> String {
        let text = String(cString: strerror(code))
        return "\(text) (\(errnoName(code) ?? "errno \(code)"))"
    }

    /// The symbolic name of a POSIX error number, e.g. `EPERM` for 1, or
    /// `nil` for one not in the list (the ones a card can give).
    static func errnoName(_ code: Int32) -> String? {
        errnoNames[code]
    }

    /// `true` if the error, or one underneath it, says a file is bigger than
    /// its drive's format can hold.
    static func isFileTooBig(_ error: Error) -> Bool {
        var current: NSError? = error as NSError
        for _ in 0..<maxDepth {
            guard let level = current else { return false }
            if level.domain == NSPOSIXErrorDomain, level.code == Int(EFBIG) { return true }
            current = level.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return false
    }

    // MARK: - Private

    private static func describeLevel(_ error: NSError) -> String {
        var text = "\(error.domain) \(error.code)"
        if error.domain == NSPOSIXErrorDomain, let code = Int32(exactly: error.code) {
            text += " \(errnoName(code) ?? "errno"): \(String(cString: strerror(code)))"
        }
        return text
    }

    private static let errnoNames: [Int32: String] = [
        EPERM: "EPERM", ENOENT: "ENOENT", EINTR: "EINTR", EIO: "EIO",
        ENXIO: "ENXIO", EBADF: "EBADF", EAGAIN: "EAGAIN", ENOMEM: "ENOMEM",
        EACCES: "EACCES", EBUSY: "EBUSY", EEXIST: "EEXIST", EXDEV: "EXDEV",
        ENODEV: "ENODEV", ENOTDIR: "ENOTDIR", EISDIR: "EISDIR",
        EINVAL: "EINVAL", ENFILE: "ENFILE", EMFILE: "EMFILE",
        ETXTBSY: "ETXTBSY", EFBIG: "EFBIG", ENOSPC: "ENOSPC",
        EROFS: "EROFS", EMLINK: "EMLINK", ETIMEDOUT: "ETIMEDOUT",
        ENAMETOOLONG: "ENAMETOOLONG", ENOTEMPTY: "ENOTEMPTY",
        EDQUOT: "EDQUOT", ESTALE: "ESTALE", EAUTH: "EAUTH",
        EFTYPE: "EFTYPE", ENOTSUP: "ENOTSUP", ENOATTR: "ENOATTR",
        EILSEQ: "EILSEQ",
    ]
}
