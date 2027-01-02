import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

/// Research into the Loremother: two topics, the sacred tomes (up to 5 RP, with what 2 and 4 RP uncover) and the
/// archivist's diary (no maximum, uncovering something at 3).
func researchPlan() -> SubsystemPlan {
    var plan = SubsystemPlan.starting(.research)
    var tomes = SubsystemTarget(name: "Sacred Tomes", goal: 5)
    tomes.checks = [CheckOption(skills: "Religion", dc: 20)]
    tomes.thresholds = [Threshold(points: 2, note: "The tree is older than the city."),
                        Threshold(points: 4, note: "Its roots reach the vault.")]
    var diary = SubsystemTarget(name: "Archivist's Diary")
    diary.thresholds = [Threshold(points: 3, note: "The archivist was a druid.")]
    plan.targets = [tomes, diary]
    return plan
}

@Suite("Research: topics studied over months, their Research Points and what they uncover")
struct ResearchRulesTests {
    private func study(_ action: TurnAction, by player: Int = 0, _ topic: Int = 0,
                       in run: SubsystemRun) -> SubsystemAdvance {
        SubsystemAdvancer.record(TurnRequest(action, by: run.participants[player].id, on: run.plan.targets[topic].id),
                                 in: run)
    }

    private func points(_ topic: Int, in run: SubsystemRun) -> Int {
        run.points(at: .target(run.plan.targets[topic].id))
    }

    @Test("A research run is open from the start, with nothing shown to the players")
    func setup() {
        let run = subsystemRun(researchPlan(), begun: false)
        #expect(run.hasStarted && run.revealed.isEmpty)
    }

    @Test("Each degree changes the topic and the total alike",
          arguments: [(DegreeOfSuccess.criticalSuccess, 2), (.success, 1), (.failure, 0)])
    func degrees(degree: DegreeOfSuccess, expected: Int) {
        let after = study(.check(degree), in: subsystemRun(researchPlan())).run
        #expect(points(0, in: after) == expected && after.value(of: .party) == expected)
    }

    @Test("A critical failure takes a point from the topic and the total, never below 0")
    func criticalFailure() {
        let start = subsystemRun(researchPlan())
        let after = study(.check(.criticalFailure), in: study(.check(.criticalSuccess), in: start).run).run
        #expect(points(0, in: after) == 1 && after.value(of: .party) == 1)
        #expect(points(0, in: study(.check(.criticalFailure), in: start).run) == 0)
    }

    @Test("A topic gives no more than its maximum; one without a maximum has none")
    func maximum() {
        var run = subsystemRun(researchPlan())
        run.add(4, at: .target(run.plan.targets[0].id))
        let capped = study(.check(.criticalSuccess), in: run).run
        #expect(points(0, in: capped) == 5 && capped.value(of: .party) == 5)
        #expect(capped.isExhausted(capped.plan.targets[0]))
        let more = study(.check(.criticalSuccess), in: capped).run
        #expect(more.turns.last?.changes.isEmpty == true)
        #expect(!run.isExhausted(run.plan.targets[1]))
    }

    @Test("A player researches again whenever the story allows: no one has acted, and there are no rounds to end")
    func noRounds() {
        let after = study(.check(.success), in: study(.check(.success), in: subsystemRun(researchPlan())).run).run
        #expect(points(0, in: after) == 2 && after.value(of: .party) == 2)
        #expect(!after.hasActed(after.participants[0].id))
        #expect(after.nextToAct?.id == after.participants[0].id && after.ending == nil)
    }

    @Test("Reaching a topic's threshold is announced, and the players learn it")
    func thresholds() {
        let start = subsystemRun(researchPlan())
        let advance = study(.check(.criticalSuccess), in: start)
        #expect(advance.notices.map(\.title) == ["Sacred Tomes: 2"])
        let uncovered = advance.run.uncovered(of: advance.run.plan.targets[0]).map(\.note)
        #expect(uncovered == ["The tree is older than the city."])
        #expect(advance.run.gauge(for: advance.run.plan.targets[0])?.marks == [2, 4])
        #expect(advance.run.gauge(for: advance.run.plan.targets[1])?.total == 3)
    }

