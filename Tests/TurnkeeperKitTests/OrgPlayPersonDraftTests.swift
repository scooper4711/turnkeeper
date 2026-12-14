import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: editing a person on their page")
struct OrgPlayPersonDraftTests {
    /// Anna with Kyra (2003), Zemir (2701), Seelah (no number) and Lini (2004), and Amiri, an iconic she played.
    private static func anna() -> OrgPlayPlayer {
        var anna = OrgPlayFixture.player()
        var amiri = OrgPlayCharacter(name: "Amiri", level: 3)
        amiri.link = CharacterLink(source: .pregen, characterID: "amiri", game: .pathfinder)
        anna.characters += [CharacterGameTests.character("Zemir", number: "2701"),
                            OrgPlayCharacter(name: "Seelah", level: 1), amiri,
                            CharacterGameTests.character("Lini", number: "2004")]
        return anna
    }

    private static func library(with player: OrgPlayPlayer) -> Library {
        var library = Library()
        library.save(player)
        return library
    }

    private static func stored(_ player: OrgPlayPlayer, in library: Library) -> OrgPlayPlayer? {
        library.orgPlayPlayers.first { $0.id == player.id }
    }

    @Test("The page groups a person's own characters by game, in their order, and leaves out an iconic")
    func groups() {
        let draft = PersonDraft(Self.anna())
        #expect(draft.characterGroups.map(\.kind) == [.pathfinder, .starfinder, .noNumber])
        #expect(draft.characterGroups.map { $0.characters.map(\.name) } == [["Kyra", "Lini"], ["Zemir"], ["Seelah"]])
        #expect(draft.characterGroups.map(\.id) == draft.characterGroups.map(\.kind))
        #expect(CharacterGroupKind.allCases.map(\.title)
                == ["Pathfinder", "Starfinder", "No number yet (either game)"])
        #expect(CharacterGroupKind.allCases.map(\.game) == [.pathfinder, .starfinder, nil])
        #expect(CharacterGroupKind.allCases.map(\.takesFaction) == [true, false, true])
        #expect(PersonDraft(OrgPlayPlayer(name: "Ben")).characterGroups.isEmpty)
    }

    @Test("A character changes group when its number is saved, not while it is typed")
    func groupFollowsTheSavedNumber() throws {
        let anna = Self.anna()
        var library = Self.library(with: anna)
        var draft = PersonDraft(anna)
        let seelah = try #require(draft.details.characters.first { $0.name == "Seelah" })
        draft.details[.characterNumber(seelah.id)] = "27"
        #expect(draft.kind(of: seelah.id) == .noNumber)
        draft.details[.characterNumber(seelah.id)] = "2702"
        library.save(&draft, except: .characterNumber(seelah.id))
        #expect(draft.kind(of: seelah.id) == .noNumber && draft.details[.characterNumber(seelah.id)] == "2702")
        library.save(&draft)
        #expect(draft.kind(of: seelah.id) == .starfinder)
        #expect(draft.characterGroups.map { $0.characters.map(\.name) } == [["Kyra", "Lini"], ["Zemir", "Seelah"]])
    }

    @Test("Saving writes the edited name, Org Play ID and notes, trimmed, and nothing when nothing was edited")
    func saveDetails() throws {
        let anna = Self.anna()
        var library = Self.library(with: anna)
        var draft = PersonDraft(anna)
        let before = library
        #expect(!library.save(&draft) && library == before)
        draft.details.name = "  Anna B. "
        draft.details.societyID = "23-45 67"
        draft.details.notes = " Discord: anna \n"
        #expect(library.save(&draft) == true)
        let saved = try #require(Self.stored(anna, in: library))
        #expect(saved.name == "Anna B." && saved.societyID == "234567" && saved.notes == "Discord: anna")
        #expect(draft.details.name == "Anna B." && draft.details.notes == "Discord: anna")
        #expect(saved.characters.map(\.name) == ["Kyra", "Zemir", "Seelah", "Amiri", "Lini"])
        var strangers = PersonDraft(PeopleFixture.person("Ed"))
        strangers.details.name = "Edd"
        let isSaved = library.save(&strangers)
        #expect(!isSaved && !library.orgPlayPlayers.contains { $0.name == "Edd" })
    }

    @Test("A character's name, number, level and faction are edited; an emptied name is put back")
    func editCharacter() throws {
        let anna = Self.anna()
        var library = Self.library(with: anna)
        var draft = PersonDraft(anna)
        draft.details.characters[0].name = " Kyra the Bold "
        draft.details.characters[0].characterNumber = "2005x"
        draft.details.characters[0].level = 11
        draft.details.characters[0].faction = "Radiant Oath"
        draft.details.characters[1].name = "  "
        #expect(library.save(&draft) == true)
        let saved = try #require(Self.stored(anna, in: library))
        #expect(saved.characters[0].name == "Kyra the Bold" && saved.characters[0].characterNumber == "2005")
        #expect(saved.characters[0].level == 11 && saved.characters[0].faction == "Radiant Oath")
        #expect(saved.characters[1].name == "Zemir" && draft.details.characters[1].name == "Zemir")
        #expect(saved.characters[3].name == "Amiri" && saved.characters[3].isIconic)
        #expect(draft.savedName(of: anna.characters[0].id) == "Kyra the Bold")
    }

    @Test("A character added on the page is the person's once it has a name, and can be dropped before")
    func addCharacter() throws {
        let anna = Self.anna()
        var library = Self.library(with: anna)
        var draft = PersonDraft(anna)
        let dropped = draft.addCharacter()
        let added = draft.addCharacter(level: 4)
        #expect(draft.isNew(added) && draft.kind(of: added) == .noNumber && draft.savedName(of: added).isEmpty)
        #expect(!library.save(&draft, except: .characterName(added)))
        #expect(draft.details.characters.map(\.id).suffix(2) == [dropped, added])
        draft.dropNewCharacter(dropped)
        draft.dropNewCharacter(anna.characters[0].id)
        #expect(draft.details.characters.count == 5)
        draft.details[.characterName(added)] = "Quinn"
        draft.details[.characterNumber(added)] = "20"
        #expect(library.save(&draft, except: .characterNumber(added)))
        let saved = try #require(Self.stored(anna, in: library))
        #expect(saved.characters.last?.name == "Quinn" && saved.characters.last?.id == added)
        #expect(saved.characters.last?.level == 4 && saved.characters.last?.characterNumber.isEmpty == true)
        #expect(!draft.isNew(added) && draft.details[.characterNumber(added)] == "20")
        library.save(&draft)
        #expect(Self.stored(anna, in: library)?.characters.last?.characterNumber == "20")
    }

    @Test("Removing a character goes through the person, and the page follows")
    func removeCharacter() throws {
        let anna = Self.anna()
        var library = Self.library(with: anna)
        var draft = PersonDraft(anna)
        draft.details.name = "Anna B."
        library.removeCharacter(anna.characters[0].id, from: anna.id)
        let stored = try #require(Self.stored(anna, in: library))
        draft.rebase(on: stored, keeping: .name)
        #expect(draft.details.characters.map(\.name) == ["Zemir", "Seelah", "Lini"])
        #expect(draft.details.name == "Anna B." && stored.removedCharacters.map(\.id) == [anna.characters[0].id])
    }

    @Test("A change from another device to a field the GM didn't touch is kept, and shown")
    func keepsOtherDevicesChanges() throws {
        let anna = Self.anna()
        var library = Self.library(with: anna)
        var draft = PersonDraft(anna)
        draft.details.notes = "Prefers ranged characters"
        var elsewhere = anna
        elsewhere.societyID = "234567"
        elsewhere.characters[0].level = 11
        elsewhere.characters.removeAll { $0.name == "Lini" }
        library.save(elsewhere)
        draft.details.characters[0].faction = "Vigilant Seal"
        #expect(library.save(&draft) == true)
        let saved = try #require(Self.stored(anna, in: library))
        #expect(saved.societyID == "234567" && saved.notes == "Prefers ranged characters")
        #expect(saved.characters.map(\.name) == ["Kyra", "Zemir", "Seelah", "Amiri"])
        #expect(saved.characters[0].level == 11 && saved.characters[0].faction == "Vigilant Seal")
        #expect(draft.details.societyID == "234567" && draft.details.characters.count == 3)
    }

    @Test("Reading the person again keeps what is being typed only when the GM changed it")
    func rebaseKeepsTyping() {
        var anna = Self.anna()
        var draft = PersonDraft(anna)
        let new = draft.addCharacter()
        anna.name = "Anna B."
        draft.rebase(on: anna, keeping: .name)
        #expect(draft.details.name == "Anna B." && draft.details.characters.last?.id == new)
        draft.details.name = "Ann"
        anna.name = "Anna C."
        anna.notes = "Discord: anna"
        draft.rebase(on: anna, keeping: .name)
        #expect(draft.details.name == "Ann" && draft.details.notes == "Discord: anna")
        #expect(draft.saved.name == "Anna C.")
        draft.rebase(on: anna)
        #expect(draft.details.name == "Anna C.")
    }

    @Test("A character reads in one line for VoiceOver, without a Starfinder character's faction")
    func summary() {
        var kyra = CharacterDraft(OrgPlayFixture.player().characters[0])
        kyra.faction = "Radiant Oath"
        #expect(kyra.summary(in: .pathfinder) == "Kyra, number 2003, level 10, Radiant Oath")
        #expect(kyra.summary(in: .starfinder) == "Kyra, number 2003, level 10")
        #expect(CharacterDraft(level: 1).summary(in: .noNumber) == "New character, level 1")
    }

    @Test("A draft is saved to its own person, also when the page already shows another (#286)")
    func savesToItsOwnPerson() throws {
        let anna = Self.anna()
        let ben = PeopleFixture.person("Ben", character: "Lem")
        var library = Self.library(with: anna)
        library.save(ben)
        var draft = PersonDraft(anna)
        draft.details.name = "Anna B."
        draft.rebase(on: ben)
        #expect(draft.playerID == anna.id && draft.details.name == "Anna B.")
        #expect(library.save(&draft) == true)
        #expect(Self.stored(anna, in: library)?.name == "Anna B.")
        #expect(Self.stored(ben, in: library)?.name == "Ben")
    }
}
