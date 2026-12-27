//
//  CardVerifyModel.swift
//  QueueSync › App
//
//  PURPOSE
//  Runs "Verify Card" for the UI: checks every file QueueSync put on the card
//  (`CardVerifier`, in the background), then, if you choose, makes the damaged
//  or missing ones again (`CardRepair`) through the normal `SyncExecutor`
//  (same safety checks, manifest and log as a sync), and checks those again.
//
//  WHICH LIBRARIES IT READS
//  None, unless a file has no stamp to be checked against, or something is
//  to be made again: then those kinds' only, whether or not they're on for
//  the player. Never one QueueSync wasn't allowed to read yet: that would
//  bring up macOS's question, which only the Allow Access buttons may (#313).
//
//  HOW IT FITS
//  Owned by `AutoSyncController`; drives `VerifyCardSheet`. Syncing and
//  firmware installs wait while it runs, and it won't start during either.
//

import Foundation
import Observation

/// UI state for verifying the card.
@MainActor
@Observable
final class CardVerifyModel {

    enum Phase: Equatable {
        /// Explaining what it does, ready to start.
        case ready
        /// Reading and comparing.
        case checking
        /// Done (or stopped); results in `result`.
        case checked
        /// Making the failed files again, then checking them.
        case repairing
        /// Done; results in `repairReport` and `fixedCount`.
        case repaired
        /// Couldn't start or failed.
        case failed(String)
    }

    var isPresentingSheet = false
    private(set) var phase: Phase = .ready
    private(set) var progress = VerifyProgress()
    private(set) var result: VerifyResult?
    /// What can be made again, once a check found problems.
    private(set) var repair: CardRepair?
    private(set) var repairReport: SyncReport?
    /// What reading the files again after fixing them found.
    private(set) var recheck = VerifyResult()
    /// The Help page about the failure showing, if it has one.
    private(set) var failureHelpAnchor: String?
    /// Files made again and found right.
    var fixedCount: Int { recheck.verified }
    private(set) var secondsRemaining: TimeInterval?

    /// `true` while checking or fixing.
    var isBusy: Bool { phase == .checking || phase == .repairing }

    private let library: LibraryModel
    private let audiobooks: AudiobookLibraryModel
    private let podcasts: PodcastLibraryModel
    private let photos: PhotoLibraryModel
    private let devices: DeviceMonitor
    private var task: Task<Void, Never>?
    @ObservationIgnored private var estimator = TimeRemainingEstimator()

    init(library: LibraryModel, audiobooks: AudiobookLibraryModel, podcasts: PodcastLibraryModel,
         photos: PhotoLibraryModel, devices: DeviceMonitor) {
        self.library = library
        self.audiobooks = audiobooks
        self.podcasts = podcasts
        self.photos = photos
        self.devices = devices
    }

    /// Opens the sheet.
    func present() {
        if !isBusy { phase = .ready; result = nil; repair = nil; repairReport = nil }
        isPresentingSheet = true
    }

    /// Closes the sheet (not while working).
    func close() {
        guard !isBusy else { return }
        isPresentingSheet = false
    }

    /// Stops the check or the fixing (after the current chunk).
    func cancel() { task?.cancel() }

    /// The card and its record, or `nil` with `phase` saying why not.
    private func openCard() -> (connected: ConnectedDevice, fileSystem: CardFileSystem, manifest: SyncManifest)? {
        failureHelpAnchor = nil
        guard let connected = devices.connected, let root = connected.accessURL else {
            phase = .failed("QueueSync doesn't have access to the \(PlayerWording.drive(devices.connected?.profile)).")
            return nil
        }
        do {
            let pathGuard = try PathGuard(cardRoot: root, expectedVolumeUUID: connected.device.volumeUUID,
                                          profile: connected.profile,
                                          extraProtectedFolders: [library.snapshot?.mediaFolderURL].compactMap { $0 })
            let fileSystem = CardFileSystem(pathGuard: pathGuard)
            return (connected, fileSystem, try SyncManifest.load(from: fileSystem))
        } catch {
            failureHelpAnchor = (error as? ManifestError)?.helpAnchor
            phase = .failed(error.localizedDescription)
            return nil
        }
    }

    /// Clears the progress for a new step.
    private func startStep(_ step: Phase) {
        phase = step
        progress = VerifyProgress()
        secondsRemaining = nil
        estimator = TimeRemainingEstimator()
    }

    /// Starts checking.
    func startCheck() {
        guard !isBusy, let card = openCard() else { return }
        let (connected, fileSystem, manifest) = (card.connected, card.fileSystem, card.manifest)
        startStep(.checking)
        repair = nil
        let report = progressReporter(during: .checking)
        task = Task {
            var sources = VerifySources()
            await read(CardVerifier.kindsToCompare(in: manifest), into: &sources)
            let found = await Self.check(manifest: manifest, sources: sources, only: nil, fileSystem: fileSystem,
                                         report: report)
            defer { task = nil }
            guard !found.wasDisconnected else {
                phase = .failed("The \(PlayerWording.drive(connected.profile)) was disconnected. Nothing on it changed.")
                return
            }
            if !found.problems.isEmpty {
                await read(CardRepair.kindsNeeded(for: found.problems, profile: connected.profile), into: &sources)
                // Read now: the check can take a long time. Fixing deletes
                // an interrupted sync's temp files first.
                let free = VolumeInfo.read(at: fileSystem.pathGuard.cardRoot)?.availableCapacity
                // Opens the library only for a cover to make again (#386).
                repair = await Self.planRepair(of: found.problems, manifest: manifest, sources: sources,
                                               profile: connected.profile, fileSizeLimit: connected.fileSizeLimit,
                                               freeBytes: free.map { $0 + fileSystem.leftoverTempBytes() },
                                               fileSystem: fileSystem,
                                               artwork: library.artworkReader(for: Set(manifest.entries.keys)))
            }
            result = found
            phase = .checked
        }
    }

