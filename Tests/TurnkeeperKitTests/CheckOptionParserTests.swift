import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Reading Overcome lines")
struct CheckOptionParserTests {
    private struct Expected: Sendable, CustomTestStringConvertible {
        var text: String
        var options: [CheckOption]
        var testDescription: String { text }
    }

    /// An expected option, kept short.
    private static func dc(_ dc: Int?, _ skills: String, _ note: String = "") -> CheckOption {
        CheckOption(skills: skills, dc: dc, note: note)
    }

    private static let lines: [Expected] = [
        Expected(text: "DC 15 Acrobatics or Athletics to weave or push through, DC 13 Society to follow the flow",
                 options: [dc(15, "Acrobatics or Athletics", "to weave or push through"),
                           dc(13, "Society", "to follow the flow")]),
        Expected(text: "DC 16 Accounting Lore (noting how the theater could be made profitable), DC 16 Crafting "
                     + "(volunteering to repair the building), DC 20 Intimidation",
                 options: [dc(16, "Accounting Lore", "noting how the theater could be made profitable"),
                           dc(16, "Crafting", "volunteering to repair the building"), dc(20, "Intimidation")]),
        Expected(text: "DC 13 Acrobatics check to avoid disturbing the walls, DC 15 Crafting check to shore up the "
                     + "walls",
                 options: [dc(13, "Acrobatics", "to avoid disturbing the walls"),
                           dc(15, "Crafting", "to shore up the walls")]),
        Expected(text: "DC 15 Fortitude save to endure poisonous spore or DC 13 Survival",
                 options: [dc(15, "Fortitude", "to endure poisonous spore"), dc(13, "Survival")]),
        Expected(text: "hard or very hard Athletics or Thievery",
                 options: [dc(nil, "hard or very hard Athletics or Thievery")]),
        Expected(text: "dc18 Diplomacy; DC 20 Intimidation.", options: [dc(18, "Diplomacy"), dc(20, "Intimidation")]),
        Expected(text: "Thievery DC 20, Crafting DC 18", options: [dc(20, "Thievery"), dc(18, "Crafting")]),
        Expected(text: "Athletics (DC 15) to climb; Stealth DC 18 (in the dark)",
                 options: [dc(15, "Athletics", "to climb"), dc(18, "Stealth", "in the dark")]),
        Expected(text: "(DC 15) Athletics", options: [dc(15, "Athletics")]),
        Expected(text: "Athletics DC 15 to climb, swim or jump",
                 options: [dc(nil, "Athletics DC 15 to climb, swim or jump")])
    ]

    @Test("Each DC starts an option, with its skills and what it is for", arguments: lines)
    private func parses(_ expected: Expected) {
        let options = CheckOptionParser.options(from: expected.text)
        #expect(options.map(\.skills) == expected.options.map(\.skills))
        #expect(options.map(\.dc) == expected.options.map(\.dc))
        #expect(options.map(\.note) == expected.options.map(\.note))
    }

    @Test("An empty line has no options")
    func empty() {
        #expect(CheckOptionParser.options(from: "  \n").isEmpty)
    }

    @Test("Options are written back as they are printed", arguments: [
        "DC 15 Acrobatics or Athletics to weave or push through, DC 13 Society to follow the flow",
        "DC 16 Accounting Lore (noting how the theater could be made profitable), DC 22 Diplomacy",
        "hard or very hard Athletics or Thievery"
    ])
    func roundTrip(text: String) {
        #expect(CheckOptionParser.text(for: CheckOptionParser.options(from: text)) == text)
    }
}
