import Foundation

public extension Library {
    /// The report sheet of a session, filled in from it (R14.24): a row for each seat but a Table Buddy's (R14.27), the
    /// session's day, its GM (the override, else the event's Default GM ID, else Me as GM), the
    /// credit character, A to D, the reputation, and each seat's Slow track, Replay and Died. Its `partyID` is the
    /// session's table, so the report it makes names that table. Nil when the event or the scenario is gone.
    func reportDraft(for session: OrgPlaySession, timeZone: TimeZone = .current) -> ReportDraft? {
        guard let campaign = campaigns.first(where: { $0.id == session.campaignID && !$0.isDeleted }),
              let scenario = scenarios.first(where: { $0.id == session.scenarioID && !$0.isDeleted }) else {
            return nil
        }
        var event = campaign
        event.defaultGMID = defaultGMSocietyID(of: campaign)
        let date = ReportDraft.date(ofDay: session.day, timeZone: timeZone) ?? Date()
        let table = table(for: session)
        var draft = ReportDraft(campaign: event, scenario: scenario, party: table, date: date)
        draft.players = ReportDraft.players(of: table, in: session)
        draft.fill(from: session)
        return draft
    }

    /// Keeps the sheet's edits on the session, so they sync and are there when the sheet opens again (R14.24), and
    /// saves each seat's typed numbers to its person, filling only empty ones (R14.12.4). Returns the numbers a
    /// person already has otherwise, by seat ID, for the GM. Nothing happens when the session is gone or already
    /// reported, which fixes it (R14.1.1).
    ///
    /// The sheet calls this when it closes, not on every keystroke: each call saves the session and its people,
    /// and every save is a change to sync.
    @discardableResult
    mutating func keepEdits(of draft: ReportDraft, onOrgPlaySession sessionID: UUID,
                            timeZone: TimeZone = .current) -> [UUID: NumbersConflict] {
        guard let session = keepEditsOnSessionOnly(of: draft, onOrgPlaySession: sessionID, timeZone: timeZone) else {
            return [:]
        }
        var conflicts: [UUID: NumbersConflict] = [:]
        for seat in session.seats {
            let conflict = saveNumbers(from: seat)
            if !conflict.isEmpty { conflicts[seat.id] = conflict }
        }
        return conflicts
    }

    /// Keeps the sheet's edits on the session alone, for when the app leaves the foreground with the sheet open and
    /// iOS may end it (R14.24). The people's numbers wait for the sheet to close: a number may be half typed, and it
    /// would fill a person's empty one for good. Returns the session as kept; nil when it is gone or reported.
    @discardableResult
    mutating func keepEditsOnSessionOnly(of draft: ReportDraft, onOrgPlaySession sessionID: UUID,
                                         timeZone: TimeZone = .current) -> OrgPlaySession? {
        guard var session = orgPlaySessions.first(where: { $0.id == sessionID && !$0.isDeleted }),
              session.step != .reported else { return nil }
        session.keep(draft, timeZone: timeZone)
        namingGM(of: &session)
        save(session)
        return session
    }
}

public extension ReportDraft {
    /// Noon on a day written "2026-12-04", in the Gregorian calendar; nil for anything else.
    static func date(ofDay day: String, timeZone: TimeZone = .current) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }
}

extension ReportDraft {
    /// A session's players: every seat but a Table Buddy's, decided by the seat and not by a pregen link, so a person
    /// playing an iconic is reported, with or without an Org Play ID yet (R14.27).
    static func players(of table: Party, in session: OrgPlaySession) -> [ReportedPlayer] {
        let buddies = Set(session.seats.filter(\.isTableBuddy).map(\.id))
        return table.presentMembers.filter { !buddies.contains($0.id) }.map(reportedPlayer)
    }

    /// Takes what the session recorded. The GM the draft starts from is Me as GM's; an override with that same ID
    /// is Me, too.
    mutating func fill(from session: OrgPlaySession) {
        if let override = session.gmOverride, !override.societyID.isEmpty { gmSocietyID = override.societyID }
        gmCharacterNumber = session.creditCharacterNumber
        flags = session.outcome.flags
        tableReputation = session.outcome.tableReputation
        for index in players.indices {
            guard let seat = session.seats.first(where: { $0.id == players[index].id }) else { continue }
            players[index].isSlowTrack = seat.isSlowTrack
            players[index].usesReplay = seat.usesReplay
            players[index].died = seat.died
        }
    }
}

extension OrgPlaySession {
    /// Takes the sheet's edits: the day, the GM (no override when it is the GM the sheet started from, Me as GM),
    /// the credit character, A to D, the reputation, and each reported seat's numbers and flags.
    mutating func keep(_ draft: ReportDraft, timeZone: TimeZone) {
        keepDay(of: draft, timeZone: timeZone)
        keepGM(of: draft)
        creditCharacterNumber = draft.gmCharacterNumber
        outcome.flags = draft.flags
        outcome.tableReputation = draft.tableReputation
        for player in draft.players {
            guard let index = seats.firstIndex(where: { $0.id == player.id }) else { continue }
            seats[index].societyID = player.societyID
            seats[index].characterNumber = player.characterNumber
            seats[index].isSlowTrack = player.isSlowTrack
            seats[index].usesReplay = player.usesReplay
            seats[index].died = player.died
        }
    }

    /// Takes the sheet's day. A start time moves with it, keeping its time of day, so the label and the order agree.
    private mutating func keepDay(of draft: ReportDraft, timeZone: TimeZone) {
        let newDay = ReportDraft.day(draft.date, timeZone: timeZone)
        guard newDay != day, let startsAt else { return day = newDay }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let time = calendar.dateComponents([.hour, .minute, .second], from: startsAt)
        guard let moved = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0,
                                        second: time.second ?? 0, of: draft.date) else { return day = newDay }
        start(at: moved, timeZone: timeZone)
    }

    private mutating func keepGM(of draft: ReportDraft) {
        let gmID = draft.gmSocietyID.trimmingCharacters(in: .whitespacesAndNewlines)
        if gmID.isEmpty || gmID == draft.defaultGMID {
            gmOverride = nil
        } else if gmOverride?.societyID != gmID {
            gmOverride = SessionGM(societyID: gmID)
        }
    }
}
