//
//  SyncCoordinator.swift
//  QueueSync › App
//
//  PURPOSE
//  Runs one sync from start to finish for the UI, as a simple state
//  machine:
//
//      idle ──Sync──▶ planning ──▶ preview ──Apply──▶ running ──▶ finished
//                        │            │                  │
//                        └──▶ failed  └──Cancel──▶ idle  └──Cancel──▶ finished (cancelled)
//
//  The user's scripts (#174) run around all of it, once per sync: Before
//  scripts ahead of planning, After scripts once every drive is done.
//
//  A PLAYER WITH SEVERAL DRIVES (docs/PLAYERS.md §7.1)
//  One sync goes through every connected drive of the player in turn,
//  each drive through the whole machine above (its own preview, unless
//  auto-sync applies it), in one sheet, writing one log with a section per
//  drive. The result shows every drive. A drive that stops (cancelled,
//  failed, errors) ends the sync there. A player with one drive is a
//  queue of one, as before.
//
//  HOW IT FITS
//  The Sync button calls `prepare`; the sync sheet shows the current
//  `phase`. All real work is done by the Core engine (SelectionResolver,
//  SyncPlanner, SyncSafety, SyncExecutor); this class only wires it to the
//  UI and to `DeviceMonitor` (for ejecting and saving device state).
//
//  SAFETY
//  • The library is re-read for every sync, and the "Mac looks empty"
//    check runs first; an unsafe library stops the sync before planning.
//  • The first sync for a device is never applied automatically.
//  • Nothing is written until the user clicks Sync in the preview.
//

import Foundation
import Observation

/// Everything needed to show a preview and later apply it.
struct SyncPreview {
    let plan: SyncPlan
    let manifest: SyncManifest
    let fileSystem: CardFileSystem
    let health: LibraryHealth
    let isFirstSync: Bool
    let availableBytes: Int64
    /// Temp files from an interrupted sync, which the sync deletes first.
    let leftoverBytes: Int64
    let deviceName: String
    let profile: DeviceProfile
    /// Reads album artwork for the planned covers (read-only), if any.
    var artwork: (any AlbumArtworkProviding)? = nil
    /// Reads the planned photos from the Photos library (read-only), if any.
    var photoRenderer: (any PhotoRendering)? = nil
    /// What is also chosen for the player's other drives, one entry per
    /// drive with an overlap (docs/PLAYERS.md §7.1). A warning only.
    var duplicates: [SiblingDuplicates] = []

    /// Safety assessment for the user's current choices.
    func assessment(for options: SyncOptions) -> SafetyAssessment {
        SyncSafety.assess(plan: plan, health: health, isFirstSync: isFirstSync,
                          availableBytes: availableBytes, reservedFreeBytes: profile.reservedFreeBytes,
                          includeRemovals: options.applyRemovals,
                          cardOnlyActions: options.cardOnlyActions,
                          leftoverBytes: leftoverBytes,
                          on: PlayerWording.drive(profile))
    }

    /// `true` if there's nothing to copy, rename or remove, and no action
    /// other than Leave chosen for a card-only file: Already Up to Date
    /// instead of Ready to Sync.
    func isUpToDate(for options: SyncOptions) -> Bool {
        plan.isEmpty && !plan.cardOnly.contains { (options.cardOnlyActions[$0.path] ?? .leave) != .leave }
    }
}

/// Drives a sync and exposes its state to the UI.
@MainActor
@Observable
final class SyncCoordinator {

    /// Where the sync is in its lifecycle.
    enum Phase: Equatable {
        case idle
        /// One of the user's scripts is running (#174).
        case runningScript(name: String, timing: ScriptTiming)
        case planning(String)
        case preview
        case running
        case finished
        /// Nothing needed syncing, but a script has something to report.
        case scriptProblems
        case failed(String)
    }

    private(set) var phase: Phase = .idle

    /// The read the drive's planning is on, or `nil` between drives. Read
    /// only while `phase` is `.planning`. The sheet names it only once it
    /// has run for a moment (`PlanningStepDisplay`, #301).
    private(set) var planningStep: PlanningStep?

    /// The plan being previewed or applied.
    private(set) var preview: SyncPreview?

    /// The user's choices in the preview sheet.
    var options = SyncOptions.removingWhatsNoLongerSynced

    /// Live progress while running.
    private(set) var progress = SyncProgress()

    /// Seconds of copying left, once there's enough to estimate.
    private(set) var secondsRemaining: TimeInterval?

    /// Bytes per second, for the progress window (#399). `nil` until there's
    /// enough to measure, and while nothing is copied.
    private(set) var copyingSpeed: Double?

    /// Measures copying speed for `secondsRemaining`.
    @ObservationIgnored private var estimator = TimeRemainingEstimator()
    /// Measures the album-cover step, which isn't counted in bytes.
    @ObservationIgnored private var coverEstimator = TimeRemainingEstimator.forCovers()
    /// Measures the removal step, counted in files (#62).
    @ObservationIgnored private var removalEstimator = TimeRemainingEstimator.forRemovals()
    /// Measures the cover-removal step, counted in covers (#177).
    @ObservationIgnored private var coverRemovalEstimator = TimeRemainingEstimator.forRemovals()

    /// The result once finished.
    private(set) var report: SyncReport?

    /// Whether Sync Complete leaves out the everyday steps (#290). Taken
    /// when the sync finishes, so checking "Don't show these steps again" doesn't take
    /// them out of the open window.
    private(set) var hidesEverydaySteps = false

    /// The card being synced, kept so the result sheet can word its steps
    /// and tell whether that card is still connected.
    private(set) var deviceUUID: String?
    /// The name of the player being synced, as its notifications have it:
    /// kept for the result, which may show over another player's page or
    /// after this one is ejected (#285).
    private(set) var playerName: String?
    private(set) var connection = CardConnection.unknown
    /// That card's profile, for the result sheet's steps and limits.
    private(set) var profile: DeviceProfile?

    /// `true` once the drive was unplugged while it was being synced (#98).
    @ObservationIgnored private var wasDisconnected = false

    /// What the text calls the drive synced ("card", "iPod"), or "player"
    /// before one is known.
    private var syncedDriveWord: String { profile.map(PlayerWording.drive) ?? "player" }

    /// `true` while ejecting from the result sheet.
    private(set) var isEjecting = false

    /// The running copy task, kept so Cancel can stop it.
    private var task: Task<Void, Never>?

    /// The running card scan and plan (`buildPlan`), kept so Cancel or
    /// unplugging the drive stops it instead of letting it read on (#176).
    /// A stopped scan finishes the file it's reading; until then the drive
    /// still counts as in use (`isUsingCard`).
    private var planTask: Task<(SyncManifest, SyncPlan), any Error>?

    /// Bumped by each `prepare` and by `close`. Planning runs across
    /// several `await`s; when it resumes it checks this, so a cancelled
    /// or superseded plan is dropped instead of reopening the sheet (or,
    /// for auto-sync, being applied after the user pressed Cancel).
    @ObservationIgnored private var planningGeneration = 0

    /// What happened in an AUTOMATIC sync, for notifications.
    enum AutomaticEvent {
        /// Nothing was applied to any drive. The results may still name
        /// libraries that couldn't be read (#267).
        case upToDate(DriveSyncResults)
        case needsReview([String])
        /// Every drive is done; at least one had something applied.
        case finished(DriveSyncResults)
        case failed(String)
    }

    // MARK: Every drive of the player

