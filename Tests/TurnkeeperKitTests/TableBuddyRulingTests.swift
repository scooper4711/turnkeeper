import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Table Buddies: the level by the scenario's scheme, and what the app says of it")
struct TableBuddyRulingTests {
    @Test("Table Size Scaling: the pregen level at or just below the minimum level, none from 8 up",
          arguments: [(1, 1), (2, 1), (3, 3), (4, 3), (5, 5), (6, 5), (7, 7), (8, nil), (12, nil)] as [(Int, Int?)])
    func tableSizeScaling(minimum: Int, expected: Int?) {
        #expect(PregenLevel.tableSizeScaling(minimumLevel: minimum) == expected)
    }

    @Test("The scheme picks the rule: the chart for Challenge Points, Table Size Scaling for the rest")
    func byScheme() {
        let challengePoints = ScenarioLevels.challengePoints("1–4")
        #expect(PregenLevel.tableBuddy(for: challengePoints, realLevels: [3, 3], tableLevel: 9) == .chart(3))
        #expect(PregenLevel.tableBuddy(for: .challengePoints("7–10"), realLevels: [8], tableLevel: 8)
                == .noneForChallengePoints)
        let easier = ScenarioLevels.easierBaseHarder("3–6")
        #expect(PregenLevel.tableBuddy(for: easier, realLevels: [6, 6], tableLevel: 6)
                == .pregenLevel(3, levels: easier))
        #expect(PregenLevel.tableBuddy(for: .easierBaseHarder("8–11"), realLevels: [8], tableLevel: 8)
                == .noneFromLevel8)
        let oneVersion = ScenarioLevels(levelRange: "5–8")
        #expect(PregenLevel.tableBuddy(for: oneVersion, realLevels: [5], tableLevel: 5)
                == .pregenLevel(5, levels: oneVersion))
        #expect(PregenLevel.tableBuddy(for: ScenarioLevels(levelRange: ""), realLevels: [], tableLevel: 4)
                == .tableLevel(4))
    }

    @Test("Only the chart's level is said to be the Guide's; the others say what they are")
    func levelTexts() {
        #expect(TableBuddyRuling.chart(3).levelText == "level 3 by the Guide")
        #expect(TableBuddyRuling.pregenLevel(3, levels: .easierBaseHarder("3–6")).levelText
                == "level 3, the pregen level for this adventure's levels 3–6")
        let assumed = ScenarioLevels(levelRange: "1–2", isAssumed: true, scheme: .easierBaseHarder)
        #expect(TableBuddyRuling.pregenLevel(1, levels: assumed).levelText
                == "level 1, the pregen level for the assumed levels 1–2")
        #expect(TableBuddyRuling.tableLevel(4).levelText
                == "level 4, the table's level, while the scenario has no levels")
        #expect(TableBuddyRuling.noneFromLevel8.levelText == nil && TableBuddyRuling.chart(1).noneText == nil)
    }

    @Test("Where the Guide adds no pregens, it says three players may play if all agree")
    func noneTexts() {
        #expect(TableBuddyRuling.noneForChallengePoints.noneText
                == "The Guide adds no pregens to adventures that use Challenge Points from level 7 up; a table of "
                + "three players may play if all agree.")
        #expect(TableBuddyRuling.noneFromLevel8.noneText
                == "The Guide adds no pregens to adventures from level 8 up; a table of three players may play if "
                + "all agree.")
        #expect(TableBuddyRuling.noneFromLevel8.whosHereNote == TableBuddyRuling.noneFromLevel8.noneText)
        #expect(TableBuddyRuling.noneFromLevel8.uncountedNote?.hasSuffix("all agree. Table Buddies aren't counted.")
                == true)
        #expect(TableBuddyRuling.chart(3).uncountedNote == nil)
    }

    @Test("Who's here? says what a Table Buddy is, and its level as it is given")
    func whosHereNote() {
        #expect(TableBuddyRuling.chart(3).whosHereNote
                == "An extra iconic someone at the table plays when there aren't enough players: level 3 by the "
                + "Guide, not reported.")
    }

    @Test("The picker tells when a pregen has no sheet at the wanted level")
    func sheetNote() {
        #expect(PregenLevel.sheetNote(wanted: 7, among: [1, 3, 5]) == "No level 7 sheet: plays at level 5")
        #expect(PregenLevel.sheetNote(wanted: 7, among: [1, 3, 5, 7]) == nil)
        #expect(PregenLevel.sheetNote(wanted: 4, among: []) == nil)
    }
}
