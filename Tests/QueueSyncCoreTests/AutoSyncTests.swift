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

    @Test("First sync and blockers each stop it")
    func stops() {
        var firstSync = SafetyAssessment(); firstSync.isFirstSync = true
        var blocked = SafetyAssessment(); blocked.blockers = ["Doesn't fit"]
        for assessment in [firstSync, blocked] {
            guard case .needsReview(let reasons) = AutoSyncPolicy.decide(plan: addPlan, assessment: assessment, on: "card") else {
                Issue.record("Expected needsReview"); continue
            }
            #expect(reasons.count == 1)
        }
    }

    @Test("A first sync stops with or without a record on the card; only the reason differs (#297)",
          arguments: ["card", "iPod"])
    func firstSyncReason(drive: String) {
        var firstSync = SafetyAssessment(); firstSync.isFirstSync = true
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: firstSync, hasRecord: false, on: drive)
                == .needsReview(["This is the \(drive)'s first sync, so it waits for you to review it."]))
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: firstSync, hasRecord: true, on: drive)
                == .needsReview(["This \(drive) already has synced files, so it waits for you to review it."]))
        // A record stops nothing by itself.
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: SafetyAssessment(), hasRecord: true, on: drive) == .apply)
    }

    @Test("A first sync with nothing to do doesn't stop, but a failed check still stops it (#380)",
          arguments: [false, true])
    func firstSyncNothingToDo(hasRecord: Bool) {
        var firstSync = SafetyAssessment(); firstSync.isFirstSync = true
        // Playlists only waiting in the import folder aren't work.
        var waiting = SyncPlan()
        waiting.playlistPlan.leavingImport = [PlannedPlaylist(playlist: makePlaylist("P", "Mix"), path: "Playlists/Mix.m3u",
                                                              nameWasChanged: false)]
        for plan in [SyncPlan(), waiting] {
            #expect(AutoSyncPolicy.decide(plan: plan, assessment: firstSync, hasRecord: hasRecord, on: "card") == .nothingToDo)
        }
        // Only the check is named: there's nothing to review.
        var blocked = firstSync; blocked.blockers = ["Doesn't fit"]
        #expect(AutoSyncPolicy.decide(plan: SyncPlan(), assessment: blocked, hasRecord: hasRecord, on: "card")
                == .needsReview(["Doesn't fit"]))
        var noAccess = SyncPlan(); noAccess.accessNeeded = [.photos]
        #expect(AutoSyncPolicy.decide(plan: noAccess, assessment: firstSync, hasRecord: hasRecord, on: "card")
                == .needsReview([ContentKind.photos.noAccessLine]))
    }

    @Test("Songs you no longer sync or deleted from Music are removed without stopping, as Finder does (#244, #322)",
          arguments: [RemoveOperation.Reason.notChosen, .notInLibrary, .musicOff])
    func removalsGoAhead(reason: RemoveOperation.Reason) {
        var withRemoval = addPlan
        withRemoval.managedSongsOnCard = 1
        withRemoval.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"), reason: reason)]
        #expect(AutoSyncPolicy.decide(plan: withRemoval, assessment: SafetyAssessment(), on: "card") == .apply)
    }

    @Test("Card-only music doesn't stop it (it's left alone)")
    func cardOnlyAllowed() {
        var plan = addPlan
        plan.cardOnly = [CardOnlyItem(path: "Old/x.mp3", size: 1)]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), on: "card") == .apply)
    }

    // MARK: A sync you start without Ready to Sync (#247)

    @Test("Without review: first sync, removals, songs gone from the library and extra files don't stop it")
    func withoutReviewGoesAhead() {
        var firstSync = SafetyAssessment(); firstSync.isFirstSync = true
        var plan = addPlan
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3")),
                         RemoveOperation(trackID: "y", entry: makeEntry("Music/y.mp3"), reason: .notInLibrary)]
        plan.cardOnly = [CardOnlyItem(path: "Old/x.mp3", size: 1)]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: firstSync, startedByYou: true, on: "card") == .apply)
    }

    @Test("Without review: a first sync stops on a card with a record, unless there's nothing to do")
    func withoutReviewFirstSync() {
        var firstSync = SafetyAssessment(); firstSync.isFirstSync = true
        func decide(_ plan: SyncPlan, hasRecord: Bool) -> AutoSyncDecision {
            AutoSyncPolicy.decide(plan: plan, assessment: firstSync, hasRecord: hasRecord, startedByYou: true, on: "card")
        }
        let stop = AutoSyncDecision.needsReview(["This card already has synced files, so it waits for you to review it."])
        #expect(decide(addPlan, hasRecord: false) == .apply)
        #expect(decide(addPlan, hasRecord: true) == stop)
        #expect(decide(SyncPlan(), hasRecord: false) == .nothingToDo)
        #expect(decide(SyncPlan(), hasRecord: true) == .nothingToDo)
        // Playlists waiting for import count: you're there to say you imported them.
        var waiting = SyncPlan()
        waiting.playlistPlan.leavingImport = [PlannedPlaylist(playlist: makePlaylist("P", "Mix"), path: "Playlists/Mix.m3u",
                                                              nameWasChanged: false)]
        #expect(decide(waiting, hasRecord: true) == stop)
        #expect(decide(waiting, hasRecord: false) == .nothingToDo)
    }

    @Test("Without review: extra files are left on the player")
    func withoutReviewLeavesExtraFiles() {
        let items = [CardOnlyItem(path: "Old/x.mp3", size: 1)]
        let options = AutoSyncAnswers().options(cardOnly: items) // What Sync Now uses.
        #expect(options.applyRemovals)
        #expect(options.cardOnlyActions.values.allSatisfy { $0 == .leave })
    }

    @Test("Without review: a failed check and a long conversion each stop it")
    func withoutReviewStops() {
        var blocked = SafetyAssessment(); blocked.blockers = ["Doesn't fit"]
        for (plan, assessment) in [(addPlan, blocked), (longConversion, SafetyAssessment())] {
            guard case .needsReview(let reasons) = AutoSyncPolicy.decide(plan: plan, assessment: assessment,
                                                                         startedByYou: true, on: "card") else {
                Issue.record("Expected needsReview"); continue
            }
            #expect(reasons.count == 1)
        }
    }

    /// 700 songs to convert, which takes longer than a sync nobody reviews may.
    private var longConversion: SyncPlan {
        var plan = SyncPlan()
        plan.copies = (0..<700).map { index in
            var copy = CopyOperation(kind: .add, track: makeCopyableTrack(id: "\(index)", title: "T\(index)"),
                                     destination: "Music/\(index).mp3", obsoletePath: nil, reason: nil)
            copy.conversion = ConversionTarget(format: .mp3, bitrate: 256)
            return copy
        }
        return plan
    }

    // MARK: What Ready to Sync says (#382)

    @Test("Ready to Sync adds only the reasons it doesn't list by itself, for Sync Now and auto-sync",
          arguments: [false, true])
    func reasonsToAdd(startedByYou: Bool) {
        func added(_ plan: SyncPlan, _ assessment: SafetyAssessment) -> [String] {
            guard case .needsReview(let reasons) = AutoSyncPolicy.decide(plan: plan, assessment: assessment, hasRecord: true,
                                                                         startedByYou: startedByYou, on: "card") else {
                Issue.record("Expected needsReview"); return []
            }
            return AutoSyncPolicy.reasonsToAdd(reasons, plan: plan, assessment: assessment, on: "card")
        }
        // Listed already: too little space, no access, no playlists in Music.
        var listed = addPlan
        listed.accessNeeded = [.photos]
        listed.missingPlaylists = .files(1)
        var assessment = SafetyAssessment(); assessment.blockers = ["Doesn't fit"]
        #expect(added(listed, assessment).isEmpty)
        // Not listed: a first sync, also beside others, and a long conversion.
        assessment.isFirstSync = true
        #expect(added(listed, assessment) == ["This card already has synced files, so it waits for you to review it."])
        let converting = added(longConversion, SafetyAssessment())
        #expect(converting.count == 1 && converting.first?.hasPrefix("Converting 700 songs would take ") == true)
    }

    // MARK: Libraries QueueSync can't read (#267)

    @Test("A kind switched on without access stops Sync Now and auto-sync, with or without other changes")
    func missingAccessStops() {
        var delete = AutoSyncAnswers()
        delete.cardOnly = .delete
        for var plan in [SyncPlan(), addPlan] {
            plan.unreadSources = [ContentKind.photos.noAccessNote]
            plan.accessNeeded = [.photos]
            for (answers, startedByYou) in [(AutoSyncAnswers(), false), (AutoSyncAnswers(), true), (delete, false)] {
                #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: answers,
                                              startedByYou: startedByYou, on: "card")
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
