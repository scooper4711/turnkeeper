import Foundation

/// What the GM is told about a subsystem before the book's own text.
public struct SubsystemHelp: Sendable, Hashable {
    /// How to run it, in order, each taken from GM Core.
    public let steps: [String]
    /// What Turnkeeper does where the rules leave it open.
    public let decisions: [String]
}

public extension SubsystemKind {
    /// Empty for a kind this build can't run yet: its planner brings its help and its text.
    var help: SubsystemHelp {
        switch self {
        case .victoryPoints: .victoryPoints
        case .chase, .influence, .infiltration, .research: SubsystemHelp(steps: [], decisions: [])
        }
    }
}

private extension SubsystemHelp {
    static let victoryPoints = SubsystemHelp(
        steps: [
            "Choose a name for the points and a structure: the party accumulates them toward a total, or starts with "
                + "some and tries not to lose them.",
            "Choose the end point and the thresholds from the Victory Point Scales table. If your DCs will be high, "
                + "choose a value on the lower end.",
            "Set some DCs in advance and improvise the rest. Where the opposition has a weak point, lower the DC or "
                + "make overcoming it grant more points.",
            "When accumulating, a critical success usually gains 2 points, a success gains 1, a failure gains none "
                + "and a critical failure loses 1.",
            "When diminishing, a failure usually loses 1 point and a critical failure loses 2. A success loses none, "
                + "and a critical success regains 1 if regaining ground is possible.",
            "Vary the skills and the options, rather than asking for the same check over and over. A well-suited "
                + "approach can succeed automatically, and one that is likely impossible can fail automatically.",
            "When the party reaches a threshold, grant a partial benefit (or, when diminishing, a drawback), or "
                + "introduce a twist.",
            "Against opposition, let both sides accumulate points rather than having the adversaries decrease the "
                + "party's: that is less at risk of a stalemate.",
            "Accumulating points stop at the end point, or are measured against the thresholds when time runs out. "
                + "When diminishing points are all lost, a negative event typically occurs."
        ],
        decisions: [
            "Each player acts once per round, in any order. The book doesn't divide Victory Points into rounds, so a "
                + "round limit is optional, and a player's menu has Take Another Turn.",
            "Totals stop at 0. The book doesn't say whether they can go below it.",
            "The presets take the top of each range in the Victory Point Scales table.",
            "The results start as the book's defaults and can be changed in the planner. The opposition starts with "
                + "none, so its points come from what you set there or from − and +.",
            "When the encounter ends, you choose whether to end it or keep going."
        ]
    )
}
