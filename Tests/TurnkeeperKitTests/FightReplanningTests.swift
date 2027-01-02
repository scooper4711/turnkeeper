import Bestiary
import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Changing a fight's plan or party after it was set up")
struct FightReplanningTests {
    private var library = Library()

    /// A library where the encounter was run once with the party, and the board closed before any initiative.
    init() {
        var encounter = Encounter(scenarioID: UUID(), name: "Docks")
        var variant = EncounterVariant(label: "Base")
        var goblins = EncounterSlot(creatureKey: "goblin")
        goblins.count = 2
        goblins.conditions = [AppliedCondition(slug: "enfeebled", value: 1)]
        variant.slots = [goblins]
        variant.events = [EncounterEvent(label: "The tide rises", trigger: .startOfRound)]
        encounter.setVariant(variant)
        library.save(encounter)
        library.save(Party(campaignID: UUID(), name: "Table 1", level: 1,
                           members: [PartyMember(name: "Kyra"), PartyMember(name: "Valeros")]))
        var context = SessionContext(campaignID: UUID(), encounterID: encounter.id, variantLabel: "Base", name: "Docks")
        context.partyID = library.parties[0].id
        library.save(CombatSession(context: context, state: fresh(party: library.parties[0])))
    }

    private var session: CombatSession { library.sessions[0] }

    private func fresh(party: Party?) -> CombatState {
        CombatSetup.state(for: library.encounters[0].variant("Base"), party: party) { key in
            BestiaryIndexEntry(creature: Creature(key: key, name: key.capitalized, game: .pathfinder))
        }
    }

    private func asks(party: Party?) -> Bool {
        session.isFightOutdated(by: fresh(party: party), encounter: library.encounters[0], party: party)
    }

    private var asks: Bool { asks(party: library.parties[0]) }

    private mutating func editPlan(_ edit: (inout EncounterVariant) -> Void) {
        var encounter = library.encounters[0]
        var variant = encounter.variant("Base")
        edit(&variant)
        encounter.setVariant(variant)
        library.save(encounter)
    }

    private mutating func saveParty(_ edit: (inout Party) -> Void) {
        var party = library.parties[0]
        edit(&party)
        library.save(party)
    }

    private mutating func editBoard(_ edit: (inout CombatState) -> Void) {
        var session = session
        edit(&session.state)
        library.save(session)
    }

    @Test("Nothing changed: the fight just opens, though an edit elsewhere in the encounter made the plan newer")
    mutating func unchanged() {
        #expect(!asks)
        var encounter = library.encounters[0]
        encounter.setVariant(EncounterVariant(label: "Harder"))
        library.save(encounter)
        #expect(!asks)
    }

    @Test("The same plan built twice is the same setup, whatever IDs it was given")
    func builtTwice() {
        let (first, second) = (fresh(party: library.parties[0]), fresh(party: library.parties[0]))
        #expect(first != second)
        #expect(first.hasSamePlan(as: second) && first.hasSameCharacters(as: second))
    }

    @Test("A creature added to the plan asks")
    mutating func addedCreature() {
        editPlan { $0.slots.append(EncounterSlot(creatureKey: "ogre")) }
        #expect(asks)
    }

    @Test("Another number, template, side, name or starting condition of a creature asks", arguments: [
        { $0.count = 3 }, { $0.template = .elite }, { $0.side = .ally }, { $0.startsOnBench = true },
        { $0.conditions = [] }, { $0.temporaryHitPoints = 5 },
        { $0.rename(to: "Grisk") }
    ] as [@Sendable (inout EncounterSlot) -> Void])
    mutating func changedCreature(edit: @Sendable (inout EncounterSlot) -> Void) {
        editPlan { edit(&$0.slots[0]) }
        #expect(asks)
    }

    @Test("An event added to the plan asks")
    mutating func addedEvent() {
        editPlan { $0.events.append(EncounterEvent(label: "Reinforcements", trigger: .endOfRound)) }
        #expect(asks)
    }

    @Test("Another character in the party asks, and so does another party with other characters, or none")
    mutating func changedParty() {
        let other = Party(campaignID: UUID(), name: "Table 2", level: 1, members: [PartyMember(name: "Seoni")])
        #expect(asks(party: other))
        #expect(asks(party: nil))
        var party = library.parties[0]
        party.members.append(PartyMember(name: "Seoni"))
        library.save(party)
        #expect(asks)
    }

