import Foundation

public extension SubsystemRun {
    /// The GM has begun round 1.
    var hasStarted: Bool { round > 0 }

    /// Whether there is anything of the GM's to lose: the run was begun, or changed on its board before that.
    var isInProgress: Bool { hasStarted || isAdjusted }

    /// The players at the table, in order.
    var present: [Participant] { participants.filter { !$0.isAway } }

    /// Present players who haven't taken a turn this round.
    var unacted: [Participant] { present.filter { !hasActed($0.id) } }

    /// The first present player who hasn't acted this round, for the board to select.
    var nextToAct: Participant? { unacted.first }

    /// Whether a player has taken a turn in this round.
    func hasActed(_ participantID: UUID) -> Bool {
        // Research has no rounds: a player researches whenever the story allows.
        guard plan.kind != .research else { return false }
        return turns.contains { $0.round == round && $0.participantID == participantID }
    }

    /// The points in a place; 0 where there are none yet.
    func points(at place: PointPlace) -> Int {
        tallies.first { $0.place == place }?.amount ?? 0
    }

    /// The value of the plan's total with a role; 0 when it has none.
    func value(of role: TrackRole) -> Int {
        plan.track(role).map { points(at: .track($0.id)) } ?? 0
    }

    func target(_ id: UUID) -> SubsystemTarget? {
        plan.targets.first { $0.id == id }
    }

    /// Adds points to a place, never taking it below 0, and returns what was really added.
    @discardableResult
    mutating func add(_ amount: Int, at place: PointPlace) -> PointDelta {
        let before = points(at: place)
        let after = max(before + amount, 0)
        if let index = tallies.firstIndex(where: { $0.place == place }) {
            tallies[index].amount = after
        } else if after > 0 {
            tallies.append(PointTally(place: place, amount: after))
        }
        return PointDelta(place: place, amount: after - before)
    }
}
