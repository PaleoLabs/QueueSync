//
//  PlanningSteps.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The reads a drive's sync does before Ready to Sync, and when the sync
//  sheet names one: only once it has run for about a second (#301).
//
//  HOW IT FITS
//  `SyncCoordinator.prepare(drive:…)` says which step it's on as each read
//  starts. `SyncSheet` decides with `PlanningStepDisplay` what to show.
//

import Foundation

/// One read before Ready to Sync.
enum PlanningStepKind: Equatable, Sendable {
    /// The Music library (only with music sync on).
    case music
    /// Apple Books (audiobooks block, audiobook sync on, Books can be read).
    case audiobooks
    /// The Podcasts app (likewise).
    case podcasts
    /// The Photos library (photos block, photo sync on, Photos can be read).
    case photos
    /// The songs already on the drive: always the last step.
    case cardCheck
}

/// The step a drive's sync is on.
struct PlanningStep: Equatable, Sendable {

    /// What the sheet says until a step has run for `PlanningStepDisplay.delay`.
    static let calmMessage = "Getting ready to sync…"

    let kind: PlanningStepKind
    /// Which planning run it belongs to, so the same read for a player's
    /// next drive is another step.
    let run: Int
    /// When it started.
    let started: ContinuousClock.Instant

    init(kind: PlanningStepKind, run: Int, started: ContinuousClock.Instant = .now) {
        self.kind = kind
        self.run = run
        self.started = started
    }
}

/// Which step the sync sheet names, if any (#301): one that has run for
/// `delay`, whichever it is. Until then the sheet says
/// `PlanningStep.calmMessage`.
///
/// It only decides what's shown: the reads never wait for it.
struct PlanningStepDisplay: Equatable, Sendable {

    /// How long a step runs before the sheet names it. The one number to
    /// change if the sheet still flickers.
    static let delay: Duration = .seconds(1)
    /// How long a named step stays, if the next step comes sooner. Never
    /// longer than `delay`, or it would cover the next step's name.
    static let minimumShown: Duration = .milliseconds(500)

    /// The step named last, and when it appeared.
    private var appeared: PlanningStep?
    private var appearedAt: ContinuousClock.Instant?
    /// Whether the sheet has drawn it. A step that ends between `show` and
    /// the next redraw was never seen, so it isn't kept up (measured in a
    /// test app: its name could otherwise appear after it had ended).
    private var wasDrawn = false

    /// The step to name while `current` runs, or `nil` for the calm message.
    /// Besides `current` itself, only an earlier step of the same run that
    /// was seen and whose time isn't up: never one from another drive or
    /// between drives.
    func step(during current: PlanningStep?) -> PlanningStep? {
        guard let appeared, let current, appeared.run == current.run,
              appeared == current || wasDrawn else { return nil }
        return appeared
    }

    /// Names `step`, unless the sync has moved on to `current` meanwhile.
    mutating func show(_ step: PlanningStep, current: PlanningStep?, at now: ContinuousClock.Instant = .now) {
        guard step == current, appeared != step else { return }
        appeared = step
        appearedAt = now
        wasDrawn = false
    }

    /// The sheet drew `step`.
    mutating func drew(_ step: PlanningStep?) {
        if let step, step == appeared { wasDrawn = true }
    }

    /// When the named step may go now that `current` runs, or `nil` if
    /// there's nothing to take away.
    func holdEnds(during current: PlanningStep?) -> ContinuousClock.Instant? {
        guard let appearedAt, appeared != current else { return nil }
        return appearedAt + Self.minimumShown
    }

    /// Back to the calm message.
    mutating func clear() { self = PlanningStepDisplay() }
}

/// A count of things read so far, of those to read: the Music library,
/// the Photos library and the card check (#232).
protocol ReadCount {
    var done: Int { get }
    var total: Int { get }
}

extension ReadCount {
    /// How far along, from 0 to 1.
    var fraction: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }

    /// "1,200 of 5,000 photos".
    func countText(_ things: String) -> String { "\(done.formatted()) of \(total.formatted()) \(things)" }
}