    @Test("On an unchanged board, what it doesn't show doesn't ask: names, notes, a player, or the order of the plan")
    mutating func unnoticedEdits() {
        var encounter = library.encounters[0]
        encounter.name = "Docks at Night"
        encounter.notes = "Read the box text"
        library.save(encounter)
        var party = library.parties[0]
        party.name = "Sunday table"
        party.members[0].playerName = "A. Player"
        party.members.reverse()
        library.save(party)
        #expect(!asks)
    }

    @Test("What the GM set up on the board since the last edit is kept without asking")
    mutating func boardSetup() {
        editPlan { $0.slots.append(EncounterSlot(creatureKey: "ogre")) }
        editBoard { $0.combatants[0].place = .bench }
        #expect(!asks)
    }

    @Test("After the GM changed a creature on the board even a note in the plan asks: only the dates tell them apart")
    mutating func noteAfterBoardSetup() {
        editBoard { $0.combatants[2].place = .bench }
        var encounter = library.encounters[0]
        encounter.notes = "Read the box text"
        library.save(encounter)
        #expect(asks)
    }

    @Test("A party saved again doesn't ask about what the GM did to creatures, or a character's condition")
    mutating func partySavedAfterBoardSetup() {
        editBoard { state in
            state.addCreature(BestiaryIndexEntry(creature: Creature(key: "ogre", name: "Ogre", game: .pathfinder)))
            state.combatants[0].conditions = [AppliedCondition(slug: "frightened", value: 1)]
        }
        saveParty { $0.name = "Sunday table" }
        #expect(!asks)
        saveParty { $0.members[1].isAway = true }
        #expect(asks)
    }

    @Test("A character the GM benched: a plan saved again doesn't ask, but any save of the party does")
    mutating func savedAfterBenching() {
        editBoard { $0.combatants[0].place = .bench }
        var encounter = library.encounters[0]
        encounter.notes = "Read the box text"
        library.save(encounter)
        #expect(!asks)
        saveParty { $0.name = "Sunday table" }
        #expect(asks)
    }

    @Test("A session saved again, for its next fight or its report, doesn't ask about a creature added on the board")
    mutating func orgPlaySessionSavedAgain() throws {
        var played = OrgPlaySession.starting(campaignID: UUID(), scenarioID: library.encounters[0].scenarioID)
        library.save(played)
        var fight = session
        fight.partyID = played.tableID
        fight.state = fresh(party: library.table(for: played))
        fight.state.addCreature(BestiaryIndexEntry(creature: Creature(key: "ogre", name: "Ogre", game: .pathfinder)))
        library.save(fight)
        played = try #require(library.orgPlaySessions.first)
        played.fightIDs.append(UUID())
        library.save(played)
        let table = library.table(for: try #require(library.orgPlaySessions.first))
        #expect(table.modifiedAt > session.modifiedAt)
        #expect(!asks(party: table))
    }

    @Test("An edit after the GM set something up on the board asks")
    mutating func editAfterBoardSetup() {
        editBoard { $0.combatants[0].place = .bench }
        editPlan { $0.slots.append(EncounterSlot(creatureKey: "ogre")) }
        #expect(asks)
    }

    @Test("A fight with an initiative, and a finished one, are never outdated")
    mutating func kept() {
        editPlan { $0.slots.append(EncounterSlot(creatureKey: "ogre")) }
        #expect(asks)
        var started = session
        started.state.setInitiative(12, for: started.state.combatants[0].id)
        var finished = session
        finished.finishedAt = Date()
        for session in [started, finished] {
            #expect(!session.isFightOutdated(by: fresh(party: nil), encounter: library.encounters[0], party: nil))
        }
    }

    @Test("Keeping the fight answers the question until the next edit")
    mutating func keeping() {
        editPlan { $0.slots.append(EncounterSlot(creatureKey: "ogre")) }
        library.keepSetup(of: session.id)
        #expect(!asks)
        editPlan { $0.slots.removeAll() }
        #expect(asks)
    }

    @Test("A kept fight keeps its party, so another one chosen asks each time")
    mutating func keepingWithAnotherParty() {
        let other = Party(campaignID: UUID(), name: "Table 2", level: 1, members: [PartyMember(name: "Seoni")])
        library.keepSetup(of: session.id)
        #expect(session.partyID == library.parties[0].id)
        #expect(asks(party: other))
        #expect(!asks)
    }
}
