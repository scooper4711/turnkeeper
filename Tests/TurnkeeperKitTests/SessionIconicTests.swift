import Foundation
import Testing
@testable import TurnkeeperKit

/// A 1–4 Challenge Points scenario's session with A. Player seated on Kyra at level 4, and Ben, a person to give an
/// iconic.
private struct IconicFixture {
    var library: Library
    var session: OrgPlaySession
    var ben = OrgPlayPlayer(name: "Ben")

    init() {
        (library, session) = PeopleFixture.library()
        if var scenario = library.scenarios.first {
            scenario.levelRange = "1–4"
            scenario.variantLabels = VariantScheme.challengePointsLowTier.labels
            library.save(scenario)
        }
        library.seat(NewPlayer(name: "A. Player", characterName: "Kyra", level: 4), in: &session)
    }

    @discardableResult
    mutating func seatBen(playing key: String, level: Int) -> Seat? {
        library.seat(IconicSeating(player: ben, pregenKey: key, level: level), from: FakePregens(), in: &session)
    }

    var storedBen: OrgPlayPlayer? { library.orgPlayPlayers.first { $0.id == ben.id } }

    /// Types numbers on the last seat, Ben's, and saves the session; returns the seat.
    @discardableResult
    mutating func typeNumbers(societyID: String, characterNumber: String) -> Seat {
        let index = session.seats.count - 1
        session.seats[index].societyID = societyID
        session.seats[index].characterNumber = characterNumber
        library.save(session)
        return session.seats[index]
    }
}

@Suite("Org Play sessions: a person playing an iconic")
struct SessionIconicTests {
    @Test("A new person seated on an iconic gets a character linked to it, with its sheet, at the GM's level")
    func seatsAPersonOnAnIconic() throws {
        var fixture = IconicFixture()
        let added = fixture.seatBen(playing: "ezren", level: 4)
        let seat = try #require(added)
        #expect(!seat.isTableBuddy && seat.playerID == fixture.ben.id && seat.characterName == "Ezren")
        #expect(seat.level == 4)
        let character = try #require(fixture.storedBen?.characters.first)
        #expect(character.link?.source == .pregen && character.link?.characterID == "ezren")
        #expect(character.sheet?.defenses.armorClass == 3 && character.maxHitPoints == 30 && character.level == 4)
        let member = try #require(fixture.library.table(for: fixture.session).members.last)
        #expect(member.sheet?.defenses.armorClass == 3 && member.level == 4)
        let unknown = fixture.seatBen(playing: "nobody", level: 1)
        #expect(unknown == nil)
    }

    @Test("A person who played the iconic before gets the same character back, without the number it was credited to")
    func reusesTheirIconic() throws {
        var fixture = IconicFixture()
        var played = OrgPlayCharacter(name: "Ezren", level: 1)
        played.characterNumber = "2001"
        played.link = CharacterLink(source: .pregen, characterID: "ezren", game: .pathfinder)
        fixture.ben.characters = [played]
        fixture.library.save(fixture.ben)
        let added = fixture.seatBen(playing: "ezren", level: 5)
        let seat = try #require(added)
        #expect(seat.characterID == played.id && seat.characterNumber.isEmpty && seat.level == 5)
        let person = try #require(fixture.storedBen)
        #expect(person.characters.count == 1 && person.characters.first?.sheet?.defenses.armorClass == 5)
        #expect(person.characters.first?.characterNumber == "")
    }

    @Test("Numbers typed on an iconic's seat: the Org Play ID is the person's, the character number the seat's alone")
    func creditNumberStaysOnTheSeat() throws {
        var fixture = IconicFixture()
        fixture.seatBen(playing: "ezren", level: 4)
        let seat = fixture.typeNumbers(societyID: "123456", characterNumber: "2001")
        let conflict = fixture.library.saveNumbers(from: seat)
        let ben = try #require(fixture.storedBen)
        #expect(conflict.isEmpty && ben.societyID == "123456")
        #expect(ben.characters.map(\.characterNumber) == [""])
        #expect(fixture.library.reportDraft(for: fixture.session)?.players.last?.characterNumber == "2001")
    }

