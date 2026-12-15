import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

/// paizo.com's answers to `getCharacterInfo`, with stand-in names and numbers.
enum LookupFixture {
    static let pathfinder = answer(name: "PF Character 12", faction: "VS", type: "PFS(2ed)")
    static let starfinder = answer(name: "SF Coop 12", faction: "", type: "SFS2")
    static let unknown = "{}"
    static let signInPage = "<!DOCTYPE html><html><head><title>paizo.com - Sign In</title></head></html>"

    static func answer(name: String, faction: String, type: String) -> String {
        """
        {"playerNum":"0","characterName":"\(name)","faction":"\(faction)","characterType":"\(type)",\
        "canReplay":false}
        """
    }

    static func character(_ json: String) throws -> PaizoCharacter {
        guard case .found(let character) = try CharacterLookupAnswer(json: Data(json.utf8)) else {
            throw CharacterLookupError.notAnAnswer
        }
        return character
    }

    static let numbers = CharacterNumbers(societyID: "123456", characterNumber: "2003")
}

@Suite("Looking a character up on paizo.com: the numbers, the answer and what it fills (R14.30)")
struct CharacterLookupTests {
    @Test("A lookup needs an Org Play ID and a character number of four digits")
    func completeNumbers() throws {
        #expect(CharacterNumbers(societyID: "", characterNumber: "2003") == nil)
        #expect(CharacterNumbers(societyID: "123456", characterNumber: "") == nil)
        #expect(CharacterNumbers(societyID: "123456", characterNumber: "200") == nil)
        let numbers = try #require(CharacterNumbers(societyID: " 123456 ", characterNumber: "2003"))
        #expect(numbers.societyID == "123456" && numbers.characterNumber == "2003")
        #expect(numbers == LookupFixture.numbers)
    }

    @Test("The request is what paizo.com's own form posts for a row")
    func request() throws {
        let numbers = try #require(LookupFixture.numbers)
        #expect(numbers.formBody == "playerID=123456&characterID=2003&playerNum=0&canReplay=false")
    }

    @Test("A hit gives the name as paizo.com spells it, the faction by its abbreviation, and the game")
    func hit() throws {
        let character = try LookupFixture.character(LookupFixture.pathfinder)
        #expect(character.name == "PF Character 12" && character.factionCode == "VS" && character.type == "PFS(2ed)")
        #expect(character.faction == "Vigilant Seal" && character.game == .pathfinder && !character.isFirstEdition)
    }

    @Test("A Starfinder character has no faction, whatever paizo.com sends for one")
    func starfinder() throws {
        let character = try LookupFixture.character(LookupFixture.starfinder)
        #expect(character.game == .starfinder && character.faction.isEmpty)
        let odd = try LookupFixture.character(LookupFixture.answer(name: "SF Coop 12", faction: "VS", type: "SFS2"))
        #expect(odd.faction.isEmpty)
    }

    @Test("An empty answer is a character paizo.com doesn't know; a page that isn't an answer is told apart")
    func noHit() throws {
        #expect(try CharacterLookupAnswer(json: Data(LookupFixture.unknown.utf8)) == .unknown)
        #expect(try CharacterLookupAnswer(json: Data(#"{"playerNum":"0"}"#.utf8)) == .unknown)
        for page in [LookupFixture.signInPage, "", "[]", #"{"characterName":7}"#] {
            #expect(throws: CharacterLookupError.notAnAnswer) { try CharacterLookupAnswer(json: Data(page.utf8)) }
        }
    }

    @Test("paizo.com's six abbreviations map to the six factions, in any case; anything else to none")
    func factions() {
        let codes = ["EA", "GA", "HH", "RO", "VW", "VS"]
        #expect(codes.map(SocietyFactions.name(ofAbbreviation:)) == SocietyFactions.pathfinder)
        #expect(SocietyFactions.name(ofAbbreviation: " vs ") == "Vigilant Seal")
        #expect(SocietyFactions.name(ofAbbreviation: "") == "" && SocietyFactions.name(ofAbbreviation: "XX") == "")
    }

    @Test("First edition and the card game are no second-edition game")
    func types() {
        #expect(PaizoCharacter(name: "Old", type: "PFS(1ed)").isFirstEdition)
        #expect(PaizoCharacter(name: "Old", type: "SFS").isFirstEdition)
        #expect(PaizoCharacter(name: "Old", type: "PFS(1ed)").game == nil)
        let card = PaizoCharacter(name: "Deck", type: "PFC")
        #expect(card.game == nil && !card.isFirstEdition)
    }

    @Test("Names compare ignoring case, accents and extra spaces")
    func names() {
        #expect(PaizoNames.areSame("Zoë  the Bold", " zoe the bold "))
        #expect(PaizoNames.areSame("Valeros", "VALEROS"))
        #expect(!PaizoNames.areSame("Valeros", "PF Character 12"))
        #expect(PaizoNames.isBlank(" \n ") && !PaizoNames.isBlank("Kyra"))
    }
}

