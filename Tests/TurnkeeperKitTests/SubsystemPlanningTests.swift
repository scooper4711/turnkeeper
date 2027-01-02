import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Planning a subsystem")
struct SubsystemPlanningTests {
    @Test("This version offers Victory Points")
    func availableKinds() {
        #expect(SubsystemKind.available == [.victoryPoints, .chase, .influence, .infiltration, .research])
    }

    @Test("A new encounter is named by its type and place, and sorts last")
    func newEncounter() {
        let scenarioID = UUID()
        let first = Encounter.new(in: scenarioID, after: [])
        var second = Encounter.new(in: scenarioID, after: [first], kind: .victoryPoints)
        #expect(first.name == "Encounter A")
        #expect(first.subsystemKind == nil)
        #expect(second.name == "Victory Points B")
        #expect(second.subsystemKind == .victoryPoints)
        #expect(second.sortIndex == first.sortIndex + 1)
        second.sortIndex = 9
        #expect(Encounter.new(in: scenarioID, after: [first, second]).sortIndex == 10)
    }

    @Test("Past Z, encounters are numbered")
    func manyEncounters() {
        let existing = (0..<26).map { Encounter(scenarioID: UUID(), name: "\($0)") }
        #expect(Encounter.new(in: UUID(), after: existing, kind: .chase).name == "Chase 27")
    }

    @Test("Why a subsystem can't run names the encounter")
    func needsPlayers() {
        let encounter = Encounter(scenarioID: UUID(), name: "Docks")
        #expect(encounter.needsPlayersMessage.contains("Docks"))
    }

    @Test("Targets are counted in the kind's own words", arguments: [
        (SubsystemKind.victoryPoints, 1, "1 obstacle"), (.chase, 3, "3 obstacles"), (.influence, 2, "2 NPCs"),
        (.infiltration, 0, "0 obstacles"), (.research, 2, "2 topics")
    ])
    func targetCounts(kind: SubsystemKind, count: Int, expected: String) {
        #expect(kind.targetCount(count) == expected)
    }

    @Test("Each kind has a title and a heading for its targets", arguments: SubsystemKind.allCases)
    func titles(kind: SubsystemKind) {
        #expect(!kind.title.isEmpty)
        #expect(kind.targetsTitle == kind.targetTitle + "s")
    }

    @Test("Turns earn points on a chase's, an infiltration's and research's targets")
    func pointsOnTargets() {
        #expect(SubsystemKind.allCases.filter(\.countsPointsOnTargets) == [.chase, .infiltration, .research])
    }

    @Test("Editing a variant without a plan starts one of the kind")
    func editingStartsAPlan() {
        var variant = EncounterVariant(label: "Base")
        variant.editPlan(of: .victoryPoints) { $0.roundLimit = 4 }
        #expect(variant.subsystem?.roundLimit == 4)
        #expect(variant.subsystem?.track(.party)?.endPoint == 5)
        variant.editPlan(of: .victoryPoints) { $0.roundLength = "1 hour" }
        #expect(variant.subsystem?.roundLimit == 4)
    }

    @Test("An event replaces the one with its ID, or is added")
    func setEvent() {
        var variant = EncounterVariant(label: "Base")
        var event = EncounterEvent(label: "Bell", trigger: .startOfRound)
        variant.setEvent(event)
        event.label = "Alarm"
        variant.setEvent(event)
        variant.setEvent(EncounterEvent(label: "Tide", trigger: .endOfRound))
        #expect(variant.events.map(\.label) == ["Alarm", "Tide"])
    }

    @Test("A target is added or replaced, and one without a name is named by its place")
    func setTarget() {
        var plan = SubsystemPlan.starting(.victoryPoints)
        plan.setTarget(SubsystemTarget(name: "Gate"))
        var unnamed = SubsystemTarget(name: "  ")
        plan.setTarget(unnamed)
        #expect(plan.targets.map(\.name) == ["Gate", "Obstacle 2"])
        unnamed.name = ""
        unnamed.text = "A wall"
        plan.setTarget(unnamed)
        #expect(plan.targets.map(\.name) == ["Gate", "Obstacle 2"])
        #expect(plan.targets[1].text == "A wall")
        plan.removeTargets([plan.targets[0].id])
        #expect(plan.targets.map(\.name) == ["Obstacle 2"])
    }

    @Test("A new target's own name is never one another target has")
    func uniqueNames() {
        var plan = SubsystemPlan.starting(.victoryPoints)
        plan.setTarget(SubsystemTarget(name: ""))
        plan.setTarget(SubsystemTarget(name: ""))
        plan.removeTargets([plan.targets[0].id])
        plan.setTarget(SubsystemTarget(name: ""))
        #expect(plan.targets.map(\.name) == ["Obstacle 2", "Obstacle 3"])
        // One that is edited may keep the name it has.
        var edited = plan.targets[1]
        edited.name = " "
        plan.setTarget(edited)
        #expect(plan.targets.map(\.name) == ["Obstacle 2", "Obstacle 3"])
    }

    @Test("A typed line sets the checks, and an unchanged one keeps them")
    func checksLine() {
        var target = SubsystemTarget(name: "Gate")
        target.setChecks(from: "DC 15 Athletics to climb, DC 13 Society")
        #expect(target.checks.map(\.dc) == [15, 13])
        let ids = target.checks.map(\.id)
        target.setChecks(from: target.checksLine)
        #expect(target.checks.map(\.id) == ids)
        target.setChecks(from: "")
        #expect(target.checks.isEmpty)
    }

