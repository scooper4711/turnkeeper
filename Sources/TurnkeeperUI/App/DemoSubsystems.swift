import TurnkeeperKit

/// The demo's subsystem encounters: `--demo victory-points` opens one in round 1.
enum DemoSubsystems {
    static let victoryPointsMode = "victory-points"

    /// Adds a Victory Points encounter to a scenario and opens its board in round 1.
    @MainActor
    static func openVictoryPoints(in scenario: Scenario, party: Party, model: AppModel) {
        let encounter = victoryPoints(in: scenario)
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
