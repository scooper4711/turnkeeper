import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

/// A Society event whose Default GM Org Play ID is `eventGMID` (only an older version stores one, R13.4), a scenario
/// of it, and a session of that scenario, with Me (123456) playing Kyra (2003) and Navasi (2701) unless `meID` is
/// nil, and Ben (654321) in People playing Ezren (2004) and Iseph (2702).
private struct GMFixture {
    var library = Library()
    var session: OrgPlaySession

    init(eventGMID: String = "", meID: String? = "123456", game: Game = .pathfinder) {
        var event = Campaign(name: "Event", game: game, isSociety: true)
        event.defaultGMID = eventGMID
        event.eventID = "12345"
        library.save(event)
        let scenario = Scenario(campaignID: event.id, name: "#7-22", variantLabels: [])
        library.save(scenario)
        if let meID {
            var me = OrgPlayPlayer.gm(societyID: meID)
            me.characters = [Self.character("Kyra", "2003"), Self.character("Navasi", "2701"),
                             Self.character("Unnumbered", "")]
            library.save(me)
        }
        var ben = OrgPlayPlayer(name: "Ben", societyID: "654321")
        ben.characters = [Self.character("Ezren", "2004"), Self.character("Iseph", "2702")]
        library.save(ben)
        session = OrgPlaySession(campaignID: event.id, scenarioID: scenario.id, day: "2026-12-14")
        library.save(session)
    }

    static func character(_ name: String, _ number: String) -> OrgPlayCharacter {
        var character = OrgPlayCharacter(name: name, level: 3)
        character.characterNumber = number
        return character
    }

    var rule: SessionGMRule { library.gmRule(of: session) }

    mutating func choose(_ choice: SessionGMChoice) {
        session.choose(choice, by: rule)
        library.save(session)
    }

    func draft() throws -> ReportDraft { try #require(library.reportDraft(for: session)) }

    mutating func keep(_ draft: ReportDraft) {
        library.keepEdits(of: draft, onOrgPlaySession: session.id)
        session = library.orgPlaySessions.first { $0.id == session.id } ?? session
    }
}

@Suite("Org Play sessions: the GM is Me or another GM")
struct SessionGMChoiceTests {
    @Test("A session starts on Me; only an older version's event ID naming someone else starts on another GM")
    func startsFromTheEvent() throws {
        for eventGMID in ["", "123456"] {
            let fixture = GMFixture(eventGMID: eventGMID)
            #expect(fixture.session.gmChoice(by: fixture.rule) == .me)
            #expect(try fixture.draft().gmChoice(by: fixture.rule) == .me)
        }
        let other = GMFixture(eventGMID: "654321")
        #expect(other.session.gmChoice(by: other.rule) == .anotherGM)
        #expect(other.session.reportingSocietyID(by: other.rule) == "654321")
        #expect(try other.draft().gmChoice(by: other.rule) == .anotherGM)
    }

    @Test("An override with Me's own ID is Me; any other is another GM")
    func override() {
        var fixture = GMFixture(eventGMID: "654321")
        fixture.session.reportFor(gmSocietyID: "123456")
        #expect(fixture.session.gmChoice(by: fixture.rule) == .me)
        fixture.session.reportFor(gmSocietyID: "234567")
        #expect(fixture.session.gmChoice(by: fixture.rule) == .anotherGM)
    }

    @Test("Choosing Me clears another GM and the credit, and needs no override where the event names no one else")
    func chooseMeWithoutOverride() {
        var fixture = GMFixture()
        fixture.session.reportFor(gmSocietyID: "234567")
        fixture.session.creditCharacterNumber = "2005"
        fixture.choose(.me)
        #expect(fixture.session.gmOverride == nil && fixture.session.creditCharacterNumber.isEmpty)
        #expect(fixture.session.gmChoice(by: fixture.rule) == .me)
    }

    @Test("Choosing Me where the event names another GM stores Me's own ID, which reads as Me everywhere")
    func chooseMeOverEventsGM() throws {
        var fixture = GMFixture(eventGMID: "654321")
        fixture.session.creditCharacterNumber = "2010"
        fixture.choose(.me)
        #expect(fixture.session.gmOverride?.societyID == "123456" && fixture.session.creditCharacterNumber.isEmpty)
        #expect(fixture.session.gmChoice(by: fixture.rule) == .me)
        let me = try #require(fixture.library.me)
        #expect(fixture.session.isGMed(by: me, eventGMID: "654321"))
        let draft = try fixture.draft()
        #expect(draft.gmSocietyID == "123456" && draft.sessionGMNote(meID: "123456") == "Me as GM.")
    }