    /// Makes the failed files again, those that can be.
    func fix() {
        guard !isBusy, let repair, !repair.fixable.isEmpty, let card = openCard() else { return }
        let (connected, fileSystem, manifest) = (card.connected, card.fileSystem, card.manifest)
        let plan = repair.plan
        var executor = SyncExecutor(fileSystem: fileSystem, deviceName: connected.device.name)
        if !plan.artworkTrackIDs.isEmpty { executor.artwork = library.artworkReader(for: plan.artworkTrackIDs) }
        if !plan.photos.copies.isEmpty { executor.photoRenderer = photos.source }
        startStep(.repairing)
        recheck = VerifyResult()
        progress.totalFiles = repair.fixable.count
        let reportProgress: @Sendable (SyncProgress) -> Void = { [weak self] update in
            Task { @MainActor in
                guard let self, self.phase == .repairing else { return }
                self.progress = VerifyProgress(bytesDone: update.bytesCopied, totalBytes: update.totalBytes,
                                               filesDone: update.completedOperations,
                                               totalFiles: update.totalOperations, current: update.currentItem)
                self.secondsRemaining = self.estimator.update(bytesCopied: update.bytesCopied,
                                                              totalBytes: update.totalBytes,
                                                              at: ProcessInfo.processInfo.systemUptime)
            }
        }
        task = Task {
            let report = await executor.run(plan: plan, manifest: manifest, options: SyncOptions(),
                                            onProgress: reportProgress)
            // Whether it really worked is for the card to say.
            if let saved = try? SyncManifest.load(from: fileSystem) {
                recheck = await Self.check(manifest: saved, sources: VerifySources(), only: repair.fixable,
                                           fileSystem: fileSystem, report: { _ in })
            }
            repairReport = report
            devices.reloadCardInfo()
            phase = .repaired
            task = nil
        }
    }

    /// Reads the libraries of these kinds into `sources`: the list from an
    /// earlier read if there is one. `unread` says why one is missing.
    private func read(_ kinds: Set<ContentKind>, into sources: inout VerifySources) async {
        for kind in ContentKind.allCases where kinds.contains(kind) {
            let isAllowed = switch kind {
            case .music: library.access.status != .notAllowed
            case .audiobooks: audiobooks.source != nil
            case .podcasts: podcasts.source != nil
            case .photos: photos.source != nil
            }
            guard isAllowed else {
                sources.unread[kind] = kind.noAccessReason
                continue
            }
            progress.current = kind.readingTitle
            sources.unread[kind] = nil
            var isRead = false
            switch kind {
            case .music:
                if library.snapshot == nil { await library.load() }
                if let snapshot = library.snapshot {
                    sources.tracks = snapshot.tracksByID
                    sources.playlists = Dictionary(snapshot.playlists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                    isRead = true
                }
            case .audiobooks:
                if case .loaded = audiobooks.state {} else { await audiobooks.load() }
                if case .loaded(let books) = audiobooks.state, !audiobooks.isListMissing { sources.books = books; isRead = true }
            case .podcasts:
                if case .loaded = podcasts.state {} else { await podcasts.load() }
                if case .loaded(let shows) = podcasts.state { sources.shows = shows; isRead = true }
            case .photos:
                if case .loaded = photos.state {} else { await photos.load() }
                if case .loaded(let contents) = photos.state { sources.photos = contents.assetsByID; isRead = true }
            }
            if !isRead { sources.unread[kind] = kind.unreadReason }
        }
        progress.current = ""
    }

    /// A thread-safe progress callback for a check during `step`.
    private func progressReporter(during step: Phase) -> @Sendable (VerifyProgress) -> Void {
        { [weak self] update in
            Task { @MainActor in
                guard let self, self.phase == step else { return }
                self.progress = update
                self.secondsRemaining = self.estimator.update(bytesCopied: update.bytesDone,
                                                              totalBytes: update.totalBytes,
                                                              at: ProcessInfo.processInfo.systemUptime)
            }
        }
    }

    /// Plans the repair on a background thread: opening Music's library for
    /// a cover can take a second or two.
    @concurrent
    private nonisolated static func planRepair(of problems: [VerifyProblem], manifest: SyncManifest,
                                               sources: VerifySources, profile: DeviceProfile,
                                               fileSizeLimit: FileSizeLimit?, freeBytes: Int64?,
                                               fileSystem: CardFileSystem,
                                               artwork: (any AlbumArtworkProviding)?) async -> CardRepair {
        CardRepair(problems: problems, manifest: manifest, sources: sources, profile: profile,
                   fileSizeLimit: fileSizeLimit, freeBytes: freeBytes, sizeOnCard: fileSystem.fileSize(at:),
                   artwork: artwork)
    }

    /// The check itself, on a background thread.
    @concurrent
    private nonisolated static func check(manifest: SyncManifest, sources: VerifySources, only: Set<CardFileRef>?,
                                          fileSystem: CardFileSystem,
                                          report: @escaping @Sendable (VerifyProgress) -> Void) async -> VerifyResult {
        let clock = ContinuousClock()
        var last = clock.now - .seconds(1)
        return CardVerifier.verify(manifest: manifest, sources: sources, only: only, fileSystem: fileSystem) { progress in
            // At most ~10 updates a second.
            if clock.now - last > .milliseconds(100) || progress.filesDone == progress.totalFiles {
                last = clock.now
                report(progress)
            }
        }
    }
}
