import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Victory Point subsystems: setting up a run")
struct SubsystemSetupTests {
    private func run(_ plan: SubsystemPlan?, kind: SubsystemKind = .victoryPoints, party: Party? = subsystemParty(),
                     events: [EncounterEvent] = []) -> SubsystemRun {
        var variant = EncounterVariant(label: "Base")
        variant.subsystem = plan
        variant.events = events
        return SubsystemSetup.run(for: variant, kind: kind, party: party)
    }

    @Test("Players come in seating order, then the rest, with their player names; nobody has acted")
    func seating() {
        var party = subsystemParty()
        party.seating = [party.members[2].id, party.members[0].id]
        party.members[3].isAway = true
        let result = run(victoryPointPlan(), party: party)
        #expect(result.participants.map(\.name) == ["Ezren", "Valeros", "Kyra", "Merisiel"])
        #expect(result.participants[1].playerName == "Sam")
        #expect(result.participants.map(\.memberID) == [2, 0, 1, 3].map { party.members[$0].id })
        #expect(result.present.count == 3)
        #expect(result.round == 0 && result.turns.isEmpty && !result.hasStarted)
    }

    @Test("Without a party there are no players")
    func noParty() {
        #expect(run(victoryPointPlan(), party: nil).participants.isEmpty)
    }

    @Test("Totals start where the plan says")
    func trackStarts() {
        var plan = victoryPointPlan()
        plan.tracks[0].countsDown = true
        plan.tracks[0].start = 6
        plan.tracks.append(PointTrack(role: .opposition, name: "Rival", endPoint: 5))
        let result = run(plan)
        #expect(result.value(of: .party) == 6 && result.value(of: .opposition) == 0)
        #expect(result.tallies.count == 1)
    }

    @Test("Without a plan the kind's starting plan is used")
    func startingPlan() {
        let result = run(nil, kind: .research)
        #expect(result.plan.kind == .research && result.plan.track(.party)?.name == "Research Points")
    }

    @Test("A plan left from before the encounter changed its type isn't run")
    func stalePlan() {
        let result = run(victoryPointPlan(), kind: .research)
        #expect(result.plan.kind == .research && result.plan.targets.isEmpty)
        var encounter = Encounter(scenarioID: UUID(), name: "A")
        encounter.subsystemKind = .research
        var variant = EncounterVariant(label: "Base")
        variant.subsystem = victoryPointPlan()
        encounter.setVariant(variant)
        #expect(encounter.plan("Base")?.kind == .research)
    }

    @Test("Only enabled events come along")
    func events() {
        let arrives = EncounterEvent(label: "The watch arrives", trigger: .startOfRound, occurrence: .onlyRound(3))
        var quiet = EncounterEvent(label: "Bells", trigger: .endOfRound)
        quiet.isEnabled = false
        #expect(run(victoryPointPlan(), events: [arrives, quiet]).events.map(\.label) == ["The watch arrives"])
    }

    @Test("Every target shows at the start, except a chase's, which show as the party reaches them")
    func revealed() {
        let plan = victoryPointPlan()
        #expect(run(plan).revealed == plan.targets.map(\.id))
        var chase = SubsystemPlan.starting(.chase)
        chase.targets = plan.targets
        chase.chase?.opponentStart = -1
        let result = run(chase, kind: .chase)
        #expect(result.revealed.isEmpty)
        #expect(result.opponentPosition == -1 && result.partyPosition == 0)
    }
}