    /// What each drive's sync reads, kept for the player's next drive.
    private struct Sources {
        let library: LibraryModel
        let devices: DeviceMonitor
        let audiobooks: (any AudiobookSource)?
        let podcasts: (any PodcastSource)?
        let photos: (any PhotoSource & PhotoRendering)?
    }
    @ObservationIgnored private var sources: Sources?

    /// Which drives are done and which is syncing.
    private var queue = DriveSyncQueue()

    /// What each drive's sync did so far.
    private(set) var results = DriveSyncResults()

    /// The drive syncing's name ("Built-in"), or `nil` for a player with
    /// one drive.
    private(set) var currentDriveName: String?

    /// "Built-in, 1 of 2" over the sheet while a player with several
    /// drives syncs, or `nil`.
    private(set) var driveCaption: String?

    /// `true` if this sync of every drive started automatically: the next
    /// drive is synced automatically too.
    @ObservationIgnored private var queueIsAutomatic = false

    /// `true` once a drive of an automatic sync stopped for review: the
    /// user is at the window, so the end isn't announced.
    @ObservationIgnored private var queueNeededReview = false

    /// `true` if you started this sync without Ready to Sync (#247): each
    /// drive's plan is applied straight away unless something needs you.
    @ObservationIgnored private var queueSkipsReview = false

    /// Why Ready to Sync opened on a sync started without it (#247) or an
    /// automatic one (#382), one sentence each; empty otherwise. What the
    /// sheet already shows isn't repeated (`AutoSyncPolicy.reasonsToAdd`).
    private(set) var reviewReasons: [String] = []

    /// `true` if this was the first full sync since the card took over its
    /// choices from Q2 Sync, so Sync Complete says Q2 Sync can be deleted.
    private(set) var suggestsDeletingQ2Sync = false

    /// `true` if the sync started automatically, or without Ready to Sync,
    /// and never stopped for review, so you haven't seen its preview.
    /// Unlike `isAutomatic`, it still holds while the result shows (#226).
    var finishedWithoutPreview: Bool { (queueIsAutomatic || queueSkipsReview) && !queueNeededReview }

    /// `true` if another connected drive of the player waits its turn.
    var hasNextDrive: Bool {
        guard let devices = sources?.devices else { return false }
        return queue.next(connected: devices.connectedDrives.map(\.device.volumeUUID)) != nil
    }

    /// `true` while the current sync was started automatically (auto-sync
    /// or a notification's "Sync Now").
    private(set) var isAutomatic = false

    /// `true` while an automatic sync needs nothing from you, through to its
    /// result. Its sheet waits until QueueSync is in front, so it doesn't
    /// bounce the Dock icon (#128). A review or a failure clears it.
    private(set) var isQuietAutomatic = false

    /// Called with automatic syncs' outcomes (set by `AutoSyncController`).
    var onAutomaticEvent: ((AutomaticEvent) -> Void)?

    // MARK: Lists for the tabs (#292)

    /// Called with each list a sync has read and trusts, so the open tab and
    /// the capacity bar show it too. Never after a read that failed. Set by
    /// `AutoSyncController`. (Music needs none: a sync reads it through
    /// `LibraryModel`.)
    @ObservationIgnored var onAudiobooksRead: (([Audiobook], any AudiobookSource) -> Void)?
    @ObservationIgnored var onPodcastsRead: (([PodcastShow]) -> Void)?
    @ObservationIgnored var onPhotosRead: ((PhotoLibraryContents) -> Void)?

    // MARK: Scripts (#174)

    /// The user's scripts. Set by `AutoSyncController`.
    @ObservationIgnored var scripts: SyncScriptsModel?

    /// What went wrong with this sync's scripts, in words. Kept after the
    /// sheet closes, for the notification.
    private(set) var scriptProblems: [String] = []

    /// The script being waited for, so Skip can stop waiting.
    @ObservationIgnored private var scriptRun: ScriptRun?

    /// Scripts QueueSync stopped waiting for.
    @ObservationIgnored private var abandonedScripts: [ScriptRun] = []

    /// `true` if an After script of this sync was skipped or timed out.
    @ObservationIgnored private var abandonedAfterScript = false

    /// `true` if a script may still be using the player, so an automatic
    /// sync mustn't eject it.
    var keepsConnectedForScripts: Bool {
        abandonedAfterScript || abandonedScripts.contains(where: \.isStillRunning)
    }

    /// Skip: stops waiting for the script, which carries on.
    func skipScript() { scriptRun?.stopWaiting() }

    /// Runs the scripts set to run now, one at a time. A script that fails
    /// doesn't stop the sync.
    ///
    /// - Returns: `false` if the sync was cancelled meanwhile.
    private func runScripts(_ timing: ScriptTiming, devices: DeviceMonitor) async -> Bool {
        guard let scripts else { return true }
        scripts.reload()
        let generation = planningGeneration
        // After a review you're at the window, so it's no longer automatic.
        let automatic = queueIsAutomatic && !queueNeededReview
        let drives = devices.connectedDrives
        let name = drives.count > 1 ? drives.first?.profile.playerShortName : drives.first?.device.name
        let arguments = ScriptArguments.make(timing: timing, automatic: automatic, playerName: name ?? "",
                                             locations: drives.map(\.volume.url.path))
        for script in scripts.scripts(running: timing) {
            phase = .runningScript(name: script.name, timing: timing)
            let run = ScriptRun(script: script, arguments: arguments)
            scriptRun = run
            let outcome = await run.run(timeLimit: automatic ? ScriptOutcome.automaticTimeLimit : nil)
            scriptRun = nil
            abandonedScripts.removeAll { !$0.isStillRunning }
            if outcome.mayStillBeRunning { abandonedScripts.append(run) }
            guard generation == planningGeneration else { return false }
            if outcome.mayStillBeRunning, timing == .after { abandonedAfterScript = true }
            if let problem = outcome.problem(scriptName: script.name) { scriptProblems.append(problem) }
        }
        return true
    }

    /// `true` while a sheet should be shown.
    var isPresentingSheet: Bool { phase != .idle }

    /// `true` while the card is being read (planning) or written (running),
    /// or a script may be using it, or a cancelled scan is still finishing
    /// its last file.
    var isUsingCard: Bool {
        if planTask != nil { return true }
        return switch phase {
        case .planning, .running, .runningScript: true
        case .idle, .preview, .finished, .scriptProblems, .failed: false
        }
    }

    /// `true` while the sheet only says how an earlier sync ended, so it
    /// can give way to an automatic sync. Not while its Eject is working,
    /// or while a stopped scan is still finishing its last file: the next
    /// sync couldn't start yet.
    var isShowingOldResult: Bool {
        guard !isEjecting, !isUsingCard else { return false }
        return switch phase {
        case .finished, .scriptProblems, .failed: true
        case .preview: isPreviewOnlyUpToDate
        case .idle, .runningScript, .planning, .running: false
        }
    }

    /// `true` while the preview only says Already Up to Date. Extra files on
    /// the card don't count: the next Sync lists them again. Not when
    /// closing would lose something: another drive to check, a library that
    /// couldn't be read, a question the sync stopped for, or an After
    /// script, which runs once you click Done.
    private var isPreviewOnlyUpToDate: Bool {
        guard let preview, preview.isUpToDate(for: options) else { return false }
        return preview.plan.unreadSources.isEmpty && !queueNeededReview && !hasNextDrive
            && scripts?.scripts(running: .after).isEmpty != false
    }

    // MARK: - Planning

