import Foundation

/// Comparing a character's name in Turnkeeper with paizo.com's (R13.12.3, R14.30.2): case, accents and extra
/// spaces don't make two names differ.
public enum PaizoNames {
    public static func areSame(_ one: String, _ other: String) -> Bool {
        folded(one) == folded(other)
    }

    /// Whether nothing is typed.
    public static func isBlank(_ name: String) -> Bool {
        folded(name).isEmpty
    }

    private static func folded(_ name: String) -> String {
        name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}

public extension ReportedPlayer {
    /// The reminder for a character paizo.com calls something else than Turnkeeper did when the report was sent
    /// (R13.12.3): the report went in under paizo.com's name, and the player should rename the character there.
    /// Nil where the names agree, and where paizo.com gave none.
    var nameReminder: String? {
        guard let paizoName, !PaizoNames.isBlank(name), !PaizoNames.areSame(paizoName, name) else { return nil }
        return "\(name): paizo.com has this character as “\(paizoName)”: "
            + "remind the player to rename it on paizo.com."
    }
}

public extension SessionReport {
    /// The reminders for the characters whose names differ on paizo.com, in the order reported.
    var nameReminders: [String] { players.compactMap(\.nameReminder) }
}

public extension Library {
    /// The reminders of a session's report, for its page (R13.12.3): none until it is reported, and none once the
    /// report is forgotten.
    func nameReminders(of session: OrgPlaySession) -> [String] {
        guard let reportID = session.reportID else { return [] }
        return reports.first { $0.id == reportID && !$0.isDeleted }?.nameReminders ?? []
    }
}
