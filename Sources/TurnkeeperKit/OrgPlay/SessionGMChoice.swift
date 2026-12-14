import Foundation

/// Who reports a session (R14.8): Me, credited to one of my characters, or another GM, by their Org Play ID and
/// character number. Nothing stores the choice: it is read from the Org Play ID the session reports under.
public enum SessionGMChoice: Sendable, Hashable, CaseIterable {
    case me, anotherGM
}

/// The rule a session's GM choice follows, from Me's Org Play ID and its event's own Default GM Org Play ID (R13.4).
/// The session's page and its Report to Paizo sheet both choose through it, so the two can't drift.
public struct SessionGMRule: Sendable, Hashable {
    /// Me's Org Play ID; empty when Me has none, or there is no Me yet.
    public let meID: String
    /// The event's own Default GM Org Play ID; empty when it has none.
    public let eventGMID: String

    public init(meID: String, eventGMID: String) {
        self.meID = meID.trimmingCharacters(in: .whitespaces)
        self.eventGMID = eventGMID.trimmingCharacters(in: .whitespaces)
    }

    /// Whether the event names a GM other than Me as its default.
    public var eventNamesAnotherGM: Bool { !eventGMID.isEmpty && eventGMID != meID }

    /// The ID a session without another GM reports under: the event's own, else Me's.
    public var defaultID: String { eventGMID.isEmpty ? meID : eventGMID }

    /// Whether Me can be chosen. Where the event names another GM, Me is told apart only by Me's own Org Play ID,
    /// so without one Me can't be chosen until it is set in People.
    public var canChooseMe: Bool { !meID.isEmpty || !eventNamesAnotherGM }

    /// The choice an Org Play ID reports as: Me for Me's ID (an empty one too while Me has none), else another GM.
    public func choice(reportingUnder societyID: String) -> SessionGMChoice {
        societyID.trimmingCharacters(in: .whitespaces) == meID ? .me : .anotherGM
    }

    /// The Org Play ID a choice starts the report under: Me's for Me; for another GM the event's default when it
    /// names someone else, else none yet.
    public func societyID(choosing choice: SessionGMChoice) -> String {
        switch choice {
        case .me: meID
        case .anotherGM: eventNamesAnotherGM ? eventGMID : ""
        }
    }

    /// What a session stores to report under an Org Play ID: nothing for the default ID, else the ID itself.
    public func storedOverride(reportingUnder societyID: String) -> String {
        let societyID = societyID.trimmingCharacters(in: .whitespaces)
        return societyID == defaultID ? "" : societyID
    }

    /// Whether a credit character number is typed rather than one of these characters'.
    public static func isTyped(credit number: String, among characters: [OrgPlayCharacter]) -> Bool {
        !number.isEmpty && !characters.contains { $0.characterNumber == number }
    }
}

public extension OrgPlaySession {
    /// The Org Play ID the session reports under: its other GM's, else the rule's default.
    func reportingSocietyID(by rule: SessionGMRule) -> String {
        let other = gmOverride?.societyID.trimmingCharacters(in: .whitespaces) ?? ""
        return other.isEmpty ? rule.defaultID : other
    }

    /// Who reports the session, Me or another GM, as the rule reads it.
    func gmChoice(by rule: SessionGMRule) -> SessionGMChoice {
        rule.choice(reportingUnder: reportingSocietyID(by: rule))
    }

    /// Chooses who reports the session and clears the credit number, which was the other choice's. Me clears the
    /// other GM, or names Me's own ID where the event names another GM; another GM starts from the event's default
    /// when it names someone else. Choosing another GM where nothing is typed for one yet changes only the credit
    /// number. Me can't be chosen where the rule says so (`canChooseMe`): nothing changes.
    mutating func choose(_ choice: SessionGMChoice, by rule: SessionGMRule) {
        guard choice == .anotherGM || rule.canChooseMe else { return }
        reportFor(gmSocietyID: rule.storedOverride(reportingUnder: rule.societyID(choosing: choice)))
        creditCharacterNumber = ""
    }

    /// Reports under an Org Play ID typed for another GM: the default ID is stored as none.
    mutating func reportFor(gmSocietyID typed: String, by rule: SessionGMRule) {
        reportFor(gmSocietyID: rule.storedOverride(reportingUnder: typed))
    }
}

public extension ReportDraft {
    /// Who the sheet reports as, Me or another GM, as the rule reads its GM's Org Play ID.
    func gmChoice(by rule: SessionGMRule) -> SessionGMChoice {
        rule.choice(reportingUnder: gmSocietyID)
    }

    /// Chooses who the sheet reports as, as a session's page does (`OrgPlaySession.choose(_:by:)`): the GM's Org
    /// Play ID starts from the choice, and the credit number, the other choice's, is cleared.
    mutating func choose(_ choice: SessionGMChoice, by rule: SessionGMRule) {
        guard choice == .anotherGM || rule.canChooseMe else { return }
        gmSocietyID = rule.societyID(choosing: choice)
        gmCharacterNumber = ""
    }
}

public extension Library {
    /// The GM rule of a session: Me's Org Play ID and its event's own Default GM Org Play ID.
    func gmRule(of session: OrgPlaySession) -> SessionGMRule {
        let event = campaigns.first { $0.id == session.campaignID && !$0.isDeleted }
        return SessionGMRule(meID: me?.societyID ?? "", eventGMID: event?.defaultGMID ?? "")
    }

    /// The characters Me can credit a session to: Me's own of the session's game that have a character number.
    func gmCreditCharacters(of session: OrgPlaySession) -> [OrgPlayCharacter] {
        guard let me else { return [] }
        return me.characters(in: game(of: session)).filter { !$0.characterNumber.isEmpty }
    }
}
