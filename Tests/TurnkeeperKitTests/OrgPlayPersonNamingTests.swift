import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: what a person is called")
struct OrgPlayPersonNamingTests {
    @Test("A person without a player name is an unnamed player, never their character")
    func unnamed() {
        var person = PeopleFixture.person("", character: "Kyra")
        #expect(!person.isNamed && person.displayName == "Unnamed player")
        #expect(person.distinctName == "Unnamed player · Kyra" && person.listingText == "Unnamed player · Kyra")
        person.societyID = "123456"
        #expect(person.displayName == "Unnamed player · 123456")
        #expect(person.distinctName == "Unnamed player · 123456 · Kyra")
        #expect(person.listingText == "Unnamed player · 123456 · Kyra")
        #expect(OrgPlayPlayer(name: "  ").distinctName == "Unnamed player")
    }

    @Test("A person with a name goes by it, with the Org Play ID where people are listed")
    func named() {
        var person = PeopleFixture.person("Anna", character: "Kyra")
        #expect(person.isNamed && person.displayName == "Anna" && person.distinctName == "Anna")
        #expect(person.listingText == "Anna" && person.characterBesideName == nil)
        person.societyID = "123456"
        #expect(person.listingText == "Anna · 123456")
    }

    @Test("The character beside an unnamed person is their own one added last, never an iconic they played")
    func characterBesideName() {
        var person = PeopleFixture.person("", character: "Kyra")
        person.characters.append(OrgPlayCharacter(name: "Lini", level: 2))
        var amiri = OrgPlayCharacter(name: "Amiri", level: 3)
        amiri.link = CharacterLink(source: .pregen, characterID: "amiri", game: .pathfinder)
        person.characters.append(amiri)
        #expect(person.ownCharacters.map(\.name) == ["Kyra", "Lini"])
        #expect(person.characterBesideName?.name == "Lini")
        person.characters = [amiri]
        #expect(person.characterBesideName == nil && person.distinctName == "Unnamed player")
    }

    @Test("Me as GM is called that without a name, and is marked with one")
    func gm() {
        var gm = PeopleFixture.me()
        gm.name = ""
        gm.societyID = "123456"
        #expect(gm.displayName == "Me as GM" && gm.distinctName == "Me as GM")
        #expect(gm.listingText == "Me as GM · 123456")
        gm.name = "A. Player"
        #expect(gm.displayName == "A. Player (Me as GM)" && gm.listingText == "A. Player (Me as GM) · 123456")
    }

    @Test("People are listed by name, the unnamed after them by character and then Org Play ID")
    func order() {
        var library = Library()
        var later = PeopleFixture.person("", character: "Lem")
        later.societyID = "234567"
        var earlier = PeopleFixture.person("", character: "Lem")
        earlier.societyID = "123456"
        let people = [later, PeopleFixture.person("Zed"), PeopleFixture.person("", character: "Amiri"), earlier,
                      PeopleFixture.person("anna")]
        for person in people { library.save(person) }
        let expected = ["anna", "Zed", "Unnamed player · Amiri", "Unnamed player · 123456 · Lem",
                        "Unnamed player · 234567 · Lem"]
        #expect(library.activeOrgPlayPlayers.map(\.distinctName) == expected)
        #expect(library.whosHereChoices(campaignID: UUID(), search: "").everyoneElse.map(\.distinctName) == expected)
    }
}
