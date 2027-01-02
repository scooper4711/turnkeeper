import Foundation
import Testing
@testable import FightRules
@testable import TurnkeeperKit

@Suite("Chases: a lead that ends the chase, and what follows an ending")
struct ChaseEndingTests {
    @Test("A lead of three ends the chase at the end of a round, not during it")
    func lead() {
        let chasing = chaseRun(.chaseDown, party: 0, opponent: 2)
        #expect(endings(chaseTurn(.pass, in: chasing).notices).isEmpty)
        #expect(endings(SubsystemAdvancer.nextRound(chasing).notices).isEmpty)
        let quarryAhead = chaseRun(.chaseDown, party: 0, opponent: 3)
        #expect(endings(chaseTurn(.pass, in: quarryAhead).notices).isEmpty)
        let escaped = SubsystemAdvancer.nextRound(quarryAhead)
        #expect(endings(escaped.notices) == [.escaped])
        #expect(escaped.run.ending == .escaped && escaped.run.hasEscapedByLead)
        let fleeing = chaseRun(.runAway, party: 3, opponent: -1)
        #expect(endings(SubsystemAdvancer.nextRound(fleeing).notices) == [.escaped])
    }

    @Test("A chase ended at the end of a round stays in that round: no step, no next round's events")
    func endedRoundStays() {
        var quarryAhead = chaseRun(.chaseDown, party: 0, opponent: 3)
        quarryAhead.events = [EncounterEvent(label: "Gulls", trigger: .startOfRound, occurrence: .everyRound)]
        let escaped = SubsystemAdvancer.nextRound(quarryAhead)
        #expect(escaped.run.round == 1 && escaped.run.opponentPosition == 3)
        #expect(!escaped.notices.map(\.title).contains("Gulls"))
        let caught = SubsystemAdvancer.nextRound(chaseRun(.runAway, party: 1, opponent: 0))
        #expect(caught.run.round == 1 && caught.run.opponentPosition == 1)
        #expect(endings(caught.notices) == [.caught])
    }

    @Test("After Keep Going, rounds go on and a lead that holds isn't announced again")
    func keepGoing() {
        let escaped = SubsystemAdvancer.nextRound(chaseRun(.chaseDown, party: 0, opponent: 2, escapeLead: 2)).run
        #expect(escaped.ending == .escaped)
        let next = SubsystemAdvancer.nextRound(escaped)
        #expect(next.run.round == 2 && endings(next.notices).isEmpty)
        let after = SubsystemAdvancer.nextRound(next.run)
        #expect(after.run.round == 3 && endings(after.notices).isEmpty && after.run.ending == .escaped)
    }

    @Test("Moving either side clears an escape by lead")
    func movingClearsLead() {
        var escaped = chaseRun(.chaseDown, party: 0, opponent: 2)
        escaped.hasEscapedByLead = true
        #expect(SubsystemAdvancer.moveParty(to: 1, in: escaped).run.ending == nil)
        #expect(SubsystemAdvancer.moveOpponent(by: -1, in: escaped).run.ending == nil)
    }

    @Test("A lead of 0 turns the lead rule off")
    func leadOff() {
        let fleeing = chaseRun(.runAway, party: 3, opponent: -1, escapeLead: 0)
        #expect(endings(SubsystemAdvancer.nextRound(fleeing).notices).isEmpty)
    }

    @Test("After Keep Going, the party's own progress keeps an escape by lead")
    func progressKeepsLead() {
        let escaped = SubsystemAdvancer.nextRound(chaseRun(.runAway, party: 2, opponent: -1, escapeLead: 2)).run
        #expect(escaped.ending == .escaped && escaped.round == 1)
        let next = SubsystemAdvancer.nextRound(escaped).run
        let onward = [TurnAction.check(.criticalSuccess), .check(.success)].reduce(next) { chaseTurn($1, in: $0).run }
        #expect(onward.partyPosition == 3 && onward.ending == .escaped)
        let after = SubsystemAdvancer.nextRound(onward)
        #expect(endings(after.notices).isEmpty && after.run.round == 3 && after.run.ending == .escaped)
    }

    @Test("A round's end is done once: Keep Going doesn't repeat the step, the count or the events")
    func roundEndsOnce() {
        var start = chaseRun(.runAway, party: 2, opponent: -1, escapeLead: 2)
        start.events = [EncounterEvent(label: "Bells", trigger: .endOfRound, occurrence: .everyRound)]
        let escaped = SubsystemAdvancer.nextRound(start)
        #expect(escaped.run.opponentPosition == 0 && escaped.run.roundsAtPosition == 1)
        #expect(escaped.notices.map(\.title).filter { $0 == "Bells" }.count == 1)
        let next = SubsystemAdvancer.nextRound(escaped.run)
        #expect(next.run.round == 2 && next.run.opponentPosition == 0 && next.run.roundsAtPosition == 1)
        #expect(!next.notices.map(\.title).contains("Bells"))
        #expect(SubsystemAdvancer.nextRound(next.run).run.roundsAtPosition == 2)
    }

    @Test("Raising the limit goes straight on to the next round")
    func raisedLimit() {
        var start = chaseRun(.beatTheClock, opponent: 0)
        start.plan.roundLimit = 1
        var out = SubsystemAdvancer.nextRound(start).run
        #expect(out.isOutOfRounds && out.roundsAtPosition == 1)
        out.plan.roundLimit = 2
        let next = SubsystemAdvancer.nextRound(out).run
        #expect(next.round == 2 && next.roundsAtPosition == 1)
    }

    @Test("An ending that turns into another is told again")
    func changedEnding() {
        var escaped = chaseRun(.chaseDown, party: 1, opponent: 2)
        escaped.hasEscapedByLead = true
        let caught = [TurnAction.check(.criticalSuccess), .check(.success)].reduce(
            SubsystemAdvance(run: escaped, notices: [])) { advance, action in
            let next = chaseTurn(action, in: advance.run)
            return SubsystemAdvance(run: next.run, notices: advance.notices + next.notices)
        }
        #expect(endings(caught.notices) == [.caught])
    }
}
