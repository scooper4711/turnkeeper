import Foundation
import Testing
@testable import FightRules
@testable import TurnkeeperKit

@Suite("Victory Point subsystems: turns, rounds, thresholds and endings")
struct SubsystemAdvancerTests {
    /// The run after a player's check, and what the GM was told.
    private func check(_ degree: DegreeOfSuccess, by player: Int = 0, in run: SubsystemRun) -> SubsystemAdvance {
        SubsystemAdvancer.record(TurnRequest(.check(degree), by: run.participants[player].id), in: run)
    }

    private func checks(_ degrees: [DegreeOfSuccess], in run: SubsystemRun) -> SubsystemAdvance {
        degrees.reduce(SubsystemAdvance(run: run, notices: [])) { advance, degree in
            let next = check(degree, in: advance.run)
            return SubsystemAdvance(run: next.run, notices: advance.notices + next.notices)
        }
    }

    private func endings(_ notices: [SubsystemNotice]) -> [Ending] {
        notices.compactMap { notice in
            if case let .ended(ending) = notice.kind { return ending }
            return nil
        }
    }

    @Test("Beginning starts round 1 with its events")
    func begin() {
        var run = subsystemRun(begun: false)
        run.events = [EncounterEvent(label: "The tide turns", trigger: .startOfRound, occurrence: .onlyRound(1))]
        let advance = SubsystemAdvancer.begin(run)
        #expect(advance.run.round == 1 && advance.run.hasStarted)
        #expect(advance.notices.map(\.title) == ["The tide turns"])
    }

    @Test("Accumulating: +2, +1, nothing and −1, never below 0")
    func accumulating() {
        let run = subsystemRun()
        #expect(check(.criticalSuccess, in: run).run.value(of: .party) == 2)
        #expect(check(.success, in: run).run.value(of: .party) == 1)
        let failed = check(.failure, in: run).run
        #expect(failed.value(of: .party) == 0 && failed.turns.first?.changes.isEmpty == true)
        #expect(check(.criticalFailure, in: run).run.value(of: .party) == 0)
        #expect(checks([.success, .criticalFailure], in: run).run.value(of: .party) == 0)
    }

    @Test("A turn is logged against its player and obstacle, so that player has acted")
    func turnLogged() {
        let run = subsystemRun()
        let request = TurnRequest(.automatic(points: 2), by: run.participants[1].id, on: run.plan.targets[0].id)
        let after = SubsystemAdvancer.record(request, in: run).run
        #expect(after.value(of: .party) == 2)
        #expect(after.turns.map(\.targetID) == [run.plan.targets[0].id])
        #expect(after.hasActed(run.participants[1].id) && after.nextToAct?.id == run.participants[0].id)
    }

    @Test("Diminishing: the party starts with points and loses them on failures")
    func diminishing() {
        var plan = victoryPointPlan()
        plan.outcomes = .diminishing
        plan.tracks[0].countsDown = true
        plan.tracks[0].start = 6
        plan.tracks[0].thresholds = [Threshold(points: 3, note: "The eggs crack")]
        let run = subsystemRun(plan)
        #expect(check(.criticalSuccess, in: run).run.value(of: .party) == 7)
        #expect(check(.success, in: run).run.value(of: .party) == 6)
        let down = checks([.criticalFailure, .failure], in: run)
        #expect(down.run.value(of: .party) == 3)
        #expect(down.notices.map(\.text) == ["The eggs crack"])
        let out = checks([.criticalFailure, .criticalFailure, .criticalFailure], in: run)
        #expect(endings(out.notices) == [.outOfPoints])
    }

    @Test("A table of the GM's own can give the other side points on a failure")
    func opposition() {
        var plan = victoryPointPlan()
        plan.tracks.append(PointTrack(role: .opposition, name: "The fey", endPoint: 2))
        plan.outcomes.failure = PointChange(party: 0, opposition: 1)
        plan.outcomes.criticalFailure = PointChange(party: 0, opposition: 2)
        let run = subsystemRun(plan)
        let failed = check(.failure, in: run).run
        #expect(failed.value(of: .opposition) == 1 && failed.value(of: .party) == 0)
        #expect(endings(check(.criticalFailure, in: run).notices) == [.oppositionWon])
    }

    @Test("A threshold is announced once, and again after the total falls back below it")
    func thresholdOnce() {
        let run = subsystemRun()
        let reached = checks([.success, .success, .success], in: run)
        #expect(reached.notices.map(\.title) == ["Victory Points: 3"])
        #expect(reached.notices.first?.text == "The harbormaster listens")
        let again = check(.failure, in: reached.run)
        #expect(again.notices.isEmpty)
        let fellBack = check(.criticalFailure, in: reached.run)
        #expect(fellBack.notices.isEmpty && fellBack.run.reached.isEmpty)
        #expect(check(.success, in: fellBack.run).notices.map(\.title) == ["Victory Points: 3"])
    }

