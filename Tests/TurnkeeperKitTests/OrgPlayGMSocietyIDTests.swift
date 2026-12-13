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

    @Test("Setting the ID makes Me as GM when there is none, with the ID every device gives Me")
    func makesGM() {
        var library = Library()
        library.setGMSocietyID("  ")
        #expect(library.me == nil && library.orgPlayPlayers.isEmpty)
        library.setGMSocietyID("12-34 56")
        #expect(library.me?.id == OrgPlayPlayer.meID && library.me?.societyID == "123456")
        #expect(library.me?.isMe == true && library.me?.name.isEmpty == true)
        #expect(OrgPlayPlayer.gm(societyID: "123456").isGM)
    }

    @Test("A changed ID goes to Me and to the events that named the old one; other events keep theirs")
    func changesGMAndEvents() {
        var library = Library()
        let (mine, other) = Self.events()
        library.save(mine)
        library.save(other)
        library.setGMSocietyID("123456")
        let before = library
        library.setGMSocietyID("123456")
        #expect(library == before)
        library.setGMSocietyID("234567")
        #expect(library.me?.societyID == "234567" && library.orgPlayPlayers.count == 1)
        #expect(Self.defaultGMID(of: mine, in: library) == "234567")
        #expect(Self.defaultGMID(of: other, in: library) == "654321")
        library.setGMSocietyID("")
        #expect(library.me?.societyID.isEmpty == true && Self.defaultGMID(of: mine, in: library) == "234567")
    }

    @Test("Me's page writes the ID the same way, and anyone else's page changes no event")
    func pageWritesTheSameWay() throws {
        var library = Library()
        let (mine, _) = Self.events()
        library.save(mine)
        library.setGMSocietyID("123456")
        let gm = try #require(library.me)
        var draft = PersonDraft(gm)
        draft.details.societyID = "234567"
        draft.details.name = "A. Player"
        #expect(library.save(&draft, of: gm.id))
        #expect(library.me?.societyID == "234567" && library.me?.name == "A. Player")
        #expect(Self.defaultGMID(of: mine, in: library) == "234567")
        var anna = PeopleFixture.person("Anna")
        anna.societyID = "234567"
        library.save(anna)
        var annasDraft = PersonDraft(anna)
        annasDraft.details.societyID = "345678"
        library.save(&annasDraft, of: anna.id)
        #expect(Self.defaultGMID(of: mine, in: library) == "234567")
    }

    @Test("Moving in still makes Me as GM from the event changed last")
    func moveInMakesTheSameGM() {
        var library = Library()
        library.save(Self.events().mine)
        library.adoptOrgPlayRecords()
        #expect(library.me?.id == OrgPlayPlayer.meID && library.me?.societyID == "123456")
    }
}
