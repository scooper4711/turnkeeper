import FightRules
import Testing
@testable import TurnkeeperKit

@Suite("Laying out a subsystem's board")
struct SubsystemArrangementTests {
    @Test("Side by side from 600 points, stacked below")
    func arrangement() {
        #expect(SubsystemArrangement(width: 599) == .stacked)
        #expect(SubsystemArrangement(width: 600) == .sideBySide)
    }

    @Test("The players' column is 30% of the width, between 220 and 320 points",
          arguments: [(600.0, 220.0), (900, 270), (1366, 320)])
    func participantsWidth(width: Double, expected: Double) {
        #expect(SubsystemArrangement.participantsWidth(in: width) == expected)
    }
}
