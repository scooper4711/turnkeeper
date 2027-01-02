import Foundation

/// What one kind of subsystem does with a turn, at the edges of a round, and when it ends. Each kind has one;
/// `SubsystemAdvancer` applies them and does what all kinds share (rounds, events, thresholds).
protocol SubsystemRules {
    /// The points a turn changes, before they are applied. Changes of 0 are left out.
    static func changes(for request: TurnRequest, in run: SubsystemRun) -> [PointDelta]
    /// Anything the kind does once a turn's points are in, such as moving a chase on.
    static func afterTurn(_ run: inout SubsystemRun, _ turn: TurnRecord) -> [SubsystemNotice]
    /// Anything the kind does once the GM has changed points by hand, such as overcoming a chase obstacle.
    static func afterAdjust(_ run: inout SubsystemRun, _ place: PointPlace) -> [SubsystemNotice]
    static func startOfRound(_ run: inout SubsystemRun) -> [SubsystemNotice]
    static func endOfRound(_ run: inout SubsystemRun) -> [SubsystemNotice]
    /// How the run has ended, judged by its state alone; nil while it goes on.
    static func ending(of run: SubsystemRun) -> Ending?
}

extension SubsystemRules {
    static func changes(for _: TurnRequest, in _: SubsystemRun) -> [PointDelta] { [] }
    static func afterTurn(_: inout SubsystemRun, _: TurnRecord) -> [SubsystemNotice] { [] }
    static func afterAdjust(_: inout SubsystemRun, _: PointPlace) -> [SubsystemNotice] { [] }
    static func startOfRound(_: inout SubsystemRun) -> [SubsystemNotice] { [] }
    static func endOfRound(_: inout SubsystemRun) -> [SubsystemNotice] { [] }
    static func ending(of _: SubsystemRun) -> Ending? { nil }
}

/// The kinds whose rules haven't been written yet: turns are logged and change nothing.
enum NoRules: SubsystemRules {}

public extension SubsystemRun {
    /// The rounds are up: the GM tried to end the last round, and the limit hasn't been raised since.
    var isOutOfRounds: Bool {
        guard hasReachedRoundLimit, let limit = plan.roundLimit else { return false }
        return round >= limit
    }

    /// How the run has ended, by its kind's rules or by running out of rounds; nil while it goes on.
    var ending: Ending? {
        plan.kind.rules.ending(of: self) ?? (isOutOfRounds ? .outOfRounds : nil)
    }
}

extension SubsystemKind {
    var rules: any SubsystemRules.Type {
        switch self {
        case .victoryPoints: VictoryPointRules.self
        case .chase: ChaseRules.self
        case .influence: InfluenceRules.self
        case .infiltration: InfiltrationRules.self
        case .research: ResearchRules.self
        }
    }
}
