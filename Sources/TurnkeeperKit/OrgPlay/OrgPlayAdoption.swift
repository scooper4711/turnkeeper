import Foundation

public extension OrgPlayPlayer {
    /// Me as GM's ID, the same on every device, so two devices that make Me make one person.
    static let meID = UUID(seed: "org-play-player me")

    /// Me as GM (R14.3.1), with an Org Play ID and no name yet: the one person with `meID`, however they are made.
    static func gm(societyID: String) -> OrgPlayPlayer {
        var gm = OrgPlayPlayer(name: "", societyID: societyID)
        gm.id = meID
        gm.isMe = true
        return gm
    }

    /// My Card before anything is filled in on it: Me, with nothing yet, and not stored until something is. The
    /// same every time, so a page showing it doesn't take it for a change; a save stamps the time.
    static var myCard: OrgPlayPlayer {
        var card = gm(societyID: "")
        card.modifiedAt = .distantPast
        return card
    }
}

public extension Library {
    /// Moves a library into Society sessions and People (R14.11): Me as GM from the events' Default GM ID, a person
    /// for the members of each Society table, and a session for each report to Paizo. It only adds records, each
    /// with an ID seeded from its source, so every device makes the same ones; a record whose ID is already here,
    /// deleted or not, isn't made again, and nothing already here is changed, except what a move-in takes back:
    /// a moved-in session another session points to the report of, or whose report is deleted, with the form and
    /// the people that were only its own (R14.11.5, R14.11.9 to R14.11.11). Returns true when anything changed.
    ///
    /// What it makes is stamped `movedInAt`, one old time that is the same on every device, never now: a library
    /// that moves in while a sync is still arriving must not beat the edits and deletions of the same records that
    /// arrive after it (R14.11.6). A table whose ID is a session's table is never moved in: it is a session's seats
    /// that a fault saved as a table, not a table of its own.
    @discardableResult
    mutating func adoptOrgPlayRecords() -> Bool {
        var adoption = OrgPlayAdoption(knownIDs: Set(orgPlayPlayers.map(\.id) + orgPlaySessions.map(\.id)),
                                       livePeople: orgPlayPlayers.filter { !$0.isDeleted })
        let me = adoptMe(into: &adoption)
        for party in societyParties { adoption.addTable(party) }
        let reportsWithSessions = Set(orgPlaySessions.compactMap(\.reportID))
        let sessions = reports.filter { !$0.isDeleted && !reportsWithSessions.contains($0.id) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .compactMap { adoptedSession(from: $0, gmID: me?.societyID, adoption: &adoption) }
        orgPlayPlayers += adoption.players.map { $0.stamped(OrgPlayAdoption.movedInAt) }
        orgPlaySessions += sessions.map { $0.stamped(OrgPlayAdoption.movedInAt) }
        let hasTakenBack = takeBackMoveIns()
        let deletedStandIns = deleteStandInPeople()
        return !adoption.players.isEmpty || !sessions.isEmpty || hasTakenBack || deletedStandIns
    }
}

extension Library {
    /// Me as GM, made from the Default GM ID of the event changed last, unless there is a Me already. Either way,
    /// a member or reported player with Me's Org Play ID is filed under Me (R14.11.7).
    private func adoptMe(into adoption: inout OrgPlayAdoption) -> OrgPlayPlayer? {
        if let existing = orgPlayPlayers.first(where: \.isMe) {
            adoption.useMe(existing)
            return existing
        }
        guard let event = campaigns.filter({ !$0.isDeleted && !$0.defaultGMID.isEmpty })
            .max(by: { ($0.modifiedAt, $0.id.uuidString) < ($1.modifiedAt, $1.id.uuidString) }) else { return nil }
        let me = OrgPlayPlayer.gm(societyID: event.defaultGMID)
        adoption.add(me)
        adoption.useMe(me)
        return me
    }

    /// The live tables of Society events, in an order every device agrees on, less any with a session's or a trial
    /// run's table ID.
    private var societyParties: [Party] {
        let society = Set(campaigns.filter { $0.isSociety && !$0.isDeleted }.map(\.id))
        let sessionTables = Set(orgPlaySessions.map(\.tableID))
        let trialTables = trialTableIndex
        return parties.filter {
            society.contains($0.campaignID) && !$0.isDeleted && !sessionTables.contains($0.id)
                && !trialTables.isTrialTable($0.id)
        }
        .sorted { $0.id.uuidString < $1.id.uuidString }
    }