    /// Starts a sync of every connected drive of the player, one after
    /// another (a player with one drive: that drive).
    ///
    /// - Parameters:
    ///   - library: The library model (re-read for each drive).
    ///   - devices: The connected drives, and their saved state.
    ///   - automatic: `true` for auto-sync: each drive's plan is applied
    ///     without showing the preview ONLY if `AutoSyncPolicy` allows it;
    ///     otherwise that drive's preview is shown and the user is notified.
    ///   - review: For a sync you start yourself: `false` applies each
    ///     drive's plan without Ready to Sync, unless something needs you
    ///     (#247, `decideWithoutReview`). Ignored for auto-sync.
    /// - Side effects: Shows each drive in turn on the player's page.
    ///   Reads the library and cards; writes only once applied.
    func prepare(library: LibraryModel, devices: DeviceMonitor,
                 audiobooks: (any AudiobookSource)? = nil, podcasts: (any PodcastSource)? = nil,
                 photos: (any PhotoSource & PhotoRendering)? = nil,
                 automatic: Bool = false, review: Bool = true) async {
        guard phase == .idle, !devices.connectedDrives.isEmpty else { return }
        sources = Sources(library: library, devices: devices, audiobooks: audiobooks,
                          podcasts: podcasts, photos: photos)
        queue = DriveSyncQueue()
        results = DriveSyncResults()
        queueIsAutomatic = automatic
        queueSkipsReview = !automatic && !review
        queueNeededReview = false
        scriptProblems = []
        abandonedAfterScript = false
        // Before scripts, as part of the sync: which drive it's for (so
        // unplugging it stops the sync), and whether it's automatic.
        deviceUUID = devices.connected?.device.volumeUUID
        connection = devices.connected?.connection ?? .unknown
        profile = devices.connected?.profile
        // A player with several drives is named as the player.
        playerName = devices.connectedDrives.count > 1 ? profile?.playerShortName : devices.connected?.device.name
        wasDisconnected = false
        isAutomatic = automatic
        isQuietAutomatic = automatic
        planningGeneration += 1
        // With only cards from Q2 Sync there's nothing to sync, so no script
        // changes them either (#388).
        let problems = devices.connectedDrives.map(q2SyncProblem)
        if let problem = problems.compactMap(\.self).first, !problems.contains(nil) {
            fail(problem)
            return
        }
        guard await runScripts(.before, devices: devices) else { return }
        guard !devices.connectedDrives.isEmpty else {
            failDisconnectedBeforeStart()
            return
        }
        await syncNextDrive()
    }

    /// Plans the player's next connected drive, or ends the sync when every
    /// drive is done.
    private func syncNextDrive() async {
        guard let sources else { return }
        let devices = sources.devices
        let connected = devices.connectedDrives.map(\.device.volumeUUID)
        guard let uuid = queue.next(connected: connected) else {
            await finishAllDrives()
            return
        }
        queue.start(uuid)
        // The page shows the drive being synced, so what's saved after it
        // (first sync done, playlist re-import) is that drive's.
        devices.showDrive(uuid: uuid)
        guard let drive = devices.connected, drive.device.volumeUUID == uuid else {
            await finishAllDrives()
            return
        }
        currentDriveName = devices.driveName(of: drive)
        if let name = currentDriveName, let position = queue.position(connected: connected) {
            driveCaption = position.count > 1 ? "\(name), \(position.number) of \(position.count)" : name
        } else {
            driveCaption = nil
        }
        await prepare(drive: drive, library: sources.library, devices: devices,
                      audiobooks: sources.audiobooks, podcasts: sources.podcasts, photos: sources.photos,
                      automatic: queueIsAutomatic)
    }

    /// What this drive's Ready to Sync warned about without stopping the
    /// sync, for Sync Complete after a sync without it (#247). An overlap
    /// with a drive already synced was said there, so it isn't repeated.
    /// With several drives, each line but the overlap names its drive.
    private func finishNotes() -> [String] {
        guard let preview else { return [] }
        let plan = preview.plan
        let earlier = Set(results.drives.compactMap(\.driveName))
        var notes = preview.duplicates.filter { !earlier.contains($0.driveName) }
            .map { $0.text(player: preview.profile.playerShortName) }
        var own = plan.photos.limitLines(profile: preview.profile)
        if let line = DriveSyncResult.cantSyncLine(songs: plan.skipped.count, audiobooks: plan.audiobooks.skipped.count,
                                                   podcastEpisodes: plan.podcasts.skipped.count,
                                                   howToReview: SyncReviewSetting.howToReview) {
            own.append(line)
        }
        if let name = currentDriveName { own = own.map { "\(name): \($0)" } }
        notes += own
        return notes
    }

    /// Every drive is done: runs the After scripts (#174) if the sync went
    /// through and the player is still there, then shows the result, or
    /// closes if nothing was applied anywhere.
    private func finishAllDrives() async {
        queue.finishCurrent()
        driveCaption = nil
        if let devices = sources?.devices, results.ranToEnd,
           devices.connectedDrives.contains(where: { $0.device.volumeUUID == deviceUUID }) {
            guard await runScripts(.after, devices: devices) else { return }
            // `close` waits for an After script; they're done.
            phase = .finished
        }
        if results.isUpToDate {
            let wasAutomatic = queueIsAutomatic && !queueNeededReview
            if !wasAutomatic, !scriptProblems.isEmpty {
                phase = .scriptProblems
                return
            }
            let upToDate = results // `close` clears them.
            close()
            if wasAutomatic { onAutomaticEvent?(.upToDate(upToDate)) }
            return
        }
        // The result's errors and steps are the first drive that stopped,
        // else the last one synced.
        report = results.firstProblem?.report ?? results.reports.last
        if queueIsAutomatic && !queueNeededReview { onAutomaticEvent?(.finished(results)) }
        isAutomatic = false
        hidesEverydaySteps = deviceUUID.flatMap { sources?.devices.hidesSyncSteps(uuid: $0) } ?? false
        phase = .finished
    }

    /// The drive's preview had nothing to apply and the user clicked Done
    /// (or auto-sync found it up to date): on to the next drive, or the end.
    func finishUpToDateDrive() {
        guard phase == .preview, let uuid = deviceUUID else { return }
        results.drives.append(DriveSyncResult(volumeUUID: uuid, driveName: currentDriveName, report: nil,
                                              cardOnlyCount: preview?.plan.cardOnly.count ?? 0, notes: finishNotes(),
                                              unreadSources: preview?.plan.unreadSources ?? []))
        planningStep = nil // Not one of the drive's steps.
        phase = .planning(PlanningStep.calmMessage) // A second click does nothing.
        Task { await syncNextDrive() }
    }

