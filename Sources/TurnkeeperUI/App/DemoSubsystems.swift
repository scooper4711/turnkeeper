import TurnkeeperKit

/// The demo's subsystem encounters: `--demo victory-points`, `--demo chase` and `--demo starfinder-chase` open one in
/// round 1.
enum DemoSubsystems {
    static let victoryPointsMode = "victory-points"
    static let chaseMode = "chase"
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
