import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Infiltration: complications and opportunities in play")
struct InfiltrationEventsTests {
    /// The test heist with GM Core's Do I Know You? (no points), a 2-point alarm, a repeatable distraction and a
    /// once-only stolen keycard.
    private func eventRun() -> SubsystemRun {
        var plan = infiltrationPlan()
        plan.edgePointsFromPreparation = 1
        var alarm = SubsystemPlan.newEvent(.complication)
        alarm.name = "Alarm"
        alarm.goal = 2
        var distraction = SubsystemPlan.newEvent(.opportunity)
        distraction.name = "Distraction"
        distraction.infiltration?.isRepeatable = true
        var keycard = SubsystemPlan.newEvent(.opportunity)
        keycard.name = "Keycard"
        var recognized = SubsystemPlan.newEvent(.complication)
        recognized.name = "Do I Know You?"
        recognized.infiltration?.trigger = "The PCs reach 5 Awareness Points for the first time."
        plan.targets += [distraction, keycard, recognized, alarm]
        return subsystemRun(plan)
    }

    private func id(_ name: String, in run: SubsystemRun) -> UUID {
        run.plan.targets.first { $0.name == name }?.id ?? UUID()
    }

    private func turn(_ action: TurnAction, on name: String, in run: SubsystemRun) -> SubsystemRun {
        SubsystemAdvancer.record(TurnRequest(action, by: run.participants[0].id, on: id(name, in: run)), in: run).run
    }

    private func up(_ names: String..., in run: SubsystemRun) -> SubsystemRun {
        var run = run
        for name in names { run.bringUp(id(name, in: run)) }
        return run
    }

    @Test("Nothing is in play until the GM brings it up; complications come first")
    func inPlay() {
        let start = eventRun()
        #expect(start.pendingEvents.isEmpty && start.waitingEvents.count == 4)
        let player = start.participants[0]
        let keycard = start.plan.targets.first { $0.name == "Keycard" }!
        #expect(start.whyNot(player, on: keycard) == "Not in play")
        let run = up("Keycard", "Alarm", in: start)
        #expect(run.pendingEvents.map(\.name) == ["Alarm", "Keycard"])
        #expect(run.whyNot(player, on: keycard) == nil && run.waitingEvents.count == 2)
    }

    @Test("A complication without points is over after any attempt, and its failure raises Awareness")
    func pointless() {
        let run = up("Do I Know You?", in: eventRun())
        let after = turn(.check(.failure), on: "Do I Know You?", in: run)
        #expect(after.value(of: .awareness) == 1 && after.pendingEvents.isEmpty)
        #expect(turn(.check(.success), on: "Do I Know You?", in: run).tallies.allSatisfy { $0.place.targetID == nil })
        #expect(!turn(.pass, on: "Do I Know You?", in: run).pendingEvents.isEmpty)
    }

    @Test("A complication with points is overcome when they reach its total, by a turn or by hand")
    func withPoints() {
        let run = up("Alarm", in: eventRun())
        let one = turn(.check(.success), on: "Alarm", in: run)
        #expect(one.pendingEvents.map(\.name) == ["Alarm"])
        #expect(turn(.check(.success), on: "Alarm", in: one).pendingEvents.isEmpty)
        let adjusted = SubsystemAdvancer.adjust(.target(id("Alarm", in: one)), by: 1, in: one).run
        #expect(adjusted.pendingEvents.isEmpty)
    }

    @Test("An opportunity changes no points; a success takes a once-only one, a repeatable one stays")
    func opportunities() {
        let run = up("Keycard", "Distraction", in: eventRun())
        let failed = turn(.check(.failure), on: "Keycard", in: run)
        #expect(failed.value(of: .awareness) == 0 && failed.pendingEvents.count == 2)
        let taken = turn(.check(.success), on: "Distraction", in: turn(.check(.success), on: "Keycard", in: run))
        #expect(taken.pendingEvents.map(\.name) == ["Distraction"])
    }

    @Test("An Edge Point on a complication without points spends one and ends it")
    func edgeOnComplication() throws {
        let run = up("Do I Know You?", in: eventRun())
        let request = try #require(run.edgeRequest(by: run.participants[0].id, on: id("Do I Know You?", in: run)))
        #expect(SubsystemAdvancer.preview(request, in: run) == "−1 Edge Point")
        let after = SubsystemAdvancer.record(request, in: run).run
        #expect(after.edgesLeft.isEmpty && after.pendingEvents.isEmpty && after.value(of: .awareness) == 0)
    }

    @Test("Brought up again, it starts afresh; set aside by hand, it leaves play")
    func again() {
        let run = up("Alarm", in: eventRun())
        let done = turn(.check(.criticalSuccess), on: "Alarm", in: run)
        #expect(done.pendingEvents.isEmpty)
        let again = up("Alarm", in: done)
        #expect(again.pendingEvents.map(\.name) == ["Alarm"] && again.points(at: .target(id("Alarm", in: again))) == 0)
        var dropped = again
        dropped.setAside(id("Alarm", in: again))
        #expect(dropped.pendingEvents.isEmpty)
    }

    @Test("The players see one only while it is in play")
    func playerScreen() {
        let run = up("Keycard", in: eventRun())
        let names = run.playerScreen(picturePath: { _ in nil }).items.map(\.name)
        #expect(names.contains("Keycard") && !names.contains("Alarm"))
        var done = run
        done.setAside(id("Keycard", in: run))
        #expect(!done.playerScreen(picturePath: { _ in nil }).items.map(\.name).contains("Keycard"))
    }
}
