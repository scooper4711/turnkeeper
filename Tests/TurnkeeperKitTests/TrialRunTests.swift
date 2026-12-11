import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: trial runs")
struct TrialRunTests {
    @Test("A trial run seats four stand-ins at the scenario's lowest level, the same table each time")
    func standIns() {
        let fixture = SessionFlowFixture()
        let table = fixture.library.trialTable(for: fixture.scenario)
        #expect(table.id == fixture.scenario.trialTableID)
        #expect(table.level == 1)
        #expect(table.members.map(\.name) == ["Character 1", "Character 2", "Character 3", "Character 4"])
        #expect(table.seating == table.members.map(\.id))
        #expect(fixture.library.trialTable(for: fixture.scenario) == table)
    }

    @Test("The trial runs at the lowest of the scenario's levels, else at level 1")
    func levels() {
        var fixture = SessionFlowFixture()
        fixture.scenario.levelRange = "5–8"
        #expect(fixture.library.trialTable(for: fixture.scenario).level == 5)
        fixture.scenario.levelRange = ""
        #expect(fixture.library.trialTable(for: fixture.scenario).level == 1)
    }

    @Test("A trial table is found by its ID while its Society scenario lives")
    func lookUp() {
        var fixture = SessionFlowFixture()
        let id = fixture.scenario.trialTableID
        #expect(fixture.library.trialTable(id)?.id == id)
        #expect(fixture.library.trialTable(UUID()) == nil)
        #expect(fixture.library.trialTable(nil) == nil)
        fixture.library.deleteScenario(fixture.scenario.id)
        #expect(fixture.library.trialTable(id) == nil)
    }

    @Test("A kept trial table index finds the table while its Society scenario lives")
    func keptIndex() {
        var fixture = SessionFlowFixture()
        let id = fixture.scenario.trialTableID
        let index = fixture.library.trialTableIndex
        #expect(index.isTrialTable(id))
        #expect(!index.isTrialTable(UUID()))
        #expect(!TrialTableIndex().isTrialTable(id))
        #expect(fixture.library.trialTable(id, in: index) == fixture.library.trialTable(for: fixture.scenario))
        #expect(fixture.library.trialTable(nil, in: index) == nil)
        #expect(fixture.library.trialTable(fixture.session.tableID, in: index) == nil)
        fixture.library.deleteScenario(fixture.scenario.id)
        // A deleted scenario's table is still a trial run's, never saved, but no longer found.
        #expect(fixture.library.trialTable(id, in: index) == nil)
        #expect(fixture.library.isTrialTable(id))
    }

    @Test("A trial run is found only in a Society event")
    func homeScenario() {
        var fixture = SessionFlowFixture()
        fixture.campaign.isSociety = false
        fixture.library.save(fixture.campaign)
        #expect(fixture.library.trialTable(fixture.scenario.trialTableID) == nil)
    }

    @Test("A trial table is never saved")
    func neverSaved() {
        var fixture = SessionFlowFixture()
        var table = fixture.library.trialTable(for: fixture.scenario)
        table.level = 3
        fixture.library.saveTable(table)
        #expect(fixture.library.parties.isEmpty)
    }

    @Test("A trial run takes up only its own unfinished fight, never a session's or a finished one")
    func trialFight() {
        var fixture = SessionFlowFixture()
        let encounterID = UUID()
        let trial = fixture.library.trialTable(for: fixture.scenario)
        let sessions = fight(encounterID, table: fixture.session.tableID, in: &fixture)
        fixture.library.addFight(sessions, toOrgPlaySession: fixture.session.id)
        _ = fight(encounterID, table: trial.id, finished: true, in: &fixture)
        _ = fight(encounterID, table: UUID(), in: &fixture)
        #expect(fixture.library.unfinishedTrialFight(encounterID: encounterID, variantLabel: "Base", table: trial)
            == nil)
        let own = fight(encounterID, table: trial.id, in: &fixture)
        #expect(fixture.library.unfinishedTrialFight(encounterID: encounterID, variantLabel: "Base", table: trial)?.id
            == own)
        #expect(fixture.library.unfinishedTrialFight(encounterID: encounterID, variantLabel: "Harder", table: trial)
            == nil)
    }

    @Test("A session takes up only its own unfinished fight")
    func sessionFight() {
        var fixture = SessionFlowFixture()
        let encounterID = UUID()
        _ = fight(encounterID, table: fixture.library.trialTable(for: fixture.scenario).id, in: &fixture)
        let finished = fight(encounterID, table: fixture.session.tableID, finished: true, in: &fixture)
        fixture.library.addFight(finished, toOrgPlaySession: fixture.session.id)
        #expect(fixture.library.unfinishedFight(encounterID: encounterID, variantLabel: "Base", of: fixture.stored)
            == nil)
        let own = fight(encounterID, table: fixture.session.tableID, in: &fixture)
        fixture.library.addFight(own, toOrgPlaySession: fixture.session.id)
        #expect(fixture.library.unfinishedFight(encounterID: encounterID, variantLabel: "Base", of: fixture.stored)?.id
            == own)
    }

    /// A fight of an encounter at Base for a table in the fixture's event, saved, and its ID.
    private func fight(_ encounterID: UUID, table: UUID, finished: Bool = false,
                       in fixture: inout SessionFlowFixture) -> UUID {
        var context = SessionContext(campaignID: fixture.campaign.id, encounterID: encounterID, variantLabel: "Base",
                                     name: "A")
        context.partyID = table
        var fight = CombatSession(context: context, state: CombatState())
        if finished { fight.finishedAt = Date() }
        fixture.library.save(fight)
        return fight.id
    }
}
