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
}
