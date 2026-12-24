//
//  AutoSyncTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  Tests that automatic syncs stop for anything needing review, and only
//  go ahead when it's safe.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Auto-sync policy")
struct AutoSyncPolicyTests {

    var addPlan: SyncPlan {
        var plan = SyncPlan()
        plan.copies = [CopyOperation(kind: .add, track: makeCopyableTrack(id: "1", title: "A"),
                                     destination: "Music/a.mp3", obsoletePath: nil, reason: nil)]
        return plan
    }

    @Test("Additions only, no problems: apply")
    func apply() {
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: SafetyAssessment(), on: "card") == .apply)
    }

    @Test("Nothing to do: up to date")
    func upToDate() {
        #expect(AutoSyncPolicy.decide(plan: SyncPlan(), assessment: SafetyAssessment(), on: "card") == .nothingToDo)
    }

    @Test("First sync, blockers, large removals and orphans each stop it")
    func stops() {
        var firstSync = SafetyAssessment(); firstSync.isFirstSync = true
        var blocked = SafetyAssessment(); blocked.blockers = ["Doesn't fit"]
        var large = SafetyAssessment(); large.needsLargeRemovalConfirmation = true
        var withRemoval = addPlan
        withRemoval.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        var withOrphan = addPlan
        withOrphan.orphanedEntries = [RemoveOperation(trackID: "y", entry: makeEntry("Music/y.mp3"))]

        for (plan, assessment) in [(addPlan, firstSync), (addPlan, blocked),
                                   (withRemoval, large), (withOrphan, SafetyAssessment())] {
            guard case .needsReview(let reasons) = AutoSyncPolicy.decide(plan: plan, assessment: assessment, on: "card") else {
                Issue.record("Expected needsReview"); continue
            }
            #expect(!reasons.isEmpty)
        }
    }

    @Test("The reason for a large removal says songs, which is all it counts")
    func largeRemovalReason() {
        var large = SafetyAssessment(); large.needsLargeRemovalConfirmation = true
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: large, on: "card")
                == .needsReview(["It would remove more than 20% of the songs on the card."]))
    }

    @Test("Songs you no longer sync are removed without stopping, as Finder does (#244)")
    func removalsGoAhead() {
        var withRemoval = addPlan
        withRemoval.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        #expect(AutoSyncPolicy.decide(plan: withRemoval, assessment: SafetyAssessment(), on: "card") == .apply)
    }

    @Test("Card-only music doesn't stop it (it's left alone)")
    func cardOnlyAllowed() {
        var plan = addPlan
        plan.cardOnly = [CardOnlyItem(path: "Old/x.mp3", size: 1, origin: .unmanaged)]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), on: "card") == .apply)
    }

    // MARK: A sync you start without Ready to Sync (#247)

    @Test("Without review: first sync, removals, songs gone from the library and extra files don't stop it")
    func withoutReviewGoesAhead() {
        let answers = AutoSyncAnswers.withoutReview
        var firstSync = SafetyAssessment(); firstSync.isFirstSync = true
        var plan = addPlan
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        plan.orphanedEntries = [RemoveOperation(trackID: "y", entry: makeEntry("Music/y.mp3"))]
        plan.cardOnly = [CardOnlyItem(path: "Old/x.mp3", size: 1, origin: .unmanaged)]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: firstSync, answers: answers, on: "card") == .apply)
    }

    @Test("Without review: extra files and songs gone from the library are left on the player")
    func withoutReviewLeavesExtraFiles() {
        let items = [CardOnlyItem(path: "Old/x.mp3", size: 1, origin: .unmanaged)]
        let options = AutoSyncAnswers.withoutReview.options(cardOnly: items)
        #expect(options.applyRemovals)
        #expect(!options.largeRemovalConfirmed)
        #expect(options.cardOnlyActions.values.allSatisfy { $0 == .leave })
    }

    @Test("Without review: a failed check, a large removal and a long conversion each stop it")
    func withoutReviewStops() {
        let answers = AutoSyncAnswers.withoutReview
        var blocked = SafetyAssessment(); blocked.blockers = ["Doesn't fit"]
        var large = SafetyAssessment(); large.needsLargeRemovalConfirmation = true
        var converting = SyncPlan()
        converting.copies = (0..<700).map { index in
            var copy = CopyOperation(kind: .add, track: makeCopyableTrack(id: "\(index)", title: "T\(index)"),
                                     destination: "Music/\(index).mp3", obsoletePath: nil, reason: nil)
            copy.conversion = ConversionTarget(format: .mp3, bitrate: 256)
            return copy
        }
        for (plan, assessment) in [(addPlan, blocked), (addPlan, large), (converting, SafetyAssessment())] {
            guard case .needsReview(let reasons) = AutoSyncPolicy.decide(plan: plan, assessment: assessment,
                                                                         answers: answers, on: "card") else {
                Issue.record("Expected needsReview"); continue
            }
            #expect(reasons.count == 1)
        }
    }

    // MARK: Libraries QueueSync can't read (#267)

    @Test("A kind switched on without access stops Sync Now and auto-sync, with or without other changes")
    func missingAccessStops() {
        var all = AutoSyncAnswers()
        all.orphans = .keep; all.largeRemovals = .goAhead; all.firstSync = .syncWithoutReview
        for var plan in [SyncPlan(), addPlan] {
            plan.unreadSources = [ContentKind.photos.noAccessNote]
            plan.accessNeeded = [.photos]
            for answers in [AutoSyncAnswers(), .withoutReview, all] {
                #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: answers, on: "card")
                        == .needsReview([ContentKind.photos.noAccessLine]))
            }
        }
    }

    @Test("A library that may be read but couldn't be doesn't stop it")
    func failedReadGoesAhead() {
        var plan = addPlan
        plan.unreadSources = ["Podcasts couldn't be read."]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), on: "card") == .apply)
        var nothing = SyncPlan()
        nothing.unreadSources = ["Podcasts couldn't be read."]
        #expect(AutoSyncPolicy.decide(plan: nothing, assessment: SafetyAssessment(), on: "card") == .nothingToDo)
    }

    @Test("Older devices.json files default to Ask")
    func defaultMode() {
        let device = KnownDevice(volumeUUID: "U", name: "Q2", playerID: .shanlingQ2, firmwareID: .q2Pod, bookmarkData: Data(),
                                 addedDate: .now, hasCompletedFirstSync: false)
        #expect(device.effectiveAutoSync == .ask)
    }
}