    @Test("Choosing another GM clears my credit and starts from the event's other GM, else from nothing")
    func chooseAnotherGM() {
        var named = GMFixture(eventGMID: "654321")
        named.session.reportFor(gmSocietyID: "123456")
        named.session.creditCharacterNumber = "2003"
        named.choose(.anotherGM)
        #expect(named.session.gmOverride == nil && named.session.creditCharacterNumber.isEmpty)
        #expect(named.session.reportingSocietyID(by: named.rule) == "654321")
        var plain = GMFixture()
        plain.session.creditCharacterNumber = "2003"
        plain.choose(.anotherGM)
        #expect(plain.session.gmOverride == nil && plain.session.creditCharacterNumber.isEmpty)
        #expect(plain.rule.societyID(choosing: .anotherGM).isEmpty)
    }

    @Test("An ID typed for another GM is stored unless it is the default one, which reads the same without")
    func typedID() {
        var fixture = GMFixture(eventGMID: "654321")
        fixture.session.reportFor(gmSocietyID: "234567", by: fixture.rule)
        #expect(fixture.session.gmOverride?.societyID == "234567")
        fixture.session.reportFor(gmSocietyID: "654321", by: fixture.rule)
        #expect(fixture.session.gmOverride == nil)
        fixture.session.reportFor(gmSocietyID: "123456", by: fixture.rule)
        #expect(fixture.session.gmChoice(by: fixture.rule) == .me)
    }

    @Test("Without an Org Play ID for Me, Me can't be chosen where the event names another GM")
    func meWithoutID() throws {
        for meID: String? in [nil, ""] {
            var fixture = GMFixture(eventGMID: "654321", meID: meID)
            #expect(!fixture.rule.canChooseMe)
            #expect(fixture.session.gmChoice(by: fixture.rule) == .anotherGM)
            fixture.session.creditCharacterNumber = "2010"
            fixture.choose(.me)
            #expect(fixture.session.gmOverride == nil && fixture.session.creditCharacterNumber == "2010")
            var draft = try fixture.draft()
            draft.choose(.me, by: fixture.rule)
            #expect(draft.gmSocietyID == "654321")
        }
        let plain = GMFixture(meID: "")
        #expect(plain.rule.canChooseMe && plain.session.gmChoice(by: plain.rule) == .me)
    }

    @Test("The sheet chooses as the page does, and what it keeps reads the same on the session")
    func sheetChoosesAlike() throws {
        var fixture = GMFixture(eventGMID: "654321")
        var draft = try fixture.draft()
        draft.gmCharacterNumber = "2010"
        draft.choose(.me, by: fixture.rule)
        #expect(draft.gmSocietyID == "123456" && draft.gmCharacterNumber.isEmpty)
        draft.gmCharacterNumber = "2003"
        fixture.keep(draft)
        #expect(fixture.session.gmChoice(by: fixture.rule) == .me && fixture.session.creditCharacterNumber == "2003")
        draft.choose(.anotherGM, by: fixture.rule)
        #expect(draft.gmSocietyID == "654321" && draft.gmCharacterNumber.isEmpty)
        fixture.keep(draft)
        #expect(fixture.session.gmOverride == nil && fixture.session.gmChoice(by: fixture.rule) == .anotherGM)
    }

    @Test("A sheet with no GM typed for another GM reads as another GM, and Me again once chosen")
    func sheetAnotherGMEmpty() throws {
        let fixture = GMFixture()
        var draft = try fixture.draft()
        draft.choose(.anotherGM, by: fixture.rule)
        #expect(draft.gmSocietyID.isEmpty && draft.gmChoice(by: fixture.rule) == .anotherGM)
        draft.choose(.me, by: fixture.rule)
        #expect(draft.gmSocietyID == "123456" && draft.gmChoice(by: fixture.rule) == .me)
    }

