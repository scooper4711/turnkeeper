import Foundation

/// GM Core's research (Pathfinder GM Core pp. 190–191), as the GM keeps it over months: each topic is a card the
/// players study whenever the story allows, gaining Research Points on it, up to its maximum if it has one, and on the
/// running total; what a topic's points reach, the players learn. There are no rounds, and it ends when the GM says.
enum ResearchRules: SubsystemRules {
    /// +2, +1, 0 or −1 on the topic (never past its maximum) and on the total; a turn without a check its points.
    static func changes(for request: TurnRequest, in run: SubsystemRun) -> [PointDelta] {
        guard let id = request.targetID, let topic = run.target(id) else { return [] }
        var amount: Int
        switch request.action {
        case let .check(degree): amount = OutcomeTable.accumulating[degree].party
        case let .automatic(points): amount = points
        case .pass, .discover: amount = 0
        }
        if amount > 0, let goal = topic.goal { amount = min(amount, max(goal - run.points(at: .target(id)), 0)) }
        guard amount != 0 else { return [] }
        var deltas = [PointDelta(place: .target(id), amount: amount)]
        if let total = run.plan.track(.party) { deltas.append(PointDelta(place: .track(total.id), amount: amount)) }
        return deltas
    }

    /// A topic the players study shows on their screen from then on.
    static func afterTurn(_ run: inout SubsystemRun, _ turn: TurnRecord) -> [SubsystemNotice] {
        if let id = turn.targetID, !run.revealed.contains(id), !turn.changes.isEmpty { run.revealed.append(id) }
        return []
    }

    /// Whether a topic has given all its maximum.
    static func isExhausted(_ topic: SubsystemTarget, in run: SubsystemRun) -> Bool {
        guard let goal = topic.goal else { return false }
        return run.points(at: .target(topic.id)) >= goal
    }
}

public extension SubsystemTarget {
    /// Every threshold it has: an NPC's influence thresholds, or a research topic's.
    var allThresholds: [Threshold] { thresholds + (npc?.thresholds ?? []) }
}

public extension SubsystemRun {
    /// Whether a research topic has nothing more to give.
    func isExhausted(_ topic: SubsystemTarget) -> Bool { ResearchRules.isExhausted(topic, in: self) }

    /// A topic's thresholds the players have reached, in order.
    func uncovered(of topic: SubsystemTarget) -> [Threshold] {
        let points = points(at: .target(topic.id))
        return topic.thresholds.filter { $0.points <= points }.sorted { $0.points < $1.points }
    }
}