    /// Re-reads the library, checks safety, scans one drive and builds a plan.
    ///
    /// - Parameters:
    ///   - drive: The drive to sync.
    ///   - library: The library model (re-read here).
    ///   - devices: For the card's saved state.
    ///   - automatic: `true` for auto-sync (see `prepare(library:…)`).
    /// - Side effects: Reads the library and card. Never writes to the card.
    private func prepare(drive connected: ConnectedDevice, library: LibraryModel, devices: DeviceMonitor,
                         audiobooks: (any AudiobookSource)?, podcasts: (any PodcastSource)?,
                         photos: (any PhotoSource & PhotoRendering)?,
                         automatic: Bool) async {
        devices.flushPendingSave() // The selection on disk matches what's synced.
        planningGeneration += 1
        let generation = planningGeneration
        options = .removingWhatsNoLongerSynced
        reviewReasons = []
        suggestsDeletingQ2Sync = false
        report = nil
        deviceUUID = connected.device.volumeUUID
        connection = connected.connection
        wasDisconnected = false
        // What the text calls the drive: "card", "built-in memory", "iPod".
        let drive = PlayerWording.drive(connected.profile)
        profile = connected.profile
        isAutomatic = automatic
        isQuietAutomatic = automatic && !queueNeededReview

        // Before the libraries are read, which can take minutes. `buildPlan`
        // checks again, and stops if it can't tell.
        if let problem = q2SyncProblem(connected) {
            fail(problem)
            return
        }

        let musicSelection = connected.device.effectiveSelection
        let audiobookSelection = connected.device.effectiveAudiobooks
        let podcastSelection = connected.device.effectivePodcasts
        let photoSelection = connected.device.effectivePhotos
        let audiobookUse = LibraryUse(isOn: audiobookSelection.isEnabled, source: audiobooks)
        let podcastUse = LibraryUse(isOn: podcastSelection.isEnabled, source: podcasts)
        let photoUse = LibraryUse(isOn: photoSelection.isEnabled, source: photos)
        planningStep = nil

        let snapshot: LibrarySnapshot
        let health: LibraryHealth
        if musicSelection.isEnabled {
            // Reading would bring up macOS's question, which only the Music
            // tab's Allow Access may do (#274).
            guard library.access.status != .notAllowed else {
                fail(LibraryError.accessNotAsked.localizedDescription)
                return
            }
            planningStep = PlanningStep(kind: .music, run: generation)
            phase = .planning(Self.readingLibraryText)
            await library.load()
            guard isCurrentPlanning(generation) else { return }
            // A failed (or timed-out) read leaves the previous snapshot in place;
            // never sync from that stale copy.
            if case .failed(let message) = library.state {
                fail(message + " Nothing was synced.")
                return
            }
            guard let loaded = library.snapshot, let loadedHealth = library.health else {
                fail("Your Music library couldn't be read, so nothing was synced.")
                return
            }
            // The "Mac looks empty" guard: stop before even looking at the card.
            if case .unsafe(let reason) = loadedHealth {
                fail(reason + " Nothing on the \(drive) was changed.")
                return
            }
            snapshot = loaded
            health = loadedHealth
        } else {
            // "Sync music" is off: the library isn't read, so an
            // audiobooks-only Q2 needs no Apple Music library. Nothing is
            // chosen; the songs QueueSync put on the card are planned as
            // removals, as in Finder (#244). The "Mac looks empty" check guards
            // against a library that failed to read, which can't happen
            // here. The media folder from an earlier read stays protected.
            snapshot = LibrarySnapshot(tracks: [], playlists: [],
                                       mediaFolderURL: library.snapshot?.mediaFolderURL)
            health = .healthy
        }
        guard let cardRoot = connected.accessURL else {
            fail(connected.accessProblem ?? "QueueSync doesn't have access to the \(drive).")
            return
        }

        // Audiobooks (players with an audiobooks block): read Apple Books now, so the sync never
        // uses an old list. Without access, or if Books can't be read,
        // audiobooks are left as they are on the card. With audiobooks off
        // Books isn't read, as with Photos below (#312).
        var accessNeeded: [ContentKind] = []
        var books: [Audiobook]?
        var audiobookNote: String?
        /// Its line depends on the card's record, read in `buildPlan`.
        var audiobookError: AudiobookError?
        if connected.profile.audiobooks != nil {
            switch audiobookUse {
            case .off:
                books = []
            case .read(let audiobooks):
                audiobookReadProgress = nil
                planningStep = PlanningStep(kind: .audiobooks, run: generation)
                phase = .planning(AudiobookReadProgress.title)
                do {
                    books = try await audiobooks.loadAudiobooks { progress in
                        Task { @MainActor in self.showAudiobookReadProgress(progress, generation: generation) }
                    }
                } catch let error as AudiobookError {
                    // Not an empty list: the card's books stay (#324).
                    audiobookError = error
                } catch {
                    audiobookNote = error.localizedDescription + " Audiobooks on the \(drive) aren't changed."
                }
                // The "OK to sync" check, like the Music library's: an
                // unreachable folder leaves the card's audiobooks as they are.
                if books != nil, case .unsafe(let reason) = audiobooks.health() {
                    books = nil
                    audiobookNote = reason + " Audiobooks on the \(drive) aren't changed."
                }
                guard isCurrentPlanning(generation) else { return }
                if let books { onAudiobooksRead?(books, audiobooks) }
            case .noAccess:
                audiobookNote = ContentKind.audiobooks.noAccessNote
                accessNeeded.append(.audiobooks)
            }
        }

        // Podcasts (players with a podcasts block): read the Podcasts app's downloads now,
        // like audiobooks. Without access, or if they can't be read,
        // podcasts are left as they are on the card; with podcasts off, not read.
        var shows: [PodcastShow]?
        var podcastNote: String?
        if connected.profile.podcasts != nil {
            switch podcastUse {
            case .off:
                shows = []
            case .read(let podcasts):
                podcastReadProgress = nil
                planningStep = PlanningStep(kind: .podcasts, run: generation)
                phase = .planning(PodcastReadProgress.title)
                do {
                    shows = try await podcasts.loadPodcasts { progress in
                        Task { @MainActor in self.showPodcastReadProgress(progress, generation: generation) }
                    }
                } catch {
                    podcastNote = error.localizedDescription + " Podcasts on the \(drive) aren't changed."
                }
                // Likewise a missing database or downloads folder.
                if shows != nil, case .unsafe(let reason) = podcasts.health() {
                    shows = nil
                    podcastNote = reason + " Podcasts on the \(drive) aren't changed."
                }
                guard isCurrentPlanning(generation) else { return }
                if let shows { onPodcastsRead?(shows) }
            case .noAccess:
                podcastNote = ContentKind.podcasts.noAccessNote
                accessNeeded.append(.podcasts)
            }
        }

        // Photos (players with a photos block): read the Photos library now, like podcasts.
        // Without access, or if it can't be read, photos are left as they
        // are on the card. With photos off the library isn't read: every
        // photo QueueSync put on the card is planned as a removal ("Photos is
        // turned off"), like any removal.
        var photoLibrary: PhotoLibraryContents?
        var photoNote: String?
        if connected.profile.photos != nil {
            switch photoUse {
            case .off:
                photoLibrary = PhotoLibraryContents()
            case .read(let photos):
                photoReadProgress = nil
                planningStep = PlanningStep(kind: .photos, run: generation)
                phase = .planning(PhotoReadProgress.title)
                do {
                    photoLibrary = try await photos.loadPhotos { progress in
                        Task { @MainActor in self.showPhotoReadProgress(progress, generation: generation) }
                    }
                } catch {
                    photoNote = error.localizedDescription + " Photos on the \(drive) aren't changed."
                }
                if photoLibrary != nil, case .unsafe(let reason) = photos.health() {
                    photoLibrary = nil
                    photoNote = reason + " Photos on the \(drive) aren't changed."
                }
                guard isCurrentPlanning(generation) else { return }
                if let photoLibrary { onPhotosRead?(photoLibrary) }
            case .noAccess:
                photoNote = ContentKind.photos.noAccessNote
                accessNeeded.append(.photos)
            }
        }

        cardCheckProgress = nil
        cardListingProgress = nil
        // One step from its spinner to its count.
        planningStep = PlanningStep(kind: .cardCheck, run: generation)
        phase = .planning(Self.checkingText(drive: drive))
        do {
            let pathGuard = try PathGuard(
                cardRoot: cardRoot,
                expectedVolumeUUID: connected.device.volumeUUID,
                profile: connected.profile,
                extraProtectedFolders: [snapshot.mediaFolderURL].compactMap { $0 })
            let fileSystem = CardFileSystem(pathGuard: pathGuard)
            let conversion = connected.device.effectiveMusicConversion
            let formats = AudioOutputChooser(profile: connected.profile, conversion: conversion)
            // This drive's own limit, so not for its siblings below (#278).
            let fileSizeLimit = connected.fileSizeLimit
            var sized = formats
            sized.fileSizeLimit = fileSizeLimit
            let selection = SelectionResolver.resolve(musicSelection, in: snapshot, formats: sized)
            // The duplicate warning: what the player's other drives' saved
            // settings also choose, from the same library reads.
            let siblings = devices.siblingDrives(of: connected.device)
            var duplicates: [SiblingDuplicates] = []
            if !siblings.isEmpty {
                let mine = DriveChoices(music: selection,
                                        books: books.map(audiobookSelection.books(from:))?
                                            .filter { fileSizeLimit?.refuses($0) != true } ?? [],
                                        episodes: shows.map(podcastSelection.episodes(from:))?
                                            .filter { fileSizeLimit?.refuses($0) != true } ?? [])
                duplicates = siblings.map { sibling in
                    SiblingDuplicates.find(
                        mine: mine,
                        theirs: DriveChoices.make(settings: sibling.device.syncSettings, snapshot: snapshot,
                                                  formats: formats, books: books, shows: shows),
                        driveName: sibling.name, albumGroups: snapshot.albumGroups)
                }.filter { !$0.isEmpty }
            }
            // Skipped songs stay on the card; songs the player can't play
            // (`unplayableTracks`) or that are unchecked in Music
            // (`uncheckedTracks`) aren't selected, so they're removed.
            let allSelectedIDs = Set((selection.tracksToSync + selection.skippedTracks).map(\.id))

            // Scanning thousands of card files happens off the main thread,
            // in a task of its own so Cancel can stop it. A cancelled scan
            // still finishing its last file is waited for, so two never
            // read the drive at once.
            if let stopping = planTask { _ = await stopping.result }
            guard isCurrentPlanning(generation) else { return }
            // Opens the library only if a song's own file has no picture (#353),
            // or an album's cover may come from a WAV (#366).
            let artwork = musicSelection.isEnabled && connected.device.effectiveAlbumCovers
                ? library.artworkReader(for: Set(selection.tracksToSync.map(\.id))) : nil
            let planning = Task { try await Self.buildPlan(selection: selection, allSelectedIDs: allSelectedIDs,
                                                            snapshot: snapshot, musicEnabled: musicSelection.isEnabled,
                                                            fileSystem: fileSystem,
                                                            profile: connected.profile,
                                                            conversion: conversion,
                                                            fileSizeLimit: fileSizeLimit,
                                                            albumCovers: connected.device.effectiveAlbumCovers,
                                                            artwork: artwork,
                                                            onlyChangedPlaylists: connected.device.effectiveImportOnlyChangedPlaylists,
                                                            reimportAllPlaylists: connected.device.reimportAllPlaylists == true,
                                                            books: books, audiobookSelection: audiobookSelection,
                                                            audiobookNote: audiobookNote,
                                                            audiobookError: audiobookError,
                                                            shows: shows, podcastSelection: podcastSelection,
                                                            podcastNote: podcastNote,
                                                            photoLibrary: photoLibrary, photoSelection: photoSelection,
                                                            photoNote: photoNote,
                                                            onCardListed: { files in
                Task { @MainActor in
                    self.showCardListingProgress(CardListingProgress(files: files), generation: generation)
                }
            },
                                                            onCardCheckProgress: { progress in
                Task { @MainActor in
                    self.showCardCheckProgress(CardCheckProgress(done: progress.done, total: progress.total,
                                                                 drive: drive),
                                               generation: generation)
                }
            }) }
            planTask = planning
            defer { if planTask == planning { planTask = nil } }
            let (manifest, planned) = try await planning.value
            var plan = planned
            plan.accessNeeded = accessNeeded
            plan.missingPlaylists = MissingPlaylists.check(plan: plan, selection: musicSelection, snapshot: snapshot,
                                                           manifest: manifest, profile: connected.profile)
            // Cancelled while the card was being scanned: drop the plan.
            guard isCurrentPlanning(generation) else { return }

            let isFirstSync = !connected.device.hasCompletedFirstSync

            // Read free space fresh: the value from when the card was
            // connected may be out of date.
            let freeNow = VolumeInfo.read(at: cardRoot)?.availableCapacity
                ?? connected.volume.availableCapacity ?? 0

            preview = SyncPreview(plan: plan, manifest: manifest, fileSystem: fileSystem, health: health,
                                  isFirstSync: isFirstSync,
                                  availableBytes: freeNow,
                                  leftoverBytes: fileSystem.leftoverTempBytes(),
                                  deviceName: connected.device.name, profile: connected.profile,
                                  // Music off: no covers to write, and the library isn't opened.
                                  artwork: musicSelection.isEnabled
                                      ? library.artworkReader(for: plan.artworkTrackIDs) : nil,
                                  photoRenderer: plan.photos.copies.isEmpty ? nil : photos,
                                  duplicates: duplicates)
            phase = .preview
            if automatic, let preview {
                decideAutomatically(preview, devices: devices)
            } else if queueSkipsReview, let preview {
                decideWithoutReview(preview, devices: devices)
            }
        } catch {
            guard isCurrentPlanning(generation) else { return }
            // Unplugged, and noticed here before macOS said so: say that,
            // whatever failed first.
            if PathGuard.isCard(connected.device.volumeUUID, at: cardRoot) {
                fail(error)
            } else {
                failDisconnectedBeforeStart()
            }
        }
    }

