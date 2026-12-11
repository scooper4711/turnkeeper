import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: saving the seats' table")
struct OrgPlayTableSavingTests {
    @Test("A level set on a seat's member goes back to the seat and saves no table")
    func levelGoesBack() {
        var fixture = SessionFlowFixture()
        var table = fixture.library.table(for: fixture.stored)
        table.members[3].level = 5
        fixture.library.saveTable(table)
        #expect(fixture.library.parties.isEmpty)
        #expect(fixture.stored.seats.map(\.level) == [3, 3, 4, 5])
    }

    @Test("Starting a fight leaves a session's pregen seat at the GM's level, in the fight and its points (R14.20.2)")
    func pregenSeatKeepsLevel() throws {
        var fixture = SessionFlowFixture()
        fixture.session.seats[3].level = 1
        fixture.library.save(fixture.session)
        let table = fixture.library.table(for: fixture.stored)
        let rules = TableBuddyRules(game: .pathfinder, levelRange: fixture.scenario.levelRange, source: FakePregens())
        // The Guide would settle this Ezren above level 1 (as a home table's below shows).
        let unsettled = table.settlingTableBuddies(game: rules.game, levelRange: rules.levelRange, source: rules.source)
        #expect(try #require(unsettled.members.last).level != 1)
        #expect(!fixture.library.settlesTableBuddies(of: table))
        #expect(fixture.library.settlingTableBuddies(of: table, by: rules) == table)
        #expect(fixture.library.countingTableBuddies(of: table, by: rules) == table)
        #expect(fixture.stored.seats.map(\.level) == [3, 3, 4, 1])
    }

    @Test("A home table with the same members still settles its Table Buddy at the scenario's level")
    func homeTableSettles() throws {
        let fixture = SessionFlowFixture()
        var party = fixture.library.table(for: fixture.stored)
        party.id = UUID()
        party.members[3].level = 1
        let rules = TableBuddyRules(game: .pathfinder, levelRange: fixture.scenario.levelRange, source: FakePregens())
        #expect(fixture.library.settlesTableBuddies(of: party))
        let settled = fixture.library.settlingTableBuddies(of: party, by: rules)
        let byTheGuide = party.settlingTableBuddies(game: .pathfinder, levelRange: rules.levelRange,
                                                    source: FakePregens())
        #expect(try #require(settled.members.last).level != 1)
        #expect(settled.members.map(\.level) == byTheGuide.members.map(\.level))
    }

    @Test("A kept session index tells a session's table from a home table as the library does")
    func keptIndex() throws {
        let fixture = SessionFlowFixture()
        let index = fixture.library.orgPlaySessionIndex
        let table = fixture.library.table(for: fixture.stored)
        var party = table
        party.id = UUID()
        party.members[3].level = 1
        let rules = TableBuddyRules(game: .pathfinder, levelRange: fixture.scenario.levelRange, source: FakePregens())
        #expect(!fixture.library.settlesTableBuddies(of: table, in: index))
        #expect(fixture.library.settlingTableBuddies(of: table, by: rules, in: index) == table)
        #expect(fixture.library.countingTableBuddies(of: table, by: rules, in: index) == table)
        #expect(fixture.library.settlesTableBuddies(of: party, in: index))
        let settled = fixture.library.settlingTableBuddies(of: party, by: rules, in: index)
        let counted = fixture.library.countingTableBuddies(of: party, by: rules, in: index)
        #expect(settled.members.map(\.level)
            == fixture.library.settlingTableBuddies(of: party, by: rules).members.map(\.level))
        #expect(counted.members.map(\.level)
            == fixture.library.countingTableBuddies(of: party, by: rules).members.map(\.level))
        #expect(try #require(settled.members.last).level != 1)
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
