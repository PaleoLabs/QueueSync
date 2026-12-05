//
//  AutoSyncAnswersTests.swift
//  QueueSync › Tests
//
//  PURPOSE
//  A player's answers chosen in advance for automatic syncs (#99): what
//  they let through, the options they give the sync, how they're saved,
//  and the line that says what they do.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Auto-sync answers")
struct AutoSyncAnswersTests {

    var addPlan: SyncPlan {
        var plan = SyncPlan()
        plan.copies = [CopyOperation(kind: .add, track: makeCopyableTrack(id: "1", title: "A"),
                                     destination: "Music/a.mp3", obsoletePath: nil, reason: nil)]
        return plan
    }

    var removalPlan: SyncPlan {
        var plan = addPlan
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        return plan
    }

    var orphanPlan: SyncPlan {
        var plan = addPlan
        plan.orphanedEntries = [RemoveOperation(trackID: "y", entry: makeEntry("Music/y.mp3"))]
        plan.cardOnly = [CardOnlyItem(path: "Music/y.mp3", size: 1, origin: .removedFromLibrary(trackID: "y"))]
        return plan
    }

    func answers(_ change: (inout AutoSyncAnswers) -> Void) -> AutoSyncAnswers {
        var answers = AutoSyncAnswers()
        change(&answers)
        return answers
    }

    // MARK: - Policy

    @Test("Removals: Keep Them and Remove Them both go ahead; only Remove turns removals on")
    func removals() {
        for answer in [AutoSyncAnswers.Removals.keep, .remove] {
            let chosen = answers { $0.removals = answer }
            #expect(AutoSyncPolicy.decide(plan: removalPlan, assessment: SafetyAssessment(), answers: chosen, on: "card") == .apply)
            #expect(chosen.options(cardOnly: []).applyRemovals == (answer == .remove))
        }
    }