    /// Shows how far the Photos library read has got, while the planning
    /// run numbered `generation` is still reading photos and the count is
    /// further on than the one shown (updates hop here from PhotoKit's
    /// thread and may arrive late or out of order).
    private func showPhotoReadProgress(_ progress: PhotoReadProgress, generation: Int) {
        guard isCurrentPlanning(generation), planningStep?.kind == .photos,
              progress.done >= (photoReadProgress?.done ?? 0) else { return }
        photoReadProgress = progress
    }

    /// The count `showPhotoReadProgress` last showed, during a Photos read
    /// (the sync sheet shows it as a ring).
    private(set) var photoReadProgress: PhotoReadProgress?

    /// Shows how far the Apple Books read has got (#235), copying
    /// `showPhotoReadProgress`.
    private func showAudiobookReadProgress(_ progress: AudiobookReadProgress, generation: Int) {
        guard isCurrentPlanning(generation), planningStep?.kind == .audiobooks,
              progress.done >= (audiobookReadProgress?.done ?? 0) else { return }
        audiobookReadProgress = progress
    }

    /// The count `showAudiobookReadProgress` last showed (a ring in the sheet).
    private(set) var audiobookReadProgress: AudiobookReadProgress?

    /// Shows how far the Podcasts read has got (#235), copying
    /// `showPhotoReadProgress`.
    private func showPodcastReadProgress(_ progress: PodcastReadProgress, generation: Int) {
        guard isCurrentPlanning(generation), planningStep?.kind == .podcasts,
              progress.done >= (podcastReadProgress?.done ?? 0) else { return }
        podcastReadProgress = progress
    }

    /// The count `showPodcastReadProgress` last showed (a ring in the sheet).
    private(set) var podcastReadProgress: PodcastReadProgress?

    /// Shows how many files the card check's walk has found (#235), until
    /// the files to open are known and `cardCheckProgress` takes over.
    private func showCardListingProgress(_ progress: CardListingProgress, generation: Int) {
        guard isCurrentPlanning(generation), planningStep?.kind == .cardCheck, cardCheckProgress == nil,
              progress.files >= (cardListingProgress?.files ?? 0) else { return }
        cardListingProgress = progress
    }

