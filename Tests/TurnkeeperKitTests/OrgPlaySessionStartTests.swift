import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: start time")
struct OrgPlaySessionStartTests {
    private static let zone = TimeZone(identifier: "America/Chicago")!
    private static let locale = Locale(identifier: "en_US")

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    private static func time(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute,
                                           second: second))!
    }

    @Test("A time rounds to the nearest quarter hour, halfway up", arguments: [
        (time(12, 14, 7), time(12, 14, 0)),
        (time(12, 14, 8), time(12, 14, 15)),
        (time(12, 14, 7, 30), time(12, 14, 15)),
        (time(12, 14, 53), time(12, 15, 0)),
        (time(12, 23, 55), time(13, 0, 0)),
        (time(12, 14, 30), time(12, 14, 30))
    ])
    func rounding(_ time: Date, _ rounded: Date) {
        #expect(time.roundedToQuarterHour(calendar: Self.calendar) == rounded)
    }

    @Test("A new session starts at the nearest quarter hour, on its day")
    func starting() {
        let session = OrgPlaySession.starting(campaignID: UUID(), scenarioID: UUID(), at: Self.time(12, 23, 55),
                                              calendar: Self.calendar)
        #expect(session.startsAt == Self.time(13, 0, 0))
        #expect(session.day == "2026-12-13")
    }

    @Test("Moving the start moves the day")
    func moving() {
        var session = OrgPlayFixture.session()
        session.start(at: Self.time(19, 9, 0), timeZone: Self.zone)
        #expect(session.startsAt == Self.time(19, 9, 0))
        #expect(session.day == "2026-12-19")
    }

    @Test("On one day, the session that starts later comes first, whichever was made first")
    func ordering() {
        var morning = OrgPlayFixture.session()
        morning.start(at: Self.time(19, 9, 0), timeZone: Self.zone)
        var afternoon = OrgPlayFixture.session()
        afternoon.start(at: Self.time(19, 14, 0), timeZone: Self.zone)
        afternoon.createdAt = morning.createdAt.addingTimeInterval(-60)
        #expect(OrgPlaySession.isLater(afternoon, than: morning))
        #expect(!OrgPlaySession.isLater(morning, than: afternoon))
        var later = OrgPlayFixture.session()
        later.start(at: Self.time(20, 8, 0), timeZone: Self.zone)
        #expect(OrgPlaySession.isLater(later, than: afternoon))
    }

    @Test("A session is named by its day and start, or its day alone")
    func label() {
        var session = OrgPlaySession(campaignID: UUID(), scenarioID: UUID(), day: "2026-12-12")
        #expect(session.label(timeZone: Self.zone, locale: Self.locale) == "Sat, Dec 12")
        session.startsAt = Self.time(12, 14, 0)
        let label = session.label(timeZone: Self.zone, locale: Self.locale)
        #expect(label.hasPrefix("Sat, Dec 12"))
        #expect(label.contains("2:00"))
        #expect(label.contains("PM"))
    }

    @Test("A day that isn't one is shown as stored")
    func storedDay() {
        let session = OrgPlaySession(campaignID: UUID(), scenarioID: UUID(), day: "someday")
        #expect(session.label(timeZone: Self.zone, locale: Self.locale) == "someday")
    }

    @Test("A session's start reads back, and an older record without one reads as nil")
    func coding() throws {
        var session = OrgPlayFixture.session()
        session.startsAt = Self.time(12, 14, 0)
        let data = try JSONEncoder().encode(session)
        #expect(try JSONDecoder().decode(OrgPlaySession.self, from: data) == session)
        session.startsAt = nil
        let older = try JSONEncoder().encode(session)
        #expect(String(bytes: older, encoding: .utf8)?.contains("startsAt") == false)
        #expect(try JSONDecoder().decode(OrgPlaySession.self, from: older).startsAt == nil)
    }
}
