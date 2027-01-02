import Bestiary
import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Turn advancing and reminders")
struct TurnAdvancerTests {
    @Test("Begin combat sorts by initiative and starts round 1 with the highest")
    func beginCombat() {
        let (state, ids) = fight()
        #expect(state.order == ids)
        #expect(state.round == 1)
        #expect(state.currentID == ids[0])
    }

    @Test("On tied initiative enemies go first")
    func ties() {
        let pc = Combatant(kind: .playerCharacter, name: "Kyra")
        let enemy = Combatant(kind: .creature, name: "Orc")
        var state = CombatState(combatants: [pc, enemy])
        state.setInitiative(10, for: pc.id)
        state.setInitiative(10, for: enemy.id)
        #expect(state.order == [enemy.id, pc.id])
    }

    @Test("Wrapping around ends the round, starts the next, and fires round events in order")
    func roundWrap() {
        let end = EncounterEvent(label: "Round ends", trigger: .endOfRound)
        let start = EncounterEvent(label: "Reinforcements", trigger: .startOfRound, occurrence: .onlyRound(2))
        var (state, ids) = fight(events: [start, end])
        state = TurnAdvancer.next(state).state
        state = TurnAdvancer.next(state).state
        let advance = TurnAdvancer.next(state)
        #expect(advance.state.round == 2)
        #expect(advance.state.currentID == ids[0])
        #expect(advance.reminders.map(\.title) == ["Round ends", "Reinforcements"])
    }

    @Test("End-of-combat events never fire in a round, and are listed for the end when enabled")
    func endOfCombatEvent() {
        let treasure = EncounterEvent(label: "Treasure", trigger: .endOfCombat)
        var skipped = EncounterEvent(label: "Door opens", trigger: .endOfCombat)
        skipped.isEnabled = false
        var (state, _) = fight(events: [treasure, skipped])
        var titles: [String] = []
        for _ in 0..<6 {
            let advance = TurnAdvancer.next(state)
            titles += advance.reminders.map(\.title)
            state = advance.state
        }
        #expect(!titles.contains("Treasure"))
        #expect(state.endOfCombatEvents.map(\.label) == ["Treasure"])
    }

    @Test("An event at initiative 15 fires once a round, between 17 and 12")
    func initiativeEvent() {
        let collapse = EncounterEvent(label: "Ceiling collapses", trigger: .initiative(15))
        var (state, _) = fight(events: [collapse])
        var fired: [Int] = []
        for _ in 0..<6 {
            let advance = TurnAdvancer.next(state)
            if advance.reminders.contains(where: { $0.title == "Ceiling collapses" }) {
                fired.append(state.order.firstIndex(of: state.currentID!)!)
            }
            state = advance.state
        }
        #expect(fired == [0, 0])
    }

    @Test("An event at the top of the order fires after the wrap, in the new round")
    func eventAboveEveryone() {
        let lair = EncounterEvent(label: "Lair action", trigger: .initiative(20), occurrence: .onlyRound(2))
        var (state, _) = fight(events: [lair])
        state = TurnAdvancer.next(state).state
        state = TurnAdvancer.next(state).state
        #expect(TurnAdvancer.next(state).reminders.map(\.title) == ["Lair action"])
    }

    @Test("Every 2 rounds from round 3 fires in rounds 3, 5 and 7")
    func occurrence() {
        let every = EventOccurrence.every(interval: 2, start: 3)
        #expect((1...8).filter(every.includes) == [3, 5, 7])
    }

    @Test("Slowed reminds at the start of the turn")
    func slowed() {
        var (state, ids) = fight()
        state.addCondition(AppliedCondition(slug: "slowed", value: 1), to: ids[1])
        let reminders = TurnAdvancer.next(state).reminders
        #expect(reminders.map(\.title) == ["Slowed 1"])
        #expect(reminders.first?.combatantID == ids[1])
    }

    @Test("Frightened goes down at the end of the turn, and the change can be undone")
    func frightened() throws {
        var (state, ids) = fight()
        state.addCondition(AppliedCondition(slug: "frightened", value: 2), to: ids[0])
        var advance = TurnAdvancer.next(state)
        #expect(advance.state[ids[0]]?.condition("frightened")?.value == 1)
        let undo = try #require(advance.reminders.first?.actions.first)
        advance.state.apply(undo)
        #expect(advance.state[ids[0]]?.condition("frightened")?.value == 2)
    }

