import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Victory Point subsystems: the stored model")
struct SubsystemModelTests {
    private func roundTrip<Value: Codable>(_ value: Value) throws -> Value {
        try JSONDecoder().decode(Value.self, from: try JSONEncoder().encode(value))
    }

    @Test("A plan with every field set survives JSON")
    func planRoundTrip() throws {
        let plan = everyFieldPlan()
        #expect(try roundTrip(plan) == plan)
    }

    @Test("A run with turns, tallies and positions survives JSON")
    func runRoundTrip() throws {
        var run = subsystemRun(everyFieldPlan())
        let target = run.plan.targets[0].id
        let player = run.participants[0].id
        run.add(2, at: .targetFor(target: target, participant: player))
        run.turns = [TurnRecord(round: 1, participantID: player, targetID: target, action: .check(.criticalSuccess),
                                changes: [PointDelta(place: .target(target), amount: 2)]),
                     TurnRecord(round: 1, participantID: player, targetID: nil, action: .automatic(points: 1),
                                changes: []),
                     TurnRecord(round: 1, participantID: player, targetID: nil, action: .pass, changes: []),
                     TurnRecord(round: 1, participantID: player, targetID: nil, action: .discover(.failure),
                                changes: [])]
        run.reached = [UUID()]
        run.partyPosition = 2
        run.opponentRoundsHere = 1
        #expect(try roundTrip(run) == run)
    }

    @Test("Records saved before the subsystems read as fights")
    func olderRecords() throws {
        let encounter = Encounter(scenarioID: UUID(), name: "A. Docks")
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(encounter)) as? [String: Any]
        json?["subsystemKind"] = nil
        let data = try JSONSerialization.data(withJSONObject: json ?? [:])
        let decoded = try JSONDecoder().decode(Encounter.self, from: data)
        #expect(decoded.subsystemKind == nil && decoded.plan("Base") == nil)
        let context = SessionContext(campaignID: UUID(), encounterID: UUID(), variantLabel: "Base", name: "Fight")
        let session = try roundTrip(CombatSession(context: context, state: CombatState()))
        #expect(session.subsystem == nil)
    }

    @Test("An encounter with a kind but no plan yet gets the kind's starting plan")
    func startingPlan() {
        var encounter = Encounter(scenarioID: UUID(), name: "Chase A")
        encounter.subsystemKind = .infiltration
        let plan = encounter.plan("Base")
        #expect(plan?.kind == .infiltration)
        #expect(plan?.track(.awareness)?.endPoint == 20)
        #expect(plan?.track(.awareness)?.thresholds.map(\.points) == [5, 10, 15])
        var variant = EncounterVariant(label: "Base")
        var planned = SubsystemPlan.starting(.infiltration)
        planned.targets = victoryPointPlan().targets
        variant.subsystem = planned
        encounter.setVariant(variant)
        #expect(encounter.plan("Base")?.targets.map(\.name) == ["Ledger", "Guards"])
    }

    @Test("Each kind starts with the totals it needs", arguments: SubsystemKind.allCases)
    func startingTracks(kind: SubsystemKind) {
        let plan = SubsystemPlan.starting(kind)
        let roles: [SubsystemKind: [TrackRole]] = [.victoryPoints: [.party], .chase: [], .influence: [],
                                                   .infiltration: [.awareness], .research: [.party]]
        #expect(plan.tracks.map(\.role) == roles[kind])
        #expect((plan.chase != nil) == (kind == .chase))
        #expect(plan.showsPointsToPlayers == (kind != .influence))
    }

    @Test("A session's content digest is the same after a trip through JSON")
    func stableDigest() throws {
        let context = SessionContext(campaignID: UUID(), encounterID: UUID(), variantLabel: "Base", name: "Talk")
        var session = CombatSession(context: context, state: CombatState())
        var run = subsystemRun(everyFieldPlan())
        run.add(3, at: .track(run.plan.tracks[0].id))
        session.subsystem = run
        #expect(try roundTrip(session).contentDigest() == session.contentDigest())
    }

    @Test("GM Core's two outcome tables")
    func outcomeTables() {
        let degrees = DegreeOfSuccess.allCases
        #expect(degrees.map { OutcomeTable.accumulating[$0].party } == [2, 1, 0, -1])
        #expect(degrees.map { OutcomeTable.diminishing[$0].party } == [1, 0, -1, -2])
        #expect(degrees.allSatisfy { OutcomeTable.accumulating[$0].opposition == 0 })
    }

    @Test("Points never go below 0, and adding says what was really added")
    func floorAtZero() {
        var run = subsystemRun()
        let place = PointPlace.track(run.plan.tracks[0].id)
        #expect(run.add(2, at: place).amount == 2)
        #expect(run.add(-5, at: place).amount == -2)
        #expect(run.points(at: place) == 0)
        #expect(run.value(of: .party) == 0 && run.value(of: .awareness) == 0)
        #expect(run.target(run.plan.targets[1].id)?.name == "Guards")
    }

    @Test("Who has acted is counted per round")
    func turnsPerRound() {
        var run = subsystemRun()
        let (valeros, kyra) = (run.participants[0].id, run.participants[1].id)
        #expect(run.nextToAct?.id == valeros)
        run.turns.append(TurnRecord(round: 1, participantID: valeros, targetID: nil, action: .pass, changes: []))
        #expect(run.hasActed(valeros) && !run.hasActed(kyra))
        #expect(run.nextToAct?.id == kyra && run.unacted.count == 3)
        run.round = 2
        #expect(!run.hasActed(valeros) && run.nextToAct?.id == valeros)
        run.participants[0].isAway = true
        #expect(run.nextToAct?.id == kyra && run.present.count == 3)
    }

    @Test("A session is in progress once its subsystem has begun")
    func inProgress() {
        let context = SessionContext(campaignID: UUID(), encounterID: UUID(), variantLabel: "Base", name: "Talk")
        var session = CombatSession(context: context, state: CombatState())
        session.subsystem = subsystemRun(begun: false)
        #expect(!session.isInProgress && session.round == 0)
        session.subsystem?.round = 2
        #expect(session.isInProgress && session.round == 2)
        session.finishedAt = Date()
        #expect(!session.isInProgress)
    }
}
