import Foundation
import Testing
@testable import FightRules
@testable import TurnkeeperKit

/// An influence encounter of 3 rounds: a landlord with three Influence skills, a weakness and a threshold at 4, and a
/// clerk with none.
func influencePlan() -> SubsystemPlan {
    var plan = SubsystemPlan.starting(.influence)
    plan.roundLimit = 3
    var landlord = SubsystemTarget(name: "Landlord")
    landlord.checks = [CheckOption(skills: "Diplomacy", dc: 18), CheckOption(skills: "Society", dc: 15),
                       CheckOption(skills: "Performance", dc: 15), CheckOption(skills: "Deception")]
    var details = NPCDetails()
    details.thresholds = [Threshold(points: 4, note: "He lowers the rent")]
    details.facts = [Fact(kind: .weakness, text: "Old songs"), Fact(kind: .resistance, text: "Sermons")]
    landlord.npc = details
    landlord.pictureHandoutID = UUID()
    var clerk = SubsystemTarget(name: "Clerk")
    clerk.npc = NPCDetails()
    plan.targets = [landlord, clerk]
    return plan
}

@Suite("Influence: Influence Points per NPC, Discover, and what the players learn")
struct InfluenceRulesTests {
    private func turn(_ action: TurnAction, by player: Int = 0, on target: Int = 0,
                      in run: SubsystemRun) -> SubsystemAdvance {
        SubsystemAdvancer.record(TurnRequest(action, by: run.participants[player].id, on: run.plan.targets[target].id),
                                 in: run)
    }

    private func points(_ target: Int, in run: SubsystemRun) -> Int {
        run.points(at: .target(run.plan.targets[target].id))
    }

    @Test("Influence gives the chosen NPC +2, +1, 0 or −1, never below 0",
          arguments: [(DegreeOfSuccess.criticalSuccess, 2), (.success, 1), (.failure, 0), (.criticalFailure, 0)])
    func degrees(degree: DegreeOfSuccess, expected: Int) {
        let after = turn(.check(degree), on: 1, in: subsystemRun(influencePlan())).run
        #expect(points(1, in: after) == expected && points(0, in: after) == 0)
    }

    @Test("A critical failure takes a point back")
    func criticalFailure() {
        let start = subsystemRun(influencePlan())
        let two = turn(.check(.criticalSuccess), in: start).run
        #expect(points(0, in: turn(.check(.criticalFailure), by: 1, in: two).run) == 1)
    }

