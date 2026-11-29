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
    public static let available: [SubsystemKind] = []
}
