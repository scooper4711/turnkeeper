import FightRules
import Foundation
@testable import TurnkeeperKit

/// A party of four at level 3: Valeros (played by Sam), Kyra, Ezren and Merisiel.
func subsystemParty() -> Party {
    var valeros = PartyMember(name: "Valeros")
    valeros.playerName = "Sam"
    let members = [valeros] + ["Kyra", "Ezren", "Merisiel"].map(PartyMember.init)
    return Party(campaignID: UUID(), name: "Friday table", level: 3, members: members)
}

/// A Victory Point plan: 5 points to win, a threshold at 3, and two obstacles with two checks each.
func victoryPointPlan() -> SubsystemPlan {
    var plan = SubsystemPlan.starting(.victoryPoints)
    plan.tracks[0].thresholds = [Threshold(points: 3, note: "The harbormaster listens")]
    plan.roundLimit = 3
    var ledger = SubsystemTarget(name: "Ledger")
    ledger.checks = [CheckOption(skills: "Society", dc: 15), CheckOption(skills: "Mercantile Lore", dc: 13)]
    var guards = SubsystemTarget(name: "Guards")
    guards.checks = [CheckOption(skills: "Diplomacy", dc: 18), CheckOption(skills: "Intimidation", dc: 20)]
    plan.targets = [ledger, guards]
    return plan
}

/// A run of a plan for `subsystemParty()`, begun in round 1 when asked.
func subsystemRun(_ plan: SubsystemPlan = victoryPointPlan(), begun: Bool = true) -> SubsystemRun {
    var variant = EncounterVariant(label: "Base")
    variant.subsystem = plan
    var run = SubsystemSetup.run(for: variant, kind: plan.kind, party: subsystemParty())
    if begun { run.round = 1 }
    return run
}

/// A plan with every field set, to check that nothing is lost on the way through JSON.
func everyFieldPlan() -> SubsystemPlan {
    var plan = SubsystemPlan.starting(.infiltration)
    plan.roundLimit = 6
    plan.roundLength = "10 minutes"
    plan.showsDCsToPlayers = false
    plan.outcomes = .diminishing
    plan.chase = ChaseSettings()
    plan.chase?.style = .runAway
    plan.chase?.opponentName = "The thief"
    let objective = Objective(name: "Into the vault", obstaclesNeeded: 2)
    plan.objectives = [objective]
    var edge = EdgePoint(label: "Forged papers")
    edge.restriction = "Only when presenting paperwork"
    edge.gmNote = "A dud"
    plan.edges = [edge]
    plan.targets = [everyFieldTarget(objectiveID: objective.id)]
    plan.tracks.append(PointTrack(role: .opposition, name: "Rival", endPoint: 8))
    plan.tracks[0].countsDown = true
    plan.tracks[0].isShownToPlayers = false
    return plan
}

private func everyFieldTarget(objectiveID: UUID) -> SubsystemTarget {
    var target = SubsystemTarget(name: "Guard Post", goal: 2)
    target.level = 4
    target.text = "Guards cluster at a checkpoint."
    target.gmNotes = "The captain is bribable."
    target.checks = [CheckOption(skills: "Deception", dc: 20, note: "to bluff past")]
    target.opponentRounds = 2
    var npc = NPCDetails()
    npc.statistics = "Perception +9, Will +12"
    npc.discovery = [CheckOption(skills: "Perception", dc: 18)]
    npc.thresholds = [Threshold(points: 4, note: "One week")]
    npc.facts = [Fact(kind: .weakness, text: "Old songs")]
    target.npc = npc
    var details = InfiltrationDetails()
    details.role = .complication
    details.scope = .individual
    details.objectiveID = objectiveID
    details.trigger = "5 Awareness Points"
    details.isRepeatable = true
    target.infiltration = details
    return target
}
