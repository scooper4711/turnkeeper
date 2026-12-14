import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: My Card")
struct MyCardTests {
    @Test("My Card is a blank Me before there is one, and nothing is stored for showing it")
    func blankBeforeMe() {
        let library = Library()
        #expect(library.myCard.id == OrgPlayPlayer.meID && library.myCard.isGM)
        #expect(library.myCard.name.isEmpty && library.myCard.societyID.isEmpty)
        #expect(library.orgPlayPlayers.isEmpty)
        #expect(library.peopleListing().gm == nil)
    }

    @Test("With a twin marked as Me, Me and My Card are both the one every device makes alike")
    func twinMeIsNotMe() throws {
        var library = Library()
        var twin = OrgPlayPlayer(name: "A. Player", societyID: "654321")
        twin.isMe = true
        library.save(twin)
        library.save(OrgPlayPlayer.gm(societyID: "123456"))
        let me = try #require(library.me)
        #expect(me.id == OrgPlayPlayer.meID && me.societyID == "123456")
        #expect(library.myCard == me && library.peopleListing().gm == me)
    }

    @Test("A person marked as Me is Me while there is none with Me's own ID")
    func markedIsMeWithoutTheSeeded() throws {
        var library = Library()
        var marked = OrgPlayPlayer(name: "A. Player", societyID: "654321")
        marked.isMe = true
        library.save(marked)
        #expect(try #require(library.me).id == marked.id)
    }

    @Test("An empty My Card saves nothing")
    func emptySavesNothing() {
        var library = Library()
        var draft = PersonDraft(library.myCard)
        #expect(library.save(&draft) == false)
        draft.details.notes = "   "
        #expect(library.save(&draft) == false)
        #expect(library.orgPlayPlayers.isEmpty && library.me == nil)
    }

    @Test("Filling in My Card makes exactly one Me, with the ID every device gives Me")
    func fillMakesMe() throws {
        var library = Library()
        var draft = PersonDraft(library.myCard)
        draft.details.societyID = "12-34 56"
        #expect(library.save(&draft) == true)
        let me = try #require(library.me)
        #expect(me.id == OrgPlayPlayer.meID && me.isMe && me.societyID == "123456")
        #expect(library.orgPlayPlayers.count == 1 && me.createdAt != nil)
        #expect(library.myCard == me && library.peopleListing().gm == me)
        #expect(draft.details.societyID == "123456")
    }

    @Test("A character added on a blank My Card makes Me with it")
    func characterMakesMe() {
        var library = Library()
        var draft = PersonDraft(library.myCard)
        let id = draft.addCharacter(level: 3)
        draft.details[.characterName(id)] = "Kyra"
        draft.details[.characterNumber(id)] = "2003"
        #expect(library.save(&draft) == true)
        #expect(library.me?.characters.map(\.name) == ["Kyra"])
        #expect(library.me?.characters.first?.characterNumber == "2003")
    }

    @Test("Filling My Card again updates the one Me")
    func secondFillUpdates() {
        var library = Library()
        var draft = PersonDraft(library.myCard)
        draft.details.name = "A. Player"
        library.save(&draft)
        var again = PersonDraft(library.myCard)
        again.details.societyID = "123456"
        #expect(library.save(&again) == true)
        #expect(library.orgPlayPlayers.count == 1)
        #expect(library.me?.name == "A. Player" && library.me?.societyID == "123456")
    }

    @Test("Another person's draft for someone gone still saves nothing")
    func goneSavesNothing() {
        var library = Library()
        var draft = PersonDraft(OrgPlayPlayer(name: "Ben"))
        draft.details.name = "Ben B."
        #expect(library.save(&draft) == false)
        #expect(library.orgPlayPlayers.isEmpty)
    }
}