@Suite("Looking a character up: notes, warnings and what is filled in (R14.30)")
struct CharacterLookupStateTests {
    private let numbers = CharacterNumbers(societyID: "123456", characterNumber: "2003")

    private func found(_ json: String = LookupFixture.pathfinder) throws -> CharacterLookupState {
        .answered(.found(try LookupFixture.character(json)))
    }

    @Test("A lookup that couldn't run says why, quietly, also while it is tried again")
    func notes() {
        #expect(CharacterLookupState.notLookedUp(.offline).note == "Not looked up: offline")
        #expect(CharacterLookupState.tryingAgain(.offline).note == "Not looked up: offline")
        #expect(CharacterLookupProblem.noAnswer.note == "Not looked up: paizo.com didn't answer")
        #expect(CharacterLookupProblem.notSignedIn.note == "Not looked up: sign in to paizo.com in Accounts")
        #expect(CharacterLookupProblem.siteTrouble.note == "Not looked up: paizo.com is having trouble")
        #expect(CharacterLookupState.looking.note == nil && CharacterLookupState.answered(.unknown).note == nil)
    }

    @Test("The spinner shows while a lookup runs or is tried again; only one that didn't run is asked again")
    func progress() {
        #expect(CharacterLookupState.looking.isLooking && CharacterLookupState.tryingAgain(.noAnswer).isLooking)
        #expect(!CharacterLookupState.answered(.unknown).isLooking)
        #expect(!CharacterLookupState.notLookedUp(.offline).isLooking)
        #expect(CharacterLookupState.notLookedUp(.offline).canBeAskedAgain)
        #expect(!CharacterLookupState.looking.canBeAskedAgain)
        #expect(!CharacterLookupState.answered(.unknown).canBeAskedAgain)
        #expect(CharacterLookupState(.answered(.unknown)) == .answered(.unknown))
        #expect(CharacterLookupState(.notLookedUp(.notSignedIn)) == .notLookedUp(.notSignedIn))
    }

    @Test("No hit is a warning that names the number")
    func unknownWarning() throws {
        let numbers = try #require(numbers)
        #expect(CharacterLookupState.answered(.unknown).warning(for: numbers, expecting: .pathfinder)
                == "paizo.com doesn't know character 2003 for this Org Play ID")
        #expect(CharacterLookupState.looking.warning(for: numbers, expecting: .pathfinder) == nil)
        #expect(CharacterLookupState.notLookedUp(.offline).warning(for: numbers, expecting: nil) == nil)
    }

    @Test("The other game, the card game and first edition are warnings; the game expected is none")
    func gameWarnings() throws {
        let numbers = try #require(numbers)
        #expect(try found().warning(for: numbers, expecting: .pathfinder) == nil)
        #expect(try found().warning(for: numbers, expecting: nil) == nil)
        #expect(try found().warning(for: numbers, expecting: .starfinder)
                == "paizo.com has character 2003 as a Pathfinder Society character, not Starfinder Society")
        #expect(try found(LookupFixture.starfinder).warning(for: numbers, expecting: .pathfinder)
                == "paizo.com has character 2003 as a Starfinder Society character, not Pathfinder Society")
        let old = LookupFixture.answer(name: "Old", faction: "", type: "PFS(1ed)")
        #expect(try found(old).warning(for: numbers, expecting: nil)
                == "paizo.com has character 2003 as a first-edition character (PFS(1ed))")
        let card = LookupFixture.answer(name: "Deck", faction: "", type: "PFC")
        #expect(try found(card).warning(for: numbers, expecting: .pathfinder)
                == "paizo.com has character 2003 as “PFC”, not Pathfinder Society")
        #expect(try found(card).warning(for: numbers, expecting: nil) == nil)
    }

    @Test("paizo.com's name is told where it isn't the one typed, and only then")
    func otherName() throws {
        #expect(try found().otherName(than: "Valeros") == "paizo.com: PF Character 12")
        #expect(try found().otherName(than: "pf  character 12") == nil)
        #expect(try found().otherName(than: "") == nil)
        #expect(CharacterLookupState.answered(.unknown).otherName(than: "Valeros") == nil)
        #expect(CharacterLookupState.looking.found == nil)
    }

    @Test("A hit fills a character's name and faction only where none is entered")
    func fillsADraft() throws {
        let character = try LookupFixture.character(LookupFixture.pathfinder)
        var draft = PersonDraft(OrgPlayPlayer(name: "Anna", societyID: "123456"))
        let id = draft.addCharacter()
        let filled = draft.details.characters[0].fill(from: character)
        #expect(filled)
        #expect(draft.details.characters[0].name == "PF Character 12")
        #expect(draft.details.characters[0].faction == "Vigilant Seal")
        draft.details[.characterName(id)] = "Valeros"
        draft.details.characters[0].faction = "Grand Archive"
        let filledAgain = draft.details.characters[0].fill(from: character)
        #expect(!filledAgain)
        #expect(draft.details.characters[0].name == "Valeros")
        #expect(draft.details.characters[0].faction == "Grand Archive")
    }

    @Test("A hit fills a new player's character name and faction, which the seated character keeps")
    func fillsANewPlayer() throws {
        let character = try LookupFixture.character(LookupFixture.pathfinder)
        var newPlayer = NewPlayer(name: "Ben", characterName: " ")
        #expect(newPlayer.numbers == nil)
        newPlayer.societyID = "123456"
        newPlayer.characterNumber = "2003"
        #expect(newPlayer.numbers == numbers)
        newPlayer.fill(from: character)
        #expect(newPlayer.characterName == "PF Character 12" && newPlayer.faction == "Vigilant Seal")
        var typed = NewPlayer(name: "Ben", characterName: "Valeros")
        typed.fill(from: character)
        #expect(typed.characterName == "Valeros" && typed.faction == "Vigilant Seal")
        var (library, session) = PeopleFixture.library()
        let seat = library.seat(newPlayer, in: &session)
        #expect(seat.numbers == numbers)
        let ben = library.orgPlayPlayers.first { $0.id == seat.playerID }
        #expect(ben?.characters.first?.faction == "Vigilant Seal")
    }

    @Test("A seat's lookup gives its character the faction where it has none; a Table Buddy is never looked up")
    func fillsASeatsFaction() throws {
        let character = try LookupFixture.character(LookupFixture.pathfinder)
        var (library, session) = PeopleFixture.library()
        let anna = OrgPlayFixture.player()
        library.save(anna)
        let seat = library.seat(Seating(player: anna, character: anna.characters[0], level: 10), in: &session)
        library.fillFaction(from: character, forSeat: seat)
        var stored = library.orgPlayPlayers.first { $0.id == anna.id }
        #expect(stored?.characters[0].faction == "Vigilant Seal" && stored?.characters[0].name == "Kyra")
        let other = PaizoCharacter(name: "Kyra", factionCode: "GA", type: "PFS(2ed)")
        library.fillFaction(from: other, forSeat: seat)
        stored = library.orgPlayPlayers.first { $0.id == anna.id }
        #expect(stored?.characters[0].faction == "Vigilant Seal")
        var buddy = seat
        buddy.isTableBuddy = true
        #expect(buddy.numbers == nil)
        library.fillFaction(from: other, forSeat: buddy)
    }
}

