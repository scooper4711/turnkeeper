import Bestiary
import CharacterImport
import DemoContent
import FightRules
import Foundation
import OrganizedPlay
import Testing
import TurnkeeperKit

@Suite("What the demo shows")
struct DemoContentTests {
    /// The bundled bestiary, where it has been imported; CI's unit tests run without it.
    private static let bestiary = BestiaryStore.locateGeneratedDirectory(sourceFile: #filePath + "/x")
        .flatMap { try? BestiaryStore(generatedDirectory: $0) }

    private func scenario(_ labels: [String]) -> Scenario {
        Scenario(campaignID: UUID(), name: "Demo", variantLabels: labels)
    }

    private func fights(in bestiary: BestiaryStore) -> [Encounter] {
        [DemoFights.goblins(in: scenario(["10–12 CP", "16–18 CP"]), bestiary: bestiary),
         DemoFights.hangar(in: scenario(["Base"]), bestiary: bestiary),
         DemoFights.mill(in: scenario(["Base"]), bestiary: bestiary)]
    }

    @Test("Each fight has creatures at every difficulty")
    func fightsHaveCreatures() {
        for fight in fights(in: BestiaryStore()) {
            #expect(!fight.variants.isEmpty && fight.variants.allSatisfy { !$0.slots.isEmpty })
        }
    }

    @Test("The Starfinder fight can run at each difficulty its adventure has, whichever the table's levels choose")
    func hangarAtEveryDifficulty() {
        let labels = VariantScheme.easierBaseHarder.labels
        let fight = DemoFights.hangar(in: scenario(labels), bestiary: BestiaryStore())
        #expect(Set(fight.variants.map(\.label)) == Set(labels))
        #expect(labels.map { fight.variant($0).slots.first?.count } == [1, 2, 3])
    }

    @Test("The crates topple once, at the start of round 2, also when nobody has rolled initiative")
    func cratesToppleOnce() {
        let fight = DemoFights.goblins(in: scenario(["10–12 CP", "16–18 CP"]), bestiary: BestiaryStore())
        let events = fight.variants.flatMap(\.events)
        #expect(!events.isEmpty && events.allSatisfy { $0.trigger == .startOfRound && $0.occurrence == .onlyRound(2) })
    }

    @Test("Every creature the demo names is in the bestiary",
          .enabled(if: bestiary != nil, "needs the imported bestiary"))
    func creaturesExist() throws {
        let bestiary = try #require(Self.bestiary)
        for slot in fights(in: bestiary).flatMap(\.variants).flatMap(\.slots) {
            #expect(bestiary.entry(slot.creatureKey) != nil)
        }
    }

    @Test("The options follow the launch arguments, and the demo a GM opens has what a report needs")
    func options() {
        #expect(DemoOptions(arguments: ["app", "--demo", "planner"]) == DemoOptions())
        let all = DemoOptions(arguments: ["--demo-art", "--demo-cover", "--demo-form", "--demo-campaigns",
                                          "--demo-report", "--demo-home", "--demo-fixed-damage"])
        #expect(all.hasArt && all.hasCover && all.hasForm && all.hasOtherCampaigns)
        #expect(all.isReportable && all.isHome && all.isDamageFixed && !all.isTour)
        #expect(DemoOptions.tour.isTour && DemoOptions.tour.isReportable && !DemoOptions.tour.isHome)
    }

    @Test("The demo has no internet, and says so in words a GM can act on")
    func network() async throws {
        let request = URLRequest(url: try #require(URL(string: "https://example.com")))
        let client: any HTTPClient = DemoNetwork()
        await #expect(throws: DemoNetworkError()) { _ = try await client.send(request) }
        let transport: any HTTPTransport = DemoNetwork()
        await #expect(throws: DemoNetworkError()) { _ = try await transport.send(request) }
        #expect(DemoNetworkError().localizedDescription.contains("Leave the demo"))
    }

    @Test("A session seats the event's people on their characters, and leaves out the GM and people of other events")
    func session() {
        var library = Library()
        let scenario = scenario(["Base"])
        library.save(scenario)
        for index in 0..<7 {
            var player = OrgPlayPlayer(name: "Player \(index)", societyID: "20000\(index)")
            player.characters = [OrgPlayCharacter(name: "Character \(index)", level: 2)]
            player.campaignIDs = [scenario.campaignID]
            library.save(player)
        }
        var elsewhere = OrgPlayPlayer(name: "Elsewhere", societyID: "100000")
        elsewhere.characters = [OrgPlayCharacter(name: "Other", level: 2)]
        library.save(elsewhere)
        library.save(OrgPlayPlayer.gm(societyID: "123456"))
        let session = DemoSession.start(of: scenario, in: &library)
        #expect(session.seats.map(\.characterName) == (0..<6).map { "Character \($0)" })
        #expect(library.orgPlaySessions.first?.seats.count == 6)
    }

    @Test("People without a name get one, and the others keep theirs")
    func names() {
        var library = Library()
        for (name, number) in [("", "200000"), ("Anna", "200001"), ("", "200002")] {
            library.save(OrgPlayPlayer(name: name, societyID: number))
        }
        DemoSession.namePeople(in: &library)
        #expect(library.orgPlayPlayers.sorted { $0.societyID < $1.societyID }.map(\.name) == ["Robin", "Anna", "Kim"])
    }

    @Test("Valeros is a linked character, and the lookup finds the made-up adventures of its game only")
    func characterAndAdventures() async {
        let valeros = DemoCharacters.valeros(bestiary: BestiaryStore())
        #expect(valeros.link?.characterID == "demo-valeros" && valeros.sheet?.level == 3)
        let numbered = DemoCharacters.numbered([valeros, PartyMember(name: "Kyra")])
        #expect(numbered.map(\.societyID) == ["200000", "200001"])
        #expect(numbered.map(\.characterNumber) == ["2001", "2002"])
        let found = await DemoAdventures().adventures(matching: "lantern", in: [.pathfinder2])
        #expect(found.adventures.count == 2)
        #expect(await DemoAdventures().adventures(matching: "lantern", in: [.starfinder2]).adventures.isEmpty)
        #expect(await DemoAdventures().adventures(matching: "la", in: [.pathfinder2]).adventures.isEmpty)
    }

    @Test("A started fight has everyone's initiative and is in round 1")
    func startedFight() {
        var generator = SystemRandomNumberGenerator()
        for isFixed in [false, true] {
            var state = CombatState()
            state.combatants = ["Goblin Warrior 2", "Kyra"].map { Combatant(kind: .playerCharacter, name: $0) }
            let started = DemoFights.started(state, isDamageFixed: isFixed, using: &generator)
            #expect(started.round == 1 && started.combatants.allSatisfy { $0.initiative != nil })
            #expect(started.combatants.allSatisfy { !$0.conditions.isEmpty })
        }
    }
}
