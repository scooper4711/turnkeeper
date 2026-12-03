import Foundation

public extension SubsystemPlan {
    /// The Infiltration Points the party needs to get through every objective by its cheapest obstacles: an
    /// individual obstacle counts once per player, a group one once.
    func infiltrationPointsNeeded(players: Int) -> Int {
        objectives.reduce(0) { total, objective in
            let costs = targets
                .filter { $0.infiltrationRole == .obstacle && $0.infiltration?.objectiveID == objective.id }
                .map { ($0.goal ?? 1) * ($0.isIndividual ? max(players, 1) : 1) }
                .sorted()
            return total + costs.prefix(objective.obstaclesNeeded).reduce(0, +)
        }
    }

    /// GM Core's usual total at which Awareness fails the infiltration: twice the points the party needs.
    func suggestedAwarenessEnd(players: Int) -> Int { 2 * infiltrationPointsNeeded(players: players) }

    /// What can't be finished as planned: an objective needing more obstacles than it has.
    var objectiveWarnings: [String] {
        objectives.compactMap { objective in
            let count = targets
                .filter { $0.infiltration?.objectiveID == objective.id && $0.infiltrationRole == .obstacle }
                .count
            guard objective.obstaclesNeeded > count else { return nil }
            return "\(objective.name) needs \(objective.obstaclesNeeded) obstacles but has \(count)."
        }
    }

    /// Adds an objective, named by its place.
    mutating func addObjective() {
        objectives.append(Objective(name: "Objective \(objectives.count + 1)"))
    }

    /// Removes objectives; their obstacles stay, belonging to none.
    mutating func removeObjectives(_ ids: Set<UUID>) {
        objectives.removeAll { ids.contains($0.id) }
        for index in targets.indices where targets[index].infiltration?.objectiveID.map(ids.contains) == true {
            targets[index].infiltration?.objectiveID = nil
        }
    }
}
