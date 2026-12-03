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

    /// What can't be finished as planned: no objective at all, obstacles that belong to none, and an objective
    /// needing more obstacles than it has.
    var objectiveWarnings: [String] {
        guard !objectives.isEmpty else {
            return ["Add an objective: the infiltration succeeds when every player is through the last one."]
        }
        let obstacles = targets.filter { $0.infiltrationRole == .obstacle }
        let loose = obstacles.filter { $0.infiltration?.objectiveID == nil }.count
        let looseWarning = loose == 0 ? [] : ["\(Self.obstacles(loose)) \(loose == 1 ? "belongs" : "belong") to no "
            + "objective, so overcoming \(loose == 1 ? "it" : "them") moves no one on."]
        return looseWarning + objectives.compactMap { objective in
            let count = obstacles.filter { $0.infiltration?.objectiveID == objective.id }.count
            guard objective.obstaclesNeeded > count else { return nil }
            return "\(objective.name) needs \(Self.obstacles(objective.obstaclesNeeded)) but has \(count)."
        }
    }

    /// "1 obstacle", "3 obstacles".
    private static func obstacles(_ count: Int) -> String { "\(count) obstacle\(count == 1 ? "" : "s")" }

    /// The Edge Points the party brings from its preparation; an older plan without the total gains it when set.
    var edgePointsFromPreparation: Int {
        get { track(.edge)?.start ?? 0 }
        set {
            if let index = tracks.firstIndex(where: { $0.role == .edge }) {
                tracks[index].start = max(newValue, 0)
            } else {
                var edge = PointTrack(role: .edge, name: "Edge Points")
                edge.start = max(newValue, 0)
                tracks.append(edge)
            }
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
