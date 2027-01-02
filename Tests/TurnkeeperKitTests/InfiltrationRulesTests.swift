import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

/// An infiltration of two objectives: into the vault needs 2 of 3 obstacles (a locked door each player picks on their
/// own, a guard post and a ward the party gets past together), then out again needs 1 obstacle. Awareness fails it at
/// 20 with thresholds at 5, 10 and 15.
func infiltrationPlan() -> SubsystemPlan {
    var plan = SubsystemPlan.starting(.infiltration)
    let vault = Objective(name: "Into the vault", obstaclesNeeded: 2)
    let out = Objective(name: "Out again", obstaclesNeeded: 1)
    plan.objectives = [vault, out]
    plan.targets = [obstacle("Locked Door", goal: 1, scope: .individual, in: vault),
                    obstacle("Guard Post", goal: 2, scope: .group, in: vault),
                    obstacle("Ward", goal: 3, scope: .group, in: vault),
                    obstacle("Back Wall", goal: 2, scope: .individual, in: out)]
    return plan
}

private func obstacle(_ name: String, goal: Int, scope: InfiltrationDetails.Scope,
                      in objective: Objective) -> SubsystemTarget {
    var target = SubsystemTarget(name: name, goal: goal)
    var details = InfiltrationDetails()
    details.scope = scope
    details.objectiveID = objective.id
    target.infiltration = details
    return target
}

@Suite("Infiltration: Infiltration Points, Awareness, objectives and the endings")
struct InfiltrationRulesTests {
    private func turn(_ action: TurnAction, by player: Int = 0, on target: String,
                      in run: SubsystemRun) -> SubsystemAdvance {
        let id = run.plan.targets.first { $0.name == target }?.id
        return SubsystemAdvancer.record(TurnRequest(action, by: run.participants[player].id, on: id), in: run)
    }

    private func target(_ name: String, in run: SubsystemRun) -> SubsystemTarget {
        run.plan.targets.first { $0.name == name } ?? SubsystemTarget(name: name)
    }

    private func awareness(_ run: SubsystemRun) -> Int { run.value(of: .awareness) }

    @Test("On an individual obstacle the player gains +2 or +1 of their own; failures raise Awareness",
          arguments: [(DegreeOfSuccess.criticalSuccess, 2, 0), (.success, 1, 0), (.failure, 0, 1),
                      (.criticalFailure, 0, 2)])
    func individual(degree: DegreeOfSuccess, points: Int, aware: Int) {
        let start = subsystemRun(infiltrationPlan())
        let after = turn(.check(degree), on: "Back Wall", in: start).run
        let wall = target("Back Wall", in: after)
        #expect(after.points(at: .targetFor(target: wall.id, participant: start.participants[0].id)) == points)
        #expect(after.points(at: .target(wall.id)) == 0 && awareness(after) == aware)
    }

