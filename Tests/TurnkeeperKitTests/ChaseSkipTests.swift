import Foundation
import Testing
@testable import FightRules
@testable import TurnkeeperKit

@Suite("Chases: obstacles the GM skips, such as the other of two ways around")
struct ChaseSkipTests {
    private func skip(_ obstacle: Int, in run: SubsystemRun, _ isSkipped: Bool = true) -> SubsystemAdvance {
        SubsystemAdvancer.setSkipped(run.plan.targets[obstacle].id, isSkipped, in: run)
    }

    @Test("Skipping the party's obstacle moves it to the next, and reveals that one")
    func skipCurrent() {
        let after = skip(0, in: chaseRun(.beatTheClock, opponent: 0)).run
        #expect(after.partyPosition == 1 && after.isSkipped(after.plan.targets[0]))
        #expect(after.revealed.contains(after.plan.targets[1].id))
        #expect(!after.resolved.contains(after.plan.targets[0].id))
    }

    @Test("Overcoming an obstacle passes over the next one when it is skipped")
    func overcomePastSkipped() {
        let skipped = skip(1, in: chaseRun(.beatTheClock, opponent: 0)).run
        let after = [TurnAction.check(.criticalSuccess), .check(.success)].reduce(skipped) { chaseTurn($1, in: $0).run }
        #expect(after.partyPosition == 2 && after.currentObstacle?.name == "Rope Bridge")
    }

    @Test("The NPC side passes over a skipped obstacle without spending a round on it")
    func opponentPassesOver() {
        let skipped = skip(3, in: chaseRun(.chaseDown, opponent: 2, escapeLead: 0)).run
        #expect(SubsystemAdvancer.nextRound(skipped).run.opponentPosition == 4)
        let standing = skip(2, in: chaseRun(.chaseDown, opponent: 2, escapeLead: 0)).run
        #expect(standing.opponentPosition == 3)
    }

    @Test("Skipped obstacles don't count in how far apart the sides are")
    func distances() {
        let skipped = skip(1, in: chaseRun(.chaseDown, party: 0, opponent: 2)).run
        #expect(skipped.chaseStanding == "The smuggler: 1 ahead")
        let caught = [TurnAction.check(.criticalSuccess), .check(.success)].reduce(
            SubsystemAdvance(run: skipped, notices: [])) { advance, action in
            let next = chaseTurn(action, in: advance.run)
            return SubsystemAdvance(run: next.run, notices: advance.notices + next.notices)
        }
        #expect(caught.run.partyPosition == 2 && endings(caught.notices) == [.caught])
    }

    @Test("A lead counts only obstacles not skipped")
    func lead() {
        let start = chaseRun(.chaseDown, party: 0, opponent: 2, escapeLead: 2)
        #expect(endings(SubsystemAdvancer.nextRound(start).notices) == [.escaped])
        let skipped = skip(1, in: start).run
        #expect(endings(SubsystemAdvancer.nextRound(skipped).notices).isEmpty)
    }

    @Test("Don't Skip takes the mark away; moving the party onto a skipped obstacle does too")
    func unskip() {
        let skipped = skip(2, in: chaseRun(.beatTheClock, opponent: 0)).run
        #expect(!skip(2, in: skipped, false).run.isSkipped(skipped.plan.targets[2]))
        let moved = SubsystemAdvancer.moveParty(to: 2, in: skipped).run
        #expect(moved.partyPosition == 2 && !moved.isSkipped(moved.plan.targets[2]))
    }

    @Test("Skipping every obstacle left takes the party past the end")
    func skipToTheEnd() {
        let start = chaseRun(.beatTheClock, party: 3, opponent: 0)
        let advance = skip(3, in: start)
        #expect(advance.run.partyPosition == 4 && endings(advance.notices) == [.escaped])
    }

    @Test("The player screen leaves skipped obstacles out and counts the path without them")
    func playerScreen() {
        var start = chaseRun(.chaseDown, party: 0, opponent: 3)
        start.revealed = start.plan.targets.map(\.id)
        let screen = skip(1, in: start).run.playerScreen
        #expect(screen.items.map(\.name) == ["Crowded Pier", "Rope Bridge", "Warehouse"])
        #expect(screen.path?.length == 3 && screen.path?.opponent == 2 && screen.path?.party == 0)
    }

    @Test("Skipped obstacles are kept through JSON, and an older run reads with none")
    func decoding() throws {
        let skipped = skip(1, in: chaseRun(.beatTheClock, opponent: 0)).run
        let decoded = try JSONDecoder().decode(SubsystemRun.self, from: JSONEncoder().encode(skipped))
        #expect(decoded.skipped == skipped.skipped)
        var older = try JSONSerialization.jsonObject(with: JSONEncoder().encode(skipped)) as? [String: Any] ?? [:]
        older.removeValue(forKey: "skipped")
        let fromOlder = try JSONDecoder().decode(SubsystemRun.self, from: JSONSerialization.data(withJSONObject: older))
        #expect(fromOlder.skipped.isEmpty)
    }

    @Test("Moving the NPC side back passes over skipped obstacles toward the start")
    func opponentBack() {
        let middle = skip(1, in: chaseRun(.chaseDown, party: 0, opponent: 2, escapeLead: 0)).run
        #expect(SubsystemAdvancer.moveOpponent(by: -1, in: middle).run.opponentPosition == 0)
        let first = skip(0, in: chaseRun(.runAway, party: 3, opponent: 1)).run
        #expect(SubsystemAdvancer.moveOpponent(by: -1, in: first).run.opponentPosition == -1)
        let last = skip(3, in: chaseRun(.chaseDown, party: 0, opponent: 4, escapeLead: 0)).run
        #expect(SubsystemAdvancer.moveOpponent(by: -1, in: last).run.opponentPosition == 2)
    }

    @Test("Before Begin, skipping or moving the party shows the players nothing")
    func hiddenBeforeBegin() {
        let start = chaseRun(.beatTheClock, opponent: 0)
        var unbegun = start
        unbegun.round = 0
        #expect(skip(0, in: unbegun).run.revealed.isEmpty)
        #expect(SubsystemAdvancer.moveParty(to: 2, in: unbegun).run.revealed.isEmpty)
        let begun = SubsystemAdvancer.begin(skip(0, in: unbegun).run).run
        #expect(begun.revealed == [begun.plan.targets[1].id])
    }
}
