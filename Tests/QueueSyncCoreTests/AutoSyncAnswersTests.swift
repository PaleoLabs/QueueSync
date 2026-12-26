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

    @Test("An automatic first sync stops, whatever the answers (#380)")
    func firstSyncAlwaysStops() {
        var first = SafetyAssessment(); first.isFirstSync = true
        let all = answers { $0.cardOnly = .delete; $0.whenFinished = .eject }
        for chosen in [AutoSyncAnswers(), all] {
            #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: first, answers: chosen, on: "card")
                    == .needsReview(["This is the card's first sync, so it waits for you to review it."]))
        }
    }

    @Test("A failed safety check stops it, whatever the answers")
    func blockersAlwaysStop() {
        var blocked = SafetyAssessment(); blocked.blockers = ["Doesn't fit"]
        let all = answers { $0.cardOnly = .delete; $0.whenFinished = .eject }
        #expect(AutoSyncPolicy.decide(plan: addPlan, assessment: blocked, answers: all, on: "card") == .needsReview(["Doesn't fit"]))
    }

    @Test("Card-only answers: Leave leaves everything; Delete deletes extra copies too")
    func cardOnly() {
        var inLibrary = CardOnlyItem(path: "Old/b.mp3", size: 1)
        inLibrary.isInLibrary = true
        let items = [CardOnlyItem(path: "Old/a.mp3", size: 1), inLibrary]
        let delete = answers { $0.cardOnly = .delete }
        #expect(delete.options(cardOnly: items).cardOnlyActions == ["Old/a.mp3": .delete, "Old/b.mp3": .delete])
        #expect(AutoSyncAnswers().options(cardOnly: items).cardOnlyActions.isEmpty)
    }

    @Test("Card-only files to delete are work on their own")
    func cardOnlyIsWork() {
        var plan = SyncPlan()
        plan.cardOnly = [CardOnlyItem(path: "Old/a.mp3", size: 1)]
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), on: "card") == .nothingToDo)
        let delete = answers { $0.cardOnly = .delete }
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: SafetyAssessment(), answers: delete, on: "card") == .apply)
        // So a first sync with only those stops, and with Leave Them doesn't (#380).
        var first = SafetyAssessment(); first.isFirstSync = true
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: first, on: "card") == .nothingToDo)
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: first, answers: delete, on: "card")
                == .needsReview(["This is the card's first sync, so it waits for you to review it."]))
        #expect(AutoSyncPolicy.decide(plan: plan, assessment: first, answers: delete, hasRecord: true, on: "card")
                == .needsReview(["This card already has synced files, so it waits for you to review it."]))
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
        let chosen = answers { $0.whenFinished = .eject; $0.cardOnly = .delete }
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: JSONEncoder().encode(chosen)) == chosen)
        let newer = Data(#"{"whenFinished":"eject","cardOnly":"somethingNew"}"#.utf8)
        let read = try JSONDecoder().decode(AutoSyncAnswers.self, from: newer)
        #expect(read.whenFinished == .eject)
        #expect(read.cardOnly == .leave)
    }

    @Test("A player saved with 1.0.0's First sync answer keeps its other answers, and isn't saved with it again (#380)",
          arguments: ["syncWithoutReview", "ask"])
    func savedFirstSync(old: String) throws {
        var device = KnownDevice(volumeUUID: "U", name: "P", playerID: .shanlingQ2, firmwareID: .q2Pod, bookmarkData: Data(),
                                 addedDate: .now, hasCompletedFirstSync: false)
        device.autoSyncAnswers = answers { $0.cardOnly = .delete; $0.whenFinished = .eject }
        let json = String(decoding: try JSONEncoder().encode(device), as: UTF8.self)
        #expect(!json.contains("firstSync"))
        let saved = json.replacingOccurrences(of: #""cardOnly":"delete""#,
                                              with: #""cardOnly":"delete","firstSync":"\#(old)""#)
        #expect(saved != json)
        let read = try JSONDecoder().decode(KnownDevice.self, from: Data(saved.utf8))
        #expect(read.autoSyncAnswers == device.autoSyncAnswers)
        #expect(!String(decoding: try JSONEncoder().encode(read), as: UTF8.self).contains("firstSync"))
        // On its own it leaves the defaults.
        let alone = Data(#"{"firstSync":"\#(old)"}"#.utf8)
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: alone).isDefault)
    }

    @Test("A player saved with 1.0.0's Move to Mac leaves the files, never deletes them (#347)")
    func savedMoveToMac() throws {
        var device = KnownDevice(volumeUUID: "U", name: "P", playerID: .shanlingQ2, firmwareID: .q2Pod, bookmarkData: Data(),
                                 addedDate: .now, hasCompletedFirstSync: true)
        device.autoSyncAnswers = answers { $0.cardOnly = .delete; $0.whenFinished = .eject }
        let json = String(decoding: try JSONEncoder().encode(device), as: UTF8.self)
        let saved = json.replacingOccurrences(of: #""cardOnly":"delete""#, with: #""cardOnly":"moveToMac""#)
        #expect(saved != json)
        let read = try JSONDecoder().decode(KnownDevice.self, from: Data(saved.utf8)).autoSyncAnswers
        #expect(read == answers { $0.whenFinished = .eject }, "The other answers stay")
        var extraCopy = CardOnlyItem(path: "Old/b.mp3", size: 1)
        extraCopy.isInLibrary = true
        let options = read.options(cardOnly: [CardOnlyItem(path: "Old/a.mp3", size: 1), extraCopy])
        #expect(options.cardOnlyActions.isEmpty)
    }

    @Test("A player's other drives take its answers")
    func siblingCopy() {
        var card = KnownDevice(volumeUUID: "A", name: "P", playerID: .shanlingQ2, firmwareID: .q2Pod, bookmarkData: Data(),
                               addedDate: .now, hasCompletedFirstSync: true)
        var other = card
        other.autoSyncAnswers = answers { $0.cardOnly = .delete; $0.whenFinished = .eject }
        card.takePlayerSettings(from: other)
        #expect(card.autoSyncAnswers == other.autoSyncAnswers)
    }

    // MARK: - Wording

    @Test("The summary is empty on defaults and names each changed answer")
    func summary() {
        #expect(AutoSyncAnswers().summary == nil)
        let delete = answers { $0.cardOnly = .delete }
        #expect(delete.summary == "Without asking, automatic syncs delete music QueueSync didn't put there.")
        #expect(delete.removesAnything)
    }

    @Test("Eject when done: off by default, saved, and named in the summary")
    func ejectWhenDone() throws {
        #expect(AutoSyncAnswers().whenFinished == .stayConnected)
        let eject = answers { $0.whenFinished = .eject }
        #expect(!eject.isDefault)
        #expect(!eject.removesAnything)
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: JSONEncoder().encode(eject)) == eject)
        // Answers this QueueSync no longer has (#244, #322) are ignored.
        let older = Data(#"{"removals":"remove","orphans":"keep","largeRemovals":"goAhead"}"#.utf8)
        #expect(try JSONDecoder().decode(AutoSyncAnswers.self, from: older).isDefault)
        #expect(eject.summary == "Without asking, automatic syncs eject when done.")
        let both = answers { $0.cardOnly = .delete; $0.whenFinished = .eject }
        #expect(both.summary == "Without asking, automatic syncs delete music QueueSync didn't put there and eject when done.")
    }

    @Test("The footer says only whether automatic syncs eject, and never names a button")
    func footer() {
        #expect(AutoSyncAnswers().footer == "Never ejects.")
        #expect(answers { $0.cardOnly = .delete }.footer == "Never ejects.")
        #expect(answers { $0.whenFinished = .eject }.footer == "Ejects only after a clean finish.")
        let all = answers { $0.cardOnly = .delete; $0.whenFinished = .eject }
        for chosen in [AutoSyncAnswers(), all] { #expect(!chosen.footer.contains("Advanced")) }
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
