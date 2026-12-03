import Foundation

/// GM Core's chases (Pathfinder GM Core pp. 192–195, Starfinder GM Core pp. 214–217): the party earns Chase Points
/// on the obstacle it is at, and moves on when it has enough. The NPC side moves at a steady pace: at the start of
/// each round when it is pursued (Chase Down), at the end when it pursues (Run Away), following "the pursued act
/// first". Positions are indexes into the plan's obstacles; their count means past the last one. Obstacles the GM
/// skips are passed over by both sides, and distances count only the others (`chaseStep(at:)`).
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
        case .discover, .edge: amount = 0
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

    /// The party's obstacle, when it has enough Chase Points, is overcome and the party moves on.
    static func overcomeIfReached(_ run: inout SubsystemRun) -> [SubsystemNotice] {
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
        let end = run.chaseStep(at: run.plan.targets.count)
        let party = run.chaseStep(at: run.partyPosition)
        let opponent = run.chaseStep(at: run.opponentPosition)
        switch settings.style {
        case .chaseDown:
            if party >= opponent { return .caught }
            if opponent >= end { return .escaped }
        case .runAway:
            if opponent >= party { return .caught }
            if party >= end { return .escaped }
        case .beatTheClock:
            if party >= end { return .escaped }
        }
        return run.hasEscapedByLead ? .escaped : nil
    }

    // MARK: Moving

    /// The GM puts the party at an obstacle, which undoes an escape by lead. An obstacle the GM moves them to isn't
    /// skipped any more.
    static func moveParty(to position: Int, in run: inout SubsystemRun) {
        if run.plan.targets.indices.contains(position) {
            run.skipped.removeAll { $0 == run.plan.targets[position].id }
        }
        place(partyAt: position, in: &run)
        run.hasEscapedByLead = false
    }

    /// The GM marks an obstacle skipped, or not. A side standing on one it skips moves on to the next.
    static func setSkipped(_ id: UUID, _ isSkipped: Bool, in run: inout SubsystemRun) {
        run.skipped.removeAll { $0 == id }
        guard isSkipped else { return }
        run.skipped.append(id)
        if run.currentObstacle?.id == id { place(partyAt: run.partyPosition, in: &run) }
        if run.plan.targets.indices.contains(run.opponentPosition), run.plan.targets[run.opponentPosition].id == id {
            place(opponentAt: run.opponentPosition, in: &run)
        }
    }

    /// Puts the party at an obstacle, or the next one not skipped, shows it to the players, and starts its count of
    /// rounds again.
    private static func place(partyAt position: Int, in run: inout SubsystemRun) {
        run.partyPosition = run.unskipped(from: min(max(position, 0), run.plan.targets.count))
        run.roundsAtPosition = 0
        // Before Begin the players see nothing; Begin shows the party's obstacle.
        if run.hasStarted, let obstacle = run.currentObstacle { reveal(obstacle.id, in: &run) }
    }

    /// Moves the NPC side by a number of obstacles, never past the last (Run Away's pursuers may start before the
    /// first), and starts its count of rounds again.
    static func moveOpponent(by steps: Int, in run: inout SubsystemRun) {
        if steps < 0 {
            place(opponentBackAt: run.opponentPosition + steps, in: &run)
        } else {
            place(opponentAt: run.opponentPosition + steps, in: &run)
        }
        run.hasEscapedByLead = false
    }

    /// One round of the NPC side's pace: it moves on once it has spent its obstacle's rounds there.
    private static func stepOpponent(in run: inout SubsystemRun) {
        run.opponentRoundsHere += 1
        if run.opponentRoundsHere >= roundsNeeded(at: run.opponentPosition, in: run) {
            place(opponentAt: run.opponentPosition + 1, in: &run)
        }
    }

    /// Going back, a skipped obstacle is passed over toward the start; off the front is one before the first.
    private static func place(opponentBackAt position: Int, in run: inout SubsystemRun) {
        var position = min(position, run.plan.targets.count)
        while run.plan.targets.indices.contains(position), run.isSkipped(run.plan.targets[position]) {
            position -= 1
        }
        run.opponentPosition = position
        run.opponentRoundsHere = 0
    }

    private static func place(opponentAt position: Int, in run: inout SubsystemRun) {
        let position = min(position, run.plan.targets.count)
        run.opponentPosition = position < 0 ? position : run.unskipped(from: position)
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
        let lead = run.chaseStep(at: run.opponentPosition) - run.chaseStep(at: run.partyPosition)
        switch settings.style {
        case .chaseDown: return lead >= settings.escapeLead
        case .runAway: return -lead >= settings.escapeLead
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

    /// How many obstacles not skipped come before a position: the distance that counts in a chase. A position
    /// before the first stays as it is.
    func chaseStep(at position: Int) -> Int {
        guard position > 0 else { return position }
        return plan.targets.prefix(position).filter { !skipped.contains($0.id) }.count
    }

    func isSkipped(_ target: SubsystemTarget) -> Bool {
        skipped.contains(target.id)
    }

    /// The first position from this one whose obstacle isn't skipped; past the last when all the rest are.
    fileprivate func unskipped(from position: Int) -> Int {
        var position = position
        while plan.targets.indices.contains(position), isSkipped(plan.targets[position]) { position += 1 }
        return position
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

    /// The GM marks an obstacle skipped, such as the other of two ways around, or takes the mark away.
    static func setSkipped(_ id: UUID, _ isSkipped: Bool, in run: SubsystemRun) -> SubsystemAdvance {
        changing(run) { run in
            ChaseRules.setSkipped(id, isSkipped, in: &run)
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
