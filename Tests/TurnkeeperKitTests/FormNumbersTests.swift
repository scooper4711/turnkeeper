import Bestiary
import Testing
@testable import TurnkeeperKit

@Suite("Reading a form: the Org Play numbers in a line")
struct FormNumbersTests {
    private func numbers(in text: String, of game: Game = .pathfinder) -> [String] {
        FormNumber.numbers(in: text, of: game).map(\.text)
    }

    @Test("A number is an Org Play ID, a dash and a character number", arguments: [
        ("A. Player     123456-2003     Kyra", ["123456-2003"]),
        ("123456 - 2003", ["123456-2003"]),
        ("123456–2003", ["123456-2003"]),
        ("123456 — 2003", ["123456-2003"]),
        ("7-2003", ["7-2003"]),
        ("1234567-200", ["1234567-200"]),
        ("12345678-2003", ["12345678-2003"]), // as long as an Org Play ID can be typed
        ("#123456-2003, 200002-2004.", ["123456-2003", "200002-2004"])
    ])
    func wellFormed(text: String, expected: [String]) {
        #expect(numbers(in: text) == expected)
    }

    @Test("What isn't a number through and through is left out", arguments: [
        "", "Kyra", "123456", "-", "- 2003", "123456 -",
        "123456789-2003",          // longer than an Org Play ID can be typed
        "123456-20", "123456-20031", // a character number has three or four
        "123456   -   2003",       // two columns, not one number
        "Scenario #7-99", "2026-12-15", "12-15-2026", "15/12-2026", "123456-2003-1",
        "ab123456-2003", "123456-2003rd",
        "012345-2003", "123456-0203", // no number starts with a zero
        "|123456-2003", "123456|-2003", "123456-|200", "123456-2003|", // a bar at an end may be a box's edge
        "l123456-2003", "I23456-2003", "12345O-2003", "123456-O203", "123456-200B" // and so may a letter
    ])
    func malformed(text: String) {
        #expect(numbers(in: text).isEmpty)
    }

    @Test("Letters read for digits inside a number are put right", arguments: [
        ("1O3456-2OO3", "103456-2003"),
        ("1234S6-2oo3", "123456-2003"),
        ("12l456-2B3", "121456-283"),
        ("123456-2|03", "123456-2103")
    ])
    func misreadLetters(text: String, expected: String) {
        #expect(numbers(in: text) == [expected])
    }

    @Test("A run that is mostly letters is a word, not a number", arguments: [
        "SOLO-2003", "BOB-SOLO", "123456-SOlO", "IOU-2003", "Bill-2003", "so-so"
    ])
    func words(text: String) {
        #expect(numbers(in: text).isEmpty)
    }

    @Test("The character number must be of the session's game")
    func game() {
        #expect(numbers(in: "123456-2003", of: .pathfinder) == ["123456-2003"])
        #expect(numbers(in: "123456-2003", of: .starfinder).isEmpty)
        #expect(numbers(in: "123456-2701", of: .starfinder) == ["123456-2701"])
        #expect(numbers(in: "123456-2701", of: .pathfinder).isEmpty)
        #expect(numbers(in: "123456-2800", of: .pathfinder).isEmpty, "a number of neither game")
        #expect(numbers(in: "123456-2800", of: .starfinder).isEmpty)
    }
}

@Suite("Reading a form: names in a row")
struct FormWordsTests {
    @Test("A row holds a name whole word for whole word, whatever its case and diacritics")
    func holds() {
        let row = FormWords("a. PLAYER  123456-2003  Zoë")
        #expect(row.words == ["a", "player", "123456", "2003", "zoe"])
        #expect(row.holds(FormWords("A. Player")) && row.holds(FormWords("Zoe")) && row.holds(FormWords("player")))
        #expect(!row.holds(FormWords("B. Player")), "every word of the name")
        #expect(!row.holds(FormWords("Play")) && !row.holds(FormWords("Zo")), "whole words")
        #expect(!row.holds(FormWords("Player A")), "in the name's order")
        #expect(!row.holds(FormWords("")) && !row.holds(FormWords("A")), "one letter is no name")
        #expect(!FormWords("Kyra").holds(FormWords("A. Player")), "a name longer than the row")
    }

    @Test("A word of five letters or more may be one letter off; a shorter one may not")
    func oneEdit() {
        #expect(FormWords.isSameWord("valeros", "valeros") && FormWords.isSameWord("valeros", "valerus"))
        #expect(FormWords.isSameWord("valeros", "valero") && FormWords.isSameWord("valeros", "valeross"))
        #expect(FormWords.isSameWord("ezren", "ezen") && FormWords.isSameWord("ezren", "eezren"))
        #expect(!FormWords.isSameWord("valeros", "valerie") && !FormWords.isSameWord("valeros", "vale"))
        #expect(!FormWords.isSameWord("valeros", "avleros"), "two letters changed")
        #expect(FormWords.isSameWord("kyra", "kyra") && !FormWords.isSameWord("kyra", "kira"))
    }

    @Test("A run of words is held only exactly")
    func exactly() {
        let row = FormWords("Event # 123456 GM # 123456-2001")
        #expect(row.holds(exactly: ["gm"]) && row.holds(exactly: ["event", "123456"]))
        #expect(!row.holds(exactly: ["g"]) && !row.holds(exactly: []) && !row.holds(exactly: ["gm", "event"]))
        #expect(!FormWords("GM").holds(exactly: ["game", "master"]))
    }
}
