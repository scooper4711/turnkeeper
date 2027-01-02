import Foundation

/// Moves a subsystem on: beginning it, a player's turn, the next round, and the GM's own adjustments. Pure
/// functions from a run to the new run and what to tell the GM, like `TurnAdvancer` for fights.
public enum SubsystemAdvancer {
    /// Round 1 begins, with the kind's start of round and the round's events.
    public static func begin(_ run: SubsystemRun) -> SubsystemAdvance {
        changing(run) { run in
            run.round = 1
            return startOfRound(&run)
        }
    }

    /// Records a player's turn and applies what it changes.
    public static func record(_ request: TurnRequest, in run: SubsystemRun) -> SubsystemAdvance {
        changing(run) { run in recordTurn(request, in: &run) }
    }

    /// Ends the round and begins the next. Those in `passingFor` pass first, as the GM chose for players who hadn't
    /// acted. At the round limit the round stays, and the GM is told the rounds are up. Once they are, it changes
    /// nothing until the GM raises the limit. A round's end is done once: a round that stayed, because its end ended
    /// the run or reached the limit, goes straight on to the next when the GM goes on.
    public static func nextRound(_ run: SubsystemRun, passingFor: [UUID] = []) -> SubsystemAdvance {
        guard !run.isOutOfRounds else { return SubsystemAdvance(run: run, notices: []) }
        return changing(run) { run in
            var notices: [SubsystemNotice] = []
            if !run.hasEndedRound {
                let before = run.ending
                notices = endRound(passingFor: passingFor, in: &run)
                // A run that this round's end has just ended stays in it; after Keep Going, rounds go on.
                if run.ending != before, run.ending != nil { return notices }
            }
            if let limit = run.plan.roundLimit, run.round >= limit {
                run.hasReachedRoundLimit = true
                return notices
            }
            run.round += 1
            run.hasEndedRound = false
            run.hasReachedRoundLimit = false
            return notices + startOfRound(&run)
        }
    }

    /// The GM changes the points in a place by hand.
    public static func adjust(_ place: PointPlace, by amount: Int, in run: SubsystemRun) -> SubsystemAdvance {
        changing(run) { run in
            run.add(amount, at: place)
            return run.plan.kind.rules.afterAdjust(&run, place)
        }
    }

    /// What a turn would change, for its button: "+2", "0", "−1", or "+1 Awareness Points" for a total other than
    /// the party's own.
    public static func preview(_ request: TurnRequest, in run: SubsystemRun) -> String {
        let changes = run.plan.kind.rules.changes(for: request, in: run)
        let spent = request.edgeID == nil ? [] : ["−1 Edge Point"]
        guard !changes.isEmpty else { return spent.first ?? "0" }
        return (changes.map { change in
            let amount = signed(change.amount)
            guard case let .track(id) = change.place, let track = run.plan.tracks.first(where: { $0.id == id }),
                  track.role != .party else { return amount }
            return "\(amount) \(track.name)"
        } + spent)
        .joined(separator: ", ")
    }

    // MARK: Shared steps

    /// Applies a change, then announces the thresholds it reached and, when the run has just ended or ends another
    /// way, the ending.
    static func changing(_ run: SubsystemRun,
                         _ change: (inout SubsystemRun) -> [SubsystemNotice]) -> SubsystemAdvance {
        var run = run
        let before = run.ending
        var notices = change(&run)
        notices += settle(&run, endingBefore: before)
        return SubsystemAdvance(run: run, notices: notices)
    }

    private static func recordTurn(_ request: TurnRequest, in run: inout SubsystemRun) -> [SubsystemNotice] {
        let rules = run.plan.kind.rules
        let applied = rules.changes(for: request, in: run).map { run.add($0.amount, at: $0.place) }
        var turn = TurnRecord(round: run.round, participantID: request.participantID, targetID: request.targetID,
                              action: request.action, changes: applied.filter { $0.amount != 0 })
        if let edge = request.edgeID {
            turn.edgeID = edge
            run.spentEdges.append(edge)
        }
        run.turns.append(turn)
        return rules.afterTurn(&run, turn)
    }

    /// The passes the GM chose, the kind's end of round and the round's end events, once per round.
    private static func endRound(passingFor: [UUID], in run: inout SubsystemRun) -> [SubsystemNotice] {
        var notices = passingFor.flatMap { recordTurn(TurnRequest(.pass, by: $0), in: &run) }
        notices += run.plan.kind.rules.endOfRound(&run) + events(.endOfRound, in: run)
        run.hasEndedRound = true
        return notices
    }

    private static func startOfRound(_ run: inout SubsystemRun) -> [SubsystemNotice] {
        run.plan.kind.rules.startOfRound(&run) + events(.startOfRound, in: run)
    }

    /// The round's planned events with this trigger.
    private static func events(_ trigger: EventTrigger, in run: SubsystemRun) -> [SubsystemNotice] {
        run.events.filter { $0.isEnabled && $0.trigger == trigger && $0.occurrence.includes(round: run.round) }
            .map { SubsystemNotice(kind: .event, title: $0.label, text: $0.text) }
    }

    private static func signed(_ amount: Int) -> String {
        amount > 0 ? "+\(amount)" : amount < 0 ? "−\(-amount)" : "0"
    }
}
