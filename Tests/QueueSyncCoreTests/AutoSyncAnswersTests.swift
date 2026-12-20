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

    @Test("What you no longer sync is removed without stopping, as Finder does (#244)")
    func removals() {
        #expect(AutoSyncPolicy.decide(plan: removalPlan, assessment: SafetyAssessment(), on: "card") == .apply)
        #expect(AutoSyncAnswers().options(cardOnly: []).applyRemovals)
    }

    @Test("Removals alone are work")
    func removalsAreWork() {
        var plan = SyncPlan()
        plan.removals = [RemoveOperation(trackID: "x", entry: makeEntry("Music/x.mp3"))]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), on: "card") == .apply)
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
        guard case .needsReview = AutoSyncPolicy.decide(plan: removalPlan, assessment: large, on: "card") else {
            Issue.record("Expected a stop"); return
        }
        let goAhead = answers { $0.largeRemovals = .goAhead }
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
            $0.orphans = .delete; $0.largeRemovals = .goAhead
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
        let chosen = answers { $0.largeRemovals = .goAhead; $0.cardOnly = .moveToMac }
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: JSONEncoder().encode(chosen)) == chosen)
        let newer = Data(#"{"largeRemovals":"goAhead","orphans":"somethingNew"}"#.utf8)
        let read = try JSONDecoder().decode(AutoSyncAnswers.self, from: newer)
        #expect(read.largeRemovals == .goAhead)
        #expect(read.orphans == .ask)
    }

    @Test("A player's other drives take its answers")
    func siblingCopy() {
        var card = KnownDevice(volumeUUID: "A", name: "P", playerID: .shanlingQ2, firmwareID: .q2Pod, bookmarkData: Data(),
                               addedDate: .now, hasCompletedFirstSync: true)
        var other = card
        other.autoSyncAnswers.largeRemovals = .goAhead
        card.takePlayerSettings(from: other)
        #expect(card.autoSyncAnswers.largeRemovals == .goAhead)
    }

    // MARK: - Wording

    @Test("The summary is empty on defaults and names each changed answer")
    func summary() {
        #expect(AutoSyncAnswers().summary == nil)
        let chosen = answers { $0.orphans = .keep; $0.cardOnly = .delete }
        #expect(chosen.summary == "Without asking, automatic syncs keep songs no longer in your library and delete music QueueSync didn't put there.")
        #expect(chosen.removesAnything)
        #expect(!answers { $0.orphans = .keep }.removesAnything)
    }

    @Test("Eject when done: off by default, saved, and named in the summary")
    func ejectWhenDone() throws {
        #expect(AutoSyncAnswers().whenFinished == .stayConnected)
        let eject = answers { $0.whenFinished = .eject }
        #expect(!eject.isDefault)
        #expect(!eject.removesAnything)
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: JSONEncoder().encode(eject)) == eject)
        // An answer this QueueSync no longer has ("removals", #244) is ignored.
        let older = Data(#"{"removals":"remove"}"#.utf8)
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: older).isDefault)
        #expect(eject.summary == "Without asking, automatic syncs eject when done.")
        let both = answers { $0.orphans = .keep; $0.whenFinished = .eject }
        #expect(both.summary == "Without asking, automatic syncs keep songs no longer in your library and eject when done.")
    }

    @Test("The footer says only whether automatic syncs eject, and never names a button")
    func footer() {
        #expect(AutoSyncAnswers().footer == "Never ejects.")
        #expect(answers { $0.cardOnly = .delete }.footer == "Never ejects.")
        #expect(answers { $0.whenFinished = .eject }.footer == "Ejects only after a clean finish.")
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
