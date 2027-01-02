import Bestiary
import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

/// A Society event with a low-tier scenario (levels 1–4) and a session of four seats: Valeros (3), Kyra (3) and
/// Merisiel (4), each a person in People, and someone playing the iconic Ezren, without an Org Play ID yet.
struct SessionFlowFixture {
    var library = Library()
    var campaign = Campaign(name: "Uppsala Society Play", game: .pathfinder)
    var scenario: Scenario
    var session: OrgPlaySession

    init(game: Game = .pathfinder) {
        campaign.game = game
        campaign.eventID = "7654321"
        campaign.defaultGMID = "123456"
        let scheme: VariantScheme = game == .pathfinder ? .challengePointsLowTier : .easierBaseHarder
        scenario = Scenario(campaignID: campaign.id, name: "#6-04: An Enkindled Carnival", variantLabels: scheme.labels)
        scenario.levelRange = "1–4"
        session = OrgPlaySession(campaignID: campaign.id, scenarioID: scenario.id, day: "2026-12-04")
        library.save(campaign)
        library.save(scenario)
        var me = OrgPlayPlayer(name: "A. Player", societyID: "123456")
        me.isMe = true
        library.save(me)
        session.seats = [seat("Valeros", level: 3, number: "200001"), seat("Kyra", level: 3, number: "200002"),
                         seat("Merisiel", level: 4, number: "200003"), pregenSeat()]
        library.save(session)
    }

    private mutating func seat(_ name: String, level: Int, number: String) -> Seat {
        var character = OrgPlayCharacter(name: name, level: level)
        character.characterNumber = "\(number.suffix(1))001"
        character.maxHitPoints = 30
        character.link = CharacterLink(source: .demiplane, characterID: "c-\(name)", game: .pathfinder)
        var person = OrgPlayPlayer(name: "Player \(name)", societyID: number)
        person.characters = [character]
        library.save(person)
        return Seat(player: person, character: character)
    }

    private mutating func pregenSeat() -> Seat {
        var character = OrgPlayCharacter(name: "Ezren", level: 3)
        character.link = CharacterLink(source: .pregen, characterID: "ezren", game: .pathfinder)
        var person = OrgPlayPlayer(name: "")
        person.characters = [character]
        library.save(person)
        return Seat(player: person, character: character)
    }

    var stored: OrgPlaySession { library.orgPlaySessions.first { $0.id == session.id } ?? session }

    /// A fight for the session's event, of an encounter (a new ID unless given), saved, and its ID.
    mutating func fight(finished: Bool = false, encounterID: UUID = UUID()) -> UUID {
        var context = SessionContext(campaignID: campaign.id, encounterID: encounterID, variantLabel: "Base",
                                     name: "A")
        context.partyID = session.tableID
        var fight = CombatSession(context: context, state: CombatState())
        if finished { fight.finishedAt = Date() }
        library.save(fight)
        return fight.id
    }
}

@Suite("Org Play sessions: the seats as a table")
struct OrgPlaySessionTableTests {
    @Test("Each seat is a member with its character's sheet, link and max HP")
    func members() throws {
        let fixture = SessionFlowFixture()
        let table = fixture.library.table(for: fixture.session)
        #expect(table.members.map(\.name) == ["Valeros", "Kyra", "Merisiel", "Ezren"])
        #expect(table.members.map(\.id) == fixture.session.seats.map(\.id))
        #expect(table.members.map(\.level) == [3, 3, 4, 3])
        #expect(table.seating == table.members.map(\.id))
        let valeros = table.members[0]
        #expect(valeros.playerName == "Player Valeros" && valeros.societyID == "200001")
        #expect(valeros.characterNumber == "1001" && valeros.maxHitPoints == 30)
        #expect(valeros.link?.characterID == "c-Valeros")
        #expect(table.members[3].isTableBuddy)
    }

    @Test("The table's ID is the same each time, and its level the most common seat level")
    func stableTable() {
        let fixture = SessionFlowFixture()
        let first = fixture.library.table(for: fixture.session)
        #expect(first.id == fixture.library.table(for: fixture.session).id && first.id == fixture.session.tableID)
        #expect(first.level == 3 && first.campaignID == fixture.campaign.id)
        #expect(first.name == "#6-04: An Enkindled Carnival, 2026-12-04")
        #expect(Library.commonLevel(of: [5, 4, 5, 4]) == 4)
        #expect(Library.commonLevel(of: []) == nil)
    }

    @Test("A seat whose character is gone from People still sits, without a sheet")
    func missingCharacter() {
        var fixture = SessionFlowFixture()
        fixture.session.seats[0].characterID = UUID()
        let member = fixture.library.table(for: fixture.session).members[0]
        #expect(member.name == "Valeros" && member.link == nil && member.maxHitPoints == nil)
    }

