import Bestiary
import Foundation

public extension OrgPlaySession {
    /// The ID of the table its seats make: the same every time and on every device, so the board, a report's
    /// `partyID` and table sharing all see one table.
    var tableID: UUID { UUID(seed: "org-play-session table \(id.uuidString)") }
}

public extension OrgPlaySession {
    /// Takes back what a change to its table says about the seats: their order, from the table's seating (else its
    /// members' order), and each seat's level, from its member's. Nothing else maps to a seat, so the rest of a
    /// change is dropped: a member added (such as a Table Buddy), removed or renamed, and a sheet, link or max HP
    /// put on one, which belong to the person in People. Seats the table doesn't name keep their order after the
    /// rest.
    mutating func takeBack(_ table: Party) {
        let levels = Dictionary(table.members.compactMap { member in member.level.map { (member.id, $0) } },
                                uniquingKeysWith: { first, _ in first })
        for index in seats.indices {
            if let level = levels[seats[index].id] { seats[index].level = level }
        }
        let order = table.seating.isEmpty ? table.members.map(\.id) : table.seating
        let rank = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let ranked = seats.enumerated().map { (rank[$0.element.id] ?? order.count, $0.offset, $0.element) }
        seats = ranked.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2)
    }
}

/// Where each session's table and seats are, by ID. Built once for a list of sessions, deleted ones included.
public struct OrgPlaySessionIndex: Sendable {
    public private(set) var sessionIDsByTableID: [UUID: UUID] = [:]
    public private(set) var sessionIDsBySeatID: [UUID: UUID] = [:]

    public init(_ sessions: [OrgPlaySession] = []) {
        for session in sessions {
            sessionIDsByTableID[session.tableID] = session.id
            for seat in session.seats { sessionIDsBySeatID[seat.id] = session.id }
        }
    }
}

public extension Library {
    /// The session's seats as a table, for the board and the report (R14.20). It lives in memory only and is never
    /// saved. Each seat is a member with the seat's ID, character name and level, player name and numbers, and the
    /// sheet, link and max HP of the person's character when People still has it.
    ///
    /// The table's level is the level most of the seats play at, the lower one on a tie: it sizes the encounter
    /// budget, which should fit the typical character without overstating a mixed table. The challenge points use
    /// each seat's own level. With no seats it is the scenario's lowest level, typed or assumed, else 1.
    func table(for session: OrgPlaySession) -> Party {
        let sessionGame = game(of: session)
        let members = session.seats.map { tableMember(for: $0, game: sessionGame) }
        let fallback = scenarios.first { $0.id == session.scenarioID }.flatMap { levels(of: $0).lowestLevel } ?? 1
        var table = Party(campaignID: session.campaignID, name: tableName(for: session),
                          level: Self.commonLevel(of: session.seats.map(\.level)) ?? fallback, members: members)
        table.id = session.tableID
        table.seating = members.map(\.id)
        table.modifiedAt = session.modifiedAt
        return table
    }

    /// Saves a table (R14.20). A session's table is never saved as a party: what it can say about the seats goes
    /// back to its session (see `OrgPlaySession.takeBack(_:)`), and a deleted session's is dropped. Any other table
    /// is saved as a party, but a trial run's stand-ins, which are never saved (R14.25).
    mutating func saveTable(_ table: Party) {
        guard !isTrialTable(table.id) else { return }
        guard let index = orgPlaySessions.firstIndex(where: { $0.tableID == table.id }) else {
            save(table)
            return
        }
        guard !orgPlaySessions[index].isDeleted else { return }
        var session = orgPlaySessions[index]
        session.takeBack(table)
        save(session)
    }

    /// Every session by its table's ID, and by each of its seats' IDs, deleted sessions too, for finding a table or
    /// a board's member without building every session's table.
    var orgPlaySessionIndex: OrgPlaySessionIndex { OrgPlaySessionIndex(orgPlaySessions) }

