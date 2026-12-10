import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: moving in")
struct OrgPlayAdoptionTests {
    /// The report fixture's event, scenario and Friday table, with one report of it by the default GM.
    private func library(gmID: String = "123456") -> Library {
        let fixture = ReportFixture()
        var draft = fixture.draft
        draft.gmSocietyID = gmID
        draft.gmCharacterNumber = "2001"
        draft.flags["B"] = true
        draft.tableReputation = 2
        draft.players[1].usesReplay = true
        var library = Library()
        library.save(fixture.campaign)
        library.save(fixture.scenario)
        library.save(fixture.party)
        library.save(draft.report(at: ReportFixture.date, timeZone: ReportFixture.timeZone))
        return library
    }

    private func person(_ societyID: String, in library: Library) -> OrgPlayPlayer? {
        library.orgPlayPlayers.first { $0.societyID == societyID }
    }

    @Test("A report gets a Reported session with its outcome and a seat for each reported player")
    func reportAdopted() throws {
        var library = library()
        let report = library.reports[0]
        let made = library.adoptOrgPlayRecords()
        #expect(made)
        let session = try #require(library.orgPlaySessions.first)
        #expect(session.step == .reported && session.reportID == report.id)
        #expect(session.scenarioID == report.scenarioID && session.campaignID == library.campaigns[0].id)
        #expect(session.day == "2026-12-04" && session.creditCharacterNumber == "2001")
        #expect(session.outcome.flags.letters == "B" && session.outcome.tableReputation == 2)
        #expect(session.gmOverride == nil)
        #expect(session.seats.map(\.characterName) == ["Valeros", "Kyra", "Merisiel"])
        #expect(session.seats.map(\.usesReplay) == [false, true, false])
        #expect(session.seats.allSatisfy { $0.level == 3 })
        let kyra = try #require(person("200001", in: library))
        #expect(session.seats[1].playerID == kyra.id && kyra.lastSeatedAt == report.reportedAt)
        #expect(library.reports == [report])
    }

    @Test("A person People already has by Org Play ID is seated and left as they were, not made again")
    func existingPersonByID() throws {
        var library = library()
        let member = library.parties[0].members[1]
        var anna = OrgPlayPlayer(name: "Anna", societyID: member.societyID)
        var kyra = OrgPlayCharacter(name: member.name, level: 9)
        kyra.characterNumber = member.characterNumber
        anna.characters = [kyra]
        library.save(anna)
        let stored = try #require(library.orgPlayPlayers.first)
        library.adoptOrgPlayRecords()
        #expect(library.orgPlayPlayers.filter { $0.societyID == member.societyID } == [stored])
        let session = try #require(library.orgPlaySessions.first)
        #expect(session.seats[1].playerID == anna.id && session.seats[1].characterID == kyra.id)
        #expect(library.seatedCharacter(session.seats[1])?.level == 9)
    }

    @Test("A report by another GM keeps that GM on its session")
    func otherGM() throws {
        var library = library(gmID: "654321")
        library.reports[0].keepNames(gm: "A. Host", players: [])
        library.adoptOrgPlayRecords()
        #expect(library.orgPlaySessions.first?.gmOverride == SessionGM(societyID: "654321", name: "A. Host"))
    }

    @Test("The Default GM ID becomes Me as GM's and stays on the event")
    func me() throws {
        var library = library()
        let campaigns = library.campaigns
        library.adoptOrgPlayRecords()
        let me = try #require(library.me)
        #expect(me.id == OrgPlayPlayer.meID && me.societyID == "123456")
        #expect(library.campaigns == campaigns)
        var noDefault = Library()
        noDefault.save(Campaign(name: "PFS", game: .pathfinder))
        let made = noDefault.adoptOrgPlayRecords()
        #expect(!made)
        #expect(noDefault.me == nil)
    }

    @Test("Table members become one person per Org Play ID, and the tables stay as they were")
    func tablesCopied() throws {
        var library = library()
        var saturday = Party(campaignID: library.campaigns[0].id, name: "Saturday", level: 5)
        var lem = PartyMember(name: "Lem")
        lem.societyID = "200001"
        lem.characterNumber = "2009"
        lem.playerName = "Anna"
        var kyra = library.parties[0].members[1]
        kyra.id = UUID()
        saturday.members = [lem, kyra]
        library.save(saturday)
        let parties = library.parties
        library.adoptOrgPlayRecords()
        #expect(library.parties == parties)
        let anna = try #require(person("200001", in: library))
        #expect(anna.name == "Anna")
        #expect(Set(anna.characters.map(\.name)) == ["Kyra", "Lem"])
        #expect(anna.campaignIDs == [library.campaigns[0].id])
        #expect(Set(library.orgPlayPlayers.map(\.societyID)) == ["123456", "200000", "200001", "200002", "200003"])
    }

