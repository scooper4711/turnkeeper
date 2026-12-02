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
        overcomeIfReached(&run)
    }

    /// Points the GM adds by hand overcome the obstacle the same way.
    static func afterAdjust(_ run: inout SubsystemRun, _: PointPlace) -> [SubsystemNotice] {
        overcomeIfReached(&run)
    }

    private static func overcomeIfReached(_ run: inout SubsystemRun) -> [SubsystemNotice] {
        guard let obstacle = run.currentObstacle,
              run.points(at: .target(obstacle.id)) >= (obstacle.goal ?? 1) else { return [] }
        if !run.resolved.contains(obstacle.id) { run.resolved.append(obstacle.id) }
        place(partyAt: run.partyPosition + 1, in: &run)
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
        run.hasEscapedByLead = false
        run.hasEscapedByLead = run.ending == nil && hasLead(in: run)
        return notices
    }

    /// Who got away or was caught, by the positions, or by a lead that `endOfRound` found.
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
        return run.hasEscapedByLead ? .escaped : nil
    }

    // MARK: Moving

    /// The GM puts the party at an obstacle, which undoes an escape by lead.
    static func moveParty(to position: Int, in run: inout SubsystemRun) {
        place(partyAt: position, in: &run)
        run.hasEscapedByLead = false
    }

    /// Puts the party at an obstacle, shows it to the players, and starts its count of rounds again.
    private static func place(partyAt position: Int, in run: inout SubsystemRun) {
        run.partyPosition = min(max(position, 0), run.plan.targets.count)
        run.roundsAtPosition = 0
        if let obstacle = run.currentObstacle { reveal(obstacle.id, in: &run) }
    }

    /// Moves the NPC side by a number of obstacles, never past the last (Run Away's pursuers may start before the
    /// first), and starts its count of rounds again.
    static func moveOpponent(by steps: Int, in run: inout SubsystemRun) {
        place(opponentAt: run.opponentPosition + steps, in: &run)
        run.hasEscapedByLead = false
    }

    /// One round of the NPC side's pace: it moves on once it has spent its obstacle's rounds there.
    private static func stepOpponent(in run: inout SubsystemRun) {
        run.opponentRoundsHere += 1
        if run.opponentRoundsHere >= roundsNeeded(at: run.opponentPosition, in: run) {
            place(opponentAt: run.opponentPosition + 1, in: &run)
        }
    }

    private static func place(opponentAt position: Int, in run: inout SubsystemRun) {
        run.opponentPosition = min(position, run.plan.targets.count)
        run.opponentRoundsHere = 0
    }

    /// An obstacle's rounds for the NPC side; 1 before the first obstacle, past the last, or when not set.
    private static func roundsNeeded(at position: Int, in run: SubsystemRun) -> Int {
        guard run.plan.targets.indices.contains(position) else { return 1 }
        return max(run.plan.targets[position].opponentRounds ?? 1, 1)
    }

    private static func reveal(_ id: UUID, in run: inout SubsystemRun) {
        if !run.revealed.contains(id) { run.revealed.append(id) }
    }

    /// Whether the side being chased leads by the plan's lead or more; never when the rule is off.
    private static func hasLead(in run: SubsystemRun) -> Bool {
        guard let settings = run.plan.chase, settings.escapeLead > 0 else { return false }
        switch settings.style {
        case .chaseDown: return run.opponentPosition - run.partyPosition >= settings.escapeLead
        case .runAway: return run.partyPosition - run.opponentPosition >= settings.escapeLead
        case .beatTheClock: return false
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
