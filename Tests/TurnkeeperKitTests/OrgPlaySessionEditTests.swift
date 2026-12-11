import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: editing")
struct OrgPlaySessionEditTests {
    @Test("Wrap Up records the XP and treasure bundles it shows where nothing was entered")
    func wrapUpRecordsShown() {
        var session = OrgPlayFixture.session()
        let bert = OrgPlayPlayer(name: "Bert", societyID: "654321")
        session = session.seating(bert, OrgPlayCharacter(name: "Lem", level: 3))
            .seating(bert, OrgPlayCharacter(name: "Seelah", level: 3))
        session.seats[1].isSlowTrack = true
        session.seats[2].experience = 3
        let filled = session.fillingShownOutcome()
        #expect(filled.seats.map(\.experience) == [4, 2, 3])
        #expect(filled.outcome.treasureBundles == 0)
        session.outcome.treasureBundles = 6
        #expect(session.fillingShownOutcome().outcome.treasureBundles == 6)
    }

    @Test("Reporting for the same GM keeps paizo.com's name for them; another ID or none drops it")
    func gmOverride() {
        var session = OrgPlayFixture.session()
        session.gmOverride = SessionGM(societyID: "654321", name: "A. Host")
        session.reportFor(gmSocietyID: " 654321 ")
        #expect(session.gmOverride == SessionGM(societyID: "654321", name: "A. Host"))
        session.reportFor(gmSocietyID: "765432")
        #expect(session.gmOverride == SessionGM(societyID: "765432"))
        session.reportFor(gmSocietyID: "")
        #expect(session.gmOverride == nil)
    }

    @Test("Handed to HQ can be taken back, which makes the session To report again")
    func undoHandIn() {
        var fixture = SessionFlowFixture()
        fixture.library.wrapUp(orgPlaySession: fixture.session.id)
        fixture.library.handIn(orgPlaySession: fixture.session.id)
        fixture.library.undoHandIn(orgPlaySession: fixture.session.id)
        #expect(fixture.stored.handedInAt == nil && fixture.stored.step == .toReport)
        #expect(fixture.stored.wrappedUpAt != nil)
    }
}