@Suite("A report reminds the GM of a character paizo.com calls something else (R13.12.3)")
struct NameReminderTests {
    private func player(_ name: String, paizo: String?) -> ReportedPlayer {
        var player = ReportedPlayer(id: UUID(), name: name, societyID: "123456", characterNumber: "2003")
        player.paizoName = paizo
        return player
    }

    @Test("Names that differ give a reminder; the same name, or none from paizo.com, gives nothing")
    func reminder() {
        #expect(player("Valeros", paizo: "PF Character 12").nameReminder
                == "Valeros: paizo.com has this character as “PF Character 12”: "
                + "remind the player to rename it on paizo.com.")
        #expect(player("Zoë the Bold", paizo: "zoe  the bold").nameReminder == nil)
        #expect(player("Kyra", paizo: nil).nameReminder == nil)
        #expect(player("", paizo: "Kyra").nameReminder == nil)
    }

    @Test("A reported table's line carries its reminders")
    func reportedTable() {
        let fixture = ReportFixture()
        var library = Library()
        library.save(fixture.party)
        var report = fixture.draft.report(at: ReportFixture.date, timeZone: ReportFixture.timeZone)
        report.keepNames(gm: "Jane Doe", players: ["Valeros", "PF Character 12"])
        library.save(report)
        #expect(report.nameReminders.count == 1)
        let table = library.reportedTables(of: fixture.scenario.id)[0]
        #expect(table.nameReminders == report.nameReminders)
        #expect(table.nameReminders.first?.hasPrefix("Kyra: paizo.com has this character as “PF Character 12”") == true)
    }

    @Test("A reported session's page has its report's reminders; none before the report, or once it is forgotten")
    func sessionReminders() throws {
        var fixture = SessionFlowFixture()
        #expect(fixture.library.nameReminders(of: fixture.stored).isEmpty)
        var report = try #require(fixture.library.reportDraft(for: fixture.stored)).report()
        report.keepNames(gm: "Jane Doe", players: report.players.map { _ in "PF Character 12" })
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        #expect(fixture.library.nameReminders(of: fixture.stored) == report.nameReminders)
        #expect(!report.nameReminders.isEmpty)
        fixture.library.forgetReports(scenarioID: report.scenarioID, partyID: report.partyID)
        #expect(fixture.library.nameReminders(of: fixture.stored).isEmpty)
    }
}
