import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("How far along something with an end is")
struct PointGaugeTests {
    private let run = subsystemRun()

    @Test("An obstacle fills as points are earned, and stops at its goal")
    func obstacle() {
        var run = run
        let crowd = SubsystemTarget(name: "Crowd", goal: 3)
        #expect(run.gauge(for: crowd) == PointGauge(points: 0, total: 3))
        run.add(1, at: .target(crowd.id))
        #expect(run.gauge(for: crowd) == PointGauge(points: 1, total: 3))
        #expect(run.gauge(for: crowd)?.isFull == false)
        run.add(4, at: .target(crowd.id))
        #expect(run.gauge(for: crowd)?.points == 3)
        #expect(run.gauge(for: crowd)?.isFull == true)
        #expect(run.gauge(for: SubsystemTarget(name: "Ledger")) == nil)
        #expect(run.gauge(for: SubsystemTarget(name: "Nothing", goal: 0)) == nil)
    }

    @Test("Each player has their own gauge on an individual obstacle")
    func individual() {
        var run = run
        let wall = SubsystemTarget(name: "Wall", goal: 2)
        let (valeros, kyra) = (run.participants[0].id, run.participants[1].id)
        run.add(2, at: .targetFor(target: wall.id, participant: valeros))
        #expect(run.gauge(for: wall, participant: valeros)?.points == 2)
        #expect(run.gauge(for: wall, participant: kyra)?.points == 0)
    }

    @Test("An NPC fills toward its highest threshold, with a mark at each")
    func npc() {
        var run = run
        var landlord = SubsystemTarget(name: "Landlord")
        var details = NPCDetails()
        details.thresholds = [4, 6, 8].map { Threshold(points: $0) }
        landlord.npc = details
        run.add(5, at: .target(landlord.id))
        #expect(run.gauge(for: landlord) == PointGauge(points: 5, total: 8, marks: [4, 6, 8]))
        landlord.npc?.thresholds = []
        #expect(run.gauge(for: landlord) == nil)
    }

    @Test("A total fills toward its end point")
    func total() {
        var run = run
        var track = run.plan.tracks[0]
        track.endPoint = 10
        track.thresholds = [Threshold(points: 4)]
        run.add(4, at: .track(track.id))
        #expect(run.gauge(for: track) == PointGauge(points: 4, total: 10, marks: [4]))
        run.add(20, at: .track(track.id))
        #expect(run.gauge(for: track)?.points == 10)
        track.endPoint = nil
        #expect(run.gauge(for: track) == nil)
    }

    @Test("A total that counts down shows what it still has of its start")
    func countsDown() {
        var run = run
        var track = run.plan.tracks[0]
        track.countsDown = true
        track.start = 6
        track.thresholds = [Threshold(points: 3)]
        run.add(4, at: .track(track.id))
        #expect(run.gauge(for: track) == PointGauge(points: 4, total: 6, marks: [3], warning: .whenLow))
        track.start = 0
        #expect(run.gauge(for: track) == nil)
    }

    @Test("A bar that warns when low turns red with a quarter left",
          arguments: [(2, true), (3, false)])
    func low(points: Int, isAlarming: Bool) {
        #expect(PointGauge(points: points, total: 8, warning: .whenLow).isAlarming == isAlarming)
    }

    @Test("A bar that warns when nearly full turns red with a quarter to go",
          arguments: [(5, false), (6, true)])
    func nearlyFull(points: Int, isAlarming: Bool) {
        #expect(PointGauge(points: points, total: 8, warning: .whenNearlyFull).isAlarming == isAlarming)
    }

    @Test("A goal for the party never turns red", arguments: [0, 3])
    func goal(points: Int) {
        #expect(!PointGauge(points: points, total: 3).isAlarming)
    }

    @Test("The opposition's and Awareness totals warn as they near their end; the party's doesn't",
          arguments: [(TrackRole.party, PointGauge.Warning.never), (.opposition, .whenNearlyFull),
                      (.awareness, .whenNearlyFull)])
    func warning(role: TrackRole, warning: PointGauge.Warning) {
        let track = PointTrack(role: role, name: "Points", endPoint: 5)
        #expect(run.gauge(for: track)?.warning == warning)
    }
}
