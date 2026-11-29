import Foundation

/// What is left of something with an end, drawn like hit points: an obstacle that needs 3 points, with 1 earned,
/// has 2 of 3 left.
public struct PointGauge: Codable, Sendable, Hashable {
    public var left: Int
    public var total: Int
    /// Where the thresholds fall on the bar, as points left; empty where there are none.
    public var marks: [Int]
    /// Running out is bad news for the party, as with a total that counts down; false for a goal to reach.
    public var warnsWhenLow: Bool

    public init(left: Int, total: Int, marks: [Int] = [], warnsWhenLow: Bool = false) {
        self.left = left
        self.total = total
        self.marks = marks
        self.warnsWhenLow = warnsWhenLow
    }

    /// Whether the bar turns red, as hit points do: a quarter or less is left of something that warns.
    public var isLow: Bool { warnsWhenLow && left * 4 <= total }
}

public extension SubsystemRun {
    /// An obstacle's or a research check's points toward its goal, a player's own on an individual obstacle, or an
    /// NPC's toward its highest threshold; nil for a target with neither.
    func gauge(for target: SubsystemTarget, participant: UUID? = nil) -> PointGauge? {
        if let thresholds = target.npc?.thresholds.map(\.points), let top = thresholds.max(), top > 0 {
            let points = self.points(at: .target(target.id))
            return PointGauge(left: max(top - points, 0), total: top, marks: thresholds.map { top - $0 })
        }
        guard let goal = target.goal, goal > 0 else { return nil }
        let place = participant.map { PointPlace.targetFor(target: target.id, participant: $0) } ?? .target(target.id)
        return PointGauge(left: max(goal - points(at: place), 0), total: goal)
    }

    /// A total with an end: what is left to the end point, or of a total that counts down; nil for one without.
    func gauge(for track: PointTrack) -> PointGauge? {
        let value = points(at: .track(track.id))
        if track.countsDown {
            guard track.start > 0 else { return nil }
            return PointGauge(left: min(max(value, 0), track.start), total: track.start,
                              marks: track.thresholds.map(\.points), warnsWhenLow: true)
        }
        guard let end = track.endPoint, end - track.start > 0 else { return nil }
        let total = end - track.start
        // Awareness and the opposition's points end badly for the party.
        return PointGauge(left: min(max(end - value, 0), total), total: total,
                          marks: track.thresholds.map { end - $0.points }, warnsWhenLow: track.role != .party)
    }
}
