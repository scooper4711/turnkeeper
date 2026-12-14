import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: the session a scenario's page runs for and reports from")
struct CurrentOrgPlaySessionTests {
    @Test("A session being played comes first, even before a newer one waiting for its report")
    func playingFirst() {
        var fixture = SessionFlowFixture()
        let wrapped = addSession(day: "2026-12-11", in: &fixture) { $0.wrappedUpAt = Date() }
        #expect(fixture.library.currentOrgPlaySession(of: fixture.scenario)?.id == fixture.session.id)
        fixture.session.wrappedUpAt = Date()
        fixture.library.save(fixture.session)
        #expect(fixture.library.currentOrgPlaySession(of: fixture.scenario)?.id == wrapped.id)
    }

    @Test("After Done Playing the session to report or handed in is still the page's, never a reported one")
    func afterWrapUp() {
        var fixture = SessionFlowFixture()
        fixture.session.wrappedUpAt = Date()
        fixture.library.save(fixture.session)
        #expect(fixture.library.currentOrgPlaySession(of: fixture.scenario)?.id == fixture.session.id)
        fixture.session.handedInAt = Date()
        fixture.library.save(fixture.session)
        #expect(fixture.library.currentOrgPlaySession(of: fixture.scenario)?.id == fixture.session.id)
        fixture.session.reportID = UUID()
        fixture.library.save(fixture.session)
        #expect(fixture.library.currentOrgPlaySession(of: fixture.scenario) == nil)
    }

    @Test("Of two sessions not being played, the newest is the page's")
    func newestUnreported() {
        var fixture = SessionFlowFixture()
        fixture.session.wrappedUpAt = Date()
        fixture.library.save(fixture.session)
        let newer = addSession(day: "2026-12-11", in: &fixture) { $0.handedInAt = Date() }
        _ = addSession(day: "2026-12-12", in: &fixture) { $0.reportID = UUID() }
        #expect(fixture.library.currentOrgPlaySession(of: fixture.scenario)?.id == newer.id)
    }

    @Test("Another scenario's sessions and deleted ones don't count")
    func onlyThisScenarios() {
        var fixture = SessionFlowFixture()
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        var other = OrgPlaySession(campaignID: fixture.campaign.id, scenarioID: UUID(), day: "2026-12-11")
        other.seats = []
        fixture.library.save(other)
        #expect(fixture.library.currentOrgPlaySession(of: fixture.scenario) == nil)
        #expect(fixture.library.orgPlaySessions(of: fixture.scenario).isEmpty)
    }

    /// A session of the fixture's scenario on a day, changed as given and saved.
    private func addSession(day: String, in fixture: inout SessionFlowFixture,
                            change: (inout OrgPlaySession) -> Void) -> OrgPlaySession {
        var session = OrgPlaySession(campaignID: fixture.campaign.id, scenarioID: fixture.scenario.id, day: day)
        change(&session)
        fixture.library.save(session)
        return session
    }
}
