import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: the list of everyone")
struct OrgPlayPeopleListingTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Me as GM, Anna and an unnamed player seen lately, and Ben and Cleo who weren't: Ben last sat down over a
    /// year ago, and Cleo moved in over a year ago and never sat down.
    private func library() -> Library {
        var library = Library()
        var gm = PeopleFixture.me()
        gm.name = ""
        gm.societyID = "123456"
        var unnamed = PeopleFixture.person("", character: "Lem", seatedAt: now.addingTimeInterval(-86_400))
        unnamed.societyID = "456789"
        var cleo = PeopleFixture.person("Cleo", character: "Merisiel")
        cleo.modifiedAt = now.addingTimeInterval(-500 * 86_400)
        library.orgPlayPlayers = [
            cleo,
            unnamed,
            PeopleFixture.person("Ben", character: "Valeros", seatedAt: now.addingTimeInterval(-400 * 86_400)),
            gm,
            PeopleFixture.person("Anna", seatedAt: now.addingTimeInterval(-3_600))
        ]
        return library
    }

    @Test("People lists Me as GM first, then those seen lately by name, and folds the others away")
    func listing() {
        let listing = library().peopleListing(now: now)
        #expect(listing.gm?.listingText == "Me as GM · 123456")
        #expect(listing.people.map(\.listingText) == ["Anna", "Unnamed player · 456789 · Lem"])
        #expect(listing.notSeenLately.map(\.name) == ["Ben", "Cleo"])
        #expect(!listing.isEmpty && Library().peopleListing(now: now).isEmpty)
    }

    @Test("A search finds a name, a character, an Org Play ID or the unnamed, and folds no one away")
    func search() {
        let library = library()
        #expect(library.peopleListing(search: "meris", now: now).people.map(\.name) == ["Cleo"])
        #expect(library.peopleListing(search: "meris", now: now).notSeenLately.isEmpty)
        #expect(library.peopleListing(search: " 4567", now: now).people.map(\.societyID) == ["456789"])
        #expect(library.peopleListing(search: "UNNAMED", now: now).people.map(\.societyID) == ["456789"])
        let gmOnly = library.peopleListing(search: "me as", now: now)
        #expect(gmOnly.gm != nil && gmOnly.people.isEmpty)
        #expect(library.peopleListing(search: "nobody", now: now).isEmpty)
    }

    @Test("A second person marked as Me is listed with the others, never hidden")
    func secondGM() {
        var library = library()
        var twin = PeopleFixture.person("Me too")
        twin.isMe = true
        library.orgPlayPlayers.append(twin)
        let listing = library.peopleListing(now: now)
        #expect(listing.gm?.id == OrgPlayPlayer.meID && listing.people.contains { $0.id == twin.id })
        library.orgPlayPlayers.removeAll { $0.id == OrgPlayPlayer.meID }
        #expect(library.peopleListing(now: now).gm?.id == twin.id)
    }

    @Test("A person added and not yet seated is seen lately for a year from when they were added")
    func addedLately() throws {
        var library = Library()
        let added = library.addPerson(NewPerson(name: "Anna"))
        let made = try #require(added?.createdAt)
        #expect(library.notSeenLately(now: made.addingTimeInterval(86_400)).isEmpty)
        #expect(library.notSeenLately(now: made.addingTimeInterval(400 * 86_400)).map(\.name) == ["Anna"])
        #expect(library.peopleListing(now: made).people.map(\.name) == ["Anna"])
    }

    @Test("A person can be added with a first character: its name trimmed, digits for its number, its level")
    func addWithACharacter() throws {
        var library = Library()
        var new = NewPerson(name: "A. Player", societyID: "123456")
        new.characterName = " Kyra "
        new.characterNumber = "20-03"
        new.characterLevel = 5
        let added = library.addPerson(new)
        let player = try #require(added)
        #expect(player.characters.map(\.name) == ["Kyra"] && player.characters[0].characterNumber == "2003")
        #expect(player.characters[0].level == 5 && player.characters[0].game == .pathfinder)
        new.characterName = "  "
        let without = library.addPerson(new)
        #expect(without?.characters.isEmpty == true)
    }
}
