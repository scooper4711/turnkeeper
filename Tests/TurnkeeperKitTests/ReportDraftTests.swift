import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Session reports: the draft")
struct ReportDraftTests {
    private let fixture = ReportFixture()
    private let timeZone = ReportFixture.timeZone

    @Test("A draft starts from the players who aren't away and the event's default GM")
    func starts() {
        let draft = fixture.draft
        #expect(draft.players.map(\.name) == ["Valeros", "Kyra", "Merisiel"])
        #expect(draft.players[0].societyID == "200000" && draft.players[0].characterNumber == "2001")
        #expect(draft.gmSocietyID == "123456" && draft.gmCharacterNumber.isEmpty)
        #expect(draft.tableReputation == 4 && draft.flags.letters.isEmpty)
        #expect(draft.scenarioCode == "#6-04" && draft.canSubmit)
    }

    @Test("A Table Buddy isn't reported, and its missing numbers don't hold the report up")
    func tableBuddies() {
        var fixture = ReportFixture()
        var buddy = PartyMember(name: "Harsk")
        buddy.link = CharacterLink(source: .pregen, characterID: "harsk", game: .pathfinder)
        fixture.party.members.append(buddy)
        #expect(fixture.party.presentMembers.count == 4, "the buddy is at the table")
        let draft = fixture.draft
        #expect(draft.players.map(\.name) == ["Valeros", "Kyra", "Merisiel"])
        #expect(draft.canSubmit && draft.problems.isEmpty)
        #expect(draft.submission(timeZone: timeZone).players.count == 3)
        #expect(draft.report(timeZone: timeZone).players.map(\.name) == ["Valeros", "Kyra", "Merisiel"])
        // A table of nothing but Table Buddies has no one to report.
        fixture.party.members = [buddy]
        #expect(fixture.draft.problems.contains("No player at this table is present."))
    }

    @Test("Slow track halves the reputation, rounding up")
    func reputation() {
        let halved = ReportDraft.reputationChoices.map { ReportDraft.reputation(table: $0, slowTrack: true) }
        #expect(halved == [2, 1, 1, 0])
        #expect(ReportDraft.reputation(table: 4, slowTrack: false) == 4)
    }

    @Test("The date goes to the form as MM/DD/YYYY and into the record as a day")
    func dates() {
        #expect(ReportDraft.formDate(ReportFixture.date, timeZone: timeZone) == "12/04/2026")
        #expect(ReportDraft.day(ReportFixture.date, timeZone: timeZone) == "2026-12-04")
        let early = Date(timeIntervalSince1970: 1_767_222_000)
        #expect(ReportDraft.formDate(early, timeZone: timeZone) == "01/01/2026")
    }

    @Test("The year is the Gregorian one, whatever calendar the device uses, and the day is the GM's own")
    func gregorianDates() throws {
        // What a device's own calendar would say of the same moment, which must never reach the form.
        for identifier in [Calendar.Identifier.buddhist, .japanese] {
            var calendar = Calendar(identifier: identifier)
            calendar.timeZone = timeZone
            #expect(calendar.component(.year, from: ReportFixture.date) != 2026)
        }
        #expect(ReportDraft.formDate(ReportFixture.date, timeZone: timeZone) == "12/04/2026")
        #expect(fixture.draft.submission(timeZone: timeZone).date == "12/04/2026")
        #expect(fixture.draft.report(timeZone: timeZone).day == "2026-12-04")
        // Late on 4 December in Stockholm is already the 5th in Tokyo.
        let late = ReportFixture.date.addingTimeInterval(11 * 3600)
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        #expect(ReportDraft.day(late, timeZone: timeZone) == "2026-12-04")
        #expect(ReportDraft.day(late, timeZone: tokyo) == "2026-12-05")
    }

