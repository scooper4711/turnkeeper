import Foundation

/// How far along something with an end is: an obstacle that needs 3 points, with 1 earned, is at 1 of 3.
public struct PointGauge: Codable, Sendable, Hashable {
    /// When the bar turns red.
    public enum Warning: String, Codable, Sendable {
        /// A goal for the party to reach.
        case never
        /// A total that counts down: running out is bad news for the party.
        case whenLow
        /// Awareness or the opposition's points: filling up is.
        case whenNearlyFull
    }

    /// Between 0 and `total`.
    public var points: Int
    public var total: Int
    /// Where the thresholds fall on the bar, in points; empty where there are none.
    public var marks: [Int]
    public var warning: Warning

    public init(points: Int, total: Int, marks: [Int] = [], warning: Warning = .never) {
        self.points = min(max(points, 0), total)
        self.total = total
        self.marks = marks
        self.warning = warning
    }

    public var isFull: Bool { points >= total }

    /// Whether the bar turns red: a quarter or less of it is between the points and the end that warns.
    public var isAlarming: Bool {
        switch warning {
        case .never: false
        case .whenLow: points * 4 <= total
        case .whenNearlyFull: (total - points) * 4 <= total
        }
    }
}

public extension SubsystemRun {
    /// An obstacle's or a research check's points toward its goal, a player's own on an individual obstacle, or an
    /// NPC's toward its highest threshold; nil for a target with neither.
    func gauge(for target: SubsystemTarget, participant: UUID? = nil) -> PointGauge? {
        let marks = target.allThresholds.map(\.points)
        if target.goal == nil, let top = marks.max(), top > 0 {
            return PointGauge(points: points(at: .target(target.id)), total: top, marks: marks)
        }
        guard let goal = target.goal, goal > 0 else { return nil }
        let place = participant.map { PointPlace.targetFor(target: target.id, participant: $0) } ?? .target(target.id)
        return PointGauge(points: points(at: place), total: goal, marks: marks.filter { $0 <= goal })
    }

    /// A total with an end: its points toward the end point, or what it still has of a start it counts down from;
    /// nil for one without.
    func gauge(for track: PointTrack) -> PointGauge? {
        guard let total = track.countsDown ? track.start : track.endPoint, total > 0 else { return nil }
        return PointGauge(points: points(at: .track(track.id)), total: total,
                          marks: track.thresholds.map(\.points), warning: warning(for: track))
    }

    private func warning(for track: PointTrack) -> PointGauge.Warning {
        if track.countsDown { return .whenLow }
        return track.role == .party ? .never : .whenNearlyFull
    }
}