    @Test("Without an ID, a person is their player name and character; a pregen without one isn't copied")
    func unnumbered() {
        var library = Library()
        let event = Campaign(name: "Thursday PFS", game: .pathfinder)
        library.save(event)
        var buddy = PartyMember(name: "Ezren")
        buddy.link = CharacterLink(source: .pregen, characterID: "ezren", game: .pathfinder, revision: "")
        var ben = PartyMember(name: "Valeros")
        ben.playerName = "Ben"
        var benAgain = ben
        benAgain.id = UUID()
        benAgain.playerName = " Ben "
        library.save(Party(campaignID: event.id, name: "Thursday", level: 2, members: [buddy, ben]))
        library.save(Party(campaignID: event.id, name: "Second table", level: 2, members: [benAgain]))
        library.adoptOrgPlayRecords()
        #expect(library.orgPlayPlayers.map(\.name) == ["Ben"])
        #expect(library.orgPlayPlayers.first?.characters.map(\.name) == ["Valeros"])
    }

    @Test("A home campaign's table isn't copied")
    func homeCampaign() {
        var library = Library()
        let home = Campaign(name: "Abomination Vaults", game: .pathfinder, isSociety: false)
        library.save(home)
        library.save(Party(campaignID: home.id, name: "Party", level: 2, members: [PartyMember(name: "Kyra")]))
        let made = library.adoptOrgPlayRecords()
        #expect(!made)
    }

    @Test("Moving in again makes nothing, and a removed record isn't made again")
    func idempotent() {
        var library = library()
        library.adoptOrgPlayRecords()
        let moved = library
        let madeAgain = library.adoptOrgPlayRecords()
        #expect(!madeAgain)
        #expect(library == moved)
        library.deleteOrgPlaySession(library.orgPlaySessions[0].id)
        library.deleteOrgPlayPlayer(library.orgPlayPlayers[0].id)
        let madeAfterRemoval = library.adoptOrgPlayRecords()
        #expect(!madeAfterRemoval)
        #expect(library.orgPlaySessions.count == 1 && library.orgPlayPlayers.count == moved.orgPlayPlayers.count)
    }

    @Test("A person already in People isn't changed by a table edited later")
    func existingPersonKept() throws {
        var library = library()
        library.adoptOrgPlayRecords()
        let kyra = try #require(person("200001", in: library))
        var party = library.parties[0]
        var newcomer = PartyMember(name: "Seelah")
        newcomer.societyID = "200001"
        newcomer.characterNumber = "2010"
        party.members.append(newcomer)
        library.save(party)
        library.adoptOrgPlayRecords()
        #expect(person("200001", in: library) == kyra)
    }

    @Test("A report that a session already points to gets no second session")
    func reportWithSession() {
        var library = library()
        var session = OrgPlaySession(campaignID: library.campaigns[0].id, scenarioID: library.scenarios[0].id,
                                     day: "2026-12-04")
        session.reportID = library.reports[0].id
        library.save(session)
        library.deleteOrgPlaySession(session.id)
        library.adoptOrgPlayRecords()
        #expect(library.orgPlaySessions.map(\.id) == [session.id])
    }

    @Test("A moved-in session starts when its report was made")
    func createdAt() {
        var library = library()
        library.adoptOrgPlayRecords()
        #expect(library.orgPlaySessions.first?.createdAt == library.reports[0].reportedAt)
    }

    @Test("Two devices moving in on their own make the same records, which merge without conflict")
    func sameOnEveryDevice() throws {
        let original = library()
        var mac = try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(original))
        var ipad = try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(original))
        mac.adoptOrgPlayRecords()
        ipad.adoptOrgPlayRecords()
        #expect(try mac.orgPlayPlayers.map { try $0.contentDigest() }
                == ipad.orgPlayPlayers.map { try $0.contentDigest() })
        #expect(try mac.orgPlaySessions.map { try $0.contentDigest() }
                == ipad.orgPlaySessions.map { try $0.contentDigest() })
        let summary = LibraryMerger.merge(ipad, into: &mac)
        #expect(summary.conflicts == 0 && summary.added == 0)
        #expect(mac.orgPlayPlayers.count == ipad.orgPlayPlayers.count)
    }

    @Test("A report whose table is gone seats at the scenario's lowest level; one whose scenario is gone gets none")
    func missingSources() {
        var library = library()
        var scenario = library.scenarios[0]
        scenario.levelRange = "5–8"
        library.save(scenario)
        library.deleteParty(library.parties[0].id)
        library.adoptOrgPlayRecords()
        #expect(library.orgPlaySessions.first?.seats.map(\.level) == [5, 5, 5])
        var gone = self.library()
        gone.deleteScenario(gone.scenarios[0].id)
        gone.adoptOrgPlayRecords()
        #expect(gone.orgPlaySessions.isEmpty)
    }
}
