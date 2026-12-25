import Bestiary
import TurnkeeperKit
import Foundation

/// A sample campaign for trying the app and for screenshots, used with the `--demo` launch argument: `--demo planner`
/// opens the planner, `--demo setup` a fight in setup, `--demo board` a fight in round 1, `--demo starfinder` a
/// Starfinder fight in round 1, `--demo starfinder-planner` its planner, and `--demo victory-points` a Victory Points
/// encounter in round 1, and `--demo scenario` the scenario with a fight and every subsystem. `--demo-art` gives the
/// Pathfinder demo's creatures drawn stand-in art; `--store-art` gives the App Store's pictures their Community Use
/// art; `--demo-cover` gives the Pathfinder demo's scenario a drawn cover; `--demo-campaigns` adds campaigns of both
/// games, to see the Campaigns column's two groups; `--demo-home` makes the Pathfinder demo's campaign a home game,
/// which has a party where a Society event has sessions and People; `--demo-form` adds Demo Form to Scan Form
/// and its first player to People (`DemoForm`).
enum DemoLibrary {
    static let starfinderPlannerMode = "starfinder-planner"
    private static let starfinderModes = ["starfinder", starfinderPlannerMode, DemoSubsystems.starfinderChaseMode,
                                          DemoSubsystems.starfinderInfluenceMode]

    @MainActor
    static func model(mode: String, bestiary: BestiaryStore) -> AppModel {
        let model = demo(mode: mode, bestiary: bestiary)
        if ProcessInfo.processInfo.arguments.contains("--demo-campaigns") { addOtherCampaigns(to: model) }
        // My Card filled in, and as a library from before sessions does when it opens (R14.11): the table's players
        // go into People, so Who's here? has people to offer.
        if isReportWanted {
            model.library.save(OrgPlayPlayer.gm(societyID: "123456"))
            model.adoptOrgPlayRecords()
        }
        if DemoForm.isWanted { DemoForm.addPlayer(to: model) }
        return model
    }

    /// Campaigns of both games around the demo's own, saved without selecting them, and a second encounter in the
    /// demo's first scenario, so the planner's lists show more than one row of each kind.
    @MainActor
    private static func addOtherCampaigns(to model: AppModel) {
        model.library.save(Campaign(name: "Saturday Home Game", game: .pathfinder, isSociety: false))
        let crew = Campaign(name: "Thursday Crew", game: .starfinder, isSociety: false)
        model.library.save(crew)
        model.library.save(Campaign(name: "Drift Run", game: .starfinder, isSociety: false))
        let signal = Scenario(campaignID: crew.id, name: "#1-98: Signal from the Vast",
                              variantLabels: VariantScheme.single.labels)
        model.library.save(signal)
        model.library.save(Encounter(scenarioID: signal.id, name: "A: Cargo Lift"))
        model.library.save(Encounter(scenarioID: signal.id, name: "B: The Envoy"))
        if model.game == .pathfinder, let campaign = model.selectedCampaign {
            var lanterns = Scenario(campaignID: campaign.id, name: "#7-98: Lanterns over Absalom",
                                    variantLabels: ["10–12 CP", "16–18 CP"])
            lanterns.sortIndex = 99
            model.library.save(lanterns)
            model.library.save(Encounter(scenarioID: lanterns.id, name: "A: The Lamplighters' Guild"))
        }
        if let first = model.selectedCampaign.flatMap({ model.library.scenarios(in: $0.id).first }) {
            let name = model.game == .starfinder ? "B: Cargo Bay" : "B: The Drowning Pit"
            model.library.save(Encounter(scenarioID: first.id, name: name))
        }
    }

    /// A model without a saved library, which keeps its art and kept forms in temporary folders and looks up no
    /// adventure on Warhorn.
    @MainActor
    private static func emptyModel(bestiary: BestiaryStore) -> AppModel {
        let folder = FileManager.default.temporaryDirectory
        let model = AppModel(bestiary: bestiary,
                             artStore: ArtStore(directory: folder.appendingPathComponent("TurnkeeperDemoArt")))
        model.formStore = ArtStore(directory: folder.appendingPathComponent("TurnkeeperDemoForms"))
        model.adventureSearch = DemoAdventures()
        return model
    }

    @MainActor
    private static func demo(mode: String, bestiary: BestiaryStore) -> AppModel {
        // Demos (and the UI tests that drive them) start from the default card and notes split.
        UserDefaults.standard.removeObject(forKey: "cardNotesSplit")
        // And with the voice initiative help showing, as on a first run.
        UserDefaults.standard.removeObject(forKey: VoiceInitiativeHelp.hiddenKey)
        let model = emptyModel(bestiary: bestiary)
        if starfinderModes.contains(mode) {
            return starfinder(model: model, bestiary: bestiary, mode: mode)
        }
        let campaign = model.addCampaign(reportable(pathfinderCampaign))
        let party = reportable(pathfinderParty(campaignID: campaign.id, bestiary: bestiary, model: model))
        model.saveTable(party)
        model.addScenario(to: campaign.id, name: "#7-99: The Goblin Docks", labels: ["10–12 CP", "16–18 CP"])
        if DemoCover.isWanted { DemoCover.add(to: model) }
        guard let scenario = model.library.scenarios(in: campaign.id).first else { return model }
        let encounter = encounter(in: scenario, bestiary: bestiary)
        model.library.save(encounter)
        if DemoArt.isWanted { DemoArt.add(to: model) }
        if DemoStoreArt.isWanted { DemoStoreArt.addCreatureArt(to: model) }
        if DemoSubsystems.open(mode, in: scenario, party: party, model: model) { return model }
        switch mode {
        case "planner":
            model.selection = .encounter(encounter.id)
        case "scenario":
            DemoSubsystems.addAll(to: scenario, model: model)
            model.selection = .scenario(scenario.id)
        default:
            model.startCombat(encounter: encounter, variantLabel: "16–18 CP", party: party)
            if mode == "board" { beginFight(in: model) }
        }
        return model
    }

