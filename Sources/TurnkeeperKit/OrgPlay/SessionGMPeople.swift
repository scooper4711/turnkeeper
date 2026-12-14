import Foundation

/// Another GM picked from People (R14.8.2): the people offered, the one an Org Play ID is, and the characters a GM
/// can be credited with. Nothing new is stored: a session keeps the picked person's Org Play ID, and their name
/// where none is kept yet, in its existing `gmOverride`.
public extension Library {
    /// The people a session's other GM is picked from: everyone in People with an Org Play ID, but Me, by name.
    var gmPeople: [OrgPlayPlayer] {
        seatablePlayers.filter { !$0.societyID.isEmpty }
    }

    /// The person in People an Org Play ID belongs to, among `gmPeople`; nil for an empty ID or one no one has.
    func gmPerson(societyID: String) -> OrgPlayPlayer? {
        let societyID = societyID.trimmingCharacters(in: .whitespaces)
        guard !societyID.isEmpty else { return nil }
        return gmPeople.first { $0.societyID == societyID }
    }

    /// The characters a GM can credit a session to: the person's own of the session's game that have a character
    /// number. None without a person.
    func creditCharacters(of person: OrgPlayPlayer?, in session: OrgPlaySession) -> [OrgPlayCharacter] {
        guard let person else { return [] }
        return person.characters(in: game(of: session)).filter { !$0.characterNumber.isEmpty }
    }

    /// The other GM's name from People on a session whose override has none yet, as when the report sheet kept a
    /// GM picked there. A name already kept, such as the one paizo.com gave, stays.
    internal func namingGM(of session: inout OrgPlaySession) {
        guard let societyID = session.gmOverride?.societyID else { return }
        session.nameGM(gmPerson(societyID: societyID))
    }
}

public extension OrgPlaySession {
    /// Reports for another GM picked from People: their Org Play ID and name, and the credit number, which was for
    /// whoever was the GM before, is cleared.
    mutating func reportFor(gm person: OrgPlayPlayer, by rule: SessionGMRule) {
        reportFor(gmSocietyID: person.societyID, by: rule)
        nameGM(person)
        creditCharacterNumber = ""
    }

    /// Names the other GM after the person with the same Org Play ID, where no name is kept yet.
    internal mutating func nameGM(_ person: OrgPlayPlayer?) {
        guard let person, person.isNamed, var gm = gmOverride, gm.name == nil,
              gm.societyID == person.societyID else { return }
        gm.name = person.name.trimmingCharacters(in: .whitespacesAndNewlines)
        gmOverride = gm
    }
}

public extension ReportDraft {
    /// Reports for another GM picked from People, as a session's page does (`OrgPlaySession.reportFor(gm:by:)`).
    mutating func reportFor(gm person: OrgPlayPlayer) {
        gmSocietyID = person.societyID
        gmCharacterNumber = ""
    }
}
