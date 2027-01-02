import Foundation

public extension SubsystemPlan {
    /// The chase's settings, or the defaults for a plan that has none yet.
    var chaseSettings: ChaseSettings { chase ?? ChaseSettings() }

    /// Sets how the chase runs, with the start GM Core gives for it: the quarry one ahead, the pursuers one behind.
    /// Beat the Clock gets a round for each obstacle.
    mutating func setChaseStyle(_ style: ChaseSettings.Style) {
        var settings = chaseSettings
        let wasClock = settings.style == .beatTheClock
        settings.style = style
        settings.opponentStart = Self.standardStart(for: style)
        chase = settings
        if style == .beatTheClock {
            roundLimit = clockRounds(for: targets.count)
        } else if wasClock, roundLimit == clockRounds(for: targets.count) {
            roundLimit = nil
        }
    }

    /// Beat the Clock's round limit follows the obstacles as they are added and removed, while it is the one the
    /// style set; a limit the GM chose stays.
    mutating func keepClockInStep(from previousCount: Int) {
        guard kind == .chase, chase?.style == .beatTheClock, roundLimit == clockRounds(for: previousCount) else {
            return
        }
        roundLimit = clockRounds(for: targets.count)
    }

    private func clockRounds(for obstacles: Int) -> Int { max(obstacles, 1) }

    /// A new target for the planner: in a chase, needing the Chase Points of the last obstacle, or 3.
    var newTarget: SubsystemTarget {
        if kind == .infiltration {
            var obstacle = SubsystemTarget(name: "", goal: 1)
            var details = InfiltrationDetails()
            details.objectiveID = objectives.first?.id
            obstacle.infiltration = details
            return obstacle
        }
        if kind == .influence {
            var npc = SubsystemTarget(name: "")
            npc.npc = NPCDetails()
            return npc
        }
        guard kind == .chase else { return SubsystemTarget(name: "") }
        var target = SubsystemTarget(name: "", goal: 3)
        if let last = targets.last { target.chasePoints = last.chasePoints }
        return target
    }

    /// Every obstacle needs these Chase Points.
    mutating func setChasePoints(_ points: ChasePoints) {
        for index in targets.indices { targets[index].chasePoints = points }
    }

    /// Each obstacle's Chase Points, to put back.
    var chasePointsByObstacle: [ChasePointsOfObstacle] {
        targets.map { ChasePointsOfObstacle(id: $0.id, points: $0.chasePoints) }
    }

    /// Undoes setting every obstacle to `set`: puts back the saved points of the obstacles that still have it.
    /// Obstacles changed or removed since are left as they are.
    mutating func restoreChasePoints(_ saved: [ChasePointsOfObstacle], replacing set: ChasePoints) {
        for entry in saved {
            guard let index = targets.firstIndex(where: { $0.id == entry.id }),
                  targets[index].chasePoints == set else { continue }
            targets[index].chasePoints = entry.points
        }
    }

    /// Whether any obstacle still has these Chase Points, so setting them all can still be undone.
    func hasObstacle(with points: ChasePoints) -> Bool {
        targets.contains { $0.chasePoints == points }
    }

    /// Whether any obstacle's Chase Points follow the players at the table.
    var followsTable: Bool { targets.contains { $0.goalFromTable != nil } }

    /// Why the chase would end as soon as it starts, or could at the end of round 1; nil when it wouldn't.
    var chaseStartWarning: String? {
        guard kind == .chase, let settings = chase else { return nil }
        guard !targets.isEmpty else { return "Add obstacles: without any, the chase ends as soon as it begins." }
        let start = settings.opponentStart
        let movesAtOnce = targets.indices.contains(start) ? (targets[start].opponentRounds ?? 1) <= 1 : true
        switch settings.style {
        case .chaseDown:
            if start <= 0 { return "The quarry starts with the party, so they catch it at once." }
            if start >= targets.count { return "The quarry starts past the last obstacle, so it gets away at once." }
            if start + 1 >= targets.count, movesAtOnce {
                return "The quarry moves at the start of round 1, past the last obstacle, so it gets away at once. Add "
                    + "obstacles, or start it closer."
            }
            if settings.escapeLead > 0, movesAtOnce, start + 1 >= settings.escapeLead {
                return "The quarry moves at the start of round 1: \(start + 1) ahead, it gets away at the end of the "
                    + "round unless the party gets past an obstacle. Turn off the lead that ends it, or start the "
                    + "quarry closer."
            }
        case .runAway:
            if start >= 0 { return "The pursuers start with the party, so they catch them at once." }
        case .beatTheClock:
            break
        }
        return nil
    }

    private static func standardStart(for style: ChaseSettings.Style) -> Int {
        switch style {
        case .chaseDown: 1
        case .runAway: -1
        case .beatTheClock: 0
        }
    }
}

public extension ChaseSettings {
    /// "Starts 2 ahead", "Starts 1 behind" or "Starts with the party".
    var startTitle: String {
        opponentStart == 0 ? "Starts with the party"
            : opponentStart > 0 ? "Starts \(opponentStart) ahead" : "Starts \(-opponentStart) behind"
    }
}

/// An obstacle's Chase Points: a number, or the players at the table and some more or fewer.
public enum ChasePoints: Hashable, Sendable {
    case fixed(Int)
    case table(offset: Int)

    /// The choices the planner offers for every obstacle at once.
    public static let tableChoices = (-2...1).map { ChasePoints.table(offset: $0) }
    public static let fixedChoices = (1...8).map { ChasePoints.fixed($0) }

    /// "3", "Party", "Party − 1" or "Party + 1".
    public var title: String {
        switch self {
        case let .fixed(points): "\(points)"
        case let .table(offset): offset == 0 ? "Party" : offset > 0 ? "Party + \(offset)" : "Party − \(-offset)"
        }
    }

    /// The Chase Points for a number of players at the table, at least 1.
    public func points(players: Int) -> Int {
        switch self {
        case let .fixed(points): max(points, 1)
        case let .table(offset): max(players + offset, 1)
        }
    }
}

/// One obstacle's Chase Points, kept to put back.
public struct ChasePointsOfObstacle: Hashable, Sendable {
    public var id: UUID
    public var points: ChasePoints
}

public extension SubsystemTarget {
    /// Its Chase Points as the GM chose them. Following the table keeps the last number reached as `goal`.
    var chasePoints: ChasePoints {
        get { goalFromTable.map { .table(offset: $0) } ?? .fixed(goal ?? 1) }
        set {
            switch newValue {
            case let .fixed(points):
                goal = max(points, 1)
                goalFromTable = nil
            case let .table(offset):
                goalFromTable = offset
                goal = max(goal ?? 1, 1)
            }
        }
    }
}

public extension SubsystemRun {
    /// Obstacles whose Chase Points follow the table need the players at the table and their offset. The party's
    /// obstacle may be overcome by it.
    mutating func matchChasePointsToTable() {
        let players = present.count
        for index in plan.targets.indices {
            guard let offset = plan.targets[index].goalFromTable else { continue }
            plan.targets[index].goal = ChasePoints.table(offset: offset).points(players: players)
        }
    }
}

public extension SubsystemAdvancer {
    /// The GM sets every obstacle's Chase Points to the players at the table, as some scenarios say.
    static func matchChasePointsToTable(in run: SubsystemRun) -> SubsystemAdvance {
        changing(run) { run in
            run.matchChasePointsToTable()
            return ChaseRules.overcomeIfReached(&run)
        }
    }
}
