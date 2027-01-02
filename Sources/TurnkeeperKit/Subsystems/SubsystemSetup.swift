import FightRules
import Foundation

/// Builds the opening state of a subsystem from a planned encounter variant and a party.
public enum SubsystemSetup {
    /// The plan (or a new one of the kind), the party's members as participants in seating order, every total at
    /// its start and the variant's enabled events. Round 0: the GM begins it.
    public static func run(for variant: EncounterVariant, kind: SubsystemKind, party: Party?) -> SubsystemRun {
        let plan = variant.plan(of: kind)
        var run = SubsystemRun(plan: plan, participants: participants(of: party))
        for track in plan.tracks { run.add(track.start, at: .track(track.id)) }
        run.events = variant.events.filter(\.isEnabled)
        run.revealed = revealedAtStart(plan)
        run.opponentPosition = plan.chase?.opponentStart ?? 0
        run.matchChasePointsToTable()
        // Research has no rounds to begin: it is open from the start, and kept for months.
        if plan.kind == .research { run.round = 1 }
        return run
    }

    /// Seated members in seating order, then the rest in the party's order.
    private static func participants(of party: Party?) -> [Participant] {
        guard let party else { return [] }
        let seated = party.seating.compactMap { id in party.members.first { $0.id == id } }
        let rest = party.members.filter { !party.seating.contains($0.id) }
        return (seated + rest).map { member in
            var participant = Participant(name: member.name)
            participant.playerName = member.playerName
            participant.memberID = member.id
            participant.isAway = member.isAway
            return participant
        }
    }

    /// Every target, except in a chase, whose obstacles show as the party reaches them. An NPC's checks and facts
    /// are only ever revealed by the GM.
    private static func revealedAtStart(_ plan: SubsystemPlan) -> [UUID] {
        // A chase shows its obstacles as the party reaches them, research its topics as they are studied.
        plan.kind == .chase || plan.kind == .research ? [] : plan.targets.map(\.id)
    }
}