    /// The count `showCardListingProgress` last showed: a climbing count
    /// under the sheet's spinner, with no ring (the total isn't known).
    private(set) var cardListingProgress: CardListingProgress?

    /// "Checking the iPod…", shown before the card check has a count.
    private static func checkingText(drive: String) -> String { "Checking the \(drive)…" }

    /// Shows how far the card check has got (#176), copying
    /// `showPhotoReadProgress`: only while the planning run numbered
    /// `generation` is still checking the card and the count is further on
    /// than the one shown (updates hop here from a background thread).
    private func showCardCheckProgress(_ progress: CardCheckProgress, generation: Int) {
        guard isCurrentPlanning(generation), planningStep?.kind == .cardCheck,
              progress.done >= (cardCheckProgress?.done ?? 0) else { return }
        cardCheckProgress = progress
    }

    /// How far the Music library read has got while the sync waits for it
    /// (#216); the sheet shows it as a ring over "Reading Music…".
    var libraryReadProgress: LibraryReadProgress? {
        guard case .planning = phase, planningStep?.kind == .music else { return nil }
        return sources?.library.readProgress
    }

    /// Shown while the sync waits for the Music library read.
    static let readingLibraryText = "Reading Music…"

    /// The count `showCardCheckProgress` last showed, while song files on
    /// the card are opened (the sync sheet shows it as a bar).
    private(set) var cardCheckProgress: CardCheckProgress?

    /// `true` if the planning run numbered `generation` is still the one
    /// the user is waiting for (not cancelled, not replaced by another).
    private func isCurrentPlanning(_ generation: Int) -> Bool {
        guard generation == planningGeneration, case .planning = phase else { return false }
        return true
    }

    /// For automatic syncs: apply, close as up to date, or stop and leave
    /// the preview open for review (see `AutoSyncPolicy`).
    private func decideAutomatically(_ preview: SyncPreview, devices: DeviceMonitor) {
        // The player's answers chosen in advance (#99). What you no longer
        // sync is removed, as in a sync you start yourself (#244).
        let answers = devices.connected?.device.autoSyncAnswers ?? AutoSyncAnswers()
        options = answers.options(cardOnly: preview.plan.cardOnly)
        let assessment = preview.assessment(for: options)
        let drive = PlayerWording.drive(preview.profile)
        let decision = AutoSyncPolicy.decide(plan: preview.plan, assessment: assessment,
                                             answers: answers, hasRecord: preview.manifest.hasContent, on: drive)
        if case .needsReview = decision {
            // You review it from the usual starting point.
            options = .removingWhatsNoLongerSynced
        }
        switch decision {
        case .apply:
            apply(devices: devices)
        case .nothingToDo:
            // On to the player's next drive, if any (`finishAllDrives`
            // announces "up to date" when none needed anything).
            finishUpToDateDrive()
        case .needsReview(let reasons):
            // Leave the preview open, saying why (#382): with QueueSync in
            // front there's no notification. The user decides from here.
            reviewReasons = AutoSyncPolicy.reasonsToAdd(reasons, plan: preview.plan, assessment: assessment, on: drive)
            isAutomatic = false
            isQuietAutomatic = false
            queueNeededReview = true
            onAutomaticEvent?(.needsReview(reasons))
        }
    }

    /// For a sync you started without Ready to Sync (#247): apply it, or
    /// leave the sheet open, saying why. With nothing to do, the sheet
    /// shows Already Up to Date, as after any Sync click.
    private func decideWithoutReview(_ preview: SyncPreview, devices: DeviceMonitor) {
        // Not the player's answers, which are for automatic syncs: extra
        // files are left on the player, and Sync Complete says so.
        let answers = AutoSyncAnswers()
        options = answers.options(cardOnly: preview.plan.cardOnly)
        let assessment = preview.assessment(for: options)
        let drive = PlayerWording.drive(preview.profile)
        let decision = AutoSyncPolicy.decide(plan: preview.plan, assessment: assessment,
                                             answers: answers, hasRecord: preview.manifest.hasContent,
                                             startedByYou: true, on: drive)
        switch decision {
        case .apply:
            apply(devices: devices)
        case .nothingToDo:
            options = .removingWhatsNoLongerSynced
        case .needsReview(let reasons):
            // You review it from the usual starting point.
            options = .removingWhatsNoLongerSynced
            reviewReasons = AutoSyncPolicy.reasonsToAdd(reasons, plan: preview.plan, assessment: assessment, on: drive)
            queueNeededReview = true
        }
    }

    /// Why a drive isn't synced because it's from Q2 Sync (#388), or `nil`.
    private func q2SyncProblem(_ drive: ConnectedDevice) -> ManifestError? {
        guard let root = drive.accessURL else { return nil }
        do {
            try Q2SyncCard.check(cardRoot: root, profile: drive.profile)
        } catch let error as ManifestError where error.helpAnchor != nil {
            return error
        } catch {}
        return nil
    }

    /// The Help page about the failure showing, if it has one.
    private(set) var failureHelpAnchor: String?

    private func fail(_ error: Error) {
        fail(error.localizedDescription, helpAnchor: (error as? ManifestError)?.helpAnchor)
    }

    /// Shows a failure, and reports it if the sync was automatic.
    private func fail(_ message: String, helpAnchor: String? = nil) {
        failureHelpAnchor = helpAnchor
        // Several drives: say which one stopped.
        let message = currentDriveName.map { "\($0): \(message)" } ?? message
        driveCaption = nil
        phase = .failed(message)
        if isAutomatic { onAutomaticEvent?(.failed(message)) }
        isAutomatic = false
        isQuietAutomatic = false
    }

    /// The synced drive went away while the sync was being prepared.
    private func failDisconnectedBeforeStart() {
        fail("The \(syncedDriveWord) was disconnected before the sync started. Nothing on it changed. Connect it again to sync.")
    }