    @Test("Me's credit choices are Me's numbered characters of the session's game; another number is typed")
    func creditCharacters() {
        let pathfinder = GMFixture()
        let names = pathfinder.library.gmCreditCharacters(of: pathfinder.session).map(\.name)
        #expect(names == ["Kyra"])
        let starfinder = GMFixture(game: .starfinder)
        let offered = starfinder.library.gmCreditCharacters(of: starfinder.session)
        #expect(offered.map(\.name) == ["Navasi"])
        #expect(!SessionGMRule.isTyped(credit: "2701", among: offered))
        #expect(SessionGMRule.isTyped(credit: "2702", among: offered))
        #expect(!SessionGMRule.isTyped(credit: "", among: offered))
        let nobody = GMFixture(meID: nil)
        #expect(nobody.library.gmCreditCharacters(of: nobody.session).isEmpty)
    }
}

@Suite("Org Play sessions: another GM picked from People")
struct SessionGMPeopleTests {
    @Test("People offers everyone with an Org Play ID as another GM, but Me, the deleted and those without one")
    func peopleOffered() throws {
        var fixture = GMFixture()
        fixture.library.save(OrgPlayPlayer(name: "Anna"))
        var gone = OrgPlayPlayer(name: "Gone", societyID: "345678")
        gone.deletedAt = Date()
        fixture.library.save(gone)
        #expect(fixture.library.gmPeople.map(\.name) == ["Ben"])
        #expect(fixture.library.gmPerson(societyID: " 654321 ")?.name == "Ben")
        #expect(fixture.library.gmPerson(societyID: "123456") == nil)
        #expect(fixture.library.gmPerson(societyID: "345678") == nil)
        #expect(fixture.library.gmPerson(societyID: "") == nil)
    }

    @Test("Another GM's credit choices are that person's numbered characters of the session's game")
    func personCredits() throws {
        let fixture = GMFixture()
        let ben = try #require(fixture.library.gmPerson(societyID: "654321"))
        #expect(fixture.library.creditCharacters(of: ben, in: fixture.session).map(\.name) == ["Ezren"])
        #expect(fixture.library.creditCharacters(of: nil, in: fixture.session).isEmpty)
        let starfinder = GMFixture(game: .starfinder)
        #expect(starfinder.library.creditCharacters(of: ben, in: starfinder.session).map(\.name) == ["Iseph"])
    }

    @Test("Picking a person on the page reports under their ID and name, and clears the credit")
    func pickOnThePage() throws {
        var fixture = GMFixture()
        let ben = try #require(fixture.library.gmPerson(societyID: "654321"))
        fixture.session.creditCharacterNumber = "2003"
        fixture.session.reportFor(gm: ben, by: fixture.rule)
        #expect(fixture.session.gmOverride == SessionGM(societyID: "654321", name: "Ben"))
        #expect(fixture.session.creditCharacterNumber.isEmpty)
        #expect(fixture.session.gmChoice(by: fixture.rule) == .anotherGM)
        let draft = try fixture.draft()
        #expect(draft.gmSocietyID == "654321")
    }

    @Test("A name already kept for the other GM, such as paizo.com's, stays when the same person is picked")
    func keepsAName() throws {
        var fixture = GMFixture()
        let ben = try #require(fixture.library.gmPerson(societyID: "654321"))
        fixture.session.gmOverride = SessionGM(societyID: "654321", name: "Benjamin B.")
        fixture.session.reportFor(gm: ben, by: fixture.rule)
        #expect(fixture.session.gmOverride?.name == "Benjamin B.")
        var unnamed = OrgPlayPlayer(name: "", societyID: "765432")
        unnamed.id = UUID()
        fixture.session.reportFor(gm: unnamed, by: fixture.rule)
        #expect(fixture.session.gmOverride == SessionGM(societyID: "765432"))
    }

    @Test("Picking a person in the sheet keeps their ID and name on the session; a typed stranger has no name")
    func pickInTheSheet() throws {
        var fixture = GMFixture()
        let ben = try #require(fixture.library.gmPerson(societyID: "654321"))
        var draft = try fixture.draft()
        draft.gmCharacterNumber = "2003"
        draft.reportFor(gm: ben)
        #expect(draft.gmSocietyID == "654321" && draft.gmCharacterNumber.isEmpty)
        draft.gmCharacterNumber = "2004"
        fixture.keep(draft)
        #expect(fixture.session.gmOverride == SessionGM(societyID: "654321", name: "Ben"))
        #expect(fixture.session.creditCharacterNumber == "2004")
        var typed = try fixture.draft()
        typed.gmSocietyID = "765432"
        fixture.keep(typed)
        #expect(fixture.session.gmOverride == SessionGM(societyID: "765432"))
    }
}
