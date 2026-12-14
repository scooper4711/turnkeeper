import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: reporting")
struct OrgPlaySessionReportTests {
    private let timeZone = TimeZone(identifier: "Europe/Stockholm") ?? .gmt

    private func recorded() -> SessionFlowFixture {
        var fixture = SessionFlowFixture()
        fixture.session.creditCharacterNumber = "2001"
        fixture.session.outcome.flags["C"] = true
        fixture.session.outcome.tableReputation = 2
        fixture.session.seats[1].isSlowTrack = true
        fixture.session.seats[2].died = true
        fixture.session.seats[0].usesReplay = true
        fixture.library.save(fixture.session)
        return fixture
    }

    @Test("The draft is filled in from the session, with Me as GM; a person on an iconic is reported")
    func draft() throws {
        let fixture = recorded()
        let draft = try #require(fixture.library.reportDraft(for: fixture.stored, timeZone: timeZone))
        #expect(draft.players.map(\.name) == ["Valeros", "Kyra", "Merisiel", "Ezren"])
        #expect(draft.players.map(\.id) == fixture.session.seats.map(\.id))
        #expect(draft.players.map(\.isSlowTrack) == [false, true, false, false])
        #expect(draft.players.map(\.usesReplay) == [true, false, false, false])
        #expect(draft.players.map(\.died) == [false, false, true, false])
        #expect(draft.gmSocietyID == "123456" && draft.defaultGMID == "123456" && draft.gmCharacterNumber == "2001")
        #expect(draft.flags.letters == "C" && draft.tableReputation == 2)
        #expect(draft.partyID == fixture.session.tableID)
        #expect(ReportDraft.day(draft.date, timeZone: timeZone) == "2026-12-04")
        #expect(draft.report(timeZone: timeZone).partyID == fixture.session.tableID)
    }

    @Test("A pregen with an Org Play ID is a player's character and is reported")
    func pregenWithID() throws {
        var fixture = SessionFlowFixture()
        fixture.session.seats[3].societyID = "200004"
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.players.map(\.name).last == "Ezren")
    }

    @Test("An override reports for another GM; one with Me's ID is Me")
    func override() throws {
        var fixture = SessionFlowFixture()
        fixture.session.gmOverride = SessionGM(societyID: "654321")
        #expect(fixture.library.reportDraft(for: fixture.session)?.gmSocietyID == "654321")
        fixture.session.gmOverride = SessionGM(societyID: "123456")
        #expect(fixture.library.reportDraft(for: fixture.session)?.gmSocietyID == "123456")
    }

    @Test("The event's own Default GM ID reports, with or without Me as GM; an event without one reports from Me")
    func eventGM() throws {
        var fixture = SessionFlowFixture()
        fixture.campaign.defaultGMID = "654321"
        fixture.library.save(fixture.campaign)
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.gmSocietyID == "654321" && draft.defaultGMID == "654321")
        fixture.session.gmOverride = SessionGM(societyID: "123456")
        #expect(fixture.library.reportDraft(for: fixture.session)?.gmSocietyID == "123456")
        fixture.session.gmOverride = nil
        fixture.library.orgPlayPlayers.removeAll(where: \.isMe)
        #expect(fixture.library.reportDraft(for: fixture.session)?.gmSocietyID == "654321")
    }

    @Test("An event without a Default GM ID reports from Me as GM, and from no one without Me")
    func eventWithoutGM() throws {
        var fixture = SessionFlowFixture()
        fixture.campaign.defaultGMID = ""
        fixture.library.save(fixture.campaign)
        #expect(fixture.library.reportDraft(for: fixture.session)?.gmSocietyID == "123456")
        fixture.library.orgPlayPlayers.removeAll(where: \.isMe)
        #expect(fixture.library.reportDraft(for: fixture.session)?.gmSocietyID.isEmpty == true)
    }

    @Test("No draft once the event or the scenario is gone")
    func gone() {
        var fixture = SessionFlowFixture()
        fixture.library.deleteScenario(fixture.scenario.id)
        #expect(fixture.library.reportDraft(for: fixture.session) == nil)
        #expect(ReportDraft.date(ofDay: "December 4") == nil)
    }

    @Test("The sheet's edits are kept on the session")
    func keepEdits() throws {
        var fixture = recorded()
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored, timeZone: timeZone))
        draft.date = try #require(ReportDraft.date(ofDay: "2026-12-05", timeZone: timeZone))
        draft.gmSocietyID = "654321"
        draft.gmCharacterNumber = "2002"
        draft.flags["A"] = true
        draft.tableReputation = 4
        draft.players[0].societyID = "200011"
        draft.players[0].characterNumber = "1002"
        draft.players[0].usesReplay = false
        draft.players[1].died = true
        fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id, timeZone: timeZone)
        let session = fixture.stored
        #expect(session.day == "2026-12-05" && session.gmOverride == SessionGM(societyID: "654321"))
        #expect(session.creditCharacterNumber == "2002" && session.outcome.flags.letters == "AC")
        #expect(session.outcome.tableReputation == 4)
        #expect(session.seats[0].societyID == "200011" && session.seats[0].characterNumber == "1002")
        #expect(!session.seats[0].usesReplay && session.seats[1].died && session.seats[1].isSlowTrack)
        #expect(session.seats[3].characterName == "Ezren")
    }

    @Test("A new day moves the start with it, at the same time of day, so the label and the order agree")
    func keepDayMovesStart() throws {
        var fixture = recorded()
        let start = try #require(ISO8601DateFormatter().date(from: "2026-12-04T14:30:00+01:00"))
        fixture.session.start(at: start, timeZone: timeZone)
        fixture.library.save(fixture.session)
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored, timeZone: timeZone))
        draft.date = try #require(ReportDraft.date(ofDay: "2026-12-05", timeZone: timeZone))
        fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id, timeZone: timeZone)
        let session = fixture.stored
        let moved = try #require(ISO8601DateFormatter().date(from: "2026-12-05T14:30:00+01:00"))
        #expect(session.day == "2026-12-05" && session.startsAt == moved)
        let locale = Locale(identifier: "en_US")
        #expect(session.label(timeZone: timeZone, locale: locale).contains("Dec 5"))
        #expect(session.label(timeZone: timeZone, locale: locale).contains("2:30"))
    }

    @Test("Keeping the sheet's edits saves typed numbers to the people and names the ones they have otherwise")
    func keepEditsSavesNumbers() throws {
        var fixture = recorded()
        let valeros = try #require(fixture.library.orgPlayPlayers.first { $0.id == fixture.session.seats[0].playerID })
        var blank = valeros
        blank.societyID = ""
        fixture.library.save(blank)
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        draft.players[0].societyID = "200011"
        draft.players[1].characterNumber = "2009"
        let conflicts = fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id)
        let saved = try #require(fixture.library.orgPlayPlayers.first { $0.id == valeros.id })
        #expect(saved.societyID == "200011")
        #expect(conflicts == [fixture.session.seats[1].id: NumbersConflict(characterNumber: "2001")])
    }

    @Test("Keeping on the session alone keeps the typed numbers on its seats, not on the people (#301)")
    func keepEditsOnSessionOnly() throws {
        var fixture = recorded()
        let valeros = try #require(fixture.library.orgPlayPlayers.first { $0.id == fixture.session.seats[0].playerID })
        var blank = valeros
        blank.societyID = ""
        fixture.library.save(blank)
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        draft.players[0].societyID = "2000"
        draft.tableReputation = 4
        let kept = fixture.library.keepEditsOnSessionOnly(of: draft, onOrgPlaySession: fixture.session.id)
        #expect(kept?.id == fixture.session.id)
        #expect(fixture.stored.seats[0].societyID == "2000" && fixture.stored.outcome.tableReputation == 4)
        let person = try #require(fixture.library.orgPlayPlayers.first { $0.id == valeros.id })
        #expect(person.societyID.isEmpty)
        #expect(fixture.library.keepEditsOnSessionOnly(of: draft, onOrgPlaySession: UUID()) == nil)
    }

    @Test("A reported session keeps what it was reported with")
    func keepEditsAfterReport() throws {
        var fixture = recorded()
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: draft.report())
        let reported = fixture.stored
        draft.tableReputation = 4
        draft.players[0].characterNumber = "2009"
        let conflicts = fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id)
        #expect(conflicts.isEmpty && fixture.stored == reported)
    }

    @Test("The GM goes back to Me, and a named override is kept while its ID is")
    func keepGM() throws {
        var fixture = recorded()
        fixture.session.gmOverride = SessionGM(societyID: "654321", name: "A. Host")
        fixture.library.save(fixture.session)
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id)
        #expect(fixture.stored.gmOverride?.name == "A. Host")
        draft.gmSocietyID = "123456"
        fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id)
        #expect(fixture.stored.gmOverride == nil)
        fixture.library.keepEdits(of: draft, onOrgPlaySession: UUID())
    }
}

