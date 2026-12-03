import Foundation

/// GM Core's research (Pathfinder GM Core pp. 190–191), as the GM keeps it over months: each topic is a card the
/// players study whenever the story allows, gaining Research Points on it, up to its maximum if it has one; the total
/// is the sum of the topics. What a topic's points reach, the players learn, and keep. There are no rounds, and it ends
/// when the GM says.
enum ResearchRules: SubsystemRules {
    /// +2, +1, 0 or −1 on the topic, never past its maximum; a turn without a check its points. The total follows
    /// (`afterTurn`).
    static func changes(for request: TurnRequest, in run: SubsystemRun) -> [PointDelta] {
        guard let id = request.targetID, let topic = run.target(id) else { return [] }
        var amount: Int
        switch request.action {
        case let .check(degree): amount = OutcomeTable.accumulating[degree].party
        case let .automatic(points): amount = points
        case .pass, .discover, .edge: amount = 0
        }
        if amount > 0, let goal = topic.goal { amount = min(amount, max(goal - run.points(at: .target(id)), 0)) }
        return amount == 0 ? [] : [PointDelta(place: .target(id), amount: amount)]
    }

    /// A topic the players study shows on their screen from then on, whatever the result; the total follows.
    static func afterTurn(_ run: inout SubsystemRun, _ turn: TurnRecord) -> [SubsystemNotice] {
        if let id = turn.targetID, !run.revealed.contains(id) { run.revealed.append(id) }
        keepTotal(&run)
        return []
    }

    /// Points the GM changes by hand on a topic count in the total too.
    static func afterAdjust(_ run: inout SubsystemRun, _: PointPlace) -> [SubsystemNotice] {
        keepTotal(&run)
        return []
    }

    /// The total is the sum of the topics' points, so the two never drift apart.
    private static func keepTotal(_ run: inout SubsystemRun) {
        guard let total = run.plan.track(.party) else { return }
        let sum = run.plan.targets.reduce(0) { $0 + run.points(at: .target($1.id)) }
        run.add(sum - run.points(at: .track(total.id)), at: .track(total.id))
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

    /// A topic's findings the players have learned, in order: each stays learned once reached.
    func uncovered(of topic: SubsystemTarget) -> [Threshold] {
        topic.thresholds.filter { reached.contains($0.id) }.sorted { $0.points < $1.points }
    }
}
