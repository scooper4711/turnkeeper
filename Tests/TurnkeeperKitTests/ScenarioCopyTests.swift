import Foundation
import Testing
@testable import TurnkeeperKit

/// An event with a prepared scenario, #7-03: a fight with a custom creature at two difficulties, a dinner whose card
/// shows the landlord's portrait, two handouts and a creature note; and a home campaign of the same game.
private struct PreparedEvent {
    var library = Library()
    let event = Campaign(name: "Event", game: .pathfinder)
    let home = Campaign(name: "Home", game: .pathfinder)
    let scenario: Scenario
    let portrait: Handout
    let creatureKey = "custom.7d1f"

    init() {
        var scenario = Scenario(campaignID: event.id, name: "#7-03", variantLabels: ["Easier", "Base"])
        scenario.notes = "Start at dusk"
        scenario.levelRange = "3–6"
        scenario.coverURL = URL(string: "https://example.com/cover.jpg")
        scenario.lastVariantLabel = "Easier"
        scenario.sharedVersion = Date(timeIntervalSince1970: 5)
        scenario.sharedVersions = [Date(timeIntervalSince1970: 5)]
        self.scenario = scenario
        var portrait = Handout(scenarioID: scenario.id, name: "Landlord")
        portrait.fileName = "landlord.jpg"
        self.portrait = portrait
        library.save(event)
        library.save(home)
        library.save(scenario)
        library.save(portrait)
        library.save(Handout(scenarioID: scenario.id, name: "Map"))
        library.save(fight())
        library.save(dinner())
        library.save(CreatureNote(scenarioID: scenario.id, subject: creatureKey, text: "Carries the key"))
    }

    private func fight() -> Encounter {
        var fight = Encounter(scenarioID: scenario.id, name: "A: Docks")
        fight.sortIndex = 1
        for (label, count) in [("Easier", 1), ("Base", 2)] {
            var variant = EncounterVariant(label: label)
            var slot = EncounterSlot(creatureKey: creatureKey)
            slot.count = count
            variant.slots = [slot]
            fight.setVariant(variant)
        }
        return fight
    }

    private func dinner() -> Encounter {
        var dinner = Encounter(scenarioID: scenario.id, name: "B: Dinner")
        dinner.sortIndex = 2
        dinner.subsystemKind = .influence
        var plan = influencePlan()
        plan.targets[0].pictureHandoutID = portrait.id
        var variant = EncounterVariant(label: "Base")
        variant.subsystem = plan
        dinner.setVariant(variant)
        return dinner
    }
}

@Suite("Copying a scenario to another campaign or event (R3.5g)")
struct ScenarioCopyTests {
    private let prepared = PreparedEvent()

