import FightRules
import Foundation
import TurnkeeperKit

/// The demo's subsystem encounters: `--demo victory-points`, `chase`, `influence`, `infiltration`, `research`,
/// `starfinder-chase` and `starfinder-influence` open one in round 1.
enum DemoSubsystems {
    static let victoryPointsMode = "victory-points"
    static let chaseMode = "chase"
    static let influenceMode = "influence"
    static let infiltrationMode = "infiltration"
    static let researchMode = "research"
    /// The same dinner in a Starfinder campaign, to see it in that game's look.
    static let starfinderInfluenceMode = "starfinder-influence"
    /// The same chase in a Starfinder campaign, to see it in that game's look.
    static let starfinderChaseMode = "starfinder-chase"

    /// Adds a Victory Points encounter to a scenario and opens its board in round 1.
    @MainActor
    static func openVictoryPoints(in scenario: Scenario, party: Party, model: AppModel) {
        open(victoryPoints(in: scenario), in: scenario, party: party, model: model)
    }

    /// Adds a chase through the docks to a scenario and opens its board in round 1.
    @MainActor
    static func openChase(in scenario: Scenario, party: Party, model: AppModel) {
        open(chase(in: scenario), in: scenario, party: party, model: model)
    }

    /// Adds one encounter of each kind to a scenario, at both of its difficulties, without opening any.
    @MainActor
    static func addAll(to scenario: Scenario, model: AppModel) {
        let encounters = [victoryPoints(in: scenario), chase(in: scenario), influence(in: scenario, model: model),
                          infiltration(in: scenario), research(in: scenario)]
        for var encounter in encounters {
            for label in scenario.variantLabels where label != difficulty {
                encounter.copyVariant(from: difficulty, to: label)
            }
            model.library.save(encounter)
        }
    }

    /// Opens the subsystem a demo mode names; false when the mode names none.
    @MainActor
    static func open(_ mode: String, in scenario: Scenario, party: Party, model: AppModel) -> Bool {
        switch mode {
        case victoryPointsMode: openVictoryPoints(in: scenario, party: party, model: model)
        case chaseMode: openChase(in: scenario, party: party, model: model)
        case influenceMode: openInfluence(in: scenario, party: party, model: model)
        case infiltrationMode: openInfiltration(in: scenario, party: party, model: model)
        case researchMode: openResearch(in: scenario, party: party, model: model)
        default: return false
        }
        return true
    }

    /// Adds a dinner with two NPCs to win over and opens its board in round 1.
    @MainActor
    static func openInfluence(in scenario: Scenario, party: Party, model: AppModel) {
        open(influence(in: scenario, model: model), in: scenario, party: party, model: model)
    }

