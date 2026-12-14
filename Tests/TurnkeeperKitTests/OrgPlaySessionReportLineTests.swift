import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: report notes and lines")
struct OrgPlaySessionReportLineTests {
    @Test("A session's GM note names Me as GM, or what it was changed from")
    func gmNote() throws {
        let fixture = SessionFlowFixture()
        var draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.sessionGMNote(meID: "123456") == "Me as GM.")
        draft.gmSocietyID = "654321"
        #expect(draft.sessionGMNote(meID: "123456") == "Changed from Me as GM, 123456.")
        draft.gmSocietyID = ""
        #expect(draft.sessionGMNote(meID: "123456") == nil)
    }

    @Test("Where the event names another GM, the note is against the event's default GM, and Me is named as Me")
    func gmNoteForAnEventsGM() throws {
        var fixture = SessionFlowFixture()
        fixture.campaign.defaultGMID = "654321"
        fixture.library.save(fixture.campaign)
        var draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.sessionGMNote(meID: "123456") == "The event's default GM.")
        draft.gmSocietyID = "345678"
        #expect(draft.sessionGMNote(meID: "123456") == "Changed from the event's default GM, 654321.")
        draft.gmSocietyID = "123456"
        #expect(draft.sessionGMNote(meID: "123456") == "Me as GM.")
    }

    @Test("Without an ID for Me the note is against the event's default GM")
    func gmNoteWithoutMe() throws {
        var fixture = SessionFlowFixture()
        fixture.library.orgPlayPlayers.removeAll(where: \.isMe)
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.sessionGMNote(meID: nil) == "The event's default GM.")
        #expect(draft.sessionGMNote(meID: "") == draft.gmNote)
    }

    @Test("A reported table is found as the session whose report it is")
    func sessionOfReport() throws {
        var fixture = SessionFlowFixture()
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        let report = draft.report()
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        let found = fixture.library.orgPlaySession(reportedAs: report.partyID, scenarioID: fixture.scenario.id)
        #expect(found?.id == fixture.session.id)
    }

    @Test("A report moved in from a saved table is found by the session pointing to it")
    func movedInReport() {
        var fixture = SessionFlowFixture()
        let tableID = UUID()
        let report = SessionReport(scenarioID: fixture.scenario.id, partyID: tableID, day: "2026-12-04",
                                   scenarioName: fixture.scenario.name)
        fixture.library.save(report)
        #expect(fixture.library.orgPlaySession(reportedAs: tableID, scenarioID: fixture.scenario.id) == nil)
        fixture.session.reportID = report.id
        fixture.library.save(fixture.session)
        let found = fixture.library.orgPlaySession(reportedAs: tableID, scenarioID: fixture.scenario.id)
        #expect(found?.id == fixture.session.id)
    }
}
