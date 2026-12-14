import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: offering Done Playing after the scenario's last encounter")
struct OrgPlayWrapUpOfferTests {
    @Test("Ending a fight of the scenario's last encounter, in the planner's order, offers Done Playing")
    func lastEncounter() {
        var fixture = SessionFlowFixture()
        let (_, last) = encounters(in: &fixture)
        let ended = run(last, finished: true, in: &fixture)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended)?.id == fixture.session.id)
    }

    @Test("Ending a fight of an earlier encounter offers nothing, even when it is the only fight")
    func earlierEncounter() {
        var fixture = SessionFlowFixture()
        let (first, _) = encounters(in: &fixture)
        let ended = run(first, finished: true, in: &fixture)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended) == nil)
    }

    @Test("The last encounter's fight with another fight of the session still open offers nothing")
    func otherFightOpen() {
        var fixture = SessionFlowFixture()
        let (first, last) = encounters(in: &fixture)
        _ = run(first, finished: false, in: &fixture)
        let ended = run(last, finished: true, in: &fixture)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended) == nil)
    }

    @Test("A session already done playing, or deleted, isn't offered again")
    func notPlaying() {
        var fixture = SessionFlowFixture()
        let (_, last) = encounters(in: &fixture)
        let ended = run(last, finished: true, in: &fixture)
        fixture.library.wrapUp(orgPlaySession: fixture.session.id)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended) == nil)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended) == nil)
    }

    @Test("A fight of no session, such as a trial run's, or no fight at all, offers nothing")
    func noSession() {
        var fixture = SessionFlowFixture()
        let (_, last) = encounters(in: &fixture)
        let trial = fixture.fight(finished: true, encounterID: last)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: trial) == nil)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: UUID()) == nil)
    }

    /// Two encounters of the fixture's scenario, saved, and their IDs in the planner's order. The last one is
    /// saved first, so the order is the planner's, not the order they were made in.
    private func encounters(in fixture: inout SessionFlowFixture) -> (first: UUID, last: UUID) {
        var last = Encounter(scenarioID: fixture.scenario.id, name: "B: Boss")
        last.sortIndex = 2
        var first = Encounter(scenarioID: fixture.scenario.id, name: "A: Ambush")
        first.sortIndex = 1
        fixture.library.save(last)
        fixture.library.save(first)
        return (first.id, last.id)
    }

    /// A fight of an encounter recorded on the fixture's session, and its ID.
    private func run(_ encounterID: UUID, finished: Bool, in fixture: inout SessionFlowFixture) -> UUID {
        let fightID = fixture.fight(finished: finished, encounterID: encounterID)
        fixture.library.addFight(fightID, toOrgPlaySession: fixture.session.id)
        return fightID
    }
}
