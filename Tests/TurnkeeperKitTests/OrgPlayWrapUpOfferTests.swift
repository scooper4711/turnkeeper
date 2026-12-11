import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: offering Wrap Up after the last fight")
struct OrgPlayWrapUpOfferTests {
    @Test("Ending a session's last unfinished fight offers its Wrap Up")
    func lastFight() {
        var fixture = SessionFlowFixture()
        let first = fixture.fight(finished: true)
        let last = fixture.fight(finished: true)
        fixture.library.addFight(first, toOrgPlaySession: fixture.session.id)
        fixture.library.addFight(last, toOrgPlaySession: fixture.session.id)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: last)?.id == fixture.session.id)
    }

    @Test("Another unfinished fight of the session holds the offer back")
    func otherFightOpen() {
        var fixture = SessionFlowFixture()
        let ended = fixture.fight(finished: true)
        let open = fixture.fight()
        fixture.library.addFight(ended, toOrgPlaySession: fixture.session.id)
        fixture.library.addFight(open, toOrgPlaySession: fixture.session.id)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended) == nil)
    }

    @Test("A session already wrapped up, or deleted, isn't offered again")
    func notPlaying() {
        var fixture = SessionFlowFixture()
        let ended = fixture.fight(finished: true)
        fixture.library.addFight(ended, toOrgPlaySession: fixture.session.id)
        fixture.library.wrapUp(orgPlaySession: fixture.session.id)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended) == nil)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        #expect(fixture.library.sessionToWrapUp(afterFinishing: ended) == nil)
    }

    @Test("A fight of no session, such as a trial run's, offers nothing")
    func noSession() {
        var fixture = SessionFlowFixture()
        #expect(fixture.library.sessionToWrapUp(afterFinishing: fixture.fight(finished: true)) == nil)
    }
}
