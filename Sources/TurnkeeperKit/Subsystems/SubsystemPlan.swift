import Foundation

/// How a chase is set up.
public struct ChaseSettings: Codable, Sendable, Hashable {
    public enum Style: String, Codable, Sendable, Hashable, CaseIterable {
        /// The party pursues; the NPC side acts first each round.
        case chaseDown
        /// The party is pursued and acts first.
        case runAway
        /// The party races the round limit.
        case beatTheClock
    }

    public var style = Style.chaseDown
    /// What the players call the other side, such as "the thief".
    public var opponentName = ""
    /// The obstacle the NPC side starts at: 1 is one ahead of the party, −1 one behind.
    public var opponentStart = 1
    /// How many obstacles ahead the pursued must be at the end of a round to get away; 0 turns that off.
    public var escapeLead = 3
    /// Every obstacle needs as many Chase Points as there are players at the table, as some scenarios say; set
    /// when the run starts, and again when the GM asks on the board.
    public var pointsMatchTable = false

    public init() {}
}

/// One goal of an infiltration, reached by overcoming some of its obstacles.
public struct Objective: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var name: String
    public var obstaclesNeeded: Int

    public init(name: String, obstaclesNeeded: Int = 1) {
        self.name = name
        self.obstaclesNeeded = obstaclesNeeded
    }
}

/// An advantage from preparing for an infiltration, spent to turn a failure into a success.
public struct EdgePoint: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var label: String
    /// When it can be used, such as "only when presenting paperwork".
    public var restriction = ""
    /// What only the GM knows, such as that it is a dud.
    public var gmNote = ""

    public init(label: String) {
        self.label = label
    }
}

/// A subsystem as the GM planned it for one difficulty of an encounter.
public struct SubsystemPlan: Codable, Sendable, Hashable {
    public var kind: SubsystemKind
    public var roundLimit: Int?
    /// How long a round is in the story, such as "15 minutes".
    public var roundLength = ""
    /// GM Core suggests telling the players the DCs of the clear paths.
    public var showsDCsToPlayers = true
    /// Whether the player screen shows how far along each obstacle or NPC is. Influence keeps it to the GM.
    public var showsPointsToPlayers: Bool
    public var targets: [SubsystemTarget] = []
    public var tracks: [PointTrack] = []
    /// What each degree of success does to the totals; used by Victory Points.
    public var outcomes = OutcomeTable.accumulating
    public var chase: ChaseSettings?
    public var objectives: [Objective] = []
    public var edges: [EdgePoint] = []

    public init(kind: SubsystemKind) {
        self.kind = kind
        showsPointsToPlayers = kind != .influence
    }

    /// A new plan of a kind, with the totals the kind needs.
    public static func starting(_ kind: SubsystemKind) -> SubsystemPlan {
        var plan = SubsystemPlan(kind: kind)
        switch kind {
        case .victoryPoints:
            plan.tracks = [PointTrack(role: .party, name: "Victory Points", endPoint: 5)]
        case .chase:
            plan.chase = ChaseSettings()
        case .influence:
            break
        case .infiltration:
            var awareness = PointTrack(role: .awareness, name: "Awareness Points", endPoint: 20)
            awareness.thresholds = [5, 10, 15].map { Threshold(points: $0) }
            plan.tracks = [awareness]
        case .research:
            plan.tracks = [PointTrack(role: .party, name: "Research Points")]
        }
        return plan
    }

    /// The total with a role, if the plan has one.
    public func track(_ role: TrackRole) -> PointTrack? {
        tracks.first { $0.role == role }
    }
}

// A missing field reads as its default (see `KeyedDecodingContainer.decode(_:or:)`).

public extension ChaseSettings {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        style = try container.decode(.style, or: style)
        opponentName = try container.decode(.opponentName, or: opponentName)
        opponentStart = try container.decode(.opponentStart, or: opponentStart)
        escapeLead = try container.decode(.escapeLead, or: escapeLead)
        pointsMatchTable = try container.decode(.pointsMatchTable, or: pointsMatchTable)
    }
}

public extension EdgePoint {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(label: container.decode(String.self, forKey: .label))
        id = try container.decode(UUID.self, forKey: .id)
        restriction = try container.decode(.restriction, or: restriction)
        gmNote = try container.decode(.gmNote, or: gmNote)
    }
}

public extension SubsystemPlan {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(kind: container.decode(SubsystemKind.self, forKey: .kind))
        roundLimit = try container.decodeIfPresent(Int.self, forKey: .roundLimit)
        roundLength = try container.decode(.roundLength, or: roundLength)
        showsDCsToPlayers = try container.decode(.showsDCsToPlayers, or: showsDCsToPlayers)
        showsPointsToPlayers = try container.decode(.showsPointsToPlayers, or: showsPointsToPlayers)
        targets = try container.decode(.targets, or: targets)
        tracks = try container.decode(.tracks, or: tracks)
        outcomes = try container.decode(.outcomes, or: outcomes)
        chase = try container.decodeIfPresent(ChaseSettings.self, forKey: .chase)
        objectives = try container.decode(.objectives, or: objectives)
        edges = try container.decode(.edges, or: edges)
    }
}