    @Test("Persistent damage reminds at the end of the turn; damage and recovery apply")
    func persistentDamage() throws {
        var (state, ids) = fight()
        state.addCondition(.persistent(DamagePart(formula: "1d6", type: "bleed", isPersistent: true)), to: ids[0])
        var advance = TurnAdvancer.next(state)
        let reminder = try #require(advance.reminders.first)
        #expect(reminder.title == "Persistent 1d6 bleed")
        #expect(reminder.persistentDamage?.formula == "1d6")
        advance.state.apply(reminder.actions[0], amount: 4)
        #expect(advance.state[ids[0]]?.damageTaken == 4)
        advance.state.apply(reminder.actions[1])
        #expect(advance.state[ids[0]]?.conditions.isEmpty == true)
    }

    @Test("Persistent damage without dice has a fixed amount; dice, and text that is no amount, have none",
          arguments: [("2", 2), (" 10 ", 10), ("0", 0), ("1d6", nil), ("1d6+2", nil), ("?", nil), ("", nil),
                      ("-3", nil)])
    func fixedAmount(formula: String, amount: Int?) {
        #expect(DamagePart(formula: formula, type: "bleed", isPersistent: true).fixedAmount == amount)
    }

    @Test("A character, also a dying one, isn't asked for damage but still makes the flat check")
    func persistentDamageOnADyingCharacter() throws {
        let kyra = Combatant(kind: .playerCharacter, name: "Kyra")
        var state = CombatState(combatants: [kyra])
        state.setInitiative(10, for: kyra.id)
        state.beginCombat()
        state.addCondition(AppliedCondition(slug: "dying", value: 1), to: kyra.id)
        state.addCondition(.persistent(DamagePart(formula: "2", type: "bleed", isPersistent: true)), to: kyra.id)
        let advance = TurnAdvancer.next(state)
        let bleed = try #require(state[kyra.id]?.condition("persistent-damage"))
        let reminder = try #require(advance.reminders.first { $0.persistentDamage != nil })
        #expect(reminder.actions == [.removeCondition(conditionID: bleed.id, combatantID: kyra.id)])
        #expect(advance.state[kyra.id]?.isDead == false)
    }

    @Test("Only persistent damage carries damage to take")
    func otherRemindersCarryNoDamage() {
        var (state, ids) = fight()
        state.addCondition(AppliedCondition(slug: "frightened", value: 2), to: ids[0])
        #expect(TurnAdvancer.next(state).reminders.map(\.persistentDamage) == [nil])
    }

    @Test("Stunned 2 loses 2 actions and ends")
    func stunned() {
        var (state, ids) = fight()
        state.addCondition(AppliedCondition(slug: "stunned", value: 2), to: ids[1])
        let advance = TurnAdvancer.next(state)
        #expect(advance.reminders.first?.text == "Loses 2 actions this turn; stunned ends.")
        #expect(advance.state[ids[1]]?.condition("stunned") == nil)
    }

    @Test("Dying recovery checks change dying, and reaching 0 adds wounded")
    func dying() {
        var (state, ids) = fight()
        state.addCondition(AppliedCondition(slug: "dying", value: 1), to: ids[1])
        state.apply(.recoveryCheck(.success, combatantID: ids[1]))
        #expect(state[ids[1]]?.condition("dying") == nil)
        #expect(state[ids[1]]?.condition("wounded")?.value == 1)
        state.addCondition(AppliedCondition(slug: "dying", value: 2), to: ids[1])
        state.apply(.recoveryCheck(.criticalFailure, combatantID: ids[1]))
        #expect(state.hasDiedOfDying(ids[1]))
        #expect(state[ids[1]]?.isDead == true)
    }

