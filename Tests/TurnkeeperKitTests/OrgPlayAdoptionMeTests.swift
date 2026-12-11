import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: moving in the GM who also played")
struct OrgPlayAdoptionMeTests {
    /// The move-in fixture, with the event's Default GM ID set to Kyra's: the GM played Kyra at that table, and the
    /// report of it, by another GM, names her.
    private func library(playerName: String = "A. Player") -> Library {
        var library = MoveInFixture.library()
        var event = library.campaigns[0]
        event.defaultGMID = "200001"
        library.save(event)
        var party = library.parties[0]
        party.members[1].playerName = playerName
        library.save(party)
        return library
    }

    private func people(_ societyID: String, in library: Library) -> [OrgPlayPlayer] {
        library.orgPlayPlayers.filter { $0.societyID == societyID }
    }

    @Test("A table member with Me's Org Play ID is Me, with that character, and no second person")
    func memberIsMe() throws {
        var library = library()
        library.adoptOrgPlayRecords()
        let me = try #require(library.me)
        #expect(people("200001", in: library).map(\.id) == [OrgPlayPlayer.meID])
        #expect(me.name == "A. Player" && me.characters.map(\.name) == ["Kyra"])
        #expect(me.campaignIDs == [library.campaigns[0].id])
    }

    @Test("A reported player with Me's Org Play ID is seated as Me")
    func reportedIsMe() throws {
        var library = library()
        library.deleteParty(library.parties[0].id)
        library.adoptOrgPlayRecords()
        let session = try #require(library.orgPlaySessions.first)
        #expect(session.seats[1].playerID == OrgPlayPlayer.meID)
        #expect(session.seats[1].characterID == library.me?.characters.first?.id)
        #expect(people("200001", in: library).count == 1)
        #expect(session.gmOverride?.societyID == "123456")
    }

    @Test("Two devices file the GM under Me alike, and moving in again changes nothing")
    func sameOnEveryDevice() throws {
        let original = library()
        var mac = try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(original))
        var ipad = try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(original))
        mac.adoptOrgPlayRecords()
        ipad.adoptOrgPlayRecords()
        #expect(try mac.orgPlayPlayers.map { try $0.contentDigest() }
                == ipad.orgPlayPlayers.map { try $0.contentDigest() })
        #expect(try mac.orgPlaySessions.map { try $0.contentDigest() }
                == ipad.orgPlaySessions.map { try $0.contentDigest() })
        let moved = mac
        let madeAgain = mac.adoptOrgPlayRecords()
        #expect(!madeAgain && mac == moved)
    }

    @Test("A Me already in People keeps its name and characters, and is seated")
    func existingMeKept() throws {
        var library = library()
        var me = OrgPlayPlayer(name: "B. Player", societyID: "200001")
        me.isMe = true
        library.save(me)
        let stored = try #require(library.me)
        library.adoptOrgPlayRecords()
        #expect(people("200001", in: library) == [stored])
        let session = try #require(library.orgPlaySessions.first)
        #expect(session.seats[1].playerID == stored.id)
    }

    @Test("A Me deleted elsewhere, or without an Org Play ID, files no one, so the player is a person of their own")
    func meFilesNoOne() throws {
        for societyID in ["200001", ""] {
            var library = library()
            var me = OrgPlayPlayer(name: "", societyID: societyID)
            me.isMe = true
            me.deletedAt = societyID.isEmpty ? nil : ReportFixture.date
            library.save(me)
            library.adoptOrgPlayRecords()
            let kyra = try #require(people("200001", in: library).first { !$0.isDeleted })
            #expect(kyra.id != me.id && !kyra.isMe)
        }
    }
}
