import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Victory Point subsystems: which session an encounter runs")
struct SubsystemSessionTests {
    @Test("A subsystem needs a party with players; a fight doesn't")
    func canRun() {
        var encounter = Encounter(scenarioID: UUID(), name: "A")
        #expect(encounter.canRun(with: nil))
        encounter.subsystemKind = .victoryPoints
        #expect(!encounter.canRun(with: nil))
        #expect(!encounter.canRun(with: Party(campaignID: UUID(), name: "Empty", level: 1, members: [])))
        #expect(encounter.canRun(with: subsystemParty()))
    }

    @Test("A session from before the encounter changed its type is passed over, and kept",
          arguments: [(SubsystemKind?.none, SubsystemKind?.some(.victoryPoints)),
                      (.victoryPoints, nil), (.chase, .research)])
    func changedType(before: SubsystemKind?, after: SubsystemKind?) {
        var encounter = Encounter(scenarioID: UUID(), name: "A")
        encounter.subsystemKind = before
        var variant = EncounterVariant(label: "Base")
        variant.subsystem = encounter.plan("Base")
        encounter.setVariant(variant)
        var library = Library()
        library.save(encounter)
        let session = session(of: encounter)
        library.save(session)
        #expect(library.unfinishedSession(encounterID: encounter.id, variantLabel: "Base")?.id == session.id)
        encounter.subsystemKind = after
        library.save(encounter)
        #expect(library.unfinishedSession(encounterID: encounter.id, variantLabel: "Base") == nil)
        #expect(library.sessions.map(\.id) == [session.id])
    }

    private func session(of encounter: Encounter) -> CombatSession {
        let context = SessionContext(campaignID: UUID(), encounterID: encounter.id, variantLabel: "Base", name: "A")
        var session = CombatSession(context: context, state: CombatState())
        session.subsystem = encounter.plan("Base").map { SubsystemRun(plan: $0, participants: []) }
        return session
    }
}
