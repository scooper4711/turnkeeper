import Foundation

public extension OrgPlaySession {
    /// The ID of the table its seats make: the same every time and on every device, so the board, a report's
    /// `partyID` and table sharing all see one table.
    var tableID: UUID { UUID(seed: "org-play-session table \(id.uuidString)") }
}

public extension Library {
    /// The session's seats as a table, for the board and the report (R14.20). It lives in memory only and is never
    /// saved. Each seat is a member with the seat's ID, character name and level, player name and numbers, and the
    /// sheet, link and max HP of the person's character when People still has it.
    ///
    /// The table's level is the level most of the seats play at, the lower one on a tie: it sizes the encounter
    /// budget and a Table Buddy's level, which should fit the typical character without overstating a mixed table.
    /// The challenge points use each seat's own level. With no seats it is the scenario's lowest level, else 1.
    func table(for session: OrgPlaySession) -> Party {
        let members = session.seats.map(member(for:))
        let fallback = scenarios.first { $0.id == session.scenarioID }
            .flatMap { ChallengePoints.lowestLevel(in: $0.levelRange) } ?? 1
        var table = Party(campaignID: session.campaignID, name: tableName(for: session),
                          level: Self.commonLevel(of: session.seats.map(\.level)) ?? fallback, members: members)
        table.id = session.tableID
        table.seating = members.map(\.id)
        table.modifiedAt = session.modifiedAt
        return table
    }

    /// The session's points from the seated levels and the difficulty they pick, as the scenario page shows them.
    /// Nil when its scenario is gone, has no point scheme or no lowest level, or no one is seated.
    func challengePoints(of session: OrgPlaySession) -> DifficultyPick? {
        guard let scenario = liveScenario(of: session) else { return nil }
        return scenario.difficulty(for: table(for: session))
    }

    /// The difficulty the points point to, which the session starts on (R14.21). Points below every band pick the
    /// lowest band and points above them the highest; a scenario without points starts on its base difficulty.
    /// Nil when the scenario is gone.
    func preselectedDifficulty(of session: OrgPlaySession) -> String? {
        guard let scenario = liveScenario(of: session) else { return nil }
        guard let pick = scenario.difficulty(for: table(for: session)) else { return scenario.baseVariantLabel }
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

    private func member(for seat: Seat) -> PartyMember {
        var member = PartyMember(name: seat.characterName)
        member.id = seat.id
        member.level = seat.level
        member.playerName = seat.playerName
        member.societyID = seat.societyID
        member.characterNumber = seat.characterNumber
        if let character = seatedCharacter(seat) {
            member.sheet = character.sheet
            member.link = character.link
            member.maxHitPoints = character.maxHitPoints
        }
        return member
    }

    /// The character a seat was copied from, while its person is in People and still has it. When that person is
    /// gone, as after a merge, it is a character of a live person with the seat's Org Play ID: the one with the
    /// seat's character number, else the one with its name.
    /// A character the person took out of People stays gone.
    func seatedCharacter(_ seat: Seat) -> OrgPlayCharacter? {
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
        return characters.first { !seat.characterNumber.isEmpty && $0.characterNumber == seat.characterNumber }
            ?? characters.first { PeopleText.normalized($0.name) == name }
    }
}