    @Test("A seat whose person was merged away finds the sheet by Org Play ID and number, else by name")
    func mergedAwayPerson() throws {
        var fixture = SessionFlowFixture()
        let seat = fixture.session.seats[0]
        var other = OrgPlayPlayer(name: "Valeros's player", societyID: seat.societyID)
        var copy = try #require(fixture.library.seatedCharacter(seat))
        copy.id = UUID()
        copy.name = "valeros"
        copy.maxHitPoints = 41
        other.characters = [copy]
        fixture.library.save(other)
        fixture.library.deleteOrgPlayPlayer(seat.playerID)
        #expect(fixture.library.table(for: fixture.session).members[0].maxHitPoints == 41)
        fixture.session.seats[0].characterNumber = ""
        #expect(fixture.library.table(for: fixture.session).members[0].maxHitPoints == 41)
        fixture.session.seats[0].characterName = "Seoni"
        #expect(fixture.library.table(for: fixture.session).members[0].maxHitPoints == nil)
        fixture.session.seats[0].societyID = ""
        #expect(fixture.library.seatedCharacter(fixture.session.seats[0]) == nil)
    }

    @Test("An empty session plays at the scenario's lowest level")
    func emptySession() {
        var fixture = SessionFlowFixture()
        fixture.session.seats = []
        #expect(fixture.library.table(for: fixture.session).level == 1)
        fixture.session.scenarioID = UUID()
        #expect(fixture.library.table(for: fixture.session).level == 1)
    }
}

@Suite("Org Play sessions: difficulty")
struct OrgPlaySessionDifficultyTests {
    @Test("The seated levels give the CP and the band they pick")
    func challengePoints() throws {
        let fixture = SessionFlowFixture()
        let pick = try #require(fixture.library.challengePoints(of: fixture.session))
        #expect(pick.points == 4 + 4 + 6 + 4 && pick.pointsText == "18 CP")
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == "16–18 CP")
        #expect(fixture.library.difficulty(of: fixture.session) == "16–18 CP")
    }

    @Test("Starfinder picks Easier, Base or Harder")
    func starfinder() {
        let fixture = SessionFlowFixture(game: .starfinder)
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == "Base")
    }

    @Test("Points outside every band pick the nearest band")
    func outsideBands() {
        var fixture = SessionFlowFixture()
        fixture.session.seats = [fixture.session.seats[0]]
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == "8–9 CP")
        fixture.session.seats = Array(repeating: fixture.session.seats[0], count: 8)
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == "16–18 CP")
        #expect(Library.nearestBand(to: 3, among: ["Standard"]) == nil)
    }

    @Test("The GM's difficulty wins while the scenario still has it")
    func chosen() {
        var fixture = SessionFlowFixture()
        fixture.session.difficulty = "12–13 CP"
        #expect(fixture.library.difficulty(of: fixture.session) == "12–13 CP")
        fixture.session.difficulty = "Harder"
        #expect(fixture.library.difficulty(of: fixture.session) == "16–18 CP")
    }

    @Test("Without seats or points the base difficulty, and without a scenario none")
    func fallbacks() {
        var fixture = SessionFlowFixture()
        fixture.session.seats = []
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == "8–9 CP")
        #expect(fixture.library.challengePoints(of: fixture.session) == nil)
        fixture.library.deleteScenario(fixture.scenario.id)
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == nil)
        #expect(fixture.library.difficulty(of: fixture.session) == nil)
        #expect(fixture.library.challengePoints(of: fixture.session) == nil)
    }
}

@Suite("Org Play sessions: fights and steps")
struct OrgPlaySessionStepTests {
    @Test("A fight is recorded once, and listed in progress or finished")
    func fights() {
        var fixture = SessionFlowFixture()
        let running = fixture.fight()
        let over = fixture.fight(finished: true)
        let trial = fixture.fight()
        fixture.library.addFight(running, toOrgPlaySession: fixture.session.id)
        fixture.library.addFight(over, toOrgPlaySession: fixture.session.id)
        fixture.library.addFight(running, toOrgPlaySession: fixture.session.id)
        #expect(fixture.stored.fightIDs == [running, over])
        let fights = fixture.library.fights(of: fixture.stored)
        #expect(fights.inProgress.map(\.id) == [running] && fights.finished.map(\.id) == [over] && !fights.isEmpty)
        #expect(fixture.library.otherFights(in: fixture.campaign.id).map(\.id) == [trial])
    }

