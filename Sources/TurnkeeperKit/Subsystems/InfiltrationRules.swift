import Foundation

/// GM Core's infiltration (Pathfinder GM Core pp. 196–199): the players work through objectives, each by overcoming
/// some of its obstacles, on their own (individual obstacles) or together (group obstacles), while failures and time
/// raise the opposition's Awareness Points. Each player moves to the next objective as soon as they have overcome
/// enough of their current one's obstacles.
enum InfiltrationRules: SubsystemRules {
    /// Overcoming an obstacle: +2 or +1 Infiltration Points for the player on an individual obstacle, or the party's
    /// pool on a group one; a failure 1 Awareness Point and a critical failure 2. A turn without a check is like a
    /// success with its points.
    static func changes(for request: TurnRequest, in run: SubsystemRun) -> [PointDelta] {
        guard let id = request.targetID, let target = run.target(id), target.infiltrationRole == .obstacle else {
            return []
        }
        let place = InfiltrationProgress.place(of: target, for: request.participantID)
        switch request.action {
        case .check(.criticalSuccess): return [PointDelta(place: place, amount: 2)]
        case .check(.success): return [PointDelta(place: place, amount: 1)]
        case .check(.failure): return awareness(1, in: run)
        case .check(.criticalFailure): return awareness(2, in: run)
        case let .automatic(points): return points == 0 ? [] : [PointDelta(place: place, amount: points)]
        case .edge: return edge(to: place, in: run)
        case .pass, .discover: return []
        }
    }

    /// A failure turned into a success by an Edge Point: +1 for the player or the party, one Edge Point fewer.
    /// Nothing while the party has none left.
    private static func edge(to place: PointPlace, in run: SubsystemRun) -> [PointDelta] {
        guard let track = run.plan.track(.edge), run.points(at: .track(track.id)) > 0 else { return [] }
        return [PointDelta(place: place, amount: 1), PointDelta(place: .track(track.id), amount: -1)]
    }

    /// Time passing raises Awareness by 1 at the end of each round.
    static func endOfRound(_ run: inout SubsystemRun) -> [SubsystemNotice] {
        if let track = run.plan.track(.awareness) { run.add(1, at: .track(track.id)) }
        return []
    }

    /// Discovered when Awareness reaches its total; infiltrated when every player at the table has finished the last
    /// objective.
    static func ending(of run: SubsystemRun) -> Ending? {
        if let track = run.plan.track(.awareness), let end = track.endPoint, run.points(at: .track(track.id)) >= end {
            return .discovered
        }
        let progress = InfiltrationProgress(run: run)
        guard !run.plan.objectives.isEmpty, !run.present.isEmpty,
              run.present.allSatisfy({ progress.objectiveIndex(of: $0.id) >= run.plan.objectives.count }) else {
            return nil
        }
        return .infiltrated
    }

    private static func awareness(_ amount: Int, in run: SubsystemRun) -> [PointDelta] {
        guard let track = run.plan.track(.awareness) else { return [] }
        return [PointDelta(place: .track(track.id), amount: amount)]
    }
}

public extension SubsystemTarget {
    /// What it is in an infiltration: an obstacle unless it says otherwise.
    var infiltrationRole: InfiltrationDetails.Role { infiltration?.role ?? .obstacle }

    /// Whether each player overcomes it on their own.
    var isIndividual: Bool { infiltration?.scope == .individual }
}
