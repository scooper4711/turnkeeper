import Foundation

/// GM Core's influence (Pathfinder GM Core pp. 187–190): each player either Influences an NPC, gaining Influence
/// Points with that NPC, or Discovers something about them, which changes no points. The NPC's thresholds are its
/// own and are announced as they are reached; the encounter ends when its rounds are up.
enum InfluenceRules: SubsystemRules {
    /// Influence: +2, +1, 0 or −1 with the chosen NPC; a turn without a check its points. Discover changes no points,
    /// though the turn is logged, so the player has acted.
    static func changes(for request: TurnRequest, in run: SubsystemRun) -> [PointDelta] {
        guard let id = request.targetID, run.target(id) != nil else { return [] }
        let amount: Int
        switch request.action {
        case let .check(degree): amount = OutcomeTable.accumulating[degree].party
        case let .automatic(points): amount = points
        case .pass, .discover, .edge: amount = 0
        }
        guard amount != 0 else { return [] }
        return [PointDelta(place: .target(id), amount: amount)]
    }

    /// How many things a Discover result learns: two, one, none, or (a critical failure) one that is false.
    static func discoveries(for degree: DegreeOfSuccess) -> Int {
        switch degree {
        case .criticalSuccess: 2
        case .success, .criticalFailure: 1
        case .failure: 0
        }
    }

    /// A critical failure learns something untrue.
    static func isFalseLead(_ degree: DegreeOfSuccess) -> Bool {
        degree == .criticalFailure
    }

    /// The Influence skill with the lowest DC the players haven't discovered; one without a DC comes last, and ties
    /// keep the plan's order.
    static func bestUndiscoveredCheck(of target: SubsystemTarget, in run: SubsystemRun) -> CheckOption? {
        target.checks.enumerated()
            .filter { !run.revealed.contains($0.element.id) }
            .min { lhs, rhs in
                let left = lhs.element.dc ?? .max, right = rhs.element.dc ?? .max
                return left == right ? lhs.offset < rhs.offset : left < right
            }?
            .element
    }
}

public extension SubsystemRun {
    /// What a Discover result tells the GM to reveal, such as "Reveal 2" or "A false lead: tell them something
    /// untrue".
    func discoveryTitle(for degree: DegreeOfSuccess) -> String {
        if InfluenceRules.isFalseLead(degree) { return "A false lead: tell them something untrue" }
        let count = InfluenceRules.discoveries(for: degree)
        return count == 0 ? "Nothing learned" : "Reveal \(count)"
    }

    /// The Influence skill with the lowest DC the players haven't discovered for an NPC.
    func bestUndiscoveredCheck(of target: SubsystemTarget) -> CheckOption? {
        InfluenceRules.bestUndiscoveredCheck(of: target, in: self)
    }
}