    /// Loads the manifest, scans the card, plans, and finds card-only
    /// music (reading its tags), on a background thread.
    @concurrent
    private static func buildPlan(selection: ResolvedSelection, allSelectedIDs: Set<PersistentID>,
                                  snapshot: LibrarySnapshot, musicEnabled: Bool,
                                  fileSystem: CardFileSystem, profile: DeviceProfile,
                                  conversion: MusicConversion, fileSizeLimit: FileSizeLimit?,
                                  albumCovers: Bool, artwork: (any AlbumArtworkProviding)?,
                                  onlyChangedPlaylists: Bool,
                                  reimportAllPlaylists: Bool,
                                  books: [Audiobook]?, audiobookSelection: AudiobookSelection,
                                  audiobookNote: String?, audiobookError: AudiobookError?,
                                  shows: [PodcastShow]?, podcastSelection: PodcastSelection,
                                  podcastNote: String?,
                                  photoLibrary: PhotoLibraryContents?, photoSelection: PhotoSelection,
                                  photoNote: String?,
                                  onCardListed: @escaping @Sendable (Int) -> Void,
                                  onCardCheckProgress: @escaping @Sendable (CardCheckProgress) -> Void) async throws
        -> (SyncManifest, SyncPlan) {
        let manifest = try SyncManifest.load(from: fileSystem)
        let nameBytes = profile.nameRules.maximumBytes
        // Covers only for a player that reads QueueSync's folder pictures.
        // Folder images only: a player that reads embedded artwork only gets
        // none, and any QueueSync wrote before come off (docs/PLAYERS.md §5.1.1).
        let coverRules = AlbumCovers.folderImageRules(profile.albumCovers, on: albumCovers)
        // The card is listed once (slow over the Q2's USB); the music and
        // playlist folders are taken from that listing. No playlists block:
        // no playlist folder to look at.
        // A folder that couldn't be read stops the sync: its files would
        // look gone (#153).
        var unread = CardReadProblems()
        let wholeCard = CardScanner.scan(folder: "", on: fileSystem, problems: &unread, onListed: onCardListed)
        try Task.checkCancellation()
        try unread.check(profile: profile)
        let cardFiles = CardScanner.files(in: profile.musicFolderName, from: wholeCard)
        let playlistFiles = CardScanner.playlistFolderFiles(for: profile, from: wholeCard)
        let plan = SyncPlanner.plan(selection: selection, allSelectedIDs: allSelectedIDs, manifest: manifest,
                                    cardFiles: cardFiles, playlistFolderFiles: playlistFiles,
                                    // Music off: the library is unread, so nothing
                                    // counts as gone from it.
                                    libraryIDs: musicEnabled ? Set(snapshot.tracks.map(\.id)) : nil,
                                    libraryPlaylistIDs: musicEnabled ? Set(snapshot.playlists.map(\.id)) : nil,
                                    layout: CardLayout(profile: profile, conversion: conversion),
                                    albumCovers: coverRules,
                                    embeddedCovers: EmbeddedCoverRules.make(profile.albumCovers, on: albumCovers),
                                    musicEnabled: musicEnabled, fileSizeLimit: fileSizeLimit,
                                    coverWasReplaced: fileSystem.coverWasReplaced(at:entry:), artwork: artwork)
        let spokenFormats = AudioOutputChooser(profile: profile, fileSizeLimit: fileSizeLimit)
        var adjusted = plan
        adjusted.playerUsesNoCoverFiles = AlbumCovers.playerUsesNoFiles(
            profile.albumCovers, on: albumCovers,
            isCustomPlayer: ActivePlayerCatalog.shared.player(profile.playerID) == nil)

        // Card-only music anywhere on the card (reserved items excluded).
        var cardOnly = CardOnlyFinder.find(allCardFiles: wholeCard, manifest: manifest,
                                           adoptedPaths: plan.adoptions.map(\.path), profile: profile)
        await AudioTagReader.fillTags(&cardOnly, cardRoot: fileSystem.pathGuard.cardRoot,
                                      onProgress: onCardCheckProgress)
        // Cancelled during the reads: half-read tags must never make a plan.
        try Task.checkCancellation()
        CardOnlyFinder.markLibraryMatches(&cardOnly, snapshot: snapshot)
        adjusted.cardOnly = cardOnly
        // Music copied to the card by hand: adopt identical copies instead
        // of copying the same songs again.
        CardOnlyFinder.adoptIdenticalCopies(in: &adjusted, musicFolderName: profile.musicFolderName)

        // The Audiobooks and Podcasts folders are listed on their own: the
        // whole-card scan skips reserved root folders. The covers below use
        // the same listings.
        // Each matters only if its kind is planned (its library was read, or it's off).
        var unreadBooks = CardReadProblems(), unreadShows = CardReadProblems()
        let audiobookListing = CardFolderListing.scan(folderName: profile.audiobooks?.folderName, on: fileSystem,
                                                      problems: &unreadBooks)
        let podcastListing = CardFolderListing.scan(folderName: profile.podcasts?.folderName, on: fileSystem,
                                                    problems: &unreadShows)
        if books != nil { try unreadBooks.check(profile: profile) }
        if shows != nil { try unreadShows.check(profile: profile) }

        // Books and shows in one folder (#184): keep their folders apart.
        let sharedFolder = SharedSpokenFolder.isShared(on: profile)

        // Audiobooks, in their own reserved folder (see AudiobookSync.swift).
        if let folderName = profile.audiobooks?.folderName {
            if let books {
                adjusted.audiobooks = AudiobookPlanner.plan(books: books, selection: audiobookSelection,
                                                            manifest: manifest, card: audiobookListing,
                                                            folderName: folderName, nameBytes: nameBytes,
                                                            formats: spokenFormats,
                                                            showFolders: sharedFolder
                                                                ? SharedSpokenFolder.showFolders(in: manifest) : [])
            }
            let note = audiobookNote ?? audiobookError?.cardNote(on: PlayerWording.drive(profile), manifest: manifest)
            if let audiobookNote = note { adjusted.unreadSources.append(audiobookNote) }
        }

        // Podcasts, in their own reserved folder (see PodcastSync.swift).
        // Without a fresh list (no access, or a read error) nothing is
        // planned, so no episode is copied or removed. Podcasts off: the list
        // is empty, and every episode goes.
        if let folderName = profile.podcasts?.folderName {
            if let shows {
                adjusted.podcasts = PodcastPlanner.plan(shows: shows, selection: podcastSelection,
                                                        manifest: manifest, card: podcastListing,
                                                        folderName: folderName, nameBytes: nameBytes,
                                                        formats: spokenFormats,
                                                        bookFolders: sharedFolder
                                                            ? SharedSpokenFolder.bookFolders(in: manifest,
                                                                                             plan: adjusted.audiobooks)
                                                            : [])
            }
            if let podcastNote { adjusted.unreadSources.append(podcastNote) }
        }

        // Covers for book and show folders (#81, #82), by the album covers'
        // switch and rules. Only for what was planned from a fresh read.
        let spokenFiles = FolderCovers.cardFiles(audiobooks: audiobookListing, podcasts: podcastListing)
        if let coverRules {
            let folderCovers = FolderCovers.plan(
                books: profile.audiobooks == nil ? nil : books, audiobooks: adjusted.audiobooks,
                shows: profile.podcasts == nil ? nil : shows, podcasts: adjusted.podcasts,
                manifest: manifest, cardFiles: spokenFiles, covers: coverRules,
                coverWasReplaced: fileSystem.coverWasReplaced(at:entry:))
            adjusted.coverWrites = (adjusted.coverWrites + folderCovers).sorted { SortKey.compare($0.path, $1.path) }
        }
        // Covers the sync removes with their folder's last song, book or
        // episode, for Ready to Sync to count (preview only).
        // A cover whose file is gone isn't counted (#341). One in a folder
        // that couldn't be read may still be there.
        let unreadSpoken = (unreadBooks.folders + unreadShows.folders).map { CardLayout.caseKey($0.path) + "/" }
        let isOnCard = { (path: CardPath) -> Bool in
            let key = CardLayout.caseKey(path)
            return cardFiles[key] != nil || spokenFiles[key] != nil || unreadSpoken.contains(where: key.hasPrefix)
        }
        adjusted.forgetMissingCovers(isOnCard: isOnCard)
        adjusted.coversInEmptiedFolders = EmptiedFolderCovers.find(plan: adjusted, manifest: manifest, isOnCard: isOnCard,
                                                                   coverWasReplaced: fileSystem.coverWasReplaced(at:entry:))

        // Photos, in their own reserved folder (see PhotoSync.swift),
        // loose files included. Without a fresh read nothing is planned.
        if let photos = profile.photos {
            if let photoLibrary {
                var unreadPhotos = CardReadProblems()
                let listing = CardFolderListing.scan(folderName: photos.folderName, on: fileSystem,
                                                     includeLooseFiles: true, problems: &unreadPhotos)
                try unreadPhotos.check(profile: profile)
                adjusted.photos = PhotoPlanner.plan(library: photoLibrary, selection: photoSelection,
                                                    manifest: manifest,
                                                    card: listing,
                                                    photos: photos, nameBytes: nameBytes)
                if adjusted.photos.isLibraryEmpty {
                    adjusted.unreadSources.append(PhotoHealthCheck.emptyReason
                        + " Photos on the \(PlayerWording.drive(profile)) aren't changed.")
                }
            }
            if let photoNote { adjusted.unreadSources.append(photoNote) }
        }

        adjusted.playlistPlan.applyImportSettings(onlyChanged: onlyChangedPlaylists, reimportAll: reimportAllPlaylists,
                                                  profile: profile)
        PlaylistWriter.dropUnchangedWrites(in: &adjusted, manifest: manifest, profile: profile,
                                           isDamaged: fileSystem.playlistIsDamaged(at:stamp:)) { path in
            try? Data(contentsOf: fileSystem.urlForReading(path))
        }
        return (manifest, adjusted)
    }

