import Foundation

/// Where each player is in an infiltration: the obstacles they have overcome and the objective they are on.
public struct InfiltrationProgress: Sendable {
    public let run: SubsystemRun

    public init(run: SubsystemRun) {
        self.run = run
    }

    /// Where a player's points on an obstacle go: their own on an individual obstacle, the party's pool on a group one.
    static func place(of target: SubsystemTarget, for participant: UUID) -> PointPlace {
        target.isIndividual ? .targetFor(target: target.id, participant: participant) : .target(target.id)
    }

    /// Whether the obstacle is overcome for a player: their own points on an individual obstacle, the pool on a group
    /// one, have reached its Infiltration Points (none counts as 1).
    public func isOvercome(_ target: SubsystemTarget, by participant: UUID) -> Bool {
        run.points(at: Self.place(of: target, for: participant)) >= (target.goal ?? 1)
    }

    /// The obstacles of an objective.
    public func obstacles(of objective: Objective) -> [SubsystemTarget] {
        run.plan.targets.filter { $0.infiltrationRole == .obstacle && $0.infiltration?.objectiveID == objective.id }
    }

    /// How many of an objective's obstacles a player has overcome. A group obstacle counts for everyone.
    public func count(for participant: UUID, in objective: Objective) -> Int {
        obstacles(of: objective).filter { isOvercome($0, by: participant) }.count
    }

    /// The objective a player is on: the first they haven't finished; the number of objectives once they have
    /// finished them all.
    public func objectiveIndex(of participant: UUID) -> Int {
        run.plan.objectives.firstIndex { count(for: participant, in: $0) < $0.obstaclesNeeded }
            ?? run.plan.objectives.count
    }

    /// The objective a player is on; nil once they have finished them all.
    public func objective(of participant: UUID) -> Objective? {
        let index = objectiveIndex(of: participant)
        return run.plan.objectives.indices.contains(index) ? run.plan.objectives[index] : nil
    }

    /// Whether a player can work on an obstacle now: it belongs to their objective (or to none) and isn't overcome for
    /// them.
    public func canAct(_ participant: UUID, on target: SubsystemTarget) -> Bool {
        // Complications and opportunities in play are open to everyone at the table.
        guard target.infiltrationRole == .obstacle else { return run.isPending(target.id) }
        guard !isOvercome(target, by: participant) else { return false }
        guard let objectiveID = target.infiltration?.objectiveID else { return true }
        return objective(of: participant)?.id == objectiveID
    }

    /// The players at the table on an objective, in seating order.
    public func players(on objective: Objective) -> [Participant] {
        run.present.filter { self.objective(of: $0.id)?.id == objective.id }
    }
}

public extension SubsystemRun {
    var infiltration: InfiltrationProgress { InfiltrationProgress(run: self) }
}

extension SubsystemRun {
    /// An infiltration as the players see it: each player's objective under their name, only the revealed obstacles
    /// of objectives someone is on, a group obstacle with the pool's bar, an individual one with a mark for each player
    /// on its objective, done once they have overcome it.
    func infiltrationScreen(_ screen: PlayerScreenSubsystem) -> PlayerScreenSubsystem {
        guard plan.kind == .infiltration else { return screen }
        let progress = infiltration
        var screen = screen
        screen.players = screen.players.map { player in
            var player = player
            player.note = progress.objective(of: player.id)?.name ?? "Through"
            return player
        }
        let current = Set(present.compactMap { progress.objective(of: $0.id)?.id })
        screen.items = screen.items.compactMap { item in
            guard let target = target(item.id) else { return item }
            // A complication or opportunity is the players' only once the GM has triggered or opened it.
            if target.infiltrationRole != .obstacle { return isPending(target.id) ? item : nil }
            if let objectiveID = target.infiltration?.objectiveID, !current.contains(objectiveID) { return nil }
            guard target.isIndividual else { return item }
            var item = item
            item.gauge = nil
            let players = target.infiltration?.objectiveID
                .flatMap { id in plan.objectives.first { $0.id == id } }
                .map(progress.players(on:)) ?? present
            item.marks = players.map { .init(id: $0.id, name: $0.name, isDone: progress.isOvercome(target, by: $0.id)) }
            return item
        }
        return screen
    }
}

public extension SubsystemRun {
    /// What the board says under a player's name: in an infiltration, the objective they are on, or "Through".
    func boardNote(for participant: UUID) -> String {
        guard plan.kind == .infiltration, !plan.objectives.isEmpty else { return "" }
        return infiltration.objective(of: participant)?.name ?? "Through"
    }

    /// Why a player can't work on an infiltration obstacle now; nil when they can.
    func whyNot(_ participant: Participant, on target: SubsystemTarget) -> String? {
        let progress = infiltration
        guard !progress.canAct(participant.id, on: target) else { return nil }
        if target.infiltrationRole != .obstacle { return "Not in play" }
        if progress.isOvercome(target, by: participant.id) {
            return target.isIndividual ? "\(participant.name) has overcome this" : "The party has overcome this"
        }
        if let objective = progress.objective(of: participant.id) {
            return "\(participant.name) is on \(objective.name)"
        }
        return "\(participant.name) is through"
    }
}
