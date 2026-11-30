import Foundation

/// The GM's changes to a plan's targets and totals.
public extension SubsystemPlan {
    /// Replaces the target with the same ID, or adds it at the end. One without a name is named by its place, such
    /// as "Obstacle 2".
    mutating func setTarget(_ target: SubsystemTarget) {
        var named = target
        let index = targets.firstIndex { $0.id == target.id }
        if named.name.trimmingCharacters(in: .whitespaces).isEmpty {
            named.name = "\(kind.targetTitle) \((index ?? targets.count) + 1)"
        }
        if let index {
            targets[index] = named
        } else {
            targets.append(named)
        }
    }

    mutating func removeTargets(_ ids: Set<UUID>) {
        targets.removeAll { ids.contains($0.id) }
    }

    /// Changes the total with a role; nothing when the plan has none.
    mutating func editTrack(_ role: TrackRole, _ edit: (inout PointTrack) -> Void) {
        guard let index = tracks.firstIndex(where: { $0.role == role }) else { return }
        edit(&tracks[index])
    }
}

public extension SubsystemTarget {
    /// The ways to overcome it as one printed line (see `CheckOptionParser`).
    var checksLine: String { CheckOptionParser.text(for: checks) }

    /// Reads the ways to overcome it from a line. An unchanged line keeps the options it has, and with them their
    /// IDs and whatever its exact wording couldn't carry.
    mutating func setChecks(from line: String) {
        guard line != checksLine else { return }
        checks = CheckOptionParser.options(from: line)
    }
}

public extension PointTrack {
    /// Adds a threshold: halfway along for the first, else one past the highest.
    mutating func addThreshold() {
        let total = countsDown ? start : endPoint ?? 0
        let points = thresholds.map(\.points).max().map { $0 + 1 } ?? max(total / 2, 1)
        thresholds.append(Threshold(points: points))
    }
}
