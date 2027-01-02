import Bestiary
import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Adding creatures from the bestiary to an encounter")
struct AddedCreatureTests {
    private var variant = EncounterVariant(label: "Base")

    private var stacks: [String] { variant.slots.map { "\($0.count) \($0.template.rawValue) \($0.creatureKey)" } }

    @Test mutating func addingAgainRaisesTheCount() {
        for _ in 1...3 { variant.addCreature("goblin") }
        #expect(stacks == ["3 normal goblin"])
    }

    @Test mutating func eachTemplateAndCreatureHasItsOwnStack() {
        variant.addCreature("goblin")
        variant.addCreature("goblin", template: .elite)
        variant.addCreature("wolf", template: .weak)
        variant.addCreature("goblin", template: .elite)
        variant.addCreature("goblin")
        #expect(stacks == ["2 normal goblin", "2 elite goblin", "1 weak wolf"])
    }

    @Test(arguments: [
        { $0.side = .ally }, { $0.startsOnBench = true }, { $0.temporaryHitPoints = 5 },
        { $0.conditions = [AppliedCondition(slug: "enfeebled", value: 1)] }
    ] as [@Sendable (inout EncounterSlot) -> Void])
    mutating func aStackTheGMChangedIsLeftAlone(change: @Sendable (inout EncounterSlot) -> Void) {
        variant.addCreature("goblin")
        change(&variant.slots[0])
        let changed = variant.slots[0]
        variant.addCreature("goblin")
        variant.addCreature("goblin")
        #expect(variant.slots.first == changed)
        #expect(stacks == ["1 normal goblin", "2 normal goblin"])
    }

    @Test(arguments: ["start", "end", "brings in"])
    mutating func aStackAnEventNamesIsLeftAlone(how: String) {
        variant.addCreature("goblin")
        let id = variant.slots[0].id
        let trigger = ["start": EventTrigger.turnStart(slotID: id), "end": .turnEnd(slotID: id)][how]
        var event = EncounterEvent(label: "Howl", trigger: trigger ?? .startOfRound)
        if trigger == nil { event.bringsInSlotIDs = [id] }
        variant.events = [event]
        variant.addCreature("goblin")
        #expect(stacks == ["1 normal goblin", "1 normal goblin"])
    }

    @Test mutating func aFullStackStartsAnother() {
        variant.addCreature("goblin")
        variant.slots[0].count = EncounterSlot.counts.upperBound
        variant.addCreature("goblin")
        #expect(stacks == ["20 normal goblin", "1 normal goblin"])
    }
}
