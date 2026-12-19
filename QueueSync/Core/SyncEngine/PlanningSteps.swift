//
//  PlanningSteps.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  The reads a drive's sync does before Ready to Sync, in order, so the
//  sync sheet can say "Step 2 of 4" (#232).
//
//  HOW IT FITS
//  `SyncCoordinator.prepare(drive:…)` works the list out before its first
//  read, from the same checks that decide whether each read runs, and
//  names the step it's on. Each drive of a player counts its own steps.
//

import Foundation

/// One read before Ready to Sync.
enum PlanningStepKind: Equatable, Sendable {
    /// The Music library (only with music sync on).
    case music
    /// Apple Books (the player has an audiobooks block and Books can be read).
    case audiobooks
    /// The Podcasts app (likewise).
    case podcasts
    /// The Photos library (photos block, photo sync on, Photos can be read).
    case photos
    /// The songs already on the drive: always the last step.
    case cardCheck
}

/// The step a drive's sync is on: "Step 2 of 4".
struct PlanningStep: Equatable, Sendable {
    let kind: PlanningStepKind
    let number: Int
    let total: Int

    /// "Step 2 of 4".
    var text: String { "Step \(number) of \(total)" }
}

/// The reads one drive's sync runs, in order.
struct PlanningSteps: Equatable, Sendable {
    let kinds: [PlanningStepKind]

    /// - Parameters: whether each optional read runs for this drive. The
    ///   card check always does.
    init(music: Bool, audiobooks: Bool, podcasts: Bool, photos: Bool) {
        var kinds: [PlanningStepKind] = []
        if music { kinds.append(.music) }
        if audiobooks { kinds.append(.audiobooks) }
        if podcasts { kinds.append(.podcasts) }
        if photos { kinds.append(.photos) }
        kinds.append(.cardCheck)
        self.kinds = kinds
    }

    /// The numbered step for `kind`, or `nil` if this drive doesn't run it.
    func step(_ kind: PlanningStepKind) -> PlanningStep? {
        guard let index = kinds.firstIndex(of: kind) else { return nil }
        return PlanningStep(kind: kind, number: index + 1, total: kinds.count)
    }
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
