import Bestiary
import DemoContent
import PaizoReporting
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
        // Demos (and the UI tests that drive them) start from the default card and notes split.
        UserDefaults.standard.removeObject(forKey: "cardNotesSplit")
        // And with the voice initiative help showing, as on a first run.
        UserDefaults.standard.removeObject(forKey: VoiceInitiativeHelp.hiddenKey)
        let model = emptyModel(bestiary: bestiary, options: DemoOptions(arguments: ProcessInfo.processInfo.arguments),
                               folder: FileManager.default.temporaryDirectory)
        fill(model, mode: mode)
        if model.demoOptions.hasOtherCampaigns { addOtherCampaigns(to: model) }
        fillPeople(of: model)
        return model
    }

    /// The demo a GM opens with Try the Demo: a home game, a Starfinder event, and a Pathfinder event with every kind
    /// of encounter and a session ready to run and to report. It keeps its files in `folder` and reaches nothing.
    @MainActor
    static func tour(bestiary: BestiaryStore, folder: URL) -> AppModel {
        let model = emptyModel(bestiary: bestiary, options: .tour, folder: folder)
        model.covers = CoverCache(folder: folder.appendingPathComponent("Covers"), http: DemoNetwork())
        model.demiplane = DemoNetwork()
        model.paizoAccount = .demo()
        model.makeReportPage = { DemoReportPage(asksToSignIn: true) }
        model.characterLookups = CharacterLookups(client: PaizoCharacterLookup(
            password: model.paizoAccount.password, calls: .immediate()) { DemoReportPage(findsCharacters: true) })
        addHomeGame(to: model)
        fill(model, mode: starfinderPlannerMode)
        fill(model, mode: "scenario")
        fillPeople(of: model)
        DemoSession.namePeople(in: &model.library)
        if let scenario = model.selectedCampaign.flatMap({ model.library.scenarios(in: $0.id).first }) {
            model.selection = .orgPlaySession(DemoSession.start(of: scenario, in: &model.library).id)
        }
        return model
    }

    @MainActor
    private static func addHomeGame(to model: AppModel) {
        let campaign = model.addCampaign(Campaign(name: "Demo: Home Game", game: .pathfinder, isSociety: false))
        if var party = model.shownParties(in: campaign.id).first {
            party.name = "Saturday table"
            party.level = 3
            party.members = pathfinderParty(campaignID: campaign.id, model: model).members
            model.saveTable(party)
        }
        model.addScenario(to: campaign.id, name: "Trouble at the Mill", labels: [])
        guard let scenario = model.library.scenarios(in: campaign.id).first else { return }
        model.library.save(DemoFights.mill(in: scenario, bestiary: model.bestiary))
    }

    @MainActor
    private static func fillPeople(of model: AppModel) {
        // My Card filled in, and as a library from before sessions does when it opens (R14.11): the table's players
        // go into People, so Who's here? has people to offer.
        if model.demoOptions.isReportable {
            model.library.save(OrgPlayPlayer.gm(societyID: "123456"))
            model.adoptOrgPlayRecords()
        }
        if model.demoOptions.hasForm { DemoForm.addPlayer(to: model) }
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
    private static func emptyModel(bestiary: BestiaryStore, options: DemoOptions, folder: URL) -> AppModel {
        let model = AppModel(bestiary: bestiary,
                             artStore: ArtStore(directory: folder.appendingPathComponent("TurnkeeperDemoArt")))
        model.formStore = ArtStore(directory: folder.appendingPathComponent("TurnkeeperDemoForms"))
        model.adventureSearch = DemoAdventures()
        model.demoOptions = options
        return model
    }

    @MainActor
    private static func fill(_ model: AppModel, mode: String) {
        if starfinderModes.contains(mode) {
            addStarfinder(to: model, mode: mode)
        } else {
            addPathfinder(to: model, mode: mode)
        }
    }

    @MainActor
    private static func addPathfinder(to model: AppModel, mode: String) {
        let campaign = model.addCampaign(pathfinderCampaign(model.demoOptions))
        var party = pathfinderParty(campaignID: campaign.id, model: model)
        if model.demoOptions.isReportable { party.members = DemoCharacters.numbered(party.members) }
        model.saveTable(party)
        model.addScenario(to: campaign.id, name: "#7-99: The Goblin Docks", labels: ["10–12 CP", "16–18 CP"])
        if model.demoOptions.hasCover { DemoCover.add(to: model) }
        guard let scenario = model.library.scenarios(in: campaign.id).first else { return }
        let encounter = DemoFights.goblins(in: scenario, bestiary: model.bestiary)
        model.library.save(encounter)
        if model.demoOptions.hasArt { DemoArt.add(to: model) }
        if DemoStoreArt.isWanted { DemoStoreArt.addCreatureArt(to: model) }
        if DemoSubsystems.open(mode, in: scenario, party: party, model: model) { return }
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
    }

    /// Valeros, linked to a character sheet, and three quick PCs; the store's pictures use iconic pregens.
    /// `--demo-report` gives the demo's event an Event ID and its players made-up Org Play numbers, so a session
    /// can be reported, and moves the table's players into People. The report runs on a stand-in for paizo.com and
    /// reaches nothing; `signin` after it makes the stand-in ask to sign in, and `unknown` not know the first player
    /// (`AppModel.makeReportPage`).
    private static func pathfinderCampaign(_ options: DemoOptions) -> Campaign {
        var event = Campaign(name: "Demo: PFS Season 7", game: .pathfinder, isSociety: !options.isHome)
        if options.isReportable { event.eventID = "7654321" }
        return event
    }

    @MainActor
    private static func pathfinderParty(campaignID: UUID, model: AppModel) -> Party {
        let party = Party(campaignID: campaignID, name: "Friday table", level: 3)
        guard !DemoStoreArt.isWanted else {
            return DemoStoreArt.party(party, pregens: ["valeros", "kyra", "ezren", "merisiel"], model: model)
        }
        var quick = party
        quick.members = [DemoCharacters.valeros(bestiary: model.bestiary)]
            + ["Ezren", "Kyra", "Merisiel"].map(PartyMember.init)
        return quick
    }

    @MainActor
    private static func beginFight(in model: AppModel) {
        guard var session = model.activeSession else { return }
        var generator = SeededGenerator(seed: 3)
        session.state = DemoFights.started(session.state, isDamageFixed: model.demoOptions.isDamageFixed,
                                           using: &generator)
        model.library.save(session)
    }

    @MainActor
    private static func addStarfinder(to model: AppModel, mode: String) {
        let campaign = model.addCampaign(Campaign(name: "Demo: SFS Season 1", game: .starfinder))
        var party = Party(campaignID: campaign.id, name: "Crew", level: 7,
                          members: ["Navasi", "Obozaya", "Keskodai", "Iseph"].map(PartyMember.init))
        if DemoStoreArt.isWanted {
            party = DemoStoreArt.party(Party(campaignID: campaign.id, name: "Crew", level: 7),
                                       pregens: ["navasi", "obozaya", "iseph", "dae"], model: model)
        }
        model.saveTable(party)
        model.addScenario(to: campaign.id, name: "#1-99: Aeon Ambush", labels: VariantScheme.easierBaseHarder.labels)
        guard let scenario = model.library.scenarios(in: campaign.id).first else { return }
        let encounter = DemoFights.hangar(in: scenario, bestiary: model.bestiary)
        model.library.save(encounter)
        if DemoStoreArt.isWanted { DemoStoreArt.addCreatureArt(to: model) }
        open(mode, encounter: encounter, party: party, model: model)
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

}