    @Test("Discover changes no points, and the player has acted")
    func discover() {
        let start = subsystemRun(influencePlan())
        let after = turn(.discover(.criticalSuccess), in: start).run
        #expect(after.tallies.isEmpty && after.hasActed(start.participants[0].id))
        #expect(SubsystemAdvancer.preview(TurnRequest(.discover(.success), by: start.participants[0].id,
                                                      on: start.plan.targets[0].id), in: start) == "0")
    }

    @Test("A turn without a check gives the NPC its points; a turn at no NPC changes nothing")
    func automaticAndNoTarget() {
        let start = subsystemRun(influencePlan())
        #expect(points(0, in: turn(.automatic(points: 2), in: start).run) == 2)
        let nowhere = SubsystemAdvancer.record(TurnRequest(.check(.success), by: start.participants[0].id), in: start)
        #expect(nowhere.run.tallies.isEmpty)
    }

    @Test("Discover learns two things, one, none, or one that is false",
          arguments: [(DegreeOfSuccess.criticalSuccess, 2, false, "Reveal 2"), (.success, 1, false, "Reveal 1"),
                      (.failure, 0, false, "Nothing learned"),
                      (.criticalFailure, 1, true, "A false lead: tell them something untrue")])
    func discoveries(degree: DegreeOfSuccess, count: Int, isFalse: Bool, title: String) {
        #expect(InfluenceRules.discoveries(for: degree) == count)
        #expect(InfluenceRules.isFalseLead(degree) == isFalse)
        #expect(subsystemRun(influencePlan()).discoveryTitle(for: degree) == title)
    }

    @Test("The best skill to learn is the lowest DC not yet discovered; ties keep the plan's order; no DC is last")
    func bestSkill() {
        var run = subsystemRun(influencePlan())
        let landlord = run.plan.targets[0]
        #expect(run.bestUndiscoveredCheck(of: landlord)?.skills == "Society")
        run.revealed.append(landlord.checks[1].id)
        #expect(run.bestUndiscoveredCheck(of: landlord)?.skills == "Performance")
        run.revealed += [landlord.checks[2].id, landlord.checks[0].id]
        #expect(run.bestUndiscoveredCheck(of: landlord)?.skills == "Deception")
        run.revealed.append(landlord.checks[3].id)
        #expect(run.bestUndiscoveredCheck(of: landlord) == nil)
    }

    @Test("Each NPC's threshold is announced once when its points reach it")
    func threshold() {
        let start = subsystemRun(influencePlan())
        let three = turn(.check(.criticalSuccess), in: turn(.check(.success), by: 1, in: start).run).run
        let reached = turn(.check(.success), by: 2, in: three)
        #expect(reached.notices.map(\.title) == ["Landlord: 4"])
        #expect(reached.notices.first?.text == "He lowers the rent")
        #expect(turn(.check(.success), by: 3, in: reached.run).notices.isEmpty)
    }

    @Test("The encounter ends only when its rounds are up")
    func ending() {
        var run = subsystemRun(influencePlan())
        run.round = 3
        #expect(run.ending == nil)
        let endings = SubsystemAdvancer.nextRound(run).notices.filter { $0.kind == .ended(.outOfRounds) }
        #expect(endings.count == 1)
    }

    @Test("The player screen shows every NPC with only what was discovered, its picture, and no points by default")
    func playerScreen() {
        var run = subsystemRun(influencePlan())
        let landlord = run.plan.targets[0]
        run.add(2, at: .target(landlord.id))
        #expect(run.playerScreen.items.map(\.name) == ["Landlord", "Clerk"])
        #expect(run.playerScreen.items[0].lines.isEmpty)
        #expect(run.playerScreen.items[0].gauge == nil)
        #expect(run.playerScreen.items[0].picture == nil)
        let pictured = run.playerScreen { $0 == landlord.pictureHandoutID ? "Pasted/landlord.jpg" : nil }
        #expect(pictured.items.map(\.picture) == ["Pasted/landlord.jpg", nil])
        #expect(TableSnapshot.Content.subsystem(pictured).artIDs == ["Pasted/landlord.jpg"])
        run.revealed += [landlord.checks[1].id, landlord.npc?.facts[0].id].compactMap { $0 }
        #expect(run.playerScreen.items[0].lines == ["DC 15 Society", "Weakness: Old songs"])
        run.plan.showsPointsToPlayers = true
        #expect(run.playerScreen.items[0].gauge?.marks == [])
        #expect(run.playerScreen.items[0].gauge?.points == 2)
        // A hidden card's picture isn't on show, so a follower can't ask for it.
        run.revealed.removeAll { $0 == landlord.id }
        let hidden = run.playerScreen { _ in "Pasted/landlord.jpg" }
        #expect(TableSnapshot.Content.subsystem(hidden).artIDs.isEmpty)
    }

    @Test("A picture link is kept through JSON, and an older target reads without one")
    func pictureDecoding() throws {
        let target = influencePlan().targets[0]
        let decoded = try JSONDecoder().decode(SubsystemTarget.self, from: JSONEncoder().encode(target))
        #expect(decoded.pictureHandoutID == target.pictureHandoutID)
        var older = try JSONSerialization.jsonObject(with: JSONEncoder().encode(target)) as? [String: Any]
        older?.removeValue(forKey: "pictureHandoutID")
        let fromOlder = try JSONDecoder().decode(SubsystemTarget.self,
                                                 from: JSONSerialization.data(withJSONObject: older ?? [:]))
        #expect(fromOlder.pictureHandoutID == nil)
    }
}
