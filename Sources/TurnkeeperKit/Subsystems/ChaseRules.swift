import Foundation

/// GM Core's chases (pp. 186–189): the party earns Chase Points on the obstacle it is at, and moves on when it has
/// enough. The NPC side moves at a steady pace: at the start of each round when it is pursued (Chase Down), at the
/// end when it pursues (Run Away), following "the pursued act first". Positions are indexes into the plan's
/// obstacles; their count means past the last one.
enum ChaseRules: SubsystemRules {
    /// The rounds the party may spend at one obstacle before the GM is told to let them around it.
    static let roundsBeforeHint = 3

    /// A turn always goes to the party's current obstacle: +2, +1, 0 or −1 for a check, the points of a turn without
    /// one, and −1 for a pass.
    static func changes(for request: TurnRequest, in run: SubsystemRun) -> [PointDelta] {
        guard let obstacle = run.currentObstacle else { return [] }
        let amount: Int
        switch request.action {
        case let .check(degree): amount = OutcomeTable.accumulating[degree].party
        case let .automatic(points): amount = points
        case .pass: amount = -1
        case .discover: amount = 0
        }
        guard amount != 0 else { return [] }
        return [PointDelta(place: .target(obstacle.id), amount: amount)]
    }

    /// An obstacle with enough points is overcome, and the party moves to the next. Extra points aren't carried.
    static func afterTurn(_ run: inout SubsystemRun, _: TurnRecord) -> [SubsystemNotice] {
        guard let obstacle = run.currentObstacle,
              run.points(at: .target(obstacle.id)) >= (obstacle.goal ?? 1) else { return [] }
        if !run.resolved.contains(obstacle.id) { run.resolved.append(obstacle.id) }
        moveParty(to: run.partyPosition + 1, in: &run)
        return [SubsystemNotice(kind: .overcome, title: "\(obstacle.name) overcome", text: arrivalText(in: run))]
    }

    /// In round 1 the players see their first obstacle. A pursued NPC side moves first.
    static func startOfRound(_ run: inout SubsystemRun) -> [SubsystemNotice] {
        if run.round == 1, let obstacle = run.currentObstacle { reveal(obstacle.id, in: &run) }
        if run.plan.chase?.style == .chaseDown { stepOpponent(in: &run) }
        return []
    }

    /// A pursuing NPC side moves last. After three rounds at one obstacle the GM is reminded of GM Core's advice,
    /// and a lead big enough ends the chase.
    static func endOfRound(_ run: inout SubsystemRun) -> [SubsystemNotice] {
        var notices: [SubsystemNotice] = []
        run.roundsAtPosition += 1
        if run.roundsAtPosition == roundsBeforeHint, let obstacle = run.currentObstacle {
            notices.append(SubsystemNotice(
                kind: .hint, title: "Three rounds at \(obstacle.name)",
                text: "GM Core suggests letting them find another way around."))
        }
        if run.plan.chase?.style == .runAway { stepOpponent(in: &run) }
        if run.ending == nil, let lead = leadEnding(of: run) { notices.append(.ended(lead)) }
        return notices
    }

    /// Who got away or was caught, judged by the positions alone. A lead that ends the chase is judged only at the
    /// end of a round, by `endOfRound`.
    static func ending(of run: SubsystemRun) -> Ending? {
        guard let settings = run.plan.chase else { return nil }
        let end = run.plan.targets.count
        switch settings.style {
        case .chaseDown:
            if run.partyPosition >= run.opponentPosition { return .caught }
            if run.opponentPosition >= end { return .escaped }
        case .runAway:
            if run.opponentPosition >= run.partyPosition { return .caught }
            if run.partyPosition >= end { return .escaped }
        case .beatTheClock:
            if run.partyPosition >= end { return .escaped }
        }
        return nil
    }

    // MARK: Moving

    /// Puts the party at an obstacle, shows it to the players, and starts its count of rounds again.
    static func moveParty(to position: Int, in run: inout SubsystemRun) {
        run.partyPosition = min(max(position, 0), run.plan.targets.count)
        run.roundsAtPosition = 0
        if let obstacle = run.currentObstacle { reveal(obstacle.id, in: &run) }
    }

    /// Moves the NPC side by a number of obstacles, and starts its count of rounds again.
    static func moveOpponent(by steps: Int, in run: inout SubsystemRun) {
        run.opponentPosition += steps
        run.opponentRoundsHere = 0
    }

    /// One round of the NPC side's pace: it moves on once it has spent its obstacle's rounds there.
    private static func stepOpponent(in run: inout SubsystemRun) {
        run.opponentRoundsHere += 1
        if run.opponentRoundsHere >= roundsNeeded(at: run.opponentPosition, in: run) {
            moveOpponent(by: 1, in: &run)
        }
    }

    /// An obstacle's rounds for the NPC side; 1 before the first obstacle, past the last, or when not set.
    private static func roundsNeeded(at position: Int, in run: SubsystemRun) -> Int {
        guard run.plan.targets.indices.contains(position) else { return 1 }
        return max(run.plan.targets[position].opponentRounds ?? 1, 1)
    }

    private static func reveal(_ id: UUID, in run: inout SubsystemRun) {
        if !run.revealed.contains(id) { run.revealed.append(id) }
    }

    /// The side that is ahead by the plan's lead gets away; nil when the rule is off or no one leads that far.
    private static func leadEnding(of run: SubsystemRun) -> Ending? {
        guard let settings = run.plan.chase, settings.escapeLead > 0 else { return nil }
        switch settings.style {
        case .chaseDown: return run.opponentPosition - run.partyPosition >= settings.escapeLead ? .escaped : nil
        case .runAway: return run.partyPosition - run.opponentPosition >= settings.escapeLead ? .escaped : nil
        case .beatTheClock: return nil
        }
    }

    private static func arrivalText(in run: SubsystemRun) -> String {
        run.currentObstacle.map { "Next: \($0.name)." } ?? "That was the last obstacle."
    }
}

public extension SubsystemRun {
    /// In a chase, the obstacle the party is at; nil before the first or past the last.
    var currentObstacle: SubsystemTarget? {
        plan.targets.indices.contains(partyPosition) ? plan.targets[partyPosition] : nil
    }
}

public extension SubsystemAdvancer {
    /// The GM moves the party to an obstacle, such as by a shortcut.
    static func moveParty(to position: Int, in run: SubsystemRun) -> SubsystemAdvance {
        changing(run) { run in
            ChaseRules.moveParty(to: position, in: &run)
            return []
        }
    }

    /// The GM moves the NPC side forward or back.
    static func moveOpponent(by steps: Int, in run: SubsystemRun) -> SubsystemAdvance {
        changing(run) { run in
            ChaseRules.moveOpponent(by: steps, in: &run)
            return []
        }
    }
}
