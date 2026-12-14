import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: Me as GM's Org Play ID")
struct OrgPlayGMSocietyIDTests {
    /// Two Society events with Default GM Org Play IDs: Me's and another GM's.
    private static func events() -> (mine: Campaign, other: Campaign) {
        var mine = Campaign(name: "PFS at the store", game: .pathfinder, isSociety: true)
        mine.defaultGMID = "123456"
        var other = Campaign(name: "PFS at the con", game: .pathfinder, isSociety: true)
        other.defaultGMID = "654321"
        return (mine, other)
    }

    private static func defaultGMID(of campaign: Campaign, in library: Library) -> String? {
        library.campaigns.first { $0.id == campaign.id }?.defaultGMID
    }

    @Test("An event's ID makes Me as GM only when there is none, with the ID every device gives Me")
    func makesGM() {
        var library = Library()
        library.makeGMIfNone(societyID: "  ")
        #expect(library.me == nil && library.orgPlayPlayers.isEmpty)
        library.makeGMIfNone(societyID: "12-34 56")
        #expect(library.me?.id == OrgPlayPlayer.meID && library.me?.societyID == "123456")
        #expect(library.me?.isMe == true && library.me?.name.isEmpty == true)
        #expect(OrgPlayPlayer.gm(societyID: "123456").isGM)
        let before = library
        library.makeGMIfNone(societyID: "654321")
        #expect(library == before)
    }

    @Test("An event reports from its own Default GM ID, else from Me as GM's")
    func eventsOwnID() {
        var library = Library()
        let (mine, other) = Self.events()
        let none = Campaign(name: "PFS online", game: .pathfinder, isSociety: true)
        #expect(library.defaultGMSocietyID(of: none).isEmpty)
        library.makeGMIfNone(societyID: "123456")
        #expect(library.defaultGMSocietyID(of: mine) == "123456")
        #expect(library.defaultGMSocietyID(of: other) == "654321")
        #expect(library.defaultGMSocietyID(of: none) == "123456")
    }

    @Test("Me's page gives a corrected ID to the events that named the old one; no other page or event changes")
    func pageCorrectsEvents() throws {
        var library = Library()
        let (mine, other) = Self.events()
        library.save(mine)
        library.save(other)
        library.makeGMIfNone(societyID: "123456")
        let gm = try #require(library.me)
        var draft = PersonDraft(gm)
        draft.details.societyID = "234567"
        draft.details.name = "A. Player"
        #expect(library.save(&draft) == true)
        #expect(library.me?.societyID == "234567" && library.me?.name == "A. Player")
        #expect(Self.defaultGMID(of: mine, in: library) == "234567")
        #expect(Self.defaultGMID(of: other, in: library) == "654321")
        var anna = PeopleFixture.person("Anna")
        anna.societyID = "234567"
        library.save(anna)
        var annasDraft = PersonDraft(anna)
        annasDraft.details.societyID = "345678"
        library.save(&annasDraft)
        #expect(Self.defaultGMID(of: mine, in: library) == "234567")
    }

    @Test("Me's emptied ID is put back while an event names it, so a retyped one still corrects the event")
    func emptiedIDIsPutBack() throws {
        var library = Library()
        let (mine, other) = Self.events()
        library.save(mine)
        library.save(other)
        library.makeGMIfNone(societyID: "123456")
        var draft = PersonDraft(try #require(library.me))
        draft.details.societyID = ""
        let isSaved = library.save(&draft)
        #expect(!isSaved && library.me?.societyID == "123456" && draft.details.societyID == "123456")
        draft.details.societyID = "234567"
        library.save(&draft, except: nil)
        #expect(library.me?.societyID == "234567" && Self.defaultGMID(of: mine, in: library) == "234567")
        #expect(Self.defaultGMID(of: other, in: library) == "654321")
    }

    @Test("Me's ID can be emptied when no event names it, and anyone else's always")
    func emptiedIDIsTaken() throws {
        var library = Library()
        library.save(Self.events().other)
        library.save(OrgPlayPlayer.gm(societyID: "123456"))
        var draft = PersonDraft(try #require(library.me))
        draft.details.societyID = ""
        library.save(&draft, except: nil)
        #expect(library.me?.societyID.isEmpty == true)
        var dana = PeopleFixture.person("Dana")
        dana.societyID = "654321"
        library.save(dana)
        var danas = PersonDraft(dana)
        danas.details.societyID = ""
        library.save(&danas, except: nil)
        #expect(library.orgPlayPlayers.first { $0.id == dana.id }?.societyID.isEmpty == true)
    }

    @Test("Moving in still makes Me as GM from the event changed last")
    func moveInMakesTheSameGM() {
        var library = Library()
        library.save(Self.events().mine)
        library.adoptOrgPlayRecords()
        #expect(library.me?.id == OrgPlayPlayer.meID && library.me?.societyID == "123456")
    }
}
