import Foundation

public extension OrgPlaySession {
    /// A new session of a scenario that starts now: today, at the quarter hour nearest now (R14.1).
    static func starting(campaignID: UUID, scenarioID: UUID, at now: Date = Date(),
                         calendar: Calendar = .current) -> OrgPlaySession {
        var session = OrgPlaySession(campaignID: campaignID, scenarioID: scenarioID, day: "")
        session.start(at: now.roundedToQuarterHour(calendar: calendar), timeZone: calendar.timeZone)
        return session
    }

    /// Moves the session's start, and its day with it.
    mutating func start(at date: Date, timeZone: TimeZone = .current) {
        startsAt = date
        day = ReportDraft.day(date, timeZone: timeZone)
    }

    /// Whether `first` comes after `second`: a later day, then a later start, then the one made later. Lists of
    /// sessions put the newest first by it, so two runs of one scenario on one day are in the order they start.
    static func isLater(_ first: OrgPlaySession, than second: OrgPlaySession) -> Bool {
        (first.day, first.startsAt ?? .distantPast, first.createdAt)
            > (second.day, second.startsAt ?? .distantPast, second.createdAt)
    }

    /// How the planner tells sessions apart: "Sat, Dec 12, 2:00 PM" with a start time, else "Sat, Dec 12"; the
    /// stored day when it isn't one.
    func label(timeZone: TimeZone = .current, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale, timeZone: timeZone)
            .weekday(.abbreviated).month(.abbreviated).day()
        if let startsAt { return startsAt.formatted(style.hour().minute()) }
        guard let date = ReportDraft.date(ofDay: day, timeZone: timeZone) else { return day }
        return date.formatted(style)
    }
}

public extension Date {
    /// The quarter hour nearest this moment; halfway rounds up (2:07:30 is 2:15).
    func roundedToQuarterHour(calendar: Calendar = .current) -> Date {
        guard let hour = calendar.dateInterval(of: .hour, for: self) else { return self }
        let quarter: TimeInterval = 15 * 60
        let quarters = (timeIntervalSince(hour.start) / quarter).rounded(.toNearestOrAwayFromZero)
        return hour.start.addingTimeInterval(quarters * quarter)
    }
}
