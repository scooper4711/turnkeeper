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
        guard kind == .chase else { return SubsystemTarget(name: "") }
        return SubsystemTarget(name: "", goal: targets.last?.goal ?? 3)
    }

    /// Every obstacle needs this many Chase Points.
    mutating func setChasePoints(_ points: Int) {
        for index in targets.indices { targets[index].goal = max(points, 1) }
    }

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
                return "The quarry moves on as round 1 starts, past the last obstacle, so it gets away at once. Add "
                    + "obstacles, or start it closer."
            }
            if settings.escapeLead > 0, movesAtOnce, start + 1 >= settings.escapeLead {
                return "The quarry moves on as round 1 starts: \(start + 1) ahead, it gets away at the end of the "
                    + "round unless the party moves on. Turn off the lead that ends it, or start the quarry closer."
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

public extension SubsystemRun {
    /// Every obstacle needs as many Chase Points as there are players at the table. The party's obstacle may be
    /// overcome by it.
    mutating func matchChasePointsToTable() {
        plan.setChasePoints(present.count)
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
