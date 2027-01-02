import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

/// A campaign whose dinner (an influence encounter) shows the landlord's portrait, a handout, and a map handout
/// nothing uses.
private struct PicturedCampaign {
    var library = Library()
    let campaign = Campaign(name: "PFS Season 7", game: .pathfinder)
    let scenario: Scenario
    let portrait: Handout
    let map: Handout
    let dinner: Encounter

    init() {
        scenario = Scenario(campaignID: campaign.id, name: "#7-03")
        var portrait = Handout(scenarioID: scenario.id, name: "Landlord")
        portrait.fileName = "landlord.jpg"
        self.portrait = portrait
        map = Handout(scenarioID: scenario.id, name: "Map")
        var dinner = Encounter(scenarioID: scenario.id, name: "D: Dinner")
        dinner.subsystemKind = .influence
        var variant = EncounterVariant(label: "Base")
        var plan = influencePlan()
        plan.targets[0].pictureHandoutID = portrait.id
        plan.targets[1].pictureHandoutID = nil
        variant.subsystem = plan
        dinner.setVariant(variant)
        self.dinner = dinner
        library.save(campaign)
        library.save(scenario)
        library.save(portrait)
        library.save(map)
        library.save(dinner)
    }
}

@Suite("Subsystem cards' pictures: handouts that are used, exported and warned of")
struct SubsystemPictureTests {
    private let pictured = PicturedCampaign()

    @Test("An encounter knows the handouts its cards show")
    func pictureHandoutIDs() {
        #expect(pictured.dinner.pictureHandoutIDs == [pictured.portrait.id])
    }

    @Test("A handout's uses name the encounter and the card, once, from plans and running runs")
    func uses() {
        var library = pictured.library
        #expect(library.pictureUses(of: pictured.portrait.id)
            == [PictureUse(encounterName: "D: Dinner", cardName: "Landlord")])
        #expect(library.pictureUses(of: pictured.map.id).isEmpty)
        let context = SessionContext(campaignID: pictured.campaign.id, encounterID: pictured.dinner.id,
                                     variantLabel: "Base", name: "D: Dinner · Base")
        var session = CombatSession(context: context, state: CombatState())
        var run = subsystemRun(pictured.dinner.plan("Base") ?? influencePlan())
        run.plan.targets[1].pictureHandoutID = pictured.portrait.id
        session.subsystem = run
        library.save(session)
        #expect(library.pictureUses(of: pictured.portrait.id).map(\.cardName) == ["Landlord", "Clerk"])
    }

    @Test("The warning names one card or several")
    func warning() {
        let one = [PictureUse(encounterName: "D: Dinner", cardName: "Landlord")]
        #expect(one.warning == "Landlord in D: Dinner uses this picture. Deleting it leaves that card without one.")
        let three = one + [PictureUse(encounterName: "D: Dinner", cardName: "Clerk"),
                           PictureUse(encounterName: "C: Chase", cardName: "Pier")]
        #expect(three.warning == "Landlord in D: Dinner, Clerk in D: Dinner and Pier in C: Chase use this picture. "
            + "Deleting it leaves those cards without one.")
        #expect([PictureUse]().warning.isEmpty)
    }

    @Test("Exporting an encounter brings its cards' pictures, not other handouts")
    func export() {
        var selection = ExportSelection(campaignID: pictured.campaign.id)
        selection.include(.encounter(pictured.dinner), from: pictured.library)
        let exported = pictured.library.exporting(selection)
        #expect(exported.handouts.map(\.id) == [pictured.portrait.id])
    }

    @Test("A new NPC has a stat block to fill, and a new influence encounter lasts 3 rounds")
    func newInfluence() {
        let plan = SubsystemPlan.starting(.influence)
        #expect(plan.roundLimit == 3 && !plan.showsPointsToPlayers)
        #expect(plan.newTarget.npc != nil && plan.newTarget.name.isEmpty)
        #expect(SubsystemPlan.starting(.victoryPoints).newTarget.npc == nil)
    }

    @Test("A picture handout holds its image and is named after the card, or Picture without a name")
    func addPictureHandout() {
        var library = pictured.library
        let image = StoredImage(fileName: "lin.jpg", byteCount: 12)
        let id = library.addPictureHandout(named: " Harbormaster Lin ", image: image, in: pictured.scenario.id)
        let handout = library.handouts.first { $0.id == id }
        #expect(handout?.name == "Harbormaster Lin" && handout?.fileName == "lin.jpg" && handout?.hasImage == true)
        let unnamed = library.addPictureHandout(named: "", image: image, in: pictured.scenario.id)
        #expect(library.handouts.first { $0.id == unnamed }?.name == "Picture")
    }
}