    /// The session a report records, Reported, with a seat for each player it named; nil when it was made already or
    /// its scenario is gone. A report that a session points to isn't passed here.
    private func adoptedSession(
        from report: SessionReport, gmID: String?, adoption: inout OrgPlayAdoption
    ) -> OrgPlaySession? {
        let id = OrgPlaySession.movedInID(reportID: report.id)
        guard !adoption.knownIDs.contains(id),
              let scenario = scenarios.first(where: { $0.id == report.scenarioID && !$0.isDeleted }) else { return nil }
        let party = parties.first { $0.id == report.partyID && !$0.isDeleted }
        var session = OrgPlaySession(campaignID: scenario.campaignID, scenarioID: scenario.id, day: report.day)
        session.id = id
        session.gmOverride = report.gmSocietyID == gmID ? nil : SessionGM(societyID: report.gmSocietyID,
                                                                           name: report.gmName)
        session.creditCharacterNumber = report.gmCharacterNumber
        session.outcome.flags = report.flags
        session.outcome.tableReputation = report.tableReputation
        session.createdAt = report.reportedAt
        session.wrappedUpAt = report.reportedAt
        session.reportID = report.id
        let fallbackLevel = party?.level ?? levels(of: scenario).lowestLevel ?? 1
        session.seats = report.players.map { reported in
            let member = party?.members.first { $0.id == reported.id }
            let source = ReportedSeat(report: report, player: reported, member: member,
                                      level: member?.level ?? fallbackLevel, campaignID: scenario.campaignID)
            return adoption.addReported(source)
        }
        return session
    }
}

private extension LibraryRecord {
    func stamped(_ date: Date) -> Self {
        var record = self
        record.modifiedAt = date
        return record
    }
}

/// One reported player, with what their table still knows of them.
struct ReportedSeat {
    var report: SessionReport
    var player: ReportedPlayer
    var member: PartyMember?
    var level: Int
    var campaignID: UUID
}

/// The people a move-in makes, gathered before they are saved, so a person at several tables is one.
struct OrgPlayAdoption {
    /// When every moved-in record says it changed: older than any edit, so a real edit or deletion of the same
    /// record from another device always wins a merge, and the same on every device, so two move-ins agree.
    static let movedInAt = Date(timeIntervalSinceReferenceDate: 0)

    /// IDs already in the library, deleted or not: never made again.
    let knownIDs: Set<UUID>
    /// The live people already in People by Org Play ID, so one made there, with a random ID, is used instead of
    /// making a seeded one.
    private var peopleBySocietyID: [String: OrgPlayPlayer]
    private var made: [UUID: OrgPlayPlayer] = [:]
    private var order: [UUID] = []

    init(knownIDs: Set<UUID>, livePeople: [OrgPlayPlayer] = []) {
        self.knownIDs = knownIDs
        peopleBySocietyID = Self.bySocietyID(livePeople)
    }

    var players: [OrgPlayPlayer] { order.compactMap { made[$0] } }

    mutating func add(_ player: OrgPlayPlayer) {
        guard !knownIDs.contains(player.id), made[player.id] == nil else { return }
        made[player.id] = player
        order.append(player.id)
    }

    /// Files everyone with Me's Org Play ID under Me, ahead of any other person with it, so the GM who also played
    /// at someone else's table isn't made a second time (R14.11.7). A deleted Me, or one without an ID, files no one.
    mutating func useMe(_ me: OrgPlayPlayer) {
        guard !me.isDeleted, !me.societyID.isEmpty else { return }
        peopleBySocietyID[me.societyID] = me
    }

    /// Copies a table's members into People. A Table Buddy without an Org Play ID is a pregen, no one's character,
    /// and a stand-in no one at all (R14.25.2).
    mutating func addTable(_ party: Party) {
        for member in party.members where member.isAPlayersCharacter && !member.isStandIn {
            var character = OrgPlayCharacter(name: member.name, level: member.level ?? party.level)
            character.characterNumber = member.characterNumber
            character.link = member.link
            character.sheet = member.sheet
            character.maxHitPoints = member.maxHitPoints
            character.modifiedAt = member.modifiedAt
            let id = personID(societyID: member.societyID, playerName: member.playerName, characterName: member.name)
            update(id, name: member.playerName, societyID: member.societyID) { player in
                if player.notes.isEmpty { player.notes = member.notes }
                Self.add(character, campaignID: party.campaignID, to: &player)
            }
        }
    }