    // MARK: - Applying

    /// Applies the previewed plan. The preview sheet only enables this when
    /// the safety assessment allows it.
    ///
    /// - Parameter devices: For ejecting and saving state afterwards.
    func apply(devices: DeviceMonitor) {
        guard phase == .preview, let preview, preview.assessment(for: options).canApply else { return }
        phase = .running
        if let deviceUUID { devices.syncStarted(on: deviceUUID) }
        progress = SyncProgress(totalOperations: 0, totalBytes: preview.plan.allBytesToCopy)
        secondsRemaining = nil
        copyingSpeed = nil
        estimator = TimeRemainingEstimator()
        coverEstimator = .forCovers()
        removalEstimator = .forRemovals()
        coverRemovalEstimator = .forRemovals()
        var executor = SyncExecutor(fileSystem: preview.fileSystem, deviceName: preview.deviceName)
        executor.artwork = preview.artwork
        executor.photoRenderer = preview.photoRenderer
        // Several drives: one log, a section each (docs/PLAYERS.md §7.1).
        executor.logSection = currentDriveName.map { "\($0) (“\(preview.deviceName)”)" }
        executor.continuingLog = results.reports.first?.logURL
        let options = options
        let configuredExecutor = executor

        // Progress arrives on a background thread; hop to the main actor
        // before touching UI state. `[weak self]` means neither this nor
        // the task below keeps the coordinator alive on its own.
        let reportProgress: @Sendable (SyncProgress) -> Void = { [weak self] update in
            guard let self else { return }
            Task { @MainActor in
                self.progress = update
                let now = ProcessInfo.processInfo.systemUptime
                if update.isRemoving {
                    self.secondsRemaining = self.removalEstimator.update(bytesCopied: UInt64(update.removalsDone),
                                                                         totalBytes: UInt64(update.removalsTotal), at: now)
                } else if update.isRemovingCovers {
                    self.secondsRemaining = self.coverRemovalEstimator.update(
                        bytesCopied: UInt64(update.coverRemovalsDone),
                        totalBytes: UInt64(update.coverRemovalsTotal), at: now)
                } else if update.isAddingCovers {
                    self.secondsRemaining = self.coverEstimator.update(bytesCopied: UInt64(update.coversDone),
                                                                       totalBytes: UInt64(update.coversTotal), at: now)
                } else {
                    self.secondsRemaining = self.estimator.update(bytesCopied: update.bytesCopied,
                                                                  totalBytes: update.totalBytes, at: now)
                }
                self.copyingSpeed = update.isCopyingFiles ? self.estimator.shownSpeed : nil
            }
        }

        task = Task { [weak self] in
            let result = await configuredExecutor.run(plan: preview.plan, manifest: preview.manifest,
                                                      options: options, onProgress: reportProgress)
            await self?.finish(with: result, devices: devices)
        }
    }

    /// Records the result. A sync that ran to the end (even with per-file
    /// errors) marks the card's first sync done; only full success clears a
    /// requested playlist re-import. The card is NOT ejected automatically:
    /// the result sheet offers Eject, so you can keep it connected to sync again.
    private func finish(with result: SyncReport, devices: DeviceMonitor) async {
        var result = result
        // Unplugged: say so, over whatever stopped the copy (the path
        // guard refusing the drive that's gone, say).
        if wasDisconnected {
            result.abortReason = "The \(syncedDriveWord) was disconnected during the sync."
        }
        report = result
        task = nil
        // Only the synced drive's record: once it's gone, another player
        // may have taken over the window (#98).
        if devices.connected?.device.volumeUUID == deviceUUID {
            if result.ranToEnd { devices.markSyncCompleted() }
            // Not when a library couldn't be read: the line waits for the
            // first sync that reads everything.
            if result.succeeded, preview?.plan.unreadSources.isEmpty == true, let deviceUUID {
                suggestsDeletingQ2Sync = devices.cardsWithQ2SyncChoices.contains(deviceUUID)
                devices.forgetQ2SyncChoices(uuid: deviceUUID)
            }
            // A requested full re-import has now been put up.
            if result.succeeded, preview?.plan.playlistPlan.reimportAll == true {
                devices.setReimportAllPlaylists(false)
            }
        }
        // The card changed: update the capacity bar's numbers.
        if let deviceUUID { devices.syncEnded(on: deviceUUID) }
        results.drives.append(DriveSyncResult(volumeUUID: deviceUUID ?? "", driveName: currentDriveName,
                                              report: result, cardOnlyCount: preview?.plan.cardOnly.count ?? 0,
                                              notes: finishNotes(),
                                              unreadSources: preview?.plan.unreadSources ?? []))
        // On to the player's next drive, unless this one stopped.
        if result.succeeded, hasNextDrive {
            await syncNextDrive()
        } else {
            await finishAllDrives()
        }
    }

    /// Ejects the card when the user clicks Eject on the result sheet, or
    /// after an automatic sync whose answer is Eject (#105), then
    /// closes the sheet. If ejecting fails, the card stays mounted and the
    /// sheet stays open, showing `DeviceMonitor`'s error.
    ///
    /// - Returns: `true` if ejected.
    @discardableResult
    func ejectAfterSync(devices: DeviceMonitor) async -> Bool {
        isEjecting = true
        let ejected = await devices.eject()
        isEjecting = false
        if ejected { close() }
        return ejected
    }

    /// A drive with this volume UUID was unplugged (#98). If it's the one
    /// being synced: before copying, the sheet says so (nothing on it
    /// changed); while copying, the sync stops and its result says the
    /// drive was disconnected. The player's other drives aren't synced.
    func cardDisconnected(volumeUUID: String) {
        guard volumeUUID == deviceUUID else { return }
        switch phase {
        case .planning, .preview:
            planningGeneration += 1 // Planning still in flight is dropped.
            planTask?.cancel()
            preview = nil
            failDisconnectedBeforeStart()
        case .runningScript(_, .before):
            planningGeneration += 1
            scriptRun?.stopWaiting()
            failDisconnectedBeforeStart()
        case .running:
            wasDisconnected = true
            task?.cancel()
        case .idle, .runningScript, .finished, .scriptProblems, .failed:
            break
        }
    }

    /// Stops a running sync (finishes the current chunk, then stops), or
    /// closes the preview (or a Before script's wait) without changing
    /// anything.
    func cancel() {
        switch phase {
        case .running: task?.cancel()
        // The copy is done; only the script is left.
        case .runningScript(_, .after): skipScript()
        default: close()
        }
    }

    /// Closes the sheet and resets.
    func close() {
        guard phase != .running else { return }
        if case .runningScript(_, .after) = phase { return }
        planningGeneration += 1 // Any planning still in flight is now stale.
        planTask?.cancel() // And stops reading the card (#176).
        scriptRun?.stopWaiting()
        phase = .idle
        planningStep = nil
        preview = nil
        isAutomatic = false
        isQuietAutomatic = false
        sources = nil
        queue = DriveSyncQueue()
        results = DriveSyncResults()
        currentDriveName = nil
        driveCaption = nil
    }
}
