import Foundation

/// The GM's changes to a plan's targets and totals.
public extension SubsystemPlan {
    /// Replaces the target with the same ID, or adds it at the end. One without a name is named by its place, such
    /// as "Obstacle 2", or the next number no other target's name has.
    mutating func setTarget(_ target: SubsystemTarget) {
        let count = targets.count
        defer { keepClockInStep(from: count) }
        var named = target
        let index = targets.firstIndex { $0.id == target.id }
        if named.name.trimmingCharacters(in: .whitespaces).isEmpty {
            named.name = unusedName(for: target, from: (index ?? targets.count) + 1)
        }
        if let index {
            targets[index] = named
        } else {
            targets.append(named)
        }
    }

    private func unusedName(for target: SubsystemTarget, from place: Int) -> String {
        let taken = Set(targets.filter { $0.id != target.id }.map(\.name))
        var number = place
        while taken.contains("\(kind.targetTitle) \(number)") { number += 1 }
        return "\(kind.targetTitle) \(number)"
    }

    mutating func removeTargets(_ ids: Set<UUID>) {
        let count = targets.count
        targets.removeAll { ids.contains($0.id) }
        keepClockInStep(from: count)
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
    /// Adds a threshold: halfway along for the first, then one past the last to be reached. Where that is beyond the
    /// total, the nearest number to it that is free.
    mutating func addThreshold() {
        let total = countsDown ? start : endPoint ?? 0
        let taken = thresholds.map(\.points)
        guard let last = countsDown ? taken.min() : taken.max() else {
            thresholds.append(Threshold(points: max(total / 2, 1)))
            return
        }
        let next = countsDown ? last - 1 : last + 1
        thresholds.append(Threshold(points: nearestFree(to: next, taken: taken)))
    }

    private func nearestFree(to next: Int, taken: [Int]) -> Int {
        // At its start a diminishing total would reach a threshold at Begin. Research Points have no end.
        let end = countsDown ? max(start - 1, 1) : max(endPoint ?? next, 1)
        let wanted = min(max(next, 1), end)
        let candidates = countsDown ? Array(wanted...end) : (1...wanted).reversed()
        return candidates.first { !taken.contains($0) } ?? wanted
    }
}