    @Test("A duration arrow counts down at its anchor's turn and reports when it ends")
    func durations() {
        var (state, ids) = fight()
        state.addDuration(DurationMarker(label: "Bless", rounds: 2, anchor: ids[0], moment: .startOfTurn))
        var titles: [String] = []
        for _ in 0..<6 {
            let advance = TurnAdvancer.next(state)
            titles += advance.reminders.map(\.title)
            state = advance.state
        }
        #expect(titles == ["Bless ends"])
        #expect(state.durations.isEmpty)
    }

    @Test("Knocked out: dying 1 plus wounded, moved to just before the current turn")
    func knockOut() {
        var (state, ids) = fight()
        state = TurnAdvancer.next(state).state
        state.addCondition(AppliedCondition(slug: "wounded", value: 1), to: ids[2])
        state.knockOut(ids[2])
        #expect(state[ids[2]]?.condition("dying")?.value == 2)
        #expect(state[ids[2]]?.condition("unconscious") != nil)
        #expect(state[ids[2]]?.condition("prone") != nil)
        #expect(state.order == [ids[0], ids[2], ids[1]])
    }

    @Test("Stabilizing ends dying, leaves unconscious, and raises wounded")
    func stabilize() {
        var (state, ids) = fight()
        state.addCondition(AppliedCondition(slug: "wounded", value: 1), to: ids[2])
        state.knockOut(ids[2])
        let order = state.order
        state.stabilize(ids[2])
        #expect(state.order == order)
        #expect(state[ids[2]]?.condition("dying") == nil)
        #expect(state[ids[2]]?.condition("unconscious") != nil)
        #expect(state[ids[2]]?.condition("prone") != nil)
        #expect(state[ids[2]]?.condition("wounded")?.value == 2)
    }

    @Test("Stabilizing a creature without wounded adds wounded 1")
    func stabilizeWithoutWounded() {
        var (state, ids) = fight()
        state.knockOut(ids[1])
        state.stabilize(ids[1])
        #expect(state[ids[1]]?.condition("wounded")?.value == 1)
    }

    @Test("Stabilizing a strip that isn't dying changes nothing")
    func stabilizeNotDying() {
        var (state, ids) = fight()
        state.stabilize(ids[0])
        #expect(state[ids[0]]?.conditions.isEmpty == true)
    }

    @Test("Stabilizing dying added from the palette adds unconscious")
    func stabilizePaletteDying() {
        var (state, ids) = fight()
        state.addCondition(AppliedCondition(slug: "dying", value: 1), to: ids[0])
        state.stabilize(ids[0])
        #expect(state[ids[0]]?.conditions.map(\.slug) == ["unconscious", "wounded"])
    }

    @Test("A recovery check that ends dying leaves a knocked-out creature unconscious")
    func recoveryKeepsUnconscious() {
        var (state, ids) = fight()
        state.knockOut(ids[1])
        state.apply(.recoveryCheck(.criticalSuccess, combatantID: ids[1]))
        #expect(state[ids[1]]?.isDying == false)
        #expect(state[ids[1]]?.condition("unconscious") != nil)
        #expect(state[ids[1]]?.condition("wounded")?.value == 1)
    }

    @Test("Benched creatures come in at their initiative")
    func bench() {
        var (state, ids) = fight()
        var wolf = Combatant(kind: .creature, name: "Wolf")
        wolf.place = .bench
        state.combatants.append(wolf)
        state.bringIn(wolf.id, initiative: 10)
        #expect(state.order == [ids[0], ids[1], wolf.id, ids[2]])
        var bear = Combatant(kind: .creature, name: "Bear")
        bear.place = .bench
        state.combatants.append(bear)
        state.bringIn(bear.id)
        #expect(state.order.last == bear.id)
        #expect(state[bear.id]?.initiative == nil)
    }

    @Test("Damage comes off temporary HP first; healing can't go below 0 damage")
    func hitPoints() {
        var (state, ids) = fight()
        state.grantTemporaryHitPoints(5, to: ids[0])
        state.applyDamage(8, to: ids[0])
        #expect(state[ids[0]]?.temporaryHitPoints == 0)
        #expect(state[ids[0]]?.damageTaken == 3)
        state.heal(10, on: ids[0])
        #expect(state[ids[0]]?.damageTaken == 0)
        state.applyDamage(5, to: ids[1])
        #expect(state[ids[1]]?.damageTaken == 0)
    }
}
