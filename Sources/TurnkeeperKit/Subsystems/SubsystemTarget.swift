import Foundation

/// One way to attempt something, as printed: "DC 15 Acrobatics or Athletics to weave or push through".
public struct CheckOption: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    /// "Acrobatics or Athletics", or a difficulty and skills where no DC is set, such as "hard Thievery".
    public var skills: String
    public var dc: Int?
    /// "to weave or push through".
    public var note = ""

    public init(skills: String, dc: Int? = nil, note: String = "") {
        self.skills = skills
        self.dc = dc
        self.note = note
    }
}

/// A number of points at which something happens, such as "Influence 6: a month to pay the back rent".
public struct Threshold: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var points: Int
    public var note = ""

    public init(points: Int, note: String = "") {
        self.points = points
        self.note = note
    }
}

/// Something about an NPC the players can learn by Discovering it.
public struct Fact: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable, Hashable, CaseIterable {
        case resistance, weakness, bias
    }

    public var id = UUID()
    public var kind: Kind
    public var text: String

    public init(kind: Kind, text: String) {
        self.kind = kind
        self.text = text
    }
}

/// An NPC's influence stat block, beyond its name, level, description and Influence skills.
public struct NPCDetails: Codable, Sendable, Hashable {
    /// "Perception +9, Will +12".
    public var statistics = ""
    /// The checks to Discover the NPC's preferences.
    public var discovery: [CheckOption] = []
    /// Influence Points and the benefit of reaching them.
    public var thresholds: [Threshold] = []
    public var facts: [Fact] = []

    public init() {}
}

/// What an infiltration's target is, and whom it counts for.
public struct InfiltrationDetails: Codable, Sendable, Hashable {
    public enum Role: String, Codable, Sendable, Hashable {
        /// Gives Infiltration Points toward an objective.
        case obstacle
        /// Must be dealt with before the players involved go on.
        case complication
        /// Gives a benefit, but no Infiltration Points.
        case opportunity
    }

    public enum Scope: String, Codable, Sendable, Hashable {
        /// The players pool their points, and overcoming it once counts for all of them.
        case group
        /// Each player earns the points and overcomes it on their own.
        case individual
    }

    public var role = Role.obstacle
    public var scope = Scope.group
    /// The objective an obstacle belongs to.
    public var objectiveID: UUID?
    /// When a complication or opportunity comes up, such as "The PCs reach 5 Awareness Points for the first time".
    public var trigger = ""
    /// Whether an opportunity can be taken more than once, like causing a distraction.
    public var isRepeatable = false

    public init() {}
}

/// Something on the right side of a subsystem's board: an obstacle, an NPC or a research check.
public struct SubsystemTarget: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var name: String
    public var level: Int?
    /// What the players are told, such as "Throngs of people crowd the streets".
    public var text = ""
    /// The GM's own notes, never shown to the players.
    public var gmNotes = ""
    /// The ways to overcome it, Influence skills, or research checks.
    public var checks: [CheckOption] = []
    /// The points needed to overcome it, or a research check's maximum. Nil when it has none.
    public var goal: Int?
    /// In a chase, the rounds the NPC side takes to clear it; nil is one.
    public var opponentRounds: Int?
    public var npc: NPCDetails?
    public var infiltration: InfiltrationDetails?

    public init(name: String, goal: Int? = nil) {
        self.name = name
        self.goal = goal
    }
}
