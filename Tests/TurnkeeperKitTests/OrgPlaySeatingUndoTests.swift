import Foundation
import Testing
@testable import TurnkeeperKit

/// A session with Anna seated, and a seating made after it, remembered for Undo.
private struct UndoFixture {
    var library: Library
    var session: OrgPlaySession
    let anna = OrgPlayFixture.player()

    init() {
        (library, session) = PeopleFixture.library()
        library.save(anna)
        library.seat(Seating(player: anna, character: anna.characters[0], level: 10), in: &session)
    }

    /// Does a seating and returns what Undo needs to take it back.
    mutating func seating(_ seat: (inout Library, inout OrgPlaySession) -> Void) -> LastSeating? {
        let before = library
        seat(&library, &session)
        return library.lastSeating(in: session.id, since: before)
    }

    func person(_ name: String) -> OrgPlayPlayer? { library.orgPlayPlayers.first { $0.name == name } }
    var storedSeats: [Seat] { library.orgPlaySessions.first { $0.id == session.id }?.seats ?? [] }
}

@Suite("Org Play People: undoing the last seating")
struct OrgPlaySeatingUndoTests {
    @Test("Undoing a new player's seating removes the seat and deletes the person it made")
    func undoNewPlayer() throws {
        var fixture = UndoFixture()
        let made = fixture.seating { library, session in
            library.seat(NewPlayer(name: "Ben", characterName: "Lem"), in: &session)
        }
        let seating = try #require(made)
        #expect(seating.name == "Ben" && seating.seat.characterName == "Lem")
        #expect(fixture.library.canUndo(seating))
        fixture.library.undo(seating)
        #expect(fixture.storedSeats.map(\.characterName) == ["Kyra"])
        #expect(fixture.person("Ben")?.isDeleted == true)
        #expect(fixture.library.activeOrgPlayPlayers.map(\.name) == ["Anna"])
        #expect(!fixture.library.canUndo(seating))
    }

    @Test("Undoing a regular's seating puts them back as they were: level, events and last seating")
    func undoRegular() throws {
        var fixture = UndoFixture()
        var cleo = PeopleFixture.person("Cleo", character: "Merisiel",
                                        seatedAt: Date(timeIntervalSinceReferenceDate: 700_000_000), at: [UUID()])
        cleo.societyID = "345678"
        fixture.library.save(cleo)
        let stored = try #require(fixture.person("Cleo"))
        let made = fixture.seating { library, session in
            library.seat(Seating(player: cleo, character: cleo.characters[0], level: 5), in: &session)
        }
        let seating = try #require(made)
        #expect(fixture.person("Cleo")?.characters[0].level == 5)
        #expect(fixture.person("Cleo")?.campaignIDs.count == 2)
        fixture.library.undo(seating)
        let after = try #require(fixture.person("Cleo"))
        #expect(!after.isDeleted && after.characters.map(\.id) == stored.characters.map(\.id))
        #expect(after.characters.map(\.level) == [3] && after.societyID == "345678")
        #expect(after.campaignIDs == stored.campaignIDs && after.lastSeatedAt == stored.lastSeatedAt)
        #expect(fixture.storedSeats.map(\.characterName) == ["Kyra"])
    }

    @Test("Undo takes a character the seating added away again, with one added by a change of character since")
    func undoRemovesAddedCharacters() throws {
        var fixture = UndoFixture()
        let cleo = PeopleFixture.person("Cleo", character: "Merisiel")
        fixture.library.save(cleo)
        let made = fixture.seating { library, session in
            let seoni = OrgPlayCharacter(name: "Seoni", level: 3)
            library.seat(Seating(player: cleo, character: seoni, level: 3), in: &session)
        }
        let seating = try #require(made)
        fixture.library.changeCharacter(ofSeat: seating.seat.id, to: OrgPlayCharacter(name: "Harsk", level: 4),
                                        in: &fixture.session)
        #expect(fixture.person("Cleo")?.characters.map(\.name) == ["Merisiel", "Seoni", "Harsk"])
        fixture.library.undo(seating)
        let after = try #require(fixture.person("Cleo"))
        #expect(after.characters.map(\.name) == ["Merisiel"])
        #expect(Set(after.removedCharacters.map(\.id)).count == 2)
        #expect(after.campaignIDs.isEmpty && after.lastSeatedAt == nil)
    }

    @Test("Undo keeps a number that reached the person since, and their name and Org Play ID")
    func undoKeepsNumbers() throws {
        var fixture = UndoFixture()
        let cleo = PeopleFixture.person("Cleo", character: "Merisiel")
        fixture.library.save(cleo)
        let made = fixture.seating { library, session in
            library.seat(Seating(player: cleo, character: cleo.characters[0], level: 6), in: &session)
        }
        let seating = try #require(made)
        var seat = seating.seat
        seat.societyID = "345678"
        seat.characterNumber = "2002"
        fixture.library.saveNumbers(from: seat)
        fixture.library.undo(seating)
        let after = try #require(fixture.person("Cleo"))
        #expect(after.societyID == "345678" && after.characters[0].characterNumber == "2002")
        #expect(after.characters[0].level == 3)
    }

    @Test("Undoing a Table Buddy's seating removes its seat and no one from People")
    func undoTableBuddy() throws {
        var fixture = UndoFixture()
        let made = fixture.seating { library, session in
            library.seatTableBuddy("valeros", from: FakePregens(), in: &session)
        }
        let seating = try #require(made)
        #expect(seating.name == "Valeros" && seating.seat.isTableBuddy)
        fixture.library.undo(seating)
        #expect(fixture.storedSeats.map(\.characterName) == ["Kyra"])
        #expect(fixture.library.activeOrgPlayPlayers.map(\.name) == ["Anna"])
    }

    @Test("A seating that added no seat, as of a person already seated, leaves nothing to undo")
    func nothingToUndo() {
        var fixture = UndoFixture()
        let anna = fixture.anna
        let made = fixture.seating { library, session in
            library.seat(Seating(player: anna, character: anna.characters[0], level: 4), in: &session)
        }
        #expect(made == nil)
        #expect(fixture.library.lastSeating(in: UUID(), since: fixture.library) == nil)
    }

    @Test("Undo does nothing once the seat was removed, or the session deleted")
    func undoAfterTheSeatIsGone() throws {
        var fixture = UndoFixture()
        let made = fixture.seating { library, session in
            library.seat(NewPlayer(name: "Ben", characterName: "Lem"), in: &session)
        }
        let seating = try #require(made)
        fixture.session.seats.removeAll { $0.id == seating.seat.id }
        fixture.library.save(fixture.session)
        #expect(!fixture.library.canUndo(seating))
        fixture.library.undo(seating)
        #expect(fixture.person("Ben")?.isDeleted == false)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        fixture.library.undo(seating)
        #expect(!fixture.library.canUndo(seating) && fixture.person("Ben")?.isDeleted == false)
    }

    @Test("Undo leaves a person who was deleted since as they are")
    func undoAfterThePersonIsGone() throws {
        var fixture = UndoFixture()
        let made = fixture.seating { library, session in
            library.seat(NewPlayer(name: "Ben", characterName: "Lem"), in: &session)
        }
        let seating = try #require(made)
        fixture.library.deleteOrgPlayPlayer(seating.seat.playerID)
        let deleted = fixture.person("Ben")
        fixture.library.undo(seating)
        #expect(fixture.person("Ben") == deleted && fixture.storedSeats.map(\.characterName) == ["Kyra"])
    }
}
