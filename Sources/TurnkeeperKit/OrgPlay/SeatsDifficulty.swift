import Foundation

/// What a session's seated characters come to (#327): their points and the difficulty those pick, as the session's
/// Seats section and Who's here?'s table show it. The difficulty is the one the Encounters section marks
/// "(from points)", so the two always agree.
public struct SeatsDifficulty: Equatable, Sendable {
    /// "Challenge points", or "Party points" for Easier, Base and Harder, as the scenario page names them.
    public var title: String
    /// "14 CP (Amiri at level 3) · 12–15 CP", or "12 points · Base"; with "· assumed levels 1–4" after it while the
    /// scenario has no levels typed.
    public var text: String
}

public extension Library {
    /// What the session's seats come to; nil when its scenario is gone or has one version, or no one is seated.
    /// Table Buddies are named with their levels, as on a party's page (R6.8). Points outside every band point to
    /// the nearest one, which the line says, and levels assumed for a scenario without typed ones are named, as the
    /// Table Buddy note names them.
    func seatsDifficulty(of session: OrgPlaySession) -> SeatsDifficulty? {
        guard let pick = challengePoints(of: session),
              let scenario = scenarios.first(where: { $0.id == session.scenarioID }),
              let difficulty = preselectedDifficulty(of: session) else { return nil }
        let isChallengePoints = scenario.pointScheme == .challengePoints
        let buddies = tableBuddiesNote(of: table(for: session))
        let nearest = pick.label == nil ? " (nearest)" : ""
        let levels = levels(of: scenario)
        let assumed = levels.isAssumed ? " · assumed levels \(levels.levelRange)" : ""
        return SeatsDifficulty(title: isChallengePoints ? "Challenge points" : "Party points",
                               text: "\(pick.pointsText)\(buddies) · \(difficulty)\(nearest)\(assumed)")
    }
}