    /// A dinner with NPCs to win over: two in the demo, four with the store's pictures.
    @MainActor
    private static func influence(in scenario: Scenario, model: AppModel) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "D: Dinner at the Guildhall")
        encounter.location = "The Guildhall"
        encounter.sortIndex = 3
        encounter.subsystemKind = .influence
        var variant = EncounterVariant(label: difficulty)
        var plan = DemoStoreArt.isWanted ? storeInfluencePlan() : influencePlan()
        let pictured = DemoStoreArt.isWanted ? plan.targets.indices : plan.targets.indices.prefix(1)
        for index in pictured {
            plan.targets[index].pictureHandoutID = portrait(named: plan.targets[index].name, in: scenario,
                                                            model: model)
        }
        variant.subsystem = plan
        encounter.setVariant(variant)
        return encounter
    }

    /// Adds a heist with two objectives and opens its board in round 1.
    @MainActor
    static func openInfiltration(in scenario: Scenario, party: Party, model: AppModel) {
        open(infiltration(in: scenario), in: scenario, party: party, model: model)
    }

    /// A heist with two objectives, a complication and an opportunity.
    @MainActor
    private static func infiltration(in scenario: Scenario) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "E: The Counting House")
        encounter.location = "The counting house"
        encounter.sortIndex = 4
        encounter.subsystemKind = .infiltration
        var variant = EncounterVariant(label: difficulty)
        variant.subsystem = infiltrationPlan()
        encounter.setVariant(variant)
        return encounter
    }

    /// Adds a research into the docks' old charts, kept from session to session, and opens its board.
    @MainActor
    static func openResearch(in scenario: Scenario, party: Party, model: AppModel) {
        open(research(in: scenario), in: scenario, party: party, model: model)
    }

    /// Research into the docks' old charts, kept from session to session.
    @MainActor
    private static func research(in scenario: Scenario) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "F: The Harbor Archive")
        encounter.location = "The harbor archive"
        encounter.sortIndex = 5
        encounter.subsystemKind = .research
        var variant = EncounterVariant(label: difficulty)
        var plan = SubsystemPlan.starting(.research)
        plan.roundLength = "1 hour"
        var charts = SubsystemTarget(name: "Old Sea Charts", goal: 6)
        charts.text = "Brittle charts in a locked cabinet."
        charts.checks = CheckOptionParser.options(from: "DC 17 Sailing Lore, DC 19 Society")
        charts.thresholds = [Threshold(points: 2, note: "The smugglers use the old north channel."),
                             Threshold(points: 5, note: "A sea cave opens under the lighthouse at low tide.")]
        var ledgers = SubsystemTarget(name: "Customs Ledgers")
        ledgers.checks = CheckOptionParser.options(from: "DC 16 Mercantile Lore, DC 18 Accounting Lore")
        ledgers.thresholds = [Threshold(points: 3, note: "One ship never pays its dues.")]
        plan.targets = [charts, ledgers]
        variant.subsystem = plan
        encounter.setVariant(variant)
        return encounter
    }

    /// A handout with a drawn figure, as a card's picture; nil without an art store.
    @MainActor
    private static func portrait(named name: String, in scenario: Scenario, model: AppModel) -> UUID? {
        guard let store = model.artStore,
              let data = DemoStoreArt.image(named: name) ?? DemoArt.figure(hue: 0.62).flatMap(ImageFile.png),
              let stored = try? store.store(data) else { return nil }
        var handout = Handout(scenarioID: scenario.id, name: name)
        handout.fileName = stored.fileName
        handout.byteCount = stored.byteCount
        model.library.save(handout)
        return handout.id
    }

    @MainActor
    private static func open(_ encounter: Encounter, in scenario: Scenario, party: Party, model: AppModel) {
        model.library.save(encounter)
        model.selection = .scenario(scenario.id)
        model.startCombat(encounter: encounter, variantLabel: difficulty, party: party)
        if var session = model.activeSession, let run = session.subsystem {
            session.subsystem = SubsystemAdvancer.begin(run).run
            model.library.save(session)
        }
    }

    private static let difficulty = "16–18 CP"

    private static func victoryPoints(in scenario: Scenario) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "B: Talk the Harbormaster Round")
        encounter.location = "The harbormaster's office"
        encounter.sortIndex = 1
        encounter.subsystemKind = .victoryPoints
        var variant = EncounterVariant(label: difficulty)
        variant.subsystem = docksPlan()
        encounter.setVariant(variant)
        return encounter
    }

    private static func chase(in scenario: Scenario) -> Encounter {
        var encounter = Encounter(scenarioID: scenario.id, name: "C: After the Smuggler")
        encounter.location = "The docks"
        encounter.sortIndex = 2
        encounter.subsystemKind = .chase
        var variant = EncounterVariant(label: difficulty)
        variant.subsystem = chasePlan()
        encounter.setVariant(variant)
        return encounter
    }

    /// Six obstacles of 3 Chase Points, after a smuggler who starts one ahead.
    private static func chasePlan() -> SubsystemPlan {
        var plan = SubsystemPlan.starting(.chase)
        plan.chase?.opponentName = "The smuggler"
        plan.roundLength = "1 minute"
        let steps = [
            ("Crowded Pier", "Dockhands and crates block the way.", "DC 16 Acrobatics or Athletics to weave or shove"),
            ("Fish Market", "Stalls, nets and a very angry fishmonger.",
             "DC 17 Diplomacy to clear a path, DC 15 Acrobatics"),
            ("Rope Bridge", "A swaying bridge over the slipway.", "DC 16 Acrobatics to keep balance, DC 18 Athletics"),
            ("Tar Pots", "Hot tar spills across the boardwalk.", "DC 17 Reflex to leap the spill, DC 15 Crafting"),
            ("Warehouse Maze", "Stacked barrels and dead ends.", "DC 18 Survival or Perception to find the way"),
            ("The Last Jetty", "A boat is casting off.", "DC 19 Athletics to jump aboard")
        ]
        plan.targets = steps.map { name, text, checks in
            var target = obstacle(name, text: text, checks: checks)
            target.goal = 3
            target.level = 3
            return target
        }
        return plan
    }

    private static func influencePlan() -> SubsystemPlan {
        var plan = SubsystemPlan.starting(.influence)
        plan.roundLimit = 3
        plan.roundLength = "20 minutes"
        plan.targets = [
            npc("Guildmistress Avra", text: "A stern elf who runs the dockworkers' guild.",
                statistics: "Perception +12, Will +14", discovery: "DC 16 Perception, DC 14 Society",
                influence: "DC 18 Diplomacy, DC 16 Society, DC 20 Intimidation",
                thresholds: [(2, "She hears them out."), (4, "She lends them a guide."), (6, "She backs them openly.")],
                facts: [(.weakness, "Praise for her workers"), (.resistance, "Talk of profit"),
                        (.bias, "Distrusts nobles")]),
            npc("Brother Tomas", text: "A cheerful priest with an ear for gossip.",
                statistics: "Perception +10, Will +12", discovery: "DC 14 Perception, DC 15 Religion",
                influence: "DC 15 Performance, DC 17 Religion, DC 15 Deception",
                thresholds: [(3, "He shares what the sailors whisper.")],
                facts: [(.weakness, "Good music")])
        ]
        return plan
    }

    // swiftlint:disable:next function_parameter_count - a demo NPC reads best as its stat block, one argument a line
    static func npc(_ name: String, text: String, statistics: String, discovery: String, influence: String,
                    thresholds: [(Int, String)], facts: [(Fact.Kind, String)]) -> SubsystemTarget {
        var target = SubsystemTarget(name: name)
        target.level = 4
        target.text = text
        target.checks = CheckOptionParser.options(from: influence)
        var details = NPCDetails()
        details.statistics = statistics
        details.discovery = CheckOptionParser.options(from: discovery)
        details.thresholds = thresholds.map { Threshold(points: $0.0, note: $0.1) }
        details.facts = facts.map { Fact(kind: $0.0, text: $0.1) }
        target.npc = details
        return target
    }

    private static func docksPlan() -> SubsystemPlan {
        var plan = SubsystemPlan.starting(.victoryPoints)
        plan.tracks[0].thresholds = [
            Threshold(points: 3, note: "The harbormaster agrees to hold the ship until morning.")
        ]
        plan.roundLimit = 3
        plan.roundLength = "10 minutes"
        plan.targets = [
            obstacle("The Missing Ledger Page", text: "The books skip the night the cargo vanished.",
                     checks: "DC 17 Society to spot the gap, DC 19 Mercantile Lore to trace the money"),
            obstacle("An Old Grudge", text: "The last adventurers who came through broke the harbor crane.",
                     checks: "DC 18 Diplomacy to make amends, DC 20 Deception to deny ever meeting them")
        ]
        return plan
    }

    private static func obstacle(_ name: String, text: String, checks: String) -> SubsystemTarget {
        var target = SubsystemTarget(name: name)
        target.text = text
        target.checks = CheckOptionParser.options(from: checks)
        return target
    }
}
