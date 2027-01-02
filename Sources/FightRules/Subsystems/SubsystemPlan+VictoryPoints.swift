import Foundation

/// Which way GM Core's Victory Points run.
public enum VictoryPointStyle: String, Sendable, Hashable, CaseIterable {
    /// The party earns points toward an end point.
    case accumulating
    /// The party starts with points and loses the encounter when they run out.
    case diminishing

    public var title: String {
        switch self {
        case .accumulating: "Accumulating"
        case .diminishing: "Diminishing"
        }
    }
}

/// A scale from GM Core's table of Victory Point subsystems (p. 184), at the top of each of its ranges.
public struct VictoryPointPreset: Sendable, Hashable, Identifiable {
    public let title: String
    public let points: Int
    public let thresholds: [Int]
    public var id: String { title }

    public static let all = [
        VictoryPointPreset(title: "Quick encounter", points: 5, thresholds: []),
        VictoryPointPreset(title: "Long encounter", points: 10, thresholds: [4]),
        VictoryPointPreset(title: "Most of a session", points: 25, thresholds: [5, 10, 15]),
        VictoryPointPreset(title: "Adventure-wide, sideline", points: 20, thresholds: [5, 10, 15]),
        VictoryPointPreset(title: "Adventure-wide, forefront", points: 50, thresholds: [10, 20, 30, 40])
    ]
}

public extension SubsystemPlan {
    var victoryPointStyle: VictoryPointStyle {
        track(.party)?.countsDown == true ? .diminishing : .accumulating
    }

    /// The points the party plays for: the end point it earns them toward, or those it starts with and can lose.
    var victoryPointGoal: Int {
        guard let party = track(.party) else { return 0 }
        return party.countsDown ? party.start : party.endPoint ?? 0
    }

    /// Switches which way the points run, with GM Core's results for that way. The number stays. Choosing the way
    /// they already run changes nothing, so the GM's own results are kept.
    mutating func setVictoryPointStyle(_ style: VictoryPointStyle) {
        guard style != victoryPointStyle else { return }
        let goal = victoryPointGoal
        editTrack(.party) { $0.countsDown = style == .diminishing }
        setVictoryPointGoal(goal)
        // The opposition's results are the GM's own and have no default, so they stay.
        let defaults = style == .diminishing ? OutcomeTable.diminishing : OutcomeTable.accumulating
        for degree in DegreeOfSuccess.allCases { outcomes[degree].party = defaults[degree].party }
    }

    mutating func setVictoryPointGoal(_ points: Int) {
        editTrack(.party) { track in
            if track.countsDown {
                track.start = points
            } else {
                track.start = 0
                track.endPoint = points
            }
        }
    }

    /// Takes a preset's number of points and thresholds, replacing the thresholds there are. Those that are
    /// already at the preset's points stay, with their notes.
    mutating func apply(_ preset: VictoryPointPreset) {
        setVictoryPointGoal(preset.points)
        editTrack(.party) { track in
            guard track.thresholds.map(\.points).sorted() != preset.thresholds else { return }
            track.thresholds = preset.thresholds.map { Threshold(points: $0) }
        }
    }

    /// Adds the other side's total, with the party's number as its end point; nothing when there is one.
    mutating func addOpposition() {
        guard track(.opposition) == nil else { return }
        let end = max(victoryPointGoal, 1)
        tracks.append(PointTrack(role: .opposition, name: "Opposition", endPoint: end))
    }

    mutating func removeOpposition() {
        tracks.removeAll { $0.role == .opposition }
    }
}