    @Test("Removals kept with nothing else to do: up to date")
    func keptRemovalsAreNotWork() {
        var plan = SyncPlan()
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        let keep = answers { $0.removals = .keep }
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: keep, on: "card") == .nothingToDo)
        let remove = answers { $0.removals = .remove }
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: remove, on: "card") == .apply)
    }

    @Test("Songs gone from your library: an answer lets it through and sets their action")
    func orphans() {
        let keep = answers { $0.orphans = .keep }
        #expect(AutoSyncPolicy.decide(plan: orphanPlan, assessment: SafetyAssessment(), answers: keep, on: "card") == .apply)
        #expect(keep.options(cardOnly: orphanPlan.cardOnly).cardOnlyActions.isEmpty)
        let move = answers { $0.orphans = .moveToMac }
        #expect(move.options(cardOnly: orphanPlan.cardOnly).cardOnlyActions == ["Music/y.mp3": .moveToMac])
        guard case .needsReview = AutoSyncPolicy.decide(plan: orphanPlan, assessment: SafetyAssessment(),
                                                        answers: AutoSyncAnswers(), on: "card") else {
            Issue.record("Stop and Ask should stop"); return
        }
    }

    @Test("A large removal stops unless the answer is Go Ahead")
    func largeRemovals() {
        var large = SafetyAssessment(); large.needsLargeRemovalConfirmation = true
        let remove = answers { $0.removals = .remove }
        guard case .needsReview = AutoSyncPolicy.decide(plan: removalPlan, assessment: large, answers: remove, on: "card") else {
            Issue.record("Expected a stop"); return
        }
        var goAhead = remove; goAhead.largeRemovals = .goAhead
        #expect(AutoSyncPolicy.decide(plan: removalPlan, assessment: large, answers: goAhead, on: "card") == .apply)
        #expect(goAhead.options(cardOnly: []).largeRemovalConfirmed)
    }

    @Test("First sync goes ahead with Sync Without Review")
    func firstSync() {
        var first = SafetyAssessment(); first.isFirstSync = true
        let sync = answers { $0.firstSync = .syncWithoutReview }
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: first, answers: sync, on: "card") == .apply)
    }

    @Test("A failed safety check stops it, whatever the answers")
    func blockersAlwaysStop() {
        var blocked = SafetyAssessment(); blocked.blockers = ["Doesn't fit"]
        let all = answers {
            $0.removals = .remove; $0.orphans = .delete; $0.largeRemovals = .goAhead
            $0.cardOnly = .delete; $0.firstSync = .syncWithoutReview
        }
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: blocked, answers: all, on: "card") == .needsReview(["Doesn't fit"]))
    }

    @Test("Card-only answers: Move to Mac leaves songs your library has; Delete deletes them")
    func cardOnly() {
        var inLibrary = CardOnlyItem(path: "Old/b.mp3", size: 1, origin: .unmanaged)
        inLibrary.isInLibrary = true
        let items = [CardOnlyItem(path: "Old/a.mp3", size: 1, origin: .unmanaged), inLibrary]
        let move = answers { $0.cardOnly = .moveToMac }
        #expect(move.options(cardOnly: items).cardOnlyActions == ["Old/a.mp3": .moveToMac])
        let delete = answers { $0.cardOnly = .delete }
        #expect(delete.options(cardOnly: items).cardOnlyActions == ["Old/a.mp3": .delete, "Old/b.mp3": .delete])
        #expect(AutoSyncAnswers().options(cardOnly: items).cardOnlyActions.isEmpty)
    }

    @Test("Card-only files to delete are work on their own")
    func cardOnlyIsWork() {
        var plan = SyncPlan()
        plan.cardOnly = [CardOnlyItem(path: "Old/a.mp3", size: 1, origin: .unmanaged)]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), on: "card") == .nothingToDo)
        let delete = answers { $0.cardOnly = .delete }
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: delete, on: "card") == .apply)
    }

    // MARK: - Saving

    @Test("A saved player without answers reads as the defaults, and the defaults aren't written")
    func savedDefaults() throws {
        let device = KnownDevice(volumeUUID: "U", name: "P", playerID: .shanlingQ2, firmwareID: .q2Pod, bookmarkData: Data(),
                                 addedDate: .now, hasCompletedFirstSync: true)
        let data = try JSONEncoder().encode(device)
        #expect(!String(decoding: data, as: UTF8.self).contains("autoSyncAnswers"))
        #expect(try JSONDecoder().decode(KnownDevice.self, from: data).autoSyncAnswers.isDefault)
    }

    @Test("Answers round-trip, and an unknown answer falls back without losing the others")
    func roundTrip() throws {
        let chosen = answers { $0.removals = .remove; $0.cardOnly = .moveToMac }
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: JSONEncoder().encode(chosen)) == chosen)
        let newer = Data(#"{"removals":"remove","orphans":"somethingNew"}"#.utf8)
        let read = try JSONDecoder().decode(AutoSyncAnswers.self, from: newer)
        #expect(read.removals == .remove)
        #expect(read.orphans == .ask)
    }

    @Test("A player's other drives take its answers")
    func siblingCopy() {
        var card = KnownDevice(volumeUUID: "A", name: "P", playerID: .shanlingQ2, firmwareID: .q2Pod, bookmarkData: Data(),
                               addedDate: .now, hasCompletedFirstSync: true)
        var other = card
        other.autoSyncAnswers.removals = .remove
        card.takePlayerSettings(from: other)
        #expect(card.autoSyncAnswers.removals == .remove)
    }

    // MARK: - Wording

    @Test("The summary is empty on defaults and names each changed answer")
    func summary() {
        #expect(AutoSyncAnswers().summary == nil)
        let chosen = answers { $0.removals = .remove; $0.cardOnly = .delete }
        #expect(chosen.summary == "Without asking, automatic syncs remove deselected items and delete music QueueSync didn't put there.")
        #expect(chosen.removesAnything)
        #expect(!answers { $0.removals = .keep }.removesAnything)
    }

    @Test("Eject when done: off by default, saved, and named in the summary")
    func ejectWhenDone() throws {
        #expect(AutoSyncAnswers().whenFinished == .stayConnected)
        let eject = answers { $0.whenFinished = .eject }
        #expect(!eject.isDefault)
        #expect(!eject.removesAnything)
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: JSONEncoder().encode(eject)) == eject)
        let older = Data(#"{"removals":"remove"}"#.utf8)
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: older).whenFinished == .stayConnected)
        #expect(eject.summary == "Without asking, automatic syncs eject when done.")
        let both = answers { $0.removals = .keep; $0.whenFinished = .eject }
        #expect(both.summary == "Without asking, automatic syncs keep deselected items and eject when done.")
    }

    @Test("The footer says never eject only while Eject is off, and never names a button")
    func footer() {
        let menuBar = " QueueSync keeps running in the menu bar."
        #expect(AutoSyncAnswers().footer
                == "Automatic syncs never remove songs or eject. If something needs your review, they stop and notify you." + menuBar)
        #expect(answers { $0.removals = .keep }.footer
                == "Automatic syncs never remove songs or eject. If anything else needs your review, they stop and notify you." + menuBar)
        #expect(answers { $0.removals = .remove }.footer
                == "Automatic syncs never eject. If anything else needs your review, they stop and notify you." + menuBar)
        #expect(answers { $0.whenFinished = .eject }.footer
                == "Automatic syncs never remove songs, and eject only after a clean finish. If something needs your review, they stop and notify you." + menuBar)
        #expect(answers { $0.removals = .remove; $0.whenFinished = .eject }.footer
                == "Automatic syncs eject only after a clean finish. If anything else needs your review, they stop and notify you." + menuBar)
        #expect(!answers { $0.orphans = .keep }.footer.contains("Advanced"))
    }
}

@Suite("Player queue: players that need you")
struct PlayerQueueNeedsYouTests {

    @Test("A player stopped for review waits until the others have synced")
    func reviewGoesLast() {
        var queue = PlayerQueue()
        queue.add(playerKey: "A", volumeUUID: "a", reason: .review)
        queue.add(playerKey: "B", volumeUUID: "b", reason: .pluggedIn)
        queue.add(playerKey: "C", volumeUUID: "c", reason: .firmwareQuestion)
        queue.add(playerKey: "D", volumeUUID: "d", reason: .syncNow)
        #expect(queue.hasPlayerReadyToSync)
        #expect(queue.takeNext()?.playerKey == "B")
        #expect(queue.takeNext()?.playerKey == "D")
        #expect(!queue.hasPlayerReadyToSync)
        #expect(queue.takeNext()?.playerKey == "A")
        #expect(queue.takeNext()?.playerKey == "C")
        #expect(queue.takeNext() == nil)
    }

    @Test("Sync Now doesn't move a player that needs you to the front")
    func syncNowKeepsReview() {
        var queue = PlayerQueue()
        queue.add(playerKey: "A", volumeUUID: "a", reason: .review)
        queue.add(playerKey: "A", volumeUUID: "a", reason: .syncNow)
        #expect(!queue.hasPlayerReadyToSync)
    }
}