    @Test("Submit waits for the Event ID, the GM's ID and every player's numbers")
    func problems() {
        var fixture = ReportFixture()
        fixture.campaign.eventID = "none"
        fixture.campaign.defaultGMID = ""
        fixture.party.members[1].characterNumber = ""
        fixture.party.members[2].societyID = ""
        let draft = fixture.draft
        #expect(!draft.canSubmit)
        #expect(draft.problems == [
            "The event has no Event ID.", "The GM's Org Play ID is missing.",
            "Missing an Org Play ID or character number: Kyra, Merisiel."
        ])
        for index in fixture.party.members.indices { fixture.party.members[index].isAway = true }
        #expect(fixture.draft.problems.contains("No player at this table is present."))
    }

    @Test("A Pathfinder report sends type 4, the code, and each player's reputation")
    func pathfinderSubmission() {
        var draft = fixture.draft
        draft.gmCharacterNumber = "2001"
        draft.tableReputation = 2
        draft.flags["B"] = true
        draft.players[0].isSlowTrack = true
        draft.players[1].died = true
        draft.players[2].usesReplay = true
        let sent = draft.submission(timeZone: timeZone)
        #expect(sent.eventID == "8538127" && sent.sessionType == "4" && sent.scenarioNeedle == "#6-04:")
        #expect(sent.date == "12/04/2026")
        #expect(sent.gmNumber == "123456" && sent.gmCharacterNumber == "2001" && sent.gmReputation == "2")
        #expect(sent.flags == [false, true, false, false])
        #expect(sent.players.map(\.reputation) == ["1", "", "2"])
        #expect(sent.players.map(\.died) == [false, true, false])
        #expect(sent.players.map(\.usesReplay) == [false, false, true])
        #expect(sent.players[0].number == "200000" && sent.players[0].characterNumber == "2001")
        #expect(sent.players[0].name == "Valeros")
    }

    @Test("A Starfinder report sends type 5 and no reputation; a name without a code is sent whole")
    func starfinderSubmission() {
        var fixture = ReportFixture(game: .starfinder)
        fixture.scenario.name = "Intro: Year of Boundless Wonder"
        let draft = fixture.draft
        #expect(!draft.reportsReputation)
        let sent = draft.submission(timeZone: timeZone)
        #expect(sent.sessionType == "5" && sent.scenarioNeedle == "Intro: Year of Boundless Wonder")
        #expect(sent.gmReputation.isEmpty && sent.players.allSatisfy { $0.reputation.isEmpty })
        #expect(draft.report(timeZone: timeZone).tableReputation == 0)
    }

    @Test("Choosing another table changes the players and keeps the rest")
    func chooseTable() {
        var draft = fixture.draft
        draft.gmCharacterNumber = "2001"
        var other = Party(campaignID: fixture.campaign.id, name: "Sunday table", level: 1,
                          members: [PartyMember(name: "Amiri")])
        other.members[0].societyID = "300000"
        draft.choose(other)
        #expect(draft.partyID == other.id && draft.players.map(\.name) == ["Amiri"])
        #expect(draft.gmCharacterNumber == "2001")
        #expect(draft.problems == ["Missing an Org Play ID or character number: Amiri."])
    }

    @Test("A second report starts from the first one's GM and slow tracks, not its replays or deaths")
    func prefill() {
        var first = fixture.draft
        first.gmSocietyID = "654321"
        first.gmCharacterNumber = "2003"
        first.players[0].isSlowTrack = true
        first.players[1].usesReplay = true
        first.players[2].died = true
        let last = first.report(timeZone: timeZone)
        var second = fixture.draft
        second.prefill(from: last)
        #expect(second.gmSocietyID == "123456", "the event's default GM wins")
        #expect(second.gmCharacterNumber == "2003")
        #expect(second.players.map(\.isSlowTrack) == [true, false, false])
        #expect(second.players.allSatisfy { !$0.usesReplay && !$0.died })
        var fixture = ReportFixture()
        fixture.campaign.defaultGMID = ""
        var third = fixture.draft
        third.prefill(from: last)
        #expect(third.gmSocietyID == "654321")
    }
}
