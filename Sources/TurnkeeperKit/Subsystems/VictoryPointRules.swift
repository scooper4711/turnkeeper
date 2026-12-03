import Foundation

/// GM Core's Victory Points (pp. 184–186): each check changes the party's total, and the other side's when there is
/// one, by the plan's outcome table. Obstacles only say what the turn was against.
enum VictoryPointRules: SubsystemRules {
    static func changes(for request: TurnRequest, in run: SubsystemRun) -> [PointDelta] {
        let change: PointChange
        switch request.action {
        case let .check(degree): change = run.plan.outcomes[degree]
        case let .automatic(points): change = PointChange(party: points)
        case .pass, .discover, .edge: change = PointChange(party: 0)
        }
        return [delta(change.party, to: .party, in: run), delta(change.opposition, to: .opposition, in: run)]
            .compactMap { $0 }
    }

    /// The party's total reaching its end point, or running out when it counts down; else the other side's reaching
    /// its end point.
    static func ending(of run: SubsystemRun) -> Ending? {
        if let party = run.plan.track(.party) {
            let value = run.points(at: .track(party.id))
            if party.countsDown, value <= 0 { return .outOfPoints }
            if !party.countsDown, let end = party.endPoint, value >= end { return .reachedEndPoint }
        }
        if let opposition = run.plan.track(.opposition), let end = opposition.endPoint,
           run.points(at: .track(opposition.id)) >= end {
            return .oppositionWon
        }
        return nil
    }

    private static func delta(_ amount: Int, to role: TrackRole, in run: SubsystemRun) -> PointDelta? {
        guard amount != 0, let track = run.plan.track(role) else { return nil }
        return PointDelta(place: .track(track.id), amount: amount)
    }
}
