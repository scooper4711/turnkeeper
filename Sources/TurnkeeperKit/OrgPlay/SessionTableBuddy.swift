import Bestiary
import Foundation

/// A Table Buddy seated in a session (R14.27): an iconic pregen that fills out a small table, at the level the Guide
/// gives for the seated players and the scenario (R6.8). It plays for no one: it has no person in People and isn't
/// reported, but it counts for challenge points like any seat.
public extension Seat {
    /// A pregen's seat at a level. Its `playerID` and `characterID` are its own ID, which no person has.
    init(tableBuddy pregen: Pregen, level: Int) {
        let id = UUID()
        self.id = id
        playerID = id
        characterID = id
        playerName = ""
        societyID = ""
        characterName = pregen.name
        characterNumber = ""
        self.level = level
        isTableBuddy = true
        pregenKey = pregen.key
        guideLevel = level
    }
}

public extension OrgPlaySession {
    /// Puts a Table Buddy at the level the Guide now gives, which the GM chose to take.
    mutating func takeTableBuddyLevel(_ level: Int, seatID: UUID) {
        guard let index = tableBuddyIndex(seatID) else { return }
        seats[index].level = level
        seats[index].guideLevel = level
    }

    /// Keeps a Table Buddy at its level against the Guide's, so the same level isn't offered again.
    mutating func keepTableBuddyLevel(against level: Int, seatID: UUID) {
        guard let index = tableBuddyIndex(seatID) else { return }
        seats[index].guideLevel = level
    }

    private func tableBuddyIndex(_ seatID: UUID) -> Int? {
        seats.firstIndex { $0.id == seatID && $0.isTableBuddy }
    }
}

public extension Library {
    /// The level a Table Buddy plays at in a session (R6.8), and what gives it: the scenario's levels and scheme as
    /// the rules read them, and for the chart the number and levels of the seated players, Table Buddies left out.
    /// A session's scenario always has levels, typed or assumed; only when it is gone (or the event is no longer
    /// Society play) is it the level most players play at, else 1.
    func tableBuddyRuling(for session: OrgPlaySession) -> TableBuddyRuling {
        let realLevels = session.seats.filter { !$0.isTableBuddy }.map(\.level)
        let scenario = scenarios.first { $0.id == session.scenarioID }
        let scenarioLevels = scenario.map { levels(of: $0) } ?? ScenarioLevels(levelRange: "")
        return PregenLevel.tableBuddy(for: scenarioLevels, realLevels: realLevels,
                                      tableLevel: Self.commonLevel(of: realLevels) ?? 1)
    }

    /// The level a Table Buddy plays at in a session; nil where the Guide adds no pregens.
    func tableBuddyLevel(for session: OrgPlaySession) -> Int? {
        tableBuddyRuling(for: session).level
    }

    /// The level a pregen plays at in a session: the Guide's, else the nearest level the pregen comes at below it.
    /// Nil when the Guide allows none.
    func tableBuddyLevel(of key: String, for session: OrgPlaySession, from source: any PregenSource) -> Int? {
        guard let wanted = tableBuddyLevel(for: session) else { return nil }
        return PregenLevel.available(wanted, among: source.levels(of: key)) ?? wanted
    }

    /// Seats a pregen as a Table Buddy at the level the Guide gives, and saves the session. Nil when the Guide
    /// allows none, or the source has no such pregen.
    @discardableResult
    mutating func seatTableBuddy(_ key: String, from source: any PregenSource,
                                 in session: inout OrgPlaySession) -> Seat? {
        guard let level = tableBuddyLevel(of: key, for: session, from: source),
              let pregen = source.pregen(key, level: level) else { return nil }
        let seat = Seat(tableBuddy: pregen, level: level)
        session.seats.append(seat)
        save(session)
        return seat
    }

    /// The level to offer a seated Table Buddy (R14.27): the Guide's, once players sat down or left, when it plays
    /// at another and the GM hasn't kept it there against that level. Nil otherwise. It is only ever offered: the
    /// seat keeps the level the GM gave it until the GM takes the offer (R14.20.2).
    func tableBuddyLevelOffer(for seat: Seat, in session: OrgPlaySession, from source: any PregenSource) -> Int? {
        guard seat.isTableBuddy,
              let level = tableBuddyLevel(of: seat.pregenKey, for: session, from: source),
              level != seat.level, level != seat.guideLevel else { return nil }
        return level
    }

    /// The game of the event a session or seat belongs to; Pathfinder when it is gone.
    func game(of session: OrgPlaySession) -> Game {
        game(ofCampaign: session.campaignID)
    }

    internal func game(ofSeat seatID: UUID) -> Game {
        orgPlaySessions.first { $0.seats.contains { $0.id == seatID } }.map(game(of:)) ?? .pathfinder
    }
}

public extension Party {
    /// The table with each Table Buddy without a sheet, as a session's table shows one (R14.27), given its pregen's
    /// sheet and max HP at its own level, or the nearest the pregen comes at below. The level stays the seat's, which
    /// only the GM changes (R14.20.2).
    func dressingTableBuddySeats(from source: any PregenSource) -> Party {
        var party = self
        party.members = members.map { $0.dressingTableBuddy(from: source) }
        return party
    }
}

public extension PartyMember {
    /// The member with its pregen's sheet when it is a Table Buddy without one; see `Party.dressingTableBuddySeats`.
    func dressingTableBuddy(from source: any PregenSource) -> PartyMember {
        guard isTableBuddy, sheet == nil, let key = link?.characterID, let level,
              let available = PregenLevel.available(level, among: source.levels(of: key)),
              let pregen = source.pregen(key, level: available) else { return self }
        var member = self
        member.play(pregen)
        member.level = level
        return member
    }
}