    @Test("On a group obstacle the points go to the party's pool")
    func group() {
        let start = subsystemRun(infiltrationPlan())
        let first = turn(.check(.criticalSuccess), on: "Ward", in: start).run
        let after = turn(.check(.success), by: 1, on: "Ward", in: first)
        #expect(after.run.points(at: .target(target("Ward", in: after.run).id)) == 3)
        #expect(turn(.automatic(points: 2), on: "Guard Post", in: start).run
            .points(at: .target(target("Guard Post", in: start).id)) == 2)
    }

    @Test("Awareness rises by 1 at the end of each round")
    func awarenessEachRound() {
        let start = subsystemRun(infiltrationPlan())
        let after = SubsystemAdvancer.nextRound(SubsystemAdvancer.nextRound(start).run).run
        #expect(awareness(after) == 2)
    }

    @Test("Two players on one individual obstacle keep their own points; a group obstacle counts for everyone")
    func ownPoints() {
        let start = subsystemRun(infiltrationPlan())
        let one = turn(.check(.success), by: 0, on: "Locked Door", in: start).run
        let progress = one.infiltration
        let door = target("Locked Door", in: one)
        #expect(progress.isOvercome(door, by: one.participants[0].id))
        #expect(!progress.isOvercome(door, by: one.participants[1].id))
        let post = turn(.check(.criticalSuccess), by: 2, on: "Guard Post", in: one).run
        let guardPost = target("Guard Post", in: post)
        #expect(post.participants.allSatisfy { post.infiltration.isOvercome(guardPost, by: $0.id) })
    }

    @Test("A player who finishes an objective moves to the next while another is still on it")
    func movingOn() {
        let start = subsystemRun(infiltrationPlan())
        let post = turn(.check(.criticalSuccess), by: 1, on: "Guard Post", in: start).run
        let door = turn(.check(.success), by: 0, on: "Locked Door", in: post).run
        let progress = door.infiltration
        #expect(progress.objectiveIndex(of: door.participants[0].id) == 1)
        #expect(progress.objective(of: door.participants[0].id)?.name == "Out again")
        #expect(progress.objectiveIndex(of: door.participants[1].id) == 0)
        #expect(progress.count(for: door.participants[1].id, in: door.plan.objectives[0]) == 1)
        #expect(progress.players(on: door.plan.objectives[0]).map(\.name) == ["Kyra", "Ezren", "Merisiel"])
    }

    @Test("A player acts on an obstacle of their own objective that they haven't overcome")
    func canAct() {
        let start = subsystemRun(infiltrationPlan())
        let valeros = start.participants[0].id
        #expect(start.infiltration.canAct(valeros, on: target("Locked Door", in: start)))
        #expect(!start.infiltration.canAct(valeros, on: target("Back Wall", in: start)))
        let done = turn(.check(.success), on: "Locked Door", in: start).run
        #expect(!done.infiltration.canAct(valeros, on: target("Locked Door", in: done)))
        var loose = start
        loose.plan.targets[0].infiltration?.objectiveID = nil
        #expect(loose.infiltration.canAct(valeros, on: loose.plan.targets[0]))
        var opportunity = start
        opportunity.plan.targets[0].infiltration?.role = .opportunity
        #expect(!opportunity.infiltration.canAct(valeros, on: opportunity.plan.targets[0]))
        #expect(turn(.check(.success), on: "Locked Door", in: opportunity).run.tallies.isEmpty)
    }

    @Test("Everyone at the table through the last objective is infiltrated; an away player doesn't hold it up")
    func infiltrated() {
        var run = subsystemRun(infiltrationPlan())
        run.participants[3].isAway = true
        for player in 0..<3 {
            run = turn(.check(.success), by: player, on: "Locked Door", in: run).run
        }
        run = turn(.check(.criticalSuccess), on: "Guard Post", in: run).run
        #expect(run.ending == nil)
        for player in 0..<2 {
            run = turn(.check(.criticalSuccess), by: player, on: "Back Wall", in: run).run
        }
        let last = turn(.check(.criticalSuccess), by: 2, on: "Back Wall", in: run)
        #expect(last.run.ending == .infiltrated)
        #expect(last.notices.contains { $0.kind == .ended(.infiltrated) })
    }

    @Test("Awareness reaching its total discovers them; its thresholds are announced")
    func discovered() {
        var run = subsystemRun(infiltrationPlan())
        let track = run.plan.track(.awareness)?.id ?? UUID()
        run.add(4, at: .track(track))
        let five = turn(.check(.failure), on: "Ward", in: run)
        #expect(five.notices.map(\.title) == ["Awareness Points: 5"])
        var almost = five.run
        almost.add(13, at: .track(track))
        let failed = turn(.check(.criticalFailure), by: 1, on: "Ward", in: almost)
        #expect(failed.run.ending == .discovered)
        #expect(SubsystemRun(plan: SubsystemPlan.starting(.infiltration), participants: []).ending == nil)
    }

    @Test("The player screen shows each objective, the current obstacles, marks on individual ones and pools on group")
    func playerScreen() {
        var run = subsystemRun(infiltrationPlan())
        run.participants[3].isAway = true
        run = turn(.check(.success), by: 0, on: "Locked Door", in: run).run
        run = turn(.check(.criticalSuccess), by: 1, on: "Guard Post", in: run).run
        let screen = run.playerScreen
        #expect(screen.players.map(\.note) == ["Out again", "Into the vault", "Into the vault"])
        #expect(screen.items.map(\.name) == ["Locked Door", "Guard Post", "Ward", "Back Wall"])
        let door = screen.items[0]
        #expect(door.gauge == nil && door.marks.map(\.name) == ["Kyra", "Ezren"])
        #expect(door.marks.allSatisfy { !$0.isDone })
        #expect(screen.items[1].gauge?.points == 2 && screen.items[1].marks.isEmpty)
        #expect(screen.items[3].marks.map(\.name) == ["Valeros"])
        var through = run
        for player in 1..<3 { through = turn(.check(.success), by: player, on: "Locked Door", in: through).run }
        #expect(!through.playerScreen.items.map(\.name).contains("Ward"))
        var complicated = run
        var details = InfiltrationDetails()
        details.role = .complication
        var alarm = SubsystemTarget(name: "Alarm")
        alarm.infiltration = details
        complicated.plan.targets.append(alarm)
        complicated.revealed.append(alarm.id)
        #expect(!complicated.playerScreen.items.map(\.name).contains("Alarm"))
        complicated.active.append(alarm.id)
        #expect(complicated.playerScreen.items.map(\.name).contains("Alarm"))
    }

    @Test("The board notes each player's objective, and says why one can't work on an obstacle")
    func boardNotes() {
        var run = subsystemRun(infiltrationPlan())
        let valeros = run.participants[0]
        #expect(run.boardNote(for: valeros.id) == "Into the vault")
        #expect(run.whyNot(valeros, on: target("Locked Door", in: run)) == nil)
        #expect(run.whyNot(valeros, on: target("Back Wall", in: run)) == "Valeros is on Into the vault")
        run = turn(.check(.success), on: "Locked Door", in: run).run
        #expect(run.whyNot(valeros, on: target("Locked Door", in: run)) == "Valeros has overcome this")
        run = turn(.check(.criticalSuccess), by: 1, on: "Guard Post", in: run).run
        #expect(run.whyNot(run.participants[1], on: target("Guard Post", in: run)) == "The party has overcome this")
        run = turn(.check(.criticalSuccess), on: "Back Wall", in: run).run
        #expect(run.boardNote(for: valeros.id) == "Through")
        #expect(run.whyNot(valeros, on: target("Ward", in: run)) == "Valeros is through")
        #expect(subsystemRun().boardNote(for: valeros.id).isEmpty)
    }

    @Test("An Edge Point records a success and spends the party's next one; with none left there is no turn")
    func edgePoint() throws {
        var plan = infiltrationPlan()
        plan.edgePointsFromPreparation = 1
        let start = subsystemRun(plan)
        let player = start.participants[0].id
        let post = target("Guard Post", in: start).id
        let request = try #require(start.edgeRequest(by: player, on: post))
        #expect(SubsystemAdvancer.preview(request, in: start) == "+1, −1 Edge Point")
        let after = SubsystemAdvancer.record(request, in: start).run
        #expect(after.points(at: .target(post)) == 1 && awareness(after) == 0)
        #expect(after.turns.last?.action == .check(.success) && after.turns.last?.edgeID == plan.edges[0].id)
        #expect(after.edgesLeft.isEmpty && after.spentEdges == [plan.edges[0].id])
        #expect(after.edgeRequest(by: player, on: post) == nil)
    }

    @Test("The GM gives Edge Points and takes them away by hand")
    func edgesByHand() {
        var run = subsystemRun(infiltrationPlan())
        run.changeEdges(by: 2)
        #expect(run.edgesLeft.map(\.label) == ["Edge Point 1", "Edge Point 2"])
        run.changeEdges(by: -1)
        #expect(run.edgesLeft.map(\.label) == ["Edge Point 2"])
        run.changeEdges(by: -5)
        #expect(run.edgesLeft.isEmpty)
        #expect(run.playerScreen(picturePath: { _ in nil }).totals.last?.name == "Edge Points")
    }

    /// Build 595 (TestFlight 2.4.0) knows no other track roles or turn actions, and drops a record it can't decode.
    @Test("Edge Points are stored the way build 595 reads them: no new track role or turn action")
    func storedFormat() throws {
        var plan = infiltrationPlan()
        plan.edgePointsFromPreparation = 2
        let start = subsystemRun(plan)
        let request = try #require(start.edgeRequest(by: start.participants[0].id, on: target("Ward", in: start).id))
        let run = SubsystemAdvancer.record(request, in: start).run
        let json = try #require(String(data: JSONEncoder().encode(run), encoding: .utf8))
        #expect(!json.contains("\"edge\""))
        let roles = Set(run.plan.tracks.map(\.role.rawValue))
        #expect(roles.isSubset(of: ["party", "opposition", "awareness"]))
    }

    @Test("An obstacle without a total counts as 1 point: one success overcomes it, individual or group",
          arguments: [InfiltrationDetails.Scope.individual, .group])
    func obstacleWithoutGoal(scope: InfiltrationDetails.Scope) {
        var plan = infiltrationPlan()
        plan.targets[1].goal = nil
        plan.targets[1].infiltration?.scope = scope
        let start = subsystemRun(plan)
        let after = turn(.check(.success), on: "Guard Post", in: start).run
        #expect(after.infiltration.isOvercome(target("Guard Post", in: after), by: start.participants[0].id))
    }
}
