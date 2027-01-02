import Bestiary
import Foundation

/// How dangerous an encounter is for the party.
public enum ThreatLevel: String, Codable, Sendable, CaseIterable, Comparable {
    case trivial
    case low
    case moderate
    case severe
    case extreme

    public static func < (left: ThreatLevel, right: ThreatLevel) -> Bool {
        allCases.firstIndex(of: left) ?? 0 < allCases.firstIndex(of: right) ?? 0
    }

    /// XP budget for a party of four. Each character more or fewer changes it by a quarter.
    fileprivate var budgetForFour: Int {
        [.trivial: 40, .low: 60, .moderate: 80, .severe: 120, .extreme: 160][self] ?? 0
    }
}

/// Encounter XP by the Core Rulebook and GM Core tables, as the pf2e system's XP macro computes it.
public struct EncounterBudget: Sendable, Equatable {
    public var partyLevel: Int
    public var partySize: Int

    public init(partyLevel: Int, partySize: Int) {
        self.partyLevel = partyLevel
        self.partySize = partySize
    }

    private static let creatureExperience = [-4: 10, -3: 15, -2: 20, -1: 30, 0: 40, 1: 60, 2: 80, 3: 120, 4: 160]

    /// XP for one creature or complex hazard of the given (template-adjusted) level. Like the pf2e
    /// system, levels beyond the table count as its ends; `isOutsideTable` flags them.
    public func experience(forLevel level: Int) -> Int {
        Self.creatureExperience[min(max(level - partyLevel, -4), 4)] ?? 0
    }

    /// Creature levels the XP table covers for this party: party level −4 to +4, kept within the levels
    /// creatures come in (−1 to 25).
    public var tableLevels: ClosedRange<Int> {
        let lower = min(max(Self.lowestLevel, partyLevel - 4), Self.highestLevel)
        return lower...max(min(Self.highestLevel, partyLevel + 4), lower)
    }

    public static let lowestLevel = -1
    public static let highestLevel = 25

    /// Whether a creature is more than four levels from the party, where the XP table stops.
    public func isOutsideTable(level: Int) -> Bool {
        abs(level - partyLevel) > 4
    }

    /// The XP budget for a threat level, adjusted for the party's size.
    public func budget(for threat: ThreatLevel) -> Int {
        threat.budgetForFour / 4 * partySize
    }

    /// The threat level whose budget is nearest to the XP total; exactly halfway between two, the higher one.
    public func threat(forExperience experience: Int) -> ThreatLevel {
        ThreatLevel.allCases[Int(shade(forExperience: experience).rounded())]
    }

    /// Where the XP total stands among the threat levels, from 0 for trivial to 4 for extreme: 2 is moderate, and 2.5
    /// halfway from there to severe. It stays on a level within a quarter of the gap from its budget and rises evenly
    /// over the half between two, so a color shaded by it changes where the threat does.
    public func shade(forExperience experience: Int) -> Double {
        let budgets = ThreatLevel.allCases.map(budget(for:))
        // No creatures are no threat, also to a party with no one present, whose budgets are all 0.
        guard experience > 0, let lower = budgets.lastIndex(where: { $0 <= experience }) else { return 0 }
        guard lower + 1 < budgets.count else { return Double(lower) }
        let position = Double(experience - budgets[lower]) / Double(budgets[lower + 1] - budgets[lower])
        return Double(lower) + min(max(position * 2 - 0.5, 0), 1)
    }

    /// Whether the XP total goes past even the extreme budget.
    public func isBeyondExtreme(experience: Int) -> Bool {
        experience > budget(for: .extreme)
    }
}
