import Bestiary
import FightRules
import Foundation
import TurnkeeperKit

/// The demo's fights, as a GM would have planned them.
public enum DemoFights {
    /// An ambush in the Society adventure, with a hazard, an event and a creature on the bench, at both difficulties.
    public static func goblins(in scenario: Scenario, bestiary: BestiaryStore) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "A: Ambush on the Docks")
        encounter.notes = "The goblins hide behind crates. The trapdoor by the pier is the drowning pit."
        var high = EncounterVariant(label: "16–18 CP")
        var warriors = EncounterSlot(creatureKey: key("Goblin Warrior", bestiary))
        warriors.count = 3
        var chanter = EncounterSlot(creatureKey: key("Goblin War Chanter", bestiary))
        chanter.template = .elite
        var dog = EncounterSlot(creatureKey: key("Goblin Dog", bestiary))
        dog.startsOnBench = true
        high.slots = [warriors, chanter, EncounterSlot(creatureKey: key("Drowning Pit", bestiary)), dog]
        var collapse = EncounterEvent(label: "Crates topple", trigger: .startOfRound, occurrence: .onlyRound(2),
                                      text: "DC 18 Reflex or take 2d6 bludgeoning.")
        collapse.bringsInSlotIDs = [dog.id]
        high.events = [collapse]
        encounter.setVariant(high)
        encounter.copyVariant(from: "16–18 CP", to: "10–12 CP")
        return encounter
    }

    /// A Starfinder fight, with a trooper fewer on Easier and one more on Harder.
    public static func hangar(in scenario: Scenario, bestiary: BestiaryStore) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "A: Hangar Bay")
        var base = EncounterVariant(label: "Base")
        var troopers = EncounterSlot(creatureKey: key("Aeon Guard Trooper", bestiary))
        troopers.count = 2
        base.slots = [troopers, EncounterSlot(creatureKey: key("Aeon Guard Commander", bestiary)),
                      EncounterSlot(creatureKey: key("Akata", bestiary))]
        encounter.setVariant(base)
        for (label, count) in [("Easier", 1), ("Harder", 3)] {
            encounter.copyVariant(from: "Base", to: label)
            var variant = encounter.variant(label)
            variant.slots[0].count = count
            encounter.setVariant(variant)
        }
        return encounter
    }

    /// A small fight for the home game.
    public static func mill(in scenario: Scenario, bestiary: BestiaryStore) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "The Old Mill")
        encounter.notes = "The goblins have moved in under the wheel. They run when the chanter falls."
        var variant = EncounterVariant(label: scenario.baseVariantLabel)
        var warriors = EncounterSlot(creatureKey: key("Goblin Warrior", bestiary))
        warriors.count = 2
        variant.slots = [warriors, EncounterSlot(creatureKey: key("Goblin War Chanter", bestiary))]
        encounter.setVariant(variant)
        return encounter
    }

    /// A fight in round 1, with initiative rolled and a few conditions.
    public static func started(_ state: CombatState, isDamageFixed: Bool = false,
                               using generator: inout some RandomNumberGenerator) -> CombatState {
        var state = state
        for combatant in state.combatants where combatant.place == .ladder {
            state.setInitiative(Double(Int.random(in: 5...24, using: &generator)), for: combatant.id)
        }
        state.beginCombat()
        if let goblin = state.combatants.first(where: { $0.name == "Goblin Warrior 2" }) {
            state.addCondition(AppliedCondition(slug: "frightened", value: 2), to: goblin.id)
            let bleed = DamagePart(formula: isDamageFixed ? "2" : "1d6", type: "bleed", isPersistent: true)
            state.addCondition(.persistent(bleed), to: goblin.id)
            state.applyDamage(4, to: goblin.id)
        }
        if let kyra = state.combatants.first(where: { $0.name == "Kyra" }) {
            state.addCondition(AppliedCondition(slug: "slowed", value: 1), to: kyra.id)
            if isDamageFixed {
                state.addCondition(.persistent(DamagePart(formula: "1", type: "fire", isPersistent: true)), to: kyra.id)
            }
        }
        return state
    }

    private static func key(_ name: String, _ bestiary: BestiaryStore) -> String {
        bestiary.index.entries.first { $0.name == name && $0.source.isRemastered }?.key
            ?? bestiary.index.entries.first { $0.name == name }?.key ?? ""
    }
}