    @Test("An NPC's thresholds are announced as its points reach them")
    func npcThresholds() {
        var plan = victoryPointPlan()
        var details = NPCDetails()
        details.thresholds = [Threshold(points: 4, note: "A week to pay"), Threshold(points: 2, note: "He listens")]
        plan.targets[0].npc = details
        let run = subsystemRun(plan)
        let place = PointPlace.target(plan.targets[0].id)
        let advance = SubsystemAdvancer.adjust(place, by: 4, in: run)
        #expect(advance.notices.map(\.title) == ["Ledger: 2", "Ledger: 4"])
        #expect(advance.notices.map(\.text) == ["He listens", "A week to pay"])
        #expect(SubsystemAdvancer.adjust(place, by: -3, in: advance.run).run.reached.isEmpty)
    }

    @Test("Reaching the end point ends it once")
    func endPoint() {
        let run = subsystemRun()
        let ended = checks([.criticalSuccess, .criticalSuccess, .success], in: run)
        #expect(endings(ended.notices) == [.reachedEndPoint])
        #expect(endings(check(.success, in: ended.run).notices).isEmpty)
    }

    @Test("A new round: the end of this round's events, then the next one's start")
    func nextRound() {
        var run = subsystemRun()
        run.events = [EncounterEvent(label: "Bells", trigger: .endOfRound),
                      EncounterEvent(label: "The watch arrives", trigger: .startOfRound, occurrence: .onlyRound(2)),
                      EncounterEvent(label: "Gulls", trigger: .startOfRound, occurrence: .onlyRound(3))]
        let advance = SubsystemAdvancer.nextRound(run)
        #expect(advance.run.round == 2)
        #expect(advance.notices.map(\.title) == ["Bells", "The watch arrives"])
        #expect(advance.run.nextToAct?.id == run.participants[0].id)
    }

    @Test("At the round limit the rounds are up and the round stays")
    func roundLimit() {
        var run = subsystemRun()
        run.round = 3
        let advance = SubsystemAdvancer.nextRound(run)
        #expect(advance.run.round == 3 && endings(advance.notices) == [.outOfRounds])
        run.plan.roundLimit = nil
        #expect(SubsystemAdvancer.nextRound(run).run.round == 4)
    }

    @Test("Once the rounds are up, Next Round changes nothing until the GM raises the limit")
    func roundsUp() {
        var run = subsystemRun()
        run.round = 3
        run.events = [EncounterEvent(label: "Bells", trigger: .endOfRound)]
        let up = SubsystemAdvancer.nextRound(run, passingFor: [run.participants[0].id]).run
        #expect(up.isOutOfRounds && up.ending == .outOfRounds)
        let again = SubsystemAdvancer.nextRound(up, passingFor: [run.participants[1].id])
        #expect(again.run == up && again.notices.isEmpty)
        #expect(check(.success, in: up).notices.isEmpty)
        var raised = up
        raised.plan.roundLimit = 4
        #expect(!raised.isOutOfRounds && raised.ending == nil)
        let next = SubsystemAdvancer.nextRound(raised).run
        #expect(next.round == 4 && !next.hasReachedRoundLimit)
    }

    @Test("Players the GM passes for have a turn in the round that ended")
    func passing() {
        let run = subsystemRun()
        let ids = [run.participants[2].id, run.participants[3].id]
        let after = SubsystemAdvancer.nextRound(run, passingFor: ids).run
        #expect(after.turns.map(\.participantID) == ids)
        #expect(after.turns.allSatisfy { $0.round == 1 && $0.action == .pass })
    }

    @Test("The GM's adjustment counts toward thresholds and the end")
    func adjust() {
        let run = subsystemRun()
        let advance = SubsystemAdvancer.adjust(.track(run.plan.tracks[0].id), by: 5, in: run)
        #expect(advance.run.value(of: .party) == 5)
        #expect(advance.notices.map(\.kind) == [.threshold, .ended(.reachedEndPoint)])
        #expect(advance.run.turns.isEmpty)
    }

    @Test("Buttons say what a result would do")
    func previews() {
        var plan = victoryPointPlan()
        plan.tracks.append(PointTrack(role: .opposition, name: "Rival", endPoint: 5))
        plan.outcomes.failure = PointChange(party: 0, opposition: 1)
        let run = subsystemRun(plan)
        let player = run.participants[0].id
        let labels = DegreeOfSuccess.allCases.map { degree in
            SubsystemAdvancer.preview(TurnRequest(.check(degree), by: player), in: run)
        }
        #expect(labels == ["+2", "+1", "+1 Rival", "−1"])
        #expect(SubsystemAdvancer.preview(TurnRequest(.automatic(points: 1), by: player), in: run) == "+1")
        #expect(SubsystemAdvancer.preview(TurnRequest(.pass, by: player), in: run) == "0")
    }

    @Test("A kind without rules yet logs turns and changes nothing", arguments: [SubsystemKind.chase, .research])
    func noRules(kind: SubsystemKind) {
        let run = subsystemRun(SubsystemPlan.starting(kind))
        let advance = check(.criticalSuccess, in: run)
        #expect(advance.run.tallies.isEmpty && advance.run.turns.count == 1 && advance.notices.isEmpty)
    }

    @Test("Taking a point from a total at 0 changes nothing, so there is nothing to undo")
    func nothingToTake() {
        let run = subsystemRun()
        let place = PointPlace.track(run.plan.tracks[0].id)
        #expect(SubsystemAdvancer.adjust(place, by: -1, in: run).run == run)
    }

    @Test("Every ending has a title", arguments: Ending.allCases)
    func titles(ending: Ending) {
        #expect(!ending.title.isEmpty)
    }
}
