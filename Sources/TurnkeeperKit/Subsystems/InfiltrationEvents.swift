import Foundation

/// An infiltration's complications and opportunities in play. The GM triggers a complication or opens an
/// opportunity, which puts it in `active`; it is done (`resolved`) once dealt with, and can come up again.
public extension SubsystemRun {
    /// The complications and opportunities in play and not yet dealt with, complications first.
    var pendingEvents: [SubsystemTarget] {
        let events = plan.targets.filter { isPending($0.id) }
        return events.filter { $0.infiltrationRole == .complication }
            + events.filter { $0.infiltrationRole == .opportunity }
    }

    /// The plan's complications and opportunities not in play: the ones the GM can trigger or open.
    var waitingEvents: [SubsystemTarget] {
        plan.targets.filter { $0.infiltrationRole != .obstacle && !isPending($0.id) }
    }

    func isPending(_ id: UUID) -> Bool { active.contains(id) && !resolved.contains(id) }

    /// Puts a complication or opportunity in play, afresh if it came up before: its points start again at 0.
    mutating func bringUp(_ id: UUID) {
        resolved.removeAll { $0 == id }
        if !active.contains(id) { active.append(id) }
        tallies.removeAll { $0.place.targetID == id }
    }

    /// Takes one out of play by hand: dealt with, or dropped.
    mutating func setAside(_ id: UUID) {
        if !resolved.contains(id) { resolved.append(id) }
    }

    /// GM Core: a complication without points of its own is over after any attempt, even a failure; one with points
    /// once they reach its total. An opportunity that can't be repeated is taken by a success.
    internal mutating func resolveEventIfDone(after turn: TurnRecord) {
        guard let id = turn.targetID, let target = target(id), isPending(id) else { return }
        switch target.infiltrationRole {
        case .obstacle: return
        case .complication:
            if target.goal == nil, turn.action != .pass { setAside(id) } else { resolveIfReached(id) }
        case .opportunity:
            if !(target.infiltration?.isRepeatable ?? false), turn.action.isSuccess { setAside(id) }
        }
    }

    /// A complication with points is overcome when the pool, or any one player's points, reach its total.
    internal mutating func resolveIfReached(_ id: UUID) {
        guard let target = target(id), target.infiltrationRole == .complication, let goal = target.goal,
              isPending(id) else { return }
        if tallies.contains(where: { $0.place.targetID == id && $0.amount >= goal }) { setAside(id) }
    }
}

public extension SubsystemPlan {
    /// A new complication or opportunity, made on the spot or in the planner.
    static func newEvent(_ role: InfiltrationDetails.Role) -> SubsystemTarget {
        var target = SubsystemTarget(name: "")
        var details = InfiltrationDetails()
        details.role = role
        target.infiltration = details
        return target
    }
}

public extension PointPlace {
    /// The obstacle, NPC or check the points are on; nil for a total.
    var targetID: UUID? {
        switch self {
        case let .target(id), let .targetFor(target: id, participant: _): id
        case .track: nil
        }
    }
}

extension TurnAction {
    /// A success, a critical success (an Edge Point records one), or help without a check.
    var isSuccess: Bool {
        switch self {
        case .check(.criticalSuccess), .check(.success), .automatic: true
        case .check, .pass, .discover: false
        }
    }
}