    @Test("One number credited on two iconics warns of nothing, nor does the character it turns out to be")
    func oneNumberOnTwoIconics() throws {
        var fixture = IconicFixture()
        fixture.seatBen(playing: "ezren", level: 4)
        fixture.typeNumbers(societyID: "123456", characterNumber: "2001")
        fixture.library.saveNumbers(from: fixture.session.seats[1])
        var next = OrgPlaySession(campaignID: fixture.session.campaignID, scenarioID: fixture.session.scenarioID,
                                  day: "2026-12-11")
        let iconic = IconicSeating(player: fixture.ben, pregenKey: "valeros", level: 3)
        var seat = try #require(fixture.library.seat(iconic, from: FakePregens(), in: &next))
        #expect(seat.societyID == "123456" && seat.characterNumber.isEmpty)
        seat.characterNumber = "2001"
        next.seats = [seat]
        fixture.library.save(next)
        #expect(fixture.library.otherCharacterNames(for: seat).isEmpty)
        // Later the player names the character the two plays went to: neither iconic is another name of it.
        var ben = try #require(fixture.storedBen)
        var own = OrgPlayCharacter(name: "Quinn", level: 1)
        own.characterNumber = "2001"
        ben.characters.append(own)
        fixture.library.save(ben)
        let seen = { fixture.library.otherCharacterNames(societyID: "123456", characterNumber: "2001",
                                                         characterName: $0) }
        #expect(seen("Quinn").isEmpty)
        #expect(seen("Lem") == ["Quinn"])
    }

    @Test("A seat on an iconic whose person is gone finds the iconic of its name, not the character of its number")
    func iconicOfAGonePerson() throws {
        var fixture = IconicFixture()
        fixture.seatBen(playing: "ezren", level: 4)
        let seat = fixture.typeNumbers(societyID: "123456", characterNumber: "2001")
        var own = OrgPlayCharacter(name: "Quinn", level: 1)
        own.characterNumber = "2001"
        var twin = OrgPlayPlayer(name: "Benjamin", societyID: "123456")
        twin.characters = [own] + (fixture.storedBen?.characters ?? [])
        fixture.library.save(twin)
        fixture.library.deleteOrgPlayPlayer(fixture.ben.id)
        #expect(fixture.library.seatedCharacter(seat)?.name == "Ezren")
    }

    @Test("Without an Org Play ID yet, a person on an iconic is reported and counts as a player for the Guide's level")
    func reportedAndCounted() throws {
        var fixture = IconicFixture()
        #expect(fixture.library.tableBuddyLevel(for: fixture.session) == 1)
        fixture.seatBen(playing: "ezren", level: 4)
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.players.map(\.name) == ["Kyra", "Ezren"])
        #expect(fixture.library.tableBuddyLevel(for: fixture.session) == 3)
    }

    @Test("A session's points name only its Table Buddy seats, not a person on an iconic; a home table its pregens")
    func pointsNote() throws {
        var fixture = IconicFixture()
        fixture.seatBen(playing: "ezren", level: 4)
        #expect(fixture.library.tableBuddiesNote(of: fixture.library.table(for: fixture.session)).isEmpty)
        let added = fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        try #require(added != nil)
        let table = fixture.library.table(for: fixture.session)
        #expect(fixture.library.presentTableBuddies(of: table).map(\.name) == ["Valeros"])
        #expect(fixture.library.tableBuddiesNote(of: table) == " (Valeros at level 3)")
        var home = table
        home.id = UUID()
        #expect(fixture.library.tableBuddiesNote(of: home) == " (Ezren at level 4, Valeros at level 3)")
    }

    @Test("Looking a table's session up in a kept index gives the same Table Buddies and note")
    func pointsNoteThroughTheIndex() throws {
        var fixture = IconicFixture()
        fixture.seatBen(playing: "ezren", level: 4)
        let added = fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        try #require(added != nil)
        let index = fixture.library.orgPlaySessionIndex
        let sessionTable = fixture.library.table(for: fixture.session)
        var home = sessionTable
        home.id = UUID()
        for table in [sessionTable, home] {
            #expect(fixture.library.presentTableBuddies(of: table, in: index).map(\.name)
                    == fixture.library.presentTableBuddies(of: table).map(\.name))
            #expect(fixture.library.tableBuddiesNote(of: table, in: index)
                    == fixture.library.tableBuddiesNote(of: table))
        }
        #expect(fixture.library.tableBuddiesNote(of: sessionTable, in: index) == " (Valeros at level 3)")
    }

    @Test("A Table Buddy seat is in neither the report nor the Guide's count of players")
    func tableBuddyInNeither() throws {
        var fixture = IconicFixture()
        let before = fixture.library.tableBuddyLevel(for: fixture.session)
        let added = fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        try #require(added != nil)
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.players.map(\.name) == ["Kyra"])
        #expect(fixture.library.tableBuddyLevel(for: fixture.session) == before)
    }
}
