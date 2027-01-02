import FightRules
import Testing
@testable import TurnkeeperKit

@Suite("Encounter budget")
struct EncounterBudgetTests {
    @Test("XP by level difference, clamped to the table's ends", arguments: [
        (-6, 10), (-4, 10), (-3, 15), (-2, 20), (-1, 30), (0, 40), (1, 60), (2, 80), (3, 120), (4, 160), (6, 160)
    ])
    func experience(difference: Int, experience: Int) {
        let budget = EncounterBudget(partyLevel: 5, partySize: 4)
        #expect(budget.experience(forLevel: 5 + difference) == experience)
        #expect(budget.isOutsideTable(level: 5 + difference) == (abs(difference) > 4))
    }

    @Test("Budgets for parties of 3, 4 and 5", arguments: [
        (3, [30, 45, 60, 90, 120]), (4, [40, 60, 80, 120, 160]), (5, [50, 75, 100, 150, 200])
    ])
    func budgets(size: Int, expected: [Int]) {
        let budget = EncounterBudget(partyLevel: 3, partySize: size)
        #expect(ThreatLevel.allCases.map(budget.budget(for:)) == expected)
    }

    @Test("The table's levels are party level ±4, kept within −1…25", arguments: [
        (3, -1...7), (10, 6...14), (0, -1...4), (24, 20...25), (-1, -1...3), (40, 25...25)
    ])
    func tableLevels(partyLevel: Int, expected: ClosedRange<Int>) {
        #expect(EncounterBudget(partyLevel: partyLevel, partySize: 4).tableLevels == expected)
    }

    @Test("Threat is the one with the nearest budget, and the higher one at exactly halfway", arguments: [
        // The first XP of Low, Moderate, Severe and Extreme. For three characters, halfway is 37.5 and 52.5 first.
        (3, [38, 53, 75, 105]), (4, [50, 70, 100, 140]), (5, [63, 88, 125, 175]), (6, [75, 105, 150, 210])
    ])
    func threat(size: Int, starts: [Int]) {
        let budget = EncounterBudget(partyLevel: 3, partySize: size)
        for (threat, start) in zip(ThreatLevel.allCases.dropFirst(), starts) {
            #expect(budget.threat(forExperience: start) == threat)
            #expect(budget.threat(forExperience: start - 1) < threat)
            #expect(budget.threat(forExperience: budget.budget(for: threat)) == threat)
        }
        #expect(budget.threat(forExperience: 10) == .trivial)
        #expect(budget.threat(forExperience: 1000) == .extreme)
    }

    @Test("The shade stays on a threat within a quarter of the gap from its budget, and rises evenly between",
          arguments: [(0, 0), (20, 0), (40, 0), (60, 1), (75, 2), (80, 2), (90, 2), (95, 2.25), (100, 2.5), (105, 2.75),
                      (110, 3), (120, 3), (130, 3), (140, 3.5), (150, 4), (160, 4), (500, 4)])
    func shade(experience: Int, expected: Double) {
        #expect(EncounterBudget(partyLevel: 3, partySize: 4).shade(forExperience: experience) == expected)
    }

    @Test("With no one present, no creatures are trivial and any creature is extreme")
    func noOnePresent() {
        let budget = EncounterBudget(partyLevel: 3, partySize: 0)
        #expect(budget.threat(forExperience: 0) == .trivial)
        #expect(budget.threat(forExperience: 10) == .extreme)
    }

    @Test("Only a total past the extreme budget is beyond extreme")
    func beyondExtreme() {
        let budget = EncounterBudget(partyLevel: 3, partySize: 4)
        #expect(!budget.isBeyondExtreme(experience: 160))
        #expect(budget.isBeyondExtreme(experience: 161))
    }
}