    /// The library after copying the scenario to the home campaign, and the copy.
    private func copied(_ library: Library) throws -> (library: Library, copy: Scenario) {
        var library = library
        let id = library.copyScenario(prepared.scenario.id, to: prepared.home.id)
        return (library, try #require(library.scenarios.first { $0.id == id }))
    }

    @Test("The details come along; the last run and the sharing history don't")
    func details() throws {
        let (_, copy) = try copied(prepared.library)
        #expect(copy.id != prepared.scenario.id && copy.campaignID == prepared.home.id)
        #expect(copy.name == "#7-03" && copy.notes == "Start at dusk" && copy.levelRange == "3–6")
        #expect(copy.variantLabels == ["Easier", "Base"] && copy.coverURL == prepared.scenario.coverURL)
        #expect(copy.lastVariantLabel.isEmpty && copy.sharedVersion == nil && copy.sharedVersions == nil)
    }

    @Test("Encounters, handouts and creature notes come along, each once")
    func contents() throws {
        let (library, copy) = try copied(prepared.library)
        let encounters = library.encounters(in: copy.id)
        #expect(encounters.map(\.name) == ["A: Docks", "B: Dinner"])
        #expect(encounters[0].variant("Easier").slots.map(\.count) == [1])
        #expect(encounters[0].variant("Base").slots.map(\.count) == [2])
        #expect(encounters[1].variant("Base").subsystem?.targets.count == influencePlan().targets.count)
        #expect(library.handouts(in: copy.id).map(\.name) == ["Landlord", "Map"])
        #expect(library.creatureNote(scenarioID: copy.id, subject: prepared.creatureKey).text == "Carries the key")
    }

    @Test("A card's picture is the copied handout, and one whose handout is gone is dropped")
    func pictures() throws {
        let (library, copy) = try copied(prepared.library)
        let portrait = try #require(library.handouts(in: copy.id).first { $0.name == "Landlord" })
        #expect(library.encounters(in: copy.id)[1].pictureHandoutIDs == [portrait.id])
        #expect(portrait.id != prepared.portrait.id && portrait.fileName == "landlord.jpg")

        var without = prepared.library
        without.deleteHandout(prepared.portrait.id)
        let (later, second) = try copied(without)
        #expect(later.encounters(in: second.id)[1].pictureHandoutIDs.isEmpty)
        #expect(later.handouts(in: second.id).map(\.name) == ["Map"])
    }

    @Test("Nothing in the copy names a record of the original")
    func noOriginalIDs() throws {
        let before = prepared.library
        let (library, copy) = try copied(before)
        var made = Library()
        made.scenarios = [copy]
        made.encounters = library.encounters(in: copy.id)
        made.handouts = library.handouts(in: copy.id)
        made.creatureNotes = library.creatureNotes.filter { $0.scenarioID == copy.id }
        let text = try #require(String(data: JSONEncoder().encode(made), encoding: .utf8))
        let originals = [prepared.event.id] + before.scenarios.map(\.id) + before.encounters.map(\.id)
            + before.handouts.map(\.id) + before.creatureNotes.map(\.id)
        #expect(made.creatureNotes.count == 1 && originals.count == 7)
        #expect(originals.filter { text.contains($0.uuidString) }.isEmpty)
    }

    @Test("What happened at a table stays with the original, which doesn't change")
    func tableStays() throws {
        var library = prepared.library
        library.save(OrgPlaySession(campaignID: prepared.event.id, scenarioID: prepared.scenario.id, day: "2026-12-23"))
        library.save(SessionReport(scenarioID: prepared.scenario.id, partyID: UUID(), day: "2026-12-23",
                                   scenarioName: "#7-03"))
        let (after, copy) = try copied(library)
        #expect(after.orgPlaySessions == library.orgPlaySessions && after.reports == library.reports)
        #expect(after.sessions == library.sessions && after.customCreatures == library.customCreatures)
        #expect(after.scenarios.filter { $0.id != copy.id } == library.scenarios)
        #expect(Array(after.encounters.prefix(library.encounters.count)) == library.encounters)
        #expect(Array(after.handouts.prefix(library.handouts.count)) == library.handouts)
    }

    @Test("Deleted encounters and handouts aren't copied")
    func deletedStay() throws {
        var library = prepared.library
        library.encounters(in: prepared.scenario.id).filter { $0.name == "A: Docks" }
            .forEach { library.deleteEncounter($0.id) }
        let (after, copy) = try copied(library)
        #expect(after.encounters(in: copy.id).map(\.name) == ["B: Dinner"])
    }

    @Test("The copy goes last in its campaign, with a number after a name that is taken")
    func nameAndOrder() throws {
        var library = prepared.library
        var first = Scenario(campaignID: prepared.home.id, name: "Zoo")
        first.sortIndex = 4
        library.save(first)
        for _ in 1...2 { library.copyScenario(prepared.scenario.id, to: prepared.home.id) }
        #expect(library.scenarios(in: prepared.home.id).map(\.name) == ["Zoo", "#7-03", "#7-03 2"])
    }

    @Test("The places are the other campaigns of the same game; nothing is copied elsewhere")
    func places() {
        var library = prepared.library
        let crew = Campaign(name: "Crew", game: .starfinder)
        library.save(crew)
        #expect(library.copyPlaces(for: prepared.scenario).map(\.name) == ["Home"])
        let elsewhere = [crew.id, prepared.event.id, UUID()].map {
            library.copyScenario(prepared.scenario.id, to: $0)
        }
        #expect(elsewhere == [nil, nil, nil])
        library.deleteScenario(prepared.scenario.id)
        let deleted = library.copyScenario(prepared.scenario.id, to: prepared.home.id)
        #expect(deleted == nil && library.scenarios.count == 1)
    }
}
