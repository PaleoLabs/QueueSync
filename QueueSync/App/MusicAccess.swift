//
//  MusicAccess.swift
//  QueueSync › App
//
//  PURPOSE
//  Permission to read the Music library (issue #274). macOS asks once,
//  with its own privacy prompt; the answer is kept by macOS (System
//  Settings › Privacy & Security › Media & Apple Music), not by QueueSync.
//
//  WHY MUSICKIT
//  Opening the library (`ITLibrary`) brings up macOS's question by itself,
//  and can't say whether it was asked before. MusicKit's authorization is
//  the same permission, and reading its status never asks (tested on
//  macOS 27). Nothing else of MusicKit is used.
//
//  HOW IT FITS
//  Owned by `LibraryModel`, which opens the library nowhere while `status`
//  is `.notAllowed`. The Music tab and the sidebar's Music browsers show
//  `status` and call `LibraryModel.allowAccess()` (or
//  `openPrivacySettings()` once refused). Shaped like `PhotosAccess`, but
//  a running app keeps the MusicKit status it first read, even after the
//  switch in System Settings changes. Reading the library follows the
//  switch, so each read's outcome sets `status` too (`readEnded`).
//

import AppKit
import Foundation
import MusicKit
import Observation

/// Whether QueueSync may read the Music library.
@MainActor
@Observable
final class MusicAccess {

    /// Where things stand.
    enum Status: Equatable {
        /// Never asked: the Allow button is shown.
        case notAllowed
        case allowed
        /// Refused, or not allowed by a Mac's administrator. Only System
        /// Settings can change it.
        case denied
    }

    private(set) var status: Status

    /// Reads the current answer from macOS, without asking.
    init() {
        status = Self.status(for: MusicAuthorization.currentStatus)
    }

    /// A fixed answer, for previews.
    init(status: Status) {
        self.status = status
    }

    /// Shows macOS's privacy prompt (only the first time; afterwards it
    /// returns the earlier answer straight away).
    func allow() async {
        status = Self.status(for: await MusicAuthorization.request())
    }

    /// Takes what a read of the library found out: it was refused, or the
    /// library answered (even if it then couldn't be read).
    func readEnded(refused: Bool) {
        status = refused ? .denied : .allowed
    }

    /// Opens System Settings › Privacy & Security › Media & Apple Music.
    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Media") {
            NSWorkspace.shared.open(url)
        }
    }

    private static func status(for authorization: MusicAuthorization.Status) -> Status {
        switch authorization {
        case .authorized: .allowed
        case .denied, .restricted: .denied
        case .notDetermined: .notAllowed
        @unknown default: .denied
        }
    }
}