    /// Adds a reported player to People, and returns their seat.
    mutating func addReported(_ source: ReportedSeat) -> Seat {
        let reported = source.player
        let playerName = source.member?.playerName ?? ""
        var character = OrgPlayCharacter(name: reported.name, level: source.level)
        character.characterNumber = reported.characterNumber
        character.modifiedAt = source.report.modifiedAt
        let id = personID(societyID: reported.societyID, playerName: playerName, characterName: reported.name)
        update(id, name: playerName, societyID: reported.societyID) { player in
            Self.add(character, campaignID: source.campaignID, to: &player)
            player.lastSeatedAt = max(player.lastSeatedAt ?? .distantPast, source.report.reportedAt)
        }
        character.id = existingCharacterID(of: character, societyID: reported.societyID)
            ?? Self.characterID(of: character, playerID: id)
        var seat = Seat(player: OrgPlayPlayer(name: playerName, societyID: reported.societyID), character: character)
        seat.id = UUID(seed: "org-play-seat \(source.report.id.uuidString) \(reported.id.uuidString)")
        seat.playerID = id
        seat.isSlowTrack = reported.isSlowTrack
        seat.usesReplay = reported.usesReplay
        seat.died = reported.died
        return seat
    }

    /// Changes a person made in this move-in, making them first; a person already in the library is left alone.
    private mutating func update(_ id: UUID, name: String, societyID: String, change: (inout OrgPlayPlayer) -> Void) {
        guard !knownIDs.contains(id) else { return }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var player = made[id] ?? OrgPlayPlayer(name: name, societyID: societyID)
        player.id = id
        if player.name.isEmpty { player.name = name }
        change(&player)
        if made[id] == nil { order.append(id) }
        made[id] = player
    }

    /// The person for these names: a live person already in People with the Org Play ID, else the seeded one.
    private func personID(societyID: String, playerName: String, characterName: String) -> UUID {
        if let person = peopleBySocietyID[societyID] { return person.id }
        return Self.playerID(societyID: societyID, playerName: playerName, characterName: characterName)
    }

    /// The ID of the same character of a person already in People with the Org Play ID, by number, else by name.
    private func existingCharacterID(of character: OrgPlayCharacter, societyID: String) -> UUID? {
        guard let person = peopleBySocietyID[societyID] else { return nil }
        return person.characters.first { $0.isSameCharacter(as: character) }?.id
    }

    /// Live people by Org Play ID. Of two with one ID the seeded one wins, as a move-in made it, else the one whose
    /// ID sorts first, so every device picks the same.
    private static func bySocietyID(_ people: [OrgPlayPlayer]) -> [String: OrgPlayPlayer] {
        let withIDs = people.filter { !$0.societyID.isEmpty }.sorted { first, second in
            let (firstSeeded, secondSeeded) = (first.id == seededID(first), second.id == seededID(second))
            return firstSeeded == secondSeeded ? first.id.uuidString < second.id.uuidString : firstSeeded
        }
        return Dictionary(withIDs.map { ($0.societyID, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private static func seededID(_ person: OrgPlayPlayer) -> UUID {
        playerID(societyID: person.societyID, playerName: "", characterName: "")
    }

    private static func add(_ character: OrgPlayCharacter, campaignID: UUID, to player: inout OrgPlayPlayer) {
        var character = character
        character.id = characterID(of: character, playerID: player.id)
        if !player.characters.contains(where: { $0.id == character.id }) { player.characters.append(character) }
        if !player.campaignIDs.contains(campaignID) { player.campaignIDs.append(campaignID) }
    }

    /// One person per Org Play ID, else per player name and character.
    static func playerID(societyID: String, playerName: String, characterName: String) -> UUID {
        guard societyID.isEmpty else { return UUID(seed: "org-play-player society \(societyID)") }
        return UUID(seed: "org-play-player name \(normalized(playerName))|\(normalized(characterName))")
    }

    /// One character per number, else per name.
    static func characterID(of character: OrgPlayCharacter, playerID: UUID) -> UUID {
        let key = character.characterNumber.isEmpty ? "name \(normalized(character.name))"
            : "number \(character.characterNumber)"
        return UUID(seed: "org-play-character \(playerID.uuidString) \(key)")
    }

    private static func normalized(_ text: String) -> String {
        text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