    @Test("A topic studied shows on the player screen with only what it uncovered")
    func playerScreen() {
        let start = subsystemRun(researchPlan())
        #expect(start.playerScreen.items.isEmpty)
        let failed = study(.check(.failure), 1, in: start).run
        #expect(failed.playerScreen.items.map(\.name) == ["Archivist's Diary"])
        #expect(failed.playerScreen.items[0].lines.isEmpty)
        let studied = study(.check(.criticalSuccess), in: failed).run
        #expect(studied.playerScreen.items.map(\.name) == ["Sacred Tomes", "Archivist's Diary"])
        #expect(studied.playerScreen.items[0].lines == ["The tree is older than the city."])
    }

    @Test("A topic's thresholds are kept through JSON, and an older target reads without them")
    func decoding() throws {
        let topic = researchPlan().targets[0]
        let decoded = try JSONDecoder().decode(SubsystemTarget.self, from: JSONEncoder().encode(topic))
        #expect(decoded.thresholds == topic.thresholds)
        var older = try JSONSerialization.jsonObject(with: JSONEncoder().encode(topic)) as? [String: Any]
        older?.removeValue(forKey: "thresholds")
        let fromOlder = try JSONDecoder().decode(SubsystemTarget.self,
                                                 from: JSONSerialization.data(withJSONObject: older ?? [:]))
        #expect(fromOlder.thresholds.isEmpty)
    }

    @Test("The total is the sum of the topics: it follows a hand change, and a loss at 0 costs it nothing")
    func totalFollowsTopics() {
        let start = subsystemRun(researchPlan())
        let studied = study(.check(.criticalSuccess), in: start).run
        let adjusted = SubsystemAdvancer.adjust(.target(studied.plan.targets[1].id), by: 3, in: studied).run
        #expect(adjusted.value(of: .party) == 5)
        let lost = study(.check(.criticalFailure), 1, in: studied).run
        #expect(points(1, in: lost) == 0 && lost.value(of: .party) == 2)
    }

    @Test("A finding stays learned when a critical failure lowers its topic, and isn't announced again")
    func findingsStay() {
        let start = subsystemRun(researchPlan())
        let two = study(.check(.criticalSuccess), in: start).run
        let one = study(.check(.criticalFailure), in: two).run
        #expect(points(0, in: one) == 1)
        #expect(one.uncovered(of: one.plan.targets[0]).map(\.points) == [2])
        #expect(one.playerScreen.items[0].lines == ["The tree is older than the city."])
        #expect(study(.check(.success), in: one).notices.isEmpty)
    }

    @Test("The board shows research's Research Points instead of a round, and has no rounds to end")
    func board() {
        var run = subsystemRun(researchPlan())
        run.plan.roundLength = "1 hour"
        #expect(run.boardSubtitle == "0 Research Points · 1 hour a check" && !run.hasRounds)
        let one = study(.check(.success), in: run).run
        #expect(one.boardSubtitle.hasPrefix("1 Research Point ·"))
        #expect(subsystemRun().hasRounds)
    }

    @Test("Research open at another difficulty is found for Run to offer; finished or other kinds aren't")
    func inProgressElsewhere() {
        var library = Library()
        let encounterID = UUID()
        func session(_ label: String, _ plan: SubsystemPlan, finished: Bool = false) -> CombatSession {
            let context = SessionContext(campaignID: UUID(), encounterID: encounterID, variantLabel: label, name: label)
            var session = CombatSession(context: context, state: CombatState())
            session.subsystem = subsystemRun(plan)
            if finished { session.finishedAt = Date() }
            return session
        }
        library.save(session("Low", researchPlan()))
        library.save(session("Mid", researchPlan(), finished: true))
        library.save(session("Top", victoryPointPlan()))
        #expect(library.researchInProgress(encounterID: encounterID, otherThan: "High")?.variantLabel == "Low")
        #expect(library.researchInProgress(encounterID: encounterID, otherThan: "Low") == nil)
    }
}
