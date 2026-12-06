import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Bestiary filter")
struct BestiaryFilterTests {
    /// A Pawn Shop pawn: a name and a size, no stat block, so level 0 and common.
    private let pawn = CustomCreature(nameOnlyID: UUID(), name: "Dock Thug", size: "Medium")

    private func entry(_ name: String, level: Int, rarity: String = "common") -> BestiaryIndexEntry {
        var creature = Creature(key: "pf2e.test.\(name)", name: name, game: .pathfinder)
        creature.level = level
        creature.traits.rarity = rarity
        return BestiaryIndexEntry(creature: creature)
    }

    private func names(_ filter: BestiaryFilter, _ entries: [BestiaryIndexEntry]) -> [String] {
        filter.results(in: [BestiaryIndexEntry(creature: pawn.creature)] + entries, defaultGame: .pathfinder,
                       custom: CustomListing([pawn])).map(\.name)
    }

    private func filter(levels: ClosedRange<Int>, rarity: String = "any") -> BestiaryFilter {
        var filter = BestiaryFilter()
        filter.minimumLevel = levels.lowerBound
        filter.maximumLevel = levels.upperBound
        filter.rarity = rarity
        return filter
    }

    @Test("A custom creature without a stat block is listed first when the range holds level 0")
    func pawnInRange() {
        #expect(names(filter(levels: -1...3), [entry("Goblin Warrior", level: -1)]) == ["Dock Thug", "Goblin Warrior"])
    }

    @Test("A range without level 0 leaves out a custom creature without a stat block", arguments: [1...5, -1 ... -1])
    func pawnOutOfRange(levels: ClosedRange<Int>) {
        #expect(!names(filter(levels: levels), [entry("Ogre", level: 3)]).contains("Dock Thug"))
    }

    @Test("A rarity other than common leaves out a custom creature without a stat block")
    func pawnIsCommon() {
        #expect(names(filter(levels: -1...25, rarity: "rare"), [entry("Akata", level: 1, rarity: "rare")]) == ["Akata"])
        #expect(names(filter(levels: -1...25, rarity: "common"), []) == ["Dock Thug"])
    }

    @Test("A custom creature with a stat block is filtered by its own level")
    func statBlockLevel() {
        var custom = CustomCreature(nameOnlyID: UUID(), name: "Grenka", size: "Small")
            .givingStatBlock(Creature(key: "", name: "Grenka", game: .pathfinder), campaignID: nil, game: .pathfinder)
        custom.creature.level = 6
        let entries = [BestiaryIndexEntry(creature: custom.creature)]
        let listed = { (levels: ClosedRange<Int>) in
            filter(levels: levels).results(in: entries, defaultGame: .pathfinder, custom: CustomListing([custom]))
        }
        #expect(listed(-1...3).isEmpty)
        #expect(listed(4...8).map(\.name) == ["Grenka"])
    }

    @Test("Each end of the level range can't pass the other, but both may be the same level")
    func levelChoices() {
        let range = filter(levels: 2...5)
        #expect(range.lowestLevelChoices == BestiaryFilter.levels.lowerBound...5)
        #expect(range.highestLevelChoices == 2...BestiaryFilter.levels.upperBound)
    }

    @Test("An end outside the bestiary's levels counts as the nearest level it has")
    func levelChoicesClamp() {
        let range = filter(levels: (BestiaryFilter.levels.lowerBound - 3)...(BestiaryFilter.levels.upperBound + 3))
        #expect(range.lowestLevelChoices == BestiaryFilter.levels)
        #expect(range.highestLevelChoices == BestiaryFilter.levels)
    }

    @Test("A level's title shows its distance from the party's level", arguments: [
        (3, 7, "3 (PL −4)"), (7, 7, "7 (PL)"), (9, 7, "9 (PL +2)")
    ])
    func levelTitle(level: Int, partyLevel: Int, title: String) {
        #expect(BestiaryFilter.title(of: level, partyLevel: partyLevel) == title)
    }

    @Test("Without a party a level's title is the level alone")
    func levelTitleWithoutParty() {
        #expect(BestiaryFilter.title(of: -1, partyLevel: nil) == "-1")
    }
}
