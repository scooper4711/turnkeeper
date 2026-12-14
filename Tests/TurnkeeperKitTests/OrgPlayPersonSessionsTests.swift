import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: a person's sessions")
struct OrgPlayPersonSessionsTests {
    private let event = UUID()

    private func session(day: String, seating players: [OrgPlayPlayer] = []) -> OrgPlaySession {
        var session = OrgPlaySession(campaignID: event, scenarioID: UUID(), day: day)
        session.seats = players.map { Seat(player: $0, character: $0.characters[0]) }
        return session
    }

    @Test("A person's sessions are the ones they sat in, newest first, with the seat's character; deleted ones not")
    func played() {
        var library = Library()
        let anna = OrgPlayFixture.player()
        let ben = PeopleFixture.person("Ben", character: "Lem")
        var renamed = session(day: "2026-12-12", seating: [anna])
        renamed.seats[0].characterName = "Kyra the Bold"
        var deleted = session(day: "2026-12-13", seating: [anna])
        deleted.deletedAt = Date()
        for session in [session(day: "2026-11-26", seating: [anna, ben]), renamed, deleted,
                        session(day: "2026-12-01", seating: [ben])] {
            library.orgPlaySessions.append(session)
        }
        let sessions = library.sessions(of: anna)
        #expect(sessions.map(\.session.day) == ["2026-12-12", "2026-11-26"])
        #expect(sessions.map(\.roleText) == ["Kyra the Bold", "Kyra"])
        #expect(sessions.allSatisfy { !$0.isGM } && sessions.map(\.id) == sessions.map(\.session.id))
        #expect(library.sessions(of: PeopleFixture.person("Cleo")).isEmpty)
    }

    @Test("A seat with the person's Org Play ID is theirs, spaces aside; a Table Buddy's seat is no one's")
    func seatMatching() {
        let anna = OrgPlayFixture.player()
        var movedIn = Seat(player: OrgPlayPlayer(name: "", societyID: " 123456 "),
                           character: OrgPlayCharacter(name: "Seoni", level: 2))
        var session = session(day: "2026-12-10")
        session.seats = [movedIn]
        #expect(session.seat(matching: anna)?.characterName == "Seoni")
        #expect(session.seat(matching: PeopleFixture.person("Ben")) == nil)
        movedIn.isTableBuddy = true
        session.seats = [movedIn]
        #expect(session.seat(matching: anna) == nil)
        var own = Seat(player: anna, character: anna.characters[0])
        own.societyID = ""
        session.seats = [movedIn, own]
        #expect(session.seat(matching: anna)?.characterName == "Kyra")
    }

    @Test("Me as GM is the GM of sessions that report for no one else, or for Me's own Org Play ID")
    func gmedByMe() {
        var library = Library()
        var gm = PeopleFixture.me()
        gm.societyID = "123456"
        library.orgPlayPlayers.append(gm)
        var forAnother = session(day: "2026-12-11")
        forAnother.gmOverride = SessionGM(societyID: "654321")
        var forMyID = session(day: "2026-12-10")
        forMyID.gmOverride = SessionGM(societyID: " 123456")
        var played = session(day: "2026-12-09", seating: [gm])
        played.gmOverride = SessionGM(societyID: "654321")
        var deleted = session(day: "2026-12-13")
        deleted.deletedAt = Date()
        for session in [session(day: "2026-12-12"), forAnother, forMyID, played, deleted] {
            library.orgPlaySessions.append(session)
        }
        let sessions = library.sessions(of: gm)
        #expect(sessions.map(\.session.day) == ["2026-12-12", "2026-12-10", "2026-12-09"])
        #expect(sessions.map(\.roleText) == ["GM", "GM", "Kyra"])
    }

    @Test("Another person is the GM of the sessions that report for their Org Play ID, and none without an ID")
    func gmedByAnother() {
        var library = Library()
        var dana = PeopleFixture.person("Dana")
        dana.societyID = "654321"
        var forDana = session(day: "2026-12-11")
        forDana.gmOverride = SessionGM(societyID: "654321", name: "D. Host")
        var playedAndRun = session(day: "2026-12-10", seating: [dana])
        playedAndRun.gmOverride = SessionGM(societyID: "654321")
        var blank = session(day: "2026-12-08")
        blank.gmOverride = SessionGM(societyID: " ")
        for session in [session(day: "2026-12-12"), forDana, playedAndRun, blank] {
            library.orgPlaySessions.append(session)
        }
        #expect(library.sessions(of: dana).map(\.roleText) == ["GM", "GM · Kyra"])
        #expect(library.sessions(of: PeopleFixture.person("Ed")).isEmpty)
        #expect(!blank.isGMed(by: dana, eventGMID: "") && blank.isGMed(by: PeopleFixture.me(), eventGMID: ""))
    }

    @Test("Without an override the GM is the one the event names, else Me; Me without an ID is the event's GM")
    func gmedByTheEventsGM() {
        var dana = PeopleFixture.person("Dana")
        dana.societyID = "654321"
        var gm = PeopleFixture.me()
        gm.societyID = "123456"
        let plain = session(day: "2026-12-12")
        #expect(plain.isGMed(by: dana, eventGMID: "654321") && !plain.isGMed(by: gm, eventGMID: "654321"))
        #expect(plain.isGMed(by: gm, eventGMID: "123456") && !plain.isGMed(by: dana, eventGMID: "123456"))
        var forMe = plain
        forMe.gmOverride = SessionGM(societyID: "123456")
        #expect(forMe.isGMed(by: gm, eventGMID: "654321") && !forMe.isGMed(by: dana, eventGMID: "654321"))
        gm.societyID = ""
        #expect(plain.isGMed(by: gm, eventGMID: "654321"))
        #expect(!plain.isGMed(by: PeopleFixture.person("Ed"), eventGMID: "654321"))

        var library = Library()
        var event = Campaign(name: "PFS at the con", game: .pathfinder, isSociety: true)
        event.defaultGMID = "654321"
        library.save(event)
        var atTheCon = OrgPlaySession(campaignID: event.id, scenarioID: UUID(), day: "2026-12-11")
        atTheCon.seats = []
        library.orgPlaySessions.append(atTheCon)
        #expect(library.sessions(of: dana).map(\.roleText) == ["GM"])
    }
}