    /// A seat as the member its session's table shows (R14.20). A Table Buddy's seat is its pregen, linked by key
    /// without a sheet: `Party.dressingTableBuddySeats(from:)` puts the sheet on (R14.27).
    /// `game` is the session's, when the caller has it already; else it is looked up from the seat.
    func tableMember(for seat: Seat, game: Game? = nil) -> PartyMember {
        var member = PartyMember(name: seat.characterName)
        member.id = seat.id
        member.level = seat.level
        member.playerName = seat.playerName
        member.societyID = seat.societyID
        member.characterNumber = seat.characterNumber
        if seat.isTableBuddy {
            let seatGame = game ?? self.game(ofSeat: seat.id)
            member.link = CharacterLink(source: .pregen, characterID: seat.pregenKey, game: seatGame)
        } else if let character = seatedCharacter(seat) {
            member.sheet = character.sheet
            member.link = character.link
            member.maxHitPoints = character.maxHitPoints
        }
        return member
    }

    /// The session's points from the seated levels and the difficulty they pick, as the scenario page shows them.
    /// Nil when its scenario is gone or has no point scheme, or no one is seated. A scenario without typed levels
    /// counts from its assumed ones (R3.2a1).
    func challengePoints(of session: OrgPlaySession) -> DifficultyPick? {
        guard let scenario = liveScenario(of: session) else { return nil }
        return difficulty(of: scenario, for: table(for: session))
    }

    /// The difficulty the points point to, which the session starts on (R14.21). Points below every band pick the
    /// lowest band and points above them the highest; a scenario without points starts on its base difficulty.
    /// Nil when the scenario is gone.
    func preselectedDifficulty(of session: OrgPlaySession) -> String? {
        guard let scenario = liveScenario(of: session) else { return nil }
        guard let pick = challengePoints(of: session) else { return scenario.baseVariantLabel }
        return pick.label ?? Self.nearestBand(to: pick.points, among: scenario.variantLabels)
            ?? scenario.baseVariantLabel
    }

    /// The difficulty the session plays at: the one the GM chose while the scenario still has it, else the
    /// preselected one (R14.21). Nil when the scenario is gone.
    func difficulty(of session: OrgPlaySession) -> String? {
        guard let scenario = liveScenario(of: session) else { return nil }
        if scenario.variantLabels.contains(session.difficulty) { return session.difficulty }
        return preselectedDifficulty(of: session)
    }
}

extension Library {
    /// The level most often seen, the lowest of those on a tie; nil for none.
    static func commonLevel(of levels: [Int]) -> Int? {
        let counts = Dictionary(levels.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.max { ($0.value, -$0.key) < ($1.value, -$1.key) }?.key
    }

    /// The lowest band when the points are below every band, else the highest; nil when no label has points.
    static func nearestBand(to points: Int, among labels: [String]) -> String? {
        let bands = labels.filter { ChallengePoints.range(of: $0) != nil }
        guard let first = bands.first, let lowest = ChallengePoints.range(of: first) else { return nil }
        return points < lowest.lowerBound ? first : bands.last
    }

    private func liveScenario(of session: OrgPlaySession) -> Scenario? {
        scenarios.first { $0.id == session.scenarioID && !$0.isDeleted }
    }

    private func tableName(for session: OrgPlaySession) -> String {
        let scenario = scenarios.first { $0.id == session.scenarioID }
        return [scenario?.name, session.day].compactMap(\.self).joined(separator: ", ")
    }

    /// The character a seat was copied from, while its person is in People and still has it. When that person is
    /// gone, as after a merge, it is a character of a live person with the seat's Org Play ID: an iconic of the
    /// seat's name (the seat's number is then another character's, the one the play is credited to, R14.27.4),
    /// else the one with the seat's character number, else the one with its name.
    /// A character the person took out of People stays gone. A Table Buddy is no one's character.
    func seatedCharacter(_ seat: Seat) -> OrgPlayCharacter? {
        guard !seat.isTableBuddy else { return nil }
        guard let person = orgPlayPlayers.first(where: { $0.id == seat.playerID && !$0.isDeleted }) else {
            return characterBySocietyID(of: seat)
        }
        return person.characters.first { $0.id == seat.characterID }
    }

    private func characterBySocietyID(of seat: Seat) -> OrgPlayCharacter? {
        guard !seat.societyID.isEmpty else { return nil }
        let characters = orgPlayPlayers.filter { !$0.isDeleted && $0.societyID == seat.societyID }
            .flatMap(\.characters)
        let name = PeopleText.normalized(seat.characterName)
        return characters.first { $0.isIconic && PeopleText.normalized($0.name) == name }
            ?? characters.first { !seat.characterNumber.isEmpty && $0.characterNumber == seat.characterNumber }
            ?? characters.first { PeopleText.normalized($0.name) == name }
    }
}
