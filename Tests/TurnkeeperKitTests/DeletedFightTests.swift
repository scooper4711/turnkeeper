import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Deleting a running fight")
struct DeletedFightTests {
    @Test("It leaves the session and its other fights, and Run finds none to go back to")
    func deletingARunningFight() {
        var fixture = SessionFlowFixture()
        let encounterID = UUID()
        let running = fixture.fight(encounterID: encounterID)
        let over = fixture.fight(finished: true)
        fixture.library.addFight(running, toOrgPlaySession: fixture.session.id)
        fixture.library.addFight(over, toOrgPlaySession: fixture.session.id)
        fixture.library.deleteSession(running)
        let fights = fixture.library.fights(of: fixture.stored)
        #expect(!fixture.stored.isDeleted)
        #expect(fights.inProgress.isEmpty && fights.finished.map(\.id) == [over])
        #expect(fixture.library.otherFights(in: fixture.campaign.id).isEmpty)
        #expect(fixture.library.unfinishedFight(encounterID: encounterID, variantLabel: "Base",
                                                of: fixture.stored) == nil)
        #expect(fixture.library.unfinishedSession(encounterID: encounterID, variantLabel: "Base") == nil)
    }
}