    @Test("Deleting a session with its fights leaves other fights alone")
    func deletingWithFights() {
        var fixture = SessionFlowFixture()
        let running = fixture.fight()
        let over = fixture.fight(finished: true)
        let trial = fixture.fight()
        fixture.library.addFight(running, toOrgPlaySession: fixture.session.id)
        fixture.library.addFight(over, toOrgPlaySession: fixture.session.id)
        fixture.library.deleteOrgPlaySessionAndFights(fixture.session.id)
        #expect(fixture.stored.isDeleted)
        #expect(fixture.library.sessions(in: fixture.campaign.id).map(\.id) == [trial])
        fixture.library.deleteOrgPlaySessionAndFights(UUID())
        #expect(fixture.library.sessions(in: fixture.campaign.id).count == 1)
    }

    @Test("A deleted session's fights are other fights")
    func deletedSessionFights() {
        var fixture = SessionFlowFixture()
        let fight = fixture.fight()
        fixture.library.addFight(fight, toOrgPlaySession: fixture.session.id)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        #expect(fixture.library.otherFights(in: fixture.campaign.id).map(\.id) == [fight])
        fixture.library.addFight(UUID(), toOrgPlaySession: fixture.session.id)
        #expect(fixture.stored.fightIDs == [fight])
    }

    @Test("Wrap up and Handed to HQ keep their first time, and the fights")
    func wrapUpAndHandIn() {
        var fixture = SessionFlowFixture()
        let fight = fixture.fight()
        fixture.library.addFight(fight, toOrgPlaySession: fixture.session.id)
        let first = Date(timeIntervalSince1970: 1_000)
        fixture.library.wrapUp(orgPlaySession: fixture.session.id, at: first)
        fixture.library.wrapUp(orgPlaySession: fixture.session.id, at: Date())
        #expect(fixture.stored.wrappedUpAt == first && fixture.stored.step == .toReport)
        fixture.library.handIn(orgPlaySession: fixture.session.id, at: first)
        fixture.library.handIn(orgPlaySession: fixture.session.id, at: Date())
        #expect(fixture.stored.handedInAt == first && fixture.stored.step == .handedIn)
        #expect(fixture.library.fights(of: fixture.stored).inProgress.count == 1)
    }

    @Test("Reporting deletes the session's fights and no other's")
    func reported() throws {
        var fixture = SessionFlowFixture()
        let running = fixture.fight()
        let over = fixture.fight(finished: true)
        let elsewhere = fixture.fight()
        fixture.library.addFight(running, toOrgPlaySession: fixture.session.id)
        fixture.library.addFight(over, toOrgPlaySession: fixture.session.id)
        let draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        let report = draft.report()
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        #expect(fixture.stored.reportID == report.id && fixture.stored.step == .reported)
        #expect(fixture.stored.wrappedUpAt == report.reportedAt)
        #expect(fixture.library.reports.map(\.id) == [report.id])
        #expect(fixture.library.fights(of: fixture.stored).isEmpty)
        #expect(fixture.library.otherFights(in: fixture.campaign.id).map(\.id) == [elsewhere])
        fixture.library.markReported(orgPlaySession: UUID(), with: report)
        #expect(fixture.library.reports.count == 1)
    }

    @Test("A report sent while its session was deleted elsewhere is still kept, and moves in again")
    func reportOfAGoneSession() throws {
        var fixture = SessionFlowFixture()
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        let report = draft.report(at: Date(), timeZone: .gmt)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        #expect(fixture.library.reports.map(\.id) == [report.id])
        fixture.library.adoptOrgPlayRecords()
        #expect(fixture.library.orgPlaySessions.contains { $0.reportID == report.id && !$0.isDeleted })
    }

    @Test("Reporting a session again deletes its earlier report, so a move-in builds no twin")
    func reportedAgain() throws {
        var fixture = SessionFlowFixture()
        let draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        let first = draft.report()
        let second = draft.report()
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: first)
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: first)
        #expect(fixture.library.reports.allSatisfy { !$0.isDeleted })
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: second)
        #expect(fixture.stored.reportID == second.id)
        #expect(fixture.library.reports.filter { !$0.isDeleted }.map(\.id) == [second.id])
        fixture.library.adoptOrgPlayRecords()
        #expect(fixture.library.orgPlaySessions.filter { !$0.isDeleted }.map(\.id) == [fixture.session.id])
    }

    @Test("Removing a table's reports takes them off its session")
    func forgetReports() throws {
        var fixture = SessionFlowFixture()
        let report = try #require(fixture.library.reportDraft(for: fixture.stored)).report()
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        fixture.library.forgetReports(scenarioID: fixture.scenario.id, partyID: fixture.session.tableID)
        #expect(fixture.stored.reportID == nil && fixture.stored.step == .toReport)
        #expect(fixture.library.reports.allSatisfy { $0.isDeleted })
    }
}
