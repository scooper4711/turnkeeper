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
    /// In a chase, obstacles the GM has marked skipped, such as the other of two ways around: no one has to clear
    /// them, and they don't count in how far apart the sides are.
    public var skipped: [UUID] = []
    /// In a chase, one side got away by its lead at the end of a round. Only then is the lead judged, so the run
    /// keeps it; moving either side clears it.
    public var hasEscapedByLead = false
    /// Round events planned for the encounter.
    public var events: [EncounterEvent] = []
    /// The end of this round has been done: passes, the kind's end of round and its events. Cleared as the next round
    /// begins.
    public var hasEndedRound = false
    /// The GM tried to end the last round the plan allows. Raising the limit lets the run go on.
    public var hasReachedRoundLimit = false
    /// The GM has changed the run on its board, perhaps before Begin: points, who is away or what the players see.
    public var isAdjusted = false

    public init(plan: SubsystemPlan, participants: [Participant]) {
        self.plan = plan
        self.participants = participants
    }
}

public extension SubsystemRun {
    /// A missing field reads as its default (see `KeyedDecodingContainer.decode(_:or:)`).
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(plan: container.decode(SubsystemPlan.self, forKey: .plan),
                      participants: container.decode([Participant].self, forKey: .participants))
        round = try container.decode(.round, or: round)
        turns = try container.decode(.turns, or: turns)
        tallies = try container.decode(.tallies, or: tallies)
        revealed = try container.decode(.revealed, or: revealed)
        reached = try container.decode(.reached, or: reached)
        resolved = try container.decode(.resolved, or: resolved)
        active = try container.decode(.active, or: active)
        spentEdges = try container.decode(.spentEdges, or: spentEdges)
        partyPosition = try container.decode(.partyPosition, or: partyPosition)
        opponentPosition = try container.decode(.opponentPosition, or: opponentPosition)
        opponentRoundsHere = try container.decode(.opponentRoundsHere, or: opponentRoundsHere)
        roundsAtPosition = try container.decode(.roundsAtPosition, or: roundsAtPosition)
        hasEscapedByLead = try container.decode(.hasEscapedByLead, or: hasEscapedByLead)
        skipped = try container.decode(.skipped, or: skipped)
        events = try container.decode(.events, or: events)
        hasEndedRound = try container.decode(.hasEndedRound, or: hasEndedRound)
        hasReachedRoundLimit = try container.decode(.hasReachedRoundLimit, or: hasReachedRoundLimit)
        isAdjusted = try container.decode(.isAdjusted, or: isAdjusted)
    }
}
