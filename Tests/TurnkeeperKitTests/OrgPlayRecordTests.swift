import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: records")
struct OrgPlayRecordTests {
    @Test("A session reads back as it was written")
    func sessionCoding() throws {
        var session = OrgPlayFixture.session()
        session.gmOverride = SessionGM(societyID: "654321", name: "A. Host")
        session.creditCharacterNumber = "2001"
        session.fightIDs = [UUID()]
        session.outcome.flags["B"] = true
        session.outcome.metBonusFactionGoal = true
        session.outcome.treasureBundles = 8
        session.seats[0].isSlowTrack = true
        session.seats[0].experience = 2
        session.formScans = [FormScan(fileName: "form.heic", scannedAt: Date(timeIntervalSinceReferenceDate: 9))]
        let data = try JSONEncoder().encode(session)
        #expect(try JSONDecoder().decode(OrgPlaySession.self, from: data) == session)
    }

    @Test("A session's step follows the wrap-up, the paper handed in and the report")
    func steps() {
        var session = OrgPlayFixture.session()
        #expect(session.step == .playing)
        session.wrappedUpAt = Date()
        #expect(session.step == .toReport)
        session.handedInAt = Date()
        #expect(session.step == .handedIn)
        session.reportID = UUID()
        #expect(session.step == .reported)
    }

    @Test("A seat copies the person and character, and later edits to the person don't reach it")
    func seatIsACopy() {
        var library = Library()
        var player = OrgPlayFixture.player()
        library.save(player)
        let session = OrgPlaySession(campaignID: UUID(), scenarioID: UUID(), day: "2026-12-10")
            .seating(player, player.characters[0])
        library.save(session)
        player.name = "Anna B."
        player.characters[0].level = 11
        library.save(player)
        let seat = library.orgPlaySessions[0].seats[0]
        #expect(seat.playerName == "Anna" && seat.characterName == "Kyra" && seat.level == 10)
        #expect(seat.societyID == "123456" && seat.characterNumber == "2003")
    }

    @Test("A library without sessions or people is written without their keys, in its old format")
    func emptyLibraryUnchanged() throws {
        var library = Library()
        library.save(Campaign(name: "PFS", game: .pathfinder))
        let object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(library)) as? [String: Any])
        #expect(object["orgPlaySessions"] == nil && object["orgPlayPlayers"] == nil)
        #expect(object.keys.count == 10)
        #expect(StoredFormat.required(for: library) == 2)
    }

    @Test("Sessions and people need format 6, and so does a library that holds one")
    func format() throws {
        #expect(StoredFormat.current == 6)
        #expect(StoredFormat.required(for: OrgPlayFixture.session()) == 6)
        #expect(StoredFormat.required(for: OrgPlayFixture.player()) == 6)
        var library = Library()
        library.save(OrgPlayFixture.player())
        #expect(StoredFormat.required(for: library) == 6)
        let decoded = try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(library))
        #expect(decoded.orgPlayPlayers.map(\.name) == ["Anna"])
    }

    @Test("A session goes with its event and with its scenario")
    func deletions() {
        var library = Library()
        let (first, second) = (OrgPlayFixture.session(), OrgPlayFixture.session())
        library.save(first)
        library.save(second)
        library.deleteCampaign(first.campaignID)
        library.deleteScenario(second.scenarioID)
        #expect(library.orgPlaySessions.filter(\.isDeleted).count == 2)
    }

    @Test("A session left inside a deleted event or scenario is retired")
    func orphans() {
        var library = Library()
        var campaign = Campaign(name: "PFS", game: .pathfinder)
        campaign.deletedAt = Date(timeIntervalSinceReferenceDate: 50)
        var scenario = Scenario(campaignID: UUID(), name: "#7-22")
        scenario.deletedAt = Date(timeIntervalSinceReferenceDate: 60)
        library.campaigns = [campaign]
        library.scenarios = [scenario]
        library.orgPlaySessions = [
            OrgPlaySession(campaignID: campaign.id, scenarioID: UUID(), day: "2026-12-10"),
            OrgPlaySession(campaignID: UUID(), scenarioID: scenario.id, day: "2026-12-10"),
            OrgPlaySession(campaignID: UUID(), scenarioID: UUID(), day: "2026-12-10")
        ]
        let hasChanged = library.retireOrphans(keepingSession: nil)
        #expect(hasChanged)
        #expect(library.orgPlaySessions.map(\.deletedAt) == [campaign.deletedAt, scenario.deletedAt, nil])
    }

    @Test("Deleting a person leaves the sessions they sat in alone")
    func deletePlayer() {
        var library = Library()
        let player = OrgPlayFixture.player()
        library.save(player)
        library.save(OrgPlaySession(campaignID: UUID(), scenarioID: UUID(), day: "2026-12-10")
            .seating(player, player.characters[0]))
        library.deleteOrgPlayPlayer(player.id)
        #expect(library.activeOrgPlayPlayers.isEmpty)
        #expect(library.orgPlaySessions[0].seats.map(\.playerName) == ["Anna"])
    }

    @Test("An event's sessions are listed newest day first, without deleted ones")
    func listing() {
        var library = Library()
        let campaignID = UUID()
        for day in ["2026-12-03", "2026-12-10", "2026-12-07"] {
            library.save(OrgPlaySession(campaignID: campaignID, scenarioID: UUID(), day: day))
        }
        library.save(OrgPlaySession(campaignID: UUID(), scenarioID: UUID(), day: "2026-12-11"))
        library.deleteOrgPlaySession(library.orgPlaySessions[0].id)
        #expect(library.orgPlaySessions(in: campaignID).map(\.day) == ["2026-12-10", "2026-12-07"])
        var morning = OrgPlaySession(campaignID: campaignID, scenarioID: UUID(), day: "2026-12-10")
        morning.createdAt = Date(timeIntervalSinceReferenceDate: 1)
        morning.notes = "Slot 1"
        library.save(morning)
        morning.notes = "Slot 1, edited last"
        library.save(morning)
        #expect(library.orgPlaySessions(in: campaignID).map(\.notes) == ["", "Slot 1, edited last", ""])
    }

    @Test("Me as GM is the person marked as the device's owner")
    func me() {
        var library = Library()
        library.save(OrgPlayFixture.player())
        #expect(library.me == nil)
        var me = OrgPlayPlayer(name: "", societyID: "123456")
        me.isMe = true
        library.save(me)
        #expect(library.me?.societyID == "123456")
    }
}

/// Sessions and people for the Org Play tests.
enum OrgPlayFixture {
    /// Anna, 123456, playing Kyra (2003) at level 10.
    static func player() -> OrgPlayPlayer {
        var player = OrgPlayPlayer(name: "Anna", societyID: "123456")
        var kyra = OrgPlayCharacter(name: "Kyra", level: 10)
        kyra.characterNumber = "2003"
        player.characters = [kyra]
        return player
    }

    /// A session of a scenario with Anna seated.
    static func session() -> OrgPlaySession {
        let anna = player()
        return OrgPlaySession(campaignID: UUID(), scenarioID: UUID(), day: "2026-12-10")
            .seating(anna, anna.characters[0])
    }
}

extension OrgPlaySession {
    func seating(_ player: OrgPlayPlayer, _ character: OrgPlayCharacter) -> OrgPlaySession {
        var session = self
        session.seats.append(Seat(player: player, character: character))
        return session
    }
}
