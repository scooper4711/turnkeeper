import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("What is left, drawn like hit points")
struct PointGaugeTests {
    private let run = subsystemRun()

    @Test("An obstacle drains as points are earned, and stops at 0")
    func obstacle() {
        var run = run
        let crowd = SubsystemTarget(name: "Crowd", goal: 3)
        run.add(1, at: .target(crowd.id))
        #expect(run.gauge(for: crowd) == PointGauge(left: 2, total: 3))
        run.add(4, at: .target(crowd.id))
        #expect(run.gauge(for: crowd) == PointGauge(left: 0, total: 3))
        #expect(run.gauge(for: SubsystemTarget(name: "Ledger")) == nil)
        #expect(run.gauge(for: SubsystemTarget(name: "Nothing", goal: 0)) == nil)
    }

    @Test("Each player has their own gauge on an individual obstacle")
    func individual() {
        var run = run
        let wall = SubsystemTarget(name: "Wall", goal: 2)
        let (valeros, kyra) = (run.participants[0].id, run.participants[1].id)
        run.add(2, at: .targetFor(target: wall.id, participant: valeros))
        #expect(run.gauge(for: wall, participant: valeros)?.left == 0)
        #expect(run.gauge(for: wall, participant: kyra)?.left == 2)
    }

    @Test("An NPC drains from its highest threshold, with a mark at each")
    func npc() {
        var run = run
        var landlord = SubsystemTarget(name: "Landlord")
        var details = NPCDetails()
        details.thresholds = [4, 6, 8].map { Threshold(points: $0) }
        landlord.npc = details
        run.add(5, at: .target(landlord.id))
        #expect(run.gauge(for: landlord) == PointGauge(left: 3, total: 8, marks: [4, 2, 0]))
        landlord.npc?.thresholds = []
        #expect(run.gauge(for: landlord) == nil)
    }

    @Test("A total drains toward its end point")
    func total() {
        var run = run
        var track = run.plan.tracks[0]
        track.endPoint = 10
        track.thresholds = [Threshold(points: 4)]
        run.add(4, at: .track(track.id))
        #expect(run.gauge(for: track) == PointGauge(left: 6, total: 10, marks: [6]))
        run.add(20, at: .track(track.id))
        #expect(run.gauge(for: track)?.left == 0)
        track.endPoint = nil
        #expect(run.gauge(for: track) == nil)
    }

    @Test("A total that counts down shows what is left of its start")
    func countsDown() {
        var run = run
        var track = run.plan.tracks[0]
        track.countsDown = true
        track.start = 6
        track.thresholds = [Threshold(points: 3)]
        run.add(4, at: .track(track.id))
        #expect(run.gauge(for: track) == PointGauge(left: 4, total: 6, marks: [3], warnsWhenLow: true))
        track.start = 0
        #expect(run.gauge(for: track) == nil)
    }

    @Test("A bar turns red with a quarter left, only where running out is bad")
    func low() {
        #expect(PointGauge(left: 2, total: 8, warnsWhenLow: true).isLow)
        #expect(!PointGauge(left: 3, total: 8, warnsWhenLow: true).isLow)
        #expect(!PointGauge(left: 0, total: 3).isLow)
    }

    @Test("The opposition's and Awareness totals warn as they near their end; the party's doesn't",
          arguments: [(TrackRole.party, false), (.opposition, true), (.awareness, true)])
    func warning(role: TrackRole, warns: Bool) {
        let track = PointTrack(role: role, name: "Points", endPoint: 5)
        #expect(run.gauge(for: track)?.warnsWhenLow == warns)
    }
}