    @Test("The first threshold is halfway, the next one past the highest")
    func addThreshold() {
        var track = PointTrack(role: .party, name: "Points", endPoint: 10)
        track.addThreshold()
        track.addThreshold()
        #expect(track.thresholds.map(\.points) == [5, 6])

        var draining = PointTrack(role: .party, name: "Points")
        draining.countsDown = true
        draining.start = 1
        draining.addThreshold()
        #expect(draining.thresholds.map(\.points) == [1])

        var endless = PointTrack(role: .party, name: "Research Points")
        endless.addThreshold()
        #expect(endless.thresholds.map(\.points) == [1])
    }

    @Test("A diminishing total's thresholds step down, and never fire at Begin")
    func addThresholdCountingDown() {
        var draining = PointTrack(role: .party, name: "Points")
        draining.countsDown = true
        draining.start = 5
        for _ in 0..<4 { draining.addThreshold() }
        #expect(draining.thresholds.map(\.points) == [2, 1, 3, 4])
    }

    @Test("A new threshold stays within the end point, and takes the highest one free")
    func addThresholdWithinEnd() {
        var track = PointTrack(role: .party, name: "Points", endPoint: 5)
        track.thresholds = [Threshold(points: 5), Threshold(points: 3)]
        track.addThreshold()
        track.addThreshold()
        #expect(track.thresholds.map(\.points) == [5, 3, 4, 2])
    }

    @Test("With no number free, a new threshold still stays within the total")
    func addThresholdWhenFull() {
        var track = PointTrack(role: .party, name: "Points", endPoint: 1)
        track.addThreshold()
        track.addThreshold()
        #expect(track.thresholds.map(\.points) == [1, 1])
    }

    @Test("Changing a track a plan doesn't have changes nothing")
    func editMissingTrack() {
        var plan = SubsystemPlan.starting(.victoryPoints)
        let before = plan
        plan.editTrack(.awareness) { $0.name = "Other" }
        #expect(plan == before)
    }
}

@Suite("Planning Victory Points")
struct VictoryPointPlanningTests {
    private var plan = SubsystemPlan.starting(.victoryPoints)

    @Test("Diminishing starts at the goal, with GM Core's results, and back again")
    mutating func styles() {
        plan.setVictoryPointGoal(8)
        plan.setVictoryPointStyle(.diminishing)
        #expect(plan.victoryPointStyle == .diminishing)
        #expect(plan.victoryPointGoal == 8)
        #expect(plan.track(.party)?.start == 8)
        #expect(plan.outcomes == .diminishing)
        plan.setVictoryPointStyle(.accumulating)
        #expect(plan.track(.party)?.start == 0)
        #expect(plan.track(.party)?.endPoint == 8)
        #expect(plan.outcomes == .accumulating)
    }

    @Test("Choosing the way the points already run keeps the GM's own results")
    mutating func sameStyle() {
        plan.outcomes[.failure].party = -3
        plan.setVictoryPointStyle(.accumulating)
        #expect(plan.outcomes.failure.party == -3)
    }

    @Test("Switching the way keeps the opposition's results")
    mutating func oppositionResults() {
        plan.addOpposition()
        plan.outcomes[.criticalFailure].opposition = 2
        plan.setVictoryPointStyle(.diminishing)
        #expect(plan.outcomes.criticalFailure == PointChange(party: -2, opposition: 2))
    }

    @Test("A preset sets the number and replaces the thresholds")
    mutating func presets() throws {
        let preset = try #require(VictoryPointPreset.all.first { $0.points == 25 })
        plan.editTrack(.party) { $0.thresholds = [Threshold(points: 2)] }
        plan.apply(preset)
        #expect(plan.victoryPointGoal == 25)
        #expect(plan.track(.party)?.thresholds.map(\.points) == [5, 10, 15])
    }

    @Test("Choosing the preset a plan already has keeps its thresholds and their notes")
    mutating func samePreset() throws {
        let preset = try #require(VictoryPointPreset.all.first { $0.points == 25 })
        plan.apply(preset)
        plan.editTrack(.party) {
            $0.thresholds[0].note = "The harbormaster listens"
            $0.thresholds.reverse()
        }
        let before = plan
        plan.apply(preset)
        #expect(plan == before)
    }

    @Test("The presets are the top of each of GM Core's ranges")
    func presetScale() {
        #expect(VictoryPointPreset.all.map(\.points) == [5, 10, 25, 20, 50])
        #expect(VictoryPointPreset.all.map(\.thresholds)
                    == [[], [4], [5, 10, 15], [5, 10, 15], [10, 20, 30, 40]])
    }

    @Test("There is at most one opposition, and it can be removed")
    mutating func opposition() {
        plan.addOpposition()
        plan.addOpposition()
        #expect(plan.tracks.map(\.role) == [.party, .opposition])
        #expect(plan.track(.opposition)?.endPoint == 5)
        plan.removeOpposition()
        #expect(plan.track(.opposition) == nil)
    }

    @Test("A plan without a party's total has no goal")
    mutating func noParty() {
        plan.tracks = []
        #expect(plan.victoryPointGoal == 0)
        #expect(plan.victoryPointStyle == .accumulating)
    }

    @Test("Each way of counting has a title", arguments: VictoryPointStyle.allCases)
    func styleTitles(style: VictoryPointStyle) {
        #expect(!style.title.isEmpty)
    }
}
