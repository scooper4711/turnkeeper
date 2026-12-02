import Foundation
import Testing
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
}
