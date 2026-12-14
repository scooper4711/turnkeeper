import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: Done Playing")
struct OrgPlayDonePlayingTests {
    @Test("Save keeps the sheet's edits and makes the session To report once; saving again keeps the first time")
    func saveMakesToReportOnce() throws {
        var fixture = SessionFlowFixture()
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        draft.flags["B"] = true
        let first = Date(timeIntervalSince1970: 1_000)
        save(draft, in: &fixture, at: first)
        #expect(fixture.stored.step == .toReport && fixture.stored.wrappedUpAt == first)
        #expect(fixture.stored.outcome.flags["B"])
        save(draft, in: &fixture, at: Date())
        #expect(fixture.stored.wrappedUpAt == first)
    }

    @Test("Reporting after Save keeps Save's time; reporting without it is done playing at the report's time")
    func reportingSetsDonePlaying() throws {
        var saved = SessionFlowFixture()
        let draft = try #require(saved.library.reportDraft(for: saved.stored))
        let first = Date(timeIntervalSince1970: 1_000)
        save(draft, in: &saved, at: first)
        saved.library.markReported(orgPlaySession: saved.session.id, with: draft.report())
        #expect(saved.stored.step == .reported && saved.stored.wrappedUpAt == first)
        var unsaved = SessionFlowFixture()
        let report = try #require(unsaved.library.reportDraft(for: unsaved.stored)).report()
        unsaved.library.markReported(orgPlaySession: unsaved.session.id, with: report)
        #expect(unsaved.stored.wrappedUpAt == report.reportedAt)
    }

    @Test("Handed to HQ while playing is done playing too, so Not Handed to HQ goes back to To report")
    func handInWhilePlaying() {
        var fixture = SessionFlowFixture()
        let time = Date(timeIntervalSince1970: 2_000)
        fixture.library.handIn(orgPlaySession: fixture.session.id, at: time)
        #expect(fixture.stored.step == .handedIn && fixture.stored.wrappedUpAt == time)
        fixture.library.undoHandIn(orgPlaySession: fixture.session.id)
        #expect(fixture.stored.step == .toReport)
    }

    @Test("Who's here? can change the seating until the session is reported")
    func seatingUntilReported() {
        var session = OrgPlayFixture.session()
        #expect(session.canChangeSeating)
        session.wrappedUpAt = Date()
        #expect(session.canChangeSeating)
        session.handedInAt = Date()
        #expect(session.canChangeSeating)
        session.reportID = UUID()
        #expect(!session.canChangeSeating)
    }

    @Test("What an earlier Wrap Up recorded reads and writes back unchanged, and the sheet's edits leave it alone")
    func earlierWrapUpKept() throws {
        var fixture = SessionFlowFixture()
        fixture.session.outcome.metBonusFactionGoal = true
        fixture.session.outcome.treasureBundles = 7
        fixture.session.seats[0].gainedInfamy = true
        fixture.session.seats[0].experience = 3
        fixture.library.save(fixture.session)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(fixture.stored)
        let decoded = try JSONDecoder().decode(OrgPlaySession.self, from: data)
        let reencoded = try encoder.encode(decoded)
        #expect(decoded == fixture.stored && reencoded == data)
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        draft.flags["A"] = true
        draft.players[0].isSlowTrack = true
        save(draft, in: &fixture, at: Date())
        let kept = fixture.stored
        #expect(kept.outcome.metBonusFactionGoal && kept.outcome.treasureBundles == 7)
        #expect(kept.seats[0].gainedInfamy && kept.seats[0].experience == 3 && kept.seats[0].isSlowTrack)
    }

    @Test("A sitting begun after the report sheet keeps a number leaves People's own number alone")
    func sittingAfterReportSheet() throws {
        var fixture = SessionFlowFixture()
        let personID = fixture.session.seats[0].playerID
        let before = NumbersSitting(fixture.stored)
        var draft = try #require(fixture.library.reportDraft(for: fixture.stored))
        draft.players[0].societyID = "200011"
        let conflicts = fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id)
        #expect(conflicts[fixture.session.seats[0].id]?.societyID == "200001")
        let after = NumbersSitting(fixture.stored)
        #expect(fixture.library.saveSeatNumbers(of: fixture.session.id, since: after).isEmpty)
        #expect(societyID(of: personID, in: fixture.library) == "200001")
        // The sitting from before the sheet would take the sheet's number as the GM's correction (#323).
        fixture.library.saveSeatNumbers(of: fixture.session.id, since: before)
        #expect(societyID(of: personID, in: fixture.library) == "200011")
    }

    /// The report sheet's Save: its edits kept on the session, then done playing.
    private func save(_ draft: ReportDraft, in fixture: inout SessionFlowFixture, at time: Date) {
        fixture.library.keepEdits(of: draft, onOrgPlaySession: fixture.session.id)
        fixture.library.wrapUp(orgPlaySession: fixture.session.id, at: time)
    }

    private func societyID(of personID: UUID, in library: Library) -> String? {
        library.orgPlayPlayers.first { $0.id == personID }?.societyID
    }
}
