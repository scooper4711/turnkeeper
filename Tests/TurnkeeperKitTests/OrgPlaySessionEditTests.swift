import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: editing")
struct OrgPlaySessionEditTests {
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
