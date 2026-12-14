import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

/// A scenario in an event, with a session of it whose new players sit down at these levels.
struct LevelsFixture {
    var library = Library()
    var scenario: Scenario
    var session: OrgPlaySession

    init(_ game: Game, labels: [String] = VariantScheme.challengePointsLowTier.labels, isSociety: Bool = true) {
        let campaign = Campaign(name: "Event", game: game, isSociety: isSociety)
        library.save(campaign)
        scenario = Scenario(campaignID: campaign.id, name: "#7-22", variantLabels: labels)
        library.save(scenario)
        session = OrgPlaySession(campaignID: campaign.id, scenarioID: scenario.id, day: "2026-12-14")
        library.save(session)
    }

    mutating func type(_ levelRange: String) {
        scenario.levelRange = levelRange
        library.save(scenario)
    }

    mutating func seat(_ levels: [Int]) {
        for (index, level) in levels.enumerated() {
            library.seat(NewPlayer(name: "A. Player \(index + 1)", characterName: "PC \(index + 1)", level: level),
                         in: &session)
        }
    }

    var levels: ScenarioLevels { library.levels(of: scenario) }
}

@Suite("A scenario's levels as the rules read them")
struct ScenarioLevelsTests {
    @Test("Typed levels are read as typed, in either game")
    func typed() {
        var fixture = LevelsFixture(.starfinder, labels: VariantScheme.easierBaseHarder.labels)
        fixture.type("3–4")
        #expect(fixture.levels == ScenarioLevels(levelRange: "3–4", scheme: .easierBaseHarder))
        #expect(fixture.levels.lowestLevel == 3 && !fixture.levels.isAssumed)
    }

    @Test("Without typed levels a Society scenario is read at 1–4 in Pathfinder and 1–2 in Starfinder, unsaved")
    func assumed() {
        let pathfinder = LevelsFixture(.pathfinder)
        #expect(pathfinder.levels == ScenarioLevels(levelRange: "1–4", isAssumed: true, scheme: .challengePoints))
        let starfinder = LevelsFixture(.starfinder, labels: VariantScheme.easierBaseHarder.labels)
        #expect(starfinder.levels.levelRange == "1–2" && starfinder.levels.isAssumed)
        #expect(starfinder.library.scenarios[0].levelRange.isEmpty)
    }

    @Test("Levels typed without a number count as none typed")
    func noNumber() {
        var fixture = LevelsFixture(.pathfinder)
        fixture.type("low tier")
        #expect(fixture.levels.levelRange == "1–4" && fixture.levels.isAssumed)
    }

    @Test("A home campaign's scenario without typed levels has none, and its prompt is an example")
    func home() {
        let fixture = LevelsFixture(.starfinder, labels: VariantScheme.single.labels, isSociety: false)
        #expect(fixture.levels == ScenarioLevels(levelRange: ""))
        #expect(fixture.levels.lowestLevel == nil)
        #expect(fixture.library.levelRangePrompt(of: fixture.scenario) == "1–4")
    }

    @Test("The Levels field's prompt is the event's assumed levels")
    func prompt() {
        let pathfinder = LevelsFixture(.pathfinder)
        #expect(pathfinder.library.levelRangePrompt(of: pathfinder.scenario) == "1–4")
        let starfinder = LevelsFixture(.starfinder)
        #expect(starfinder.library.levelRangePrompt(of: starfinder.scenario) == "1–2")
    }

    @Test("A scenario without typed levels still has points, a preselected difficulty and starting levels")
    func readersUseAssumedLevels() {
        var fixture = LevelsFixture(.pathfinder)
        #expect(fixture.library.startingLevel(for: fixture.session) == 1)
        #expect(fixture.library.trialTable(for: fixture.scenario).level == 1)
        #expect(fixture.library.table(for: fixture.session).level == 1)
        fixture.seat([3, 3, 3, 3])
        let pick = fixture.library.challengePoints(of: fixture.session)
        #expect(pick == DifficultyPick(points: 16, pointsText: "16 CP", label: "16–18 CP"))
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == "16–18 CP")
        #expect(fixture.library.difficulty(of: fixture.scenario, for: fixture.library.table(for: fixture.session))
                == pick)
    }

    @Test("Typed levels win over the assumed ones everywhere")
    func typedWins() {
        var fixture = LevelsFixture(.starfinder)
        fixture.type("5–6")
        #expect(fixture.library.startingLevel(for: fixture.session) == 5)
        #expect(fixture.library.trialTable(for: fixture.scenario).level == 5)
    }
}
