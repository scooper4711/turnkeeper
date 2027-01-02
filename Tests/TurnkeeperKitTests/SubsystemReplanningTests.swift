import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Changing a subsystem's plan after it was run")
struct SubsystemReplanningTests {
    private let encounter: Encounter
    private let party: Party
    private let library: Library

    /// A library where the encounter was run once with the party, and the board closed before Begin.
    init() throws {
        var library = Library()
        var encounter = Encounter(scenarioID: UUID(), name: "Docks")
        encounter.subsystemKind = .victoryPoints
        library.save(encounter)
        library.save(subsystemParty())
        self.encounter = try #require(library.encounters.first)
        party = try #require(library.parties.first)
        var context = SessionContext(campaignID: UUID(), encounterID: encounter.id, variantLabel: "Base", name: "Docks")
        context.partyID = party.id
        var session = CombatSession(context: context, state: CombatState())
        session.subsystem = subsystemRun(begun: false)
        library.save(session)
        self.library = library
    }

    private var session: CombatSession { library.sessions[0] }

    @Test("A run nothing has changed for is kept")
    func unchanged() {
        #expect(!session.isOutdated(by: encounter, party: party))
    }

    @Test("A run that wasn't begun is outdated once its encounter changes")
    func changedEncounter() {
        var changed = library
        var edited = encounter
        edited.notes = "At night"
        changed.save(edited)
        #expect(session.isOutdated(by: changed.encounters[0], party: party))
    }

    @Test("A run that wasn't begun is outdated once its party changes, or with another one or none")
    func changedParty() {
        var changed = library
        var edited = party
        edited.members.append(PartyMember(name: "Seoni"))
        changed.save(edited)
        #expect(session.isOutdated(by: encounter, party: changed.parties[0]))
        #expect(session.isOutdated(by: encounter, party: subsystemParty()))
        #expect(session.isOutdated(by: encounter, party: nil))
    }

    @Test("A begun run and a finished one are never outdated, and a fight is never built again without asking")
    func kept() {
        var begun = session
        begun.subsystem?.round = 1
        #expect(!begun.isOutdated(by: encounter, party: nil))
        var finished = session
        finished.finishedAt = Date()
        #expect(!finished.isOutdated(by: encounter, party: nil))
        var fight = session
        fight.subsystem = nil
        #expect(!fight.isOutdated(by: encounter, party: nil))
    }

    @Test("A run the GM has changed before Begin is in progress, so it is never outdated")
    func changedBeforeBegin() {
        #expect(!session.isInProgress)
        var touched = session
        touched.subsystem?.isAdjusted = true
        #expect(touched.isInProgress)
        #expect(!touched.isOutdated(by: encounter, party: nil))
        touched.finishedAt = Date()
        #expect(!touched.isInProgress)
    }

    @Test("Whether the GM has changed a run is saved, and a run saved before that was known is unchanged")
    func adjustedIsSaved() throws {
        var run = subsystemRun(begun: false)
        run.isAdjusted = true
        let data = try JSONEncoder().encode(run)
        #expect(try JSONDecoder().decode(SubsystemRun.self, from: data).isAdjusted)
        var fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        fields["isAdjusted"] = nil
        let older = try JSONSerialization.data(withJSONObject: fields)
        #expect(try !JSONDecoder().decode(SubsystemRun.self, from: older).isAdjusted)
    }

    @Test("Only what the players see can change without ending a run",
          arguments: [\SubsystemPlan.showsDCsToPlayers, \.showsPointsToPlayers])
    func playerSettings(path: WritableKeyPath<SubsystemPlan, Bool> & Sendable) {
        let plan = victoryPointPlan()
        var edited = plan
        #expect(!edited.differsOnlyInPlayerSettings(from: plan))
        edited[keyPath: path].toggle()
        #expect(edited.differsOnlyInPlayerSettings(from: plan))
        var taken = plan
        taken.takePlayerSettings(from: edited)
        #expect(taken == edited)
        edited.roundLimit = 9
        #expect(!edited.differsOnlyInPlayerSettings(from: plan))
    }
}
