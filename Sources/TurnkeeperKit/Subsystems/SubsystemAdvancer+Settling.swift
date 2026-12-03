import Foundation

extension SubsystemAdvancer {
    /// After every change: thresholds newly met are announced once, those no longer met can be announced again,
    /// and a run that has just ended, or now ends another way, says how.
    static func settle(_ run: inout SubsystemRun, endingBefore: Ending?) -> [SubsystemNotice] {
        var notices: [SubsystemNotice] = []
        for state in thresholdStates(of: run) {
            let isReached = run.reached.contains(state.threshold.id)
            if state.isMet, !isReached {
                run.reached.append(state.threshold.id)
                notices.append(SubsystemNotice(kind: .threshold, title: state.title, text: state.threshold.note))
            } else if !state.isMet, isReached, !state.isKept {
                run.reached.removeAll { $0 == state.threshold.id }
            }
        }
        if let ending = run.ending, ending != endingBefore { notices.append(.ended(ending)) }
        return notices
    }

    /// Every threshold of the totals and the NPCs, in the order they are reached, and whether each is met now.
    private static func thresholdStates(of run: SubsystemRun) -> [ThresholdState] {
        let tracks = run.plan.tracks.flatMap { track in
            let value = run.points(at: .track(track.id))
            return track.thresholds.sorted { track.countsDown ? $0.points > $1.points : $0.points < $1.points }
                .map { threshold in
                    ThresholdState(threshold: threshold, title: "\(track.name): \(threshold.points)",
                                   isMet: track.countsDown ? value <= threshold.points : value >= threshold.points)
                }
        }
        let npcs = run.plan.targets.flatMap { target in
            let value = run.points(at: .target(target.id))
            return target.allThresholds.sorted { $0.points < $1.points }.map { threshold in
                ThresholdState(threshold: threshold, title: "\(target.name): \(threshold.points)",
                               isMet: value >= threshold.points,
                               isKept: run.plan.kind == .research && target.thresholds.contains(threshold))
            }
        }
        return tracks + npcs
    }
}

private struct ThresholdState {
    var threshold: Threshold
    var title: String
    var isMet: Bool
    /// A research finding stays learned once reached, even when a critical failure lowers its topic.
    var isKept = false
}
