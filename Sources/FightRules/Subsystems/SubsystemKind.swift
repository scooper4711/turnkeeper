import Foundation

/// The Victory Point subsystems of GM Core an encounter can be, instead of a fight. Each counts points toward goals
/// over rounds in which every player acts once, in any order.
///
/// Stored types of the subsystems hold no `Set` and no `Dictionary` with keys other than strings: their JSON order
/// varies between runs, so a record's content digest would change and sync would send it again.
public enum SubsystemKind: String, Codable, Sendable, Hashable, CaseIterable {
    /// Victory Points as GM Core describes them for a subsystem of the GM's own.
    case victoryPoints
    case chase
    case influence
    case infiltration
    case research

    /// The kinds this build can plan and run. Each kind is added with its planner, so an unfinished one is never
    /// offered.
    public static let available: [SubsystemKind] = [.victoryPoints, .chase, .influence, .infiltration, .research]

    /// What the subsystem is called.
    public var title: String {
        switch self {
        case .victoryPoints: "Victory Points"
        case .chase: "Chase"
        case .influence: "Influence"
        case .infiltration: "Infiltration"
        case .research: "Research"
        }
    }

    /// What one of its targets is.
    public var targetTitle: String {
        switch self {
        case .victoryPoints, .chase, .infiltration: "Obstacle"
        case .influence: "NPC"
        case .research: "Topic"
        }
    }

    /// What several of its targets are called, as a heading.
    public var targetsTitle: String { "\(targetTitle)s" }

    /// "1 obstacle", "3 research checks" or "2 NPCs".
    public func targetCount(_ count: Int) -> String {
        let noun = self == .influence ? targetTitle : targetTitle.lowercased()
        return "\(count) \(noun)\(count == 1 ? "" : "s")"
    }

    /// Whether turns earn points on a target itself, which then has a number of them to reach. Victory Points go to
    /// the totals, and an NPC's goals are its thresholds.
    public var countsPointsOnTargets: Bool {
        switch self {
        case .chase, .infiltration, .research: true
        case .victoryPoints, .influence: false
        }
    }
}
