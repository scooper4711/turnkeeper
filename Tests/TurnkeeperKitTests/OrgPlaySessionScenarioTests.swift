import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: changing the scenario")
struct OrgPlaySessionScenarioTests {
    @Test("A session moves to another scenario of its event with its fights, its difficulty picked anew")
    func changes() {
        var fixture = SessionFlowFixture()
        let other = scenario(in: &fixture)
        let fightID = fixture.fight()
        fixture.library.addFight(fightID, toOrgPlaySession: fixture.session.id)
        var chosen = fixture.stored
        chosen.difficulty = "16–18 CP"
        fixture.library.save(chosen)
        let changed = fixture.library.changeScenario(of: fixture.session.id, to: other.id)
        #expect(changed)
        #expect(fixture.stored.scenarioID == other.id)
        #expect(fixture.stored.fightIDs == [fightID])
        #expect(fixture.stored.difficulty.isEmpty)
    }

    @Test("Picking the scenario it already has changes nothing")
    func same() {
        var fixture = SessionFlowFixture()
        let before = fixture.stored
        let changed = fixture.library.changeScenario(of: fixture.session.id, to: fixture.scenario.id)
        #expect(changed)
        #expect(fixture.stored == before)
    }

    @Test("A reported session keeps its scenario")
    func reported() throws {
        var fixture = SessionFlowFixture()
        let other = scenario(in: &fixture)
        let report = try #require(fixture.library.reportDraft(for: fixture.stored)).report()
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        let changed = fixture.library.changeScenario(of: fixture.session.id, to: other.id)
        #expect(!changed)
        #expect(fixture.stored.scenarioID == fixture.scenario.id)
    }

    @Test("Another event's scenario, a deleted one, or a deleted session is refused")
    func refused() {
        var fixture = SessionFlowFixture()
        var elsewhere = Scenario(campaignID: UUID(), name: "#6-05: Elsewhere")
        fixture.library.save(elsewhere)
        let toElsewhere = fixture.library.changeScenario(of: fixture.session.id, to: elsewhere.id)
        #expect(!toElsewhere)
        elsewhere = scenario(in: &fixture)
        fixture.library.deleteScenario(elsewhere.id)
        let toDeleted = fixture.library.changeScenario(of: fixture.session.id, to: elsewhere.id)
        #expect(!toDeleted)
        let toNone = fixture.library.changeScenario(of: fixture.session.id, to: UUID())
        #expect(!toNone)
        let other = scenario(in: &fixture)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        let ofDeleted = fixture.library.changeScenario(of: fixture.session.id, to: other.id)
        #expect(!ofDeleted)
        #expect(fixture.stored.scenarioID == fixture.scenario.id)
    }

    /// Another scenario of the fixture's event, saved.
    private func scenario(in fixture: inout SessionFlowFixture) -> Scenario {
        var scenario = Scenario(campaignID: fixture.campaign.id, name: "#6-06: Another Scenario",
                                variantLabels: fixture.scenario.variantLabels)
        scenario.levelRange = "1–4"
        fixture.library.save(scenario)
        return scenario
    }
}