@Suite("Org Play sessions: moved-in twins")
struct OrgPlayMovedInTwinTests {
    /// A library with a report and its moved-in session, as a device that hadn't seen the reporting session yet.
    private func movedIn() throws -> (SessionFlowFixture, SessionReport) {
        var fixture = SessionFlowFixture()
        let report = try #require(fixture.library.reportDraft(for: fixture.stored)).report()
        var other = fixture.library
        other.markReported(orgPlaySession: fixture.session.id, with: report)
        fixture.library.save(report)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        fixture.library.orgPlaySessions.removeAll { $0.id == fixture.session.id }
        fixture.library.adoptOrgPlayRecords()
        #expect(fixture.library.orgPlaySessions.contains { $0.id == OrgPlaySession.movedInID(reportID: report.id) })
        let reporting = try #require(other.orgPlaySessions.first { $0.id == fixture.session.id })
        fixture.library.orgPlaySessions.append(reporting)
        return (fixture, report)
    }

    @Test("A moved-in session is deleted once the session that reported arrives")
    func twinDeleted() throws {
        var (fixture, report) = try movedIn()
        let deleted = fixture.library.adoptOrgPlayRecords()
        #expect(deleted)
        let live = fixture.library.orgPlaySessions.filter { !$0.isDeleted }
        #expect(live.map(\.id) == [fixture.session.id] && live[0].reportID == report.id)
        let again = fixture.library.deleteMovedInTwins()
        #expect(!again)
    }

    @Test("A moved-in session stays when the other session is deleted")
    func twinKept() throws {
        var (fixture, report) = try movedIn()
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        let deleted = fixture.library.deleteMovedInTwins()
        #expect(!deleted)
        #expect(fixture.library.orgPlaySessions.contains { $0.id == OrgPlaySession.movedInID(reportID: report.id)
            && !$0.isDeleted })
    }
}
