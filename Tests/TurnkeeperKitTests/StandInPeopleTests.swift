import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

/// Stand-ins never become people (R14.25.2): a trial run's, and a table's members nobody named.
@Suite("Org Play sessions: stand-ins in People")
struct StandInPeopleTests {
    @Test("A trial fight, ended, saved, loaded and moved in, makes no one in People")
    func trialFight() throws {
        var fixture = SessionFlowFixture()
        let people = fixture.library.orgPlayPlayers
        let table = fixture.library.trialTable(for: fixture.scenario)
        fixture.library.saveTable(table)
        var fight = Self.fight(of: fixture.scenario, table: table)
        fixture.library.save(fight)
        fight.finishedAt = Date()
        fixture.library.save(fight)
        var loaded = try Self.reloaded(fixture.library)
        loaded.adoptOrgPlayRecords()
        #expect(loaded.parties.isEmpty)
        #expect(loaded.orgPlayPlayers == people)
    }

    @Test("A table saved under a trial run's ID, as only a fault could, is never moved in")
    func savedTrialTable() {
        var fixture = SessionFlowFixture()
        let people = fixture.library.orgPlayPlayers
        var table = fixture.library.trialTable(for: fixture.scenario)
        table.members[0].playerName = "A. Player"
        fixture.library.save(table)
        fixture.library.adoptOrgPlayRecords()
        #expect(fixture.library.orgPlayPlayers == people)
    }

    @Test("A Society table's members nobody named, from before sessions, aren't moved into People")
    func unnamedTable() {
        var fixture = SessionFlowFixture()
        let people = fixture.library.orgPlayPlayers
        fixture.library.save(Self.newParty(in: fixture.campaign.id))
        fixture.library.adoptOrgPlayRecords()
        #expect(fixture.library.orgPlayPlayers == people)
    }

    @Test("A member with a player, an Org Play ID or a character number is moved in, whatever their name")
    func namedMembersMoveIn() {
        var fixture = SessionFlowFixture()
        var party = Self.newParty(in: fixture.campaign.id)
        party.members[0].playerName = "A. Player"
        party.members[1].societyID = "200009"
        party.members[2].characterNumber = "2001"
        party.members[3].name = "Valeros"
        fixture.library.save(party)
        let before = fixture.library.orgPlayPlayers.count
        fixture.library.adoptOrgPlayRecords()
        #expect(fixture.library.orgPlayPlayers.count == before + 4)
    }

    @Test("Stand-ins an earlier move-in put in People are deleted alike on every device; real people stay")
    func cleanup() throws {
        var fixture = SessionFlowFixture()
        let strays = (1...4).map { Self.movedInStandIn(PartyMember.placeholderName(number: $0)) }
        let trial = Self.movedInStandIn(Library.trialStandInName(number: 1))
        fixture.library.orgPlayPlayers += strays + [trial]
        var other = fixture.library
        let deleted = fixture.library.adoptOrgPlayRecords()
        other.adoptOrgPlayRecords()
        #expect(deleted)
        let left = fixture.library.orgPlayPlayers.filter { !$0.isDeleted }.map(\.id)
        #expect(Set(left).isDisjoint(with: (strays + [trial]).map(\.id)))
        #expect(fixture.library.orgPlayPlayers == other.orgPlayPlayers)
        let gone = try #require(fixture.library.orgPlayPlayers.first { $0.id == strays[0].id })
        #expect(gone.modifiedAt < Date(timeIntervalSinceReferenceDate: 60))
        let again = fixture.library.adoptOrgPlayRecords()
        #expect(!again)
    }

    @Test("A stand-in someone changed, seated or gave more is left in People")
    func cleanupLeavesTouchedPeople() {
        var fixture = SessionFlowFixture()
        var edited = Self.movedInStandIn("Player 1")
        edited.modifiedAt = Date()
        var named = Self.movedInStandIn("Player 2")
        named.name = "A. Player"
        var numbered = Self.movedInStandIn("Player 3")
        numbered.characters[0].characterNumber = "2001"
        var twoCharacters = Self.movedInStandIn("Player 4")
        twoCharacters.characters.append(OrgPlayCharacter(name: "Valeros", level: 1))
        let seated = Self.movedInStandIn("Player 5")
        fixture.session.seats[0].playerID = seated.id
        fixture.library.save(fixture.session)
        var noted = Self.movedInStandIn("Player 6")
        noted.notes = "Brings snacks"
        let kept = [edited, named, numbered, twoCharacters, seated, noted]
        fixture.library.orgPlayPlayers += kept
        fixture.library.adoptOrgPlayRecords()
        let live = Set(fixture.library.orgPlayPlayers.filter { !$0.isDeleted }.map(\.id))
        #expect(Set(kept.map(\.id)).isSubset(of: live))
    }

    @Test("Stand-in names: a table's unnamed members and a trial run's")
    func standInNames() {
        #expect(PartyMember.isStandInName("Player 3"))
        #expect(PartyMember.isStandInName(Library.trialStandInName(number: 2)))
        #expect(!PartyMember.isStandInName("Player"))
        #expect(!PartyMember.isStandInName("Character sheet"))
        #expect(!PartyMember.isStandInName("Valeros"))
    }

    // MARK: Helpers

    /// A fight of the scenario's first encounter run with a table, as the board starts one.
    private static func fight(of scenario: Scenario, table: Party) -> CombatSession {
        var context = SessionContext(campaignID: scenario.campaignID, encounterID: UUID(), variantLabel: "Low",
                                     name: "Trial · Low")
        context.partyID = table.id
        return CombatSession(context: context, state: CombatState())
    }

    private static func reloaded(_ library: Library) throws -> Library {
        try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(library))
    }

    /// A table as Add Party made one before sessions: four members nobody named.
    private static func newParty(in campaignID: UUID) -> Party {
        Party(campaignID: campaignID, name: "New party", level: 1,
              members: (1...4).map { PartyMember(name: PartyMember.placeholderName(number: $0)) })
    }

    /// A person a move-in made from a stand-in member, as it did before stand-ins were left out.
    private static func movedInStandIn(_ characterName: String) -> OrgPlayPlayer {
        var person = OrgPlayPlayer(name: "", societyID: "")
        person.id = OrgPlayAdoption.playerID(societyID: "", playerName: "", characterName: characterName)
        var character = OrgPlayCharacter(name: characterName, level: 1)
        character.id = OrgPlayAdoption.characterID(of: character, playerID: person.id)
        person.characters = [character]
        person.modifiedAt = OrgPlayAdoption.movedInAt
        return person
    }
}