    /// Valeros, linked to a character sheet, and three quick PCs; the store's pictures use iconic pregens.
    /// `--demo-report` gives the demo's event an Event ID and its players made-up Org Play numbers, so a session
    /// can be reported, and moves the table's players into People. The report runs on a stand-in for paizo.com and
    /// reaches nothing; `signin` after it makes the stand-in ask to sign in, and `unknown` not know the first player
    /// (`AppModel.makeReportPage`).
    private static var isReportWanted: Bool { ProcessInfo.processInfo.arguments.contains("--demo-report") }

    /// The Pathfinder demo's event, or with `--demo-home` a home game.
    private static var pathfinderCampaign: Campaign {
        let isHome = ProcessInfo.processInfo.arguments.contains("--demo-home")
        return Campaign(name: "Demo: PFS Season 7", game: .pathfinder, isSociety: !isHome)
    }

    private static func reportable(_ campaign: Campaign) -> Campaign {
        guard isReportWanted else { return campaign }
        var event = campaign
        event.eventID = "7654321"
        return event
    }

    private static func reportable(_ party: Party) -> Party {
        guard isReportWanted else { return party }
        var table = party
        for index in table.members.indices {
            table.members[index].societyID = "20000\(index)"
            table.members[index].characterNumber = "200\(index + 1)"
        }
        return table
    }

    @MainActor
    private static func pathfinderParty(campaignID: UUID, bestiary: BestiaryStore, model: AppModel) -> Party {
        let party = Party(campaignID: campaignID, name: "Friday table", level: 3)
        guard !DemoStoreArt.isWanted else {
            return DemoStoreArt.party(party, pregens: ["valeros", "kyra", "ezren", "merisiel"], model: model)
        }
        var quick = party
        quick.members = [DemoCharacters.valeros(bestiary: bestiary)]
            + ["Ezren", "Kyra", "Merisiel"].map(PartyMember.init)
        return quick
    }

    @MainActor
    private static func beginFight(in model: AppModel) {
        guard var session = model.activeSession else { return }
        session.state = startedFight(session.state)
        model.library.save(session)
    }

    @MainActor
    private static func starfinder(model: AppModel, bestiary: BestiaryStore, mode: String) -> AppModel {
        let campaign = model.addCampaign(Campaign(name: "Demo: SFS Season 1", game: .starfinder))
        var party = Party(campaignID: campaign.id, name: "Crew", level: 7,
                          members: ["Navasi", "Obozaya", "Keskodai", "Iseph"].map(PartyMember.init))
        if DemoStoreArt.isWanted {
            party = DemoStoreArt.party(Party(campaignID: campaign.id, name: "Crew", level: 7),
                                       pregens: ["navasi", "obozaya", "iseph", "dae"], model: model)
        }
        model.saveTable(party)
        model.addScenario(to: campaign.id, name: "#1-99: Aeon Ambush", labels: VariantScheme.easierBaseHarder.labels)
        guard let scenario = model.library.scenarios(in: campaign.id).first else { return model }
        var encounter = Encounter(scenarioID: scenario.id, name: "A: Hangar Bay")
        var base = EncounterVariant(label: "Base")
        var troopers = EncounterSlot(creatureKey: key("Aeon Guard Trooper", bestiary))
        troopers.count = 2
        base.slots = [troopers, EncounterSlot(creatureKey: key("Aeon Guard Commander", bestiary)),
                      EncounterSlot(creatureKey: key("Akata", bestiary))]
        encounter.setVariant(base)
        model.library.save(encounter)
        if DemoStoreArt.isWanted { DemoStoreArt.addCreatureArt(to: model) }
        open(mode, encounter: encounter, party: party, model: model)
        return model
    }

    /// What a Starfinder demo opens: a subsystem, the planner, or else the fight in round 1.
    @MainActor
    private static func open(_ mode: String, encounter: Encounter, party: Party, model: AppModel) {
        switch mode {
        case DemoSubsystems.starfinderChaseMode:
            if let scenario = model.scenario(encounter.scenarioID) {
                DemoSubsystems.openChase(in: scenario, party: party, model: model)
            }
        case DemoSubsystems.starfinderInfluenceMode:
            if let scenario = model.scenario(encounter.scenarioID) {
                DemoSubsystems.openInfluence(in: scenario, party: party, model: model)
            }
        case starfinderPlannerMode:
            model.selection = .encounter(encounter.id)
        default:
            model.startCombat(encounter: encounter, variantLabel: "Base", party: party)
            beginFight(in: model)
        }
    }

    private static func encounter(in scenario: Scenario, bestiary: BestiaryStore) -> Encounter {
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
        var collapse = EncounterEvent(label: "Crates topple", trigger: .initiative(15), occurrence: .onlyRound(2),
                                      text: "DC 18 Reflex or take 2d6 bludgeoning.")
        collapse.bringsInSlotIDs = [dog.id]
        high.events = [collapse]
        encounter.setVariant(high)
        encounter.copyVariant(from: "16–18 CP", to: "10–12 CP")
        return encounter
    }

    /// `--demo-fixed-damage`: persistent damage without dice, also on a character.
    private static var isDamageFixed: Bool { ProcessInfo.processInfo.arguments.contains("--demo-fixed-damage") }

    private static func startedFight(_ state: CombatState) -> CombatState {
        var state = state
        var generator = SeededGenerator(seed: 3)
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
