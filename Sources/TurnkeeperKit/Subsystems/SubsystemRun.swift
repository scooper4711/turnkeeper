import Foundation

/// A subsystem being run. A value, so every change can be undone by keeping the one before.
public struct SubsystemRun: Codable, Sendable, Hashable {
    /// The run's own copy of the plan, so the GM can change it mid-run without changing the encounter.
    public var plan: SubsystemPlan
    /// 0 until the GM begins.
    public var round = 0
    public var participants: [Participant]
    public var turns: [TurnRecord] = []
    /// The points of every total and every target that has any.
    public var tallies: [PointTally] = []
    /// The targets, check options and facts the players may see.
    public var revealed: [UUID] = []
    /// The thresholds already announced.
    public var reached: [UUID] = []
    /// Chase obstacles overcome, and complications and one-time opportunities dealt with.
    public var resolved: [UUID] = []
    /// Complications triggered and opportunities opened.
    public var active: [UUID] = []
    public var spentEdges: [UUID] = []
    /// In a chase, the obstacle the party is at.
    public var partyPosition = 0
    /// In a chase, the obstacle the NPC side is at.
    public var opponentPosition = 0
    /// In a chase, the rounds the NPC side has spent at its obstacle.
    public var opponentRoundsHere = 0
    /// In a chase, the rounds the party has spent at its obstacle.
    public var roundsAtPosition = 0
    /// Round events planned for the encounter.
    public var events: [EncounterEvent] = []
    /// The GM tried to end the last round the plan allows. Raising the limit lets the run go on.
    public var hasReachedRoundLimit = false

    public init(plan: SubsystemPlan, participants: [Participant]) {
        self.plan = plan
        self.participants = participants
    }
}
