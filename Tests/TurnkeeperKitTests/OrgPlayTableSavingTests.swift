import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: saving the seats' table")
struct OrgPlayTableSavingTests {
    @Test("Settling a pregen seat for a fight sets the seat's level and saves no table")
    func settlingPregenSeat() throws {
        var fixture = SessionFlowFixture()
        fixture.session.seats[3].level = 1
        fixture.library.save(fixture.session)
        let table = fixture.library.table(for: fixture.stored)
        let settled = table.settlingTableBuddies(game: .pathfinder, levelRange: fixture.scenario.levelRange,
                                                 source: FakePregens())
        let ezren = try #require(settled.members.last)
        #expect(ezren.level != 1)
        fixture.library.saveTable(settled)
        #expect(fixture.library.parties.isEmpty)
        #expect(fixture.stored.seats.map(\.level) == [3, 3, 4, ezren.level])
    }

    @Test("Moving a seat on the board reorders the session's seats and saves no table")
    func movingSeat() {
        var fixture = SessionFlowFixture()
        var table = fixture.library.table(for: fixture.session)
        table.seating = table.seating.reversed()
        fixture.library.saveTable(table)
        #expect(fixture.library.parties.isEmpty)
        #expect(fixture.stored.seats.map(\.characterName) == ["Ezren", "Merisiel", "Kyra", "Valeros"])
    }

    @Test("What maps to no seat is dropped, and a change that maps to nothing doesn't touch the session")
    func unmappedDropped() {
        var fixture = SessionFlowFixture()
        let before = fixture.stored
        var table = fixture.library.table(for: before)
        table.members[0].name = "Renamed"
        table.members[0].maxHitPoints = 99
        table.members.append(PartyMember(name: "Seelah"))
        fixture.library.saveTable(table)
        #expect(fixture.library.parties.isEmpty)
        #expect(fixture.stored == before)
    }

    @Test("A deleted session's table is dropped; any other table is saved as a party")
    func otherTables() {
        var fixture = SessionFlowFixture()
        let table = fixture.library.table(for: fixture.session)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        fixture.library.saveTable(table)
        #expect(fixture.library.parties.isEmpty)
        let party = Party(campaignID: fixture.campaign.id, name: "Friday", level: 3, members: [])
        fixture.library.saveTable(party)
        #expect(fixture.library.parties.map(\.id) == [party.id])
    }

    @Test("The index finds each session by its table's ID and its seats' IDs")
    func index() {
        let fixture = SessionFlowFixture()
        let index = fixture.library.orgPlaySessionIndex
        #expect(index.sessionIDsByTableID == [fixture.session.tableID: fixture.session.id])
        #expect(Set(index.sessionIDsBySeatID.keys) == Set(fixture.session.seats.map(\.id)))
        let member = fixture.library.tableMember(for: fixture.session.seats[0])
        #expect(member == fixture.library.table(for: fixture.session).members[0])
    }
}
