import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Subsystems saved before a field existed")
struct SubsystemDecodingTests {
    /// The value after a trip through JSON that keeps only `keys`, as a record saved before the others existed.
    private func decoded<Value: Codable>(_ value: Value, keeping keys: [String]) throws -> Value {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any] ?? [:]
        let kept = object.filter { keys.contains($0.key) }
        return try JSONDecoder().decode(Value.self, from: JSONSerialization.data(withJSONObject: kept))
    }

    @Test("Targets and their details read every missing field as its default")
    func targets() throws {
        let check = CheckOption(skills: "Society")
        #expect(try decoded(check, keeping: ["id", "skills"]) == check)
        let threshold = Threshold(points: 3)
        #expect(try decoded(threshold, keeping: ["id", "points"]) == threshold)
        #expect(try decoded(NPCDetails(), keeping: []) == NPCDetails())
        #expect(try decoded(InfiltrationDetails(), keeping: []) == InfiltrationDetails())
        let target = SubsystemTarget(name: "Ledger")
        #expect(try decoded(target, keeping: ["id", "name"]) == target)
    }

    @Test("Plans, totals and their settings read every missing field as its default")
    func plans() throws {
        let track = PointTrack(role: .party, name: "Victory Points")
        #expect(try decoded(track, keeping: ["id", "role", "name"]) == track)
        #expect(try decoded(ChaseSettings(), keeping: []) == ChaseSettings())
        let edge = EdgePoint(label: "Forged papers")
        #expect(try decoded(edge, keeping: ["id", "label"]) == edge)
        for kind in SubsystemKind.allCases {
            #expect(try decoded(SubsystemPlan(kind: kind), keeping: ["kind"]) == SubsystemPlan(kind: kind))
        }
    }

    @Test("Runs and participants read every missing field as their default")
    func runs() throws {
        let participant = Participant(name: "Kyra")
        #expect(try decoded(participant, keeping: ["id", "name"]) == participant)
        let run = SubsystemRun(plan: SubsystemPlan(kind: .victoryPoints), participants: [participant])
        #expect(try decoded(run, keeping: ["plan", "participants"]) == run)
    }

    @Test("A required field that is missing still fails")
    func required() {
        #expect(throws: DecodingError.self) { try decoded(SubsystemTarget(name: "Ledger"), keeping: ["id"]) }
    }
}
